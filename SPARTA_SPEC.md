# Sparta Specification

**Status:** living specification — slice 3c implemented 2026-12-19
**Repo:** `Sparta` (private; no license chosen yet)
**Siblings used as dependencies:** `AsterismLang`, `Accretion`, `Nebula (Graphics API)`

---

## 1. Vision

Sparta is a **local-first alternative to Google Docs** built around
**unlimited nested subtabs**, with the Asterism code editor and an optional
AI panel inside the same workspace.

- Every workspace, document, and tab is backed by ordinary files on disk.
- A document is a tree of tabs, and any tab can own child tabs to any depth.
- Prose tabs are Markdown-backed with a source editor and rendered preview;
  code tabs are Asterism source pages with local intelligence.
- The hub discovers registered document folders and searches them locally.
- The AI panel is a **want, not a need**. By explicit user direction it is
  deferred until the app is largely complete. When added it is configured
  only in the GUI (never command-line config), has per-model adapters and
  reasoning **effort levels only** (`low`, `medium`, `high`, `xhigh`,
  `max`), and never becomes a permission system.

Non-goals right now: collaborative cloud sync, accounts, plugin markets,
permission levels, AI calls before the app is complete, and cloud-required
document access.

---

## 2. Superdirectory rules

Sparta belongs to the sibling-project superdirectory. Each project stays its
own git repository and a clean consumer of the others.

1. **Depend through local symlinks under `deps/`.** Tracked relative links:
   - `deps/asterism -> ../../AsterismLang`
   - `deps/accretion -> ../../Accretion`
   - `deps/nebula -> ../../Nebula (Graphics API)`
2. **Do not vendor or fork siblings.** Capabilities that belong to a
   dependency go upstream in that dependency.
3. **Extend upstream; do not cross-contaminate.**
   - Slice 1 needed readable prose/code, so Accretion's HUD glyph baker
     (`Accretion/src/text.ast`) gained lowercase and ASCII punctuation and
     stopped folding lowercase to uppercase (Accretion `d1bf8c0`).
   - Slice 2 needed Ctrl/Shift shortcuts, so Nebula's Wayland client
     (`nebula-rt/src/wl_surface.ast`) now snapshots held modifiers per queued
     key (`nrt_wl_key_mods`; Nebula `d239c05`). Accretion's include graph
     resolves its nested `deps/nebula` checkout for Nebula headers; that
     checkout carries the same modifier patch so Sparta compiles through the
     canonical Accretion import path without duplicate symbols.
   - Sparta did not fork the font, the Wayland client, or the shader.
4. **Cross-reference rather than absorb.** Documents are plain files; the
   hub indexes registered roots. A workspace can reference sibling project
   files without importing them into a database.

Asterism resolves imports by raw path text, not normalized path. Files that
must share modules already imported by Accretion import through the same
path form Accretion uses (for example
`../deps/accretion/src/../deps/nebula/nebula-rt/src/wl_surface.ast`).

---

## 3. On-disk document model

A **document** is a folder. A **tab** is a file, not a subdirectory.

```
workspace/
  welcome/                       # one document folder
    .sparta/
      manifest.json              # schema, title, description, tab tree
    start.md                     # tab body: Markdown prose
    nested.md
    deep.md
    shape.ast                    # tab body: Asterism code
    roadmap.md
  asterism-guide/
    .sparta/manifest.json
    overview.md
    forms.md
    hello.ast
```

### 3.1 Manifest schema (`version: 1`)

```json
{
  "version": 1,
  "title": "Welcome to Sparta",
  "description": "Start here: local-first documents with unlimited nested tabs.",
  "pages": [
    {
      "id": "start",
      "title": "Start Here",
      "file": "start.md",
      "parent": null,
      "order": 0
    },
    {
      "id": "nested",
      "title": "Nested Tabs",
      "file": "nested.md",
      "parent": "start",
      "order": 1
    }
  ]
}
```

- `id` — unique within the document; stable reference used by `parent`.
- `title` — display title.
- `file` — path relative to the document folder. Must be relative, with no
  leading `/` and no `..` substring. Extension selects body type:
  `.md` → Markdown (kind 1), `.ast` → Asterism (kind 2).
- `parent` — parent tab `id`, or `null` for a root tab.
- `order` — sibling sort key (integer, ascending); ties break by manifest
  index. Missing `order` defaults to the page's array index. New tabs use
  `max(sibling orders) + 1`.
- `description` — optional document summary shown on hub cards.

Children are resolved dynamically from `(parent, order, manifest index)`, so
moving a tab is a manifest edit and never a folder move. Depth is computed
from parent chains; valid documents have no missing parents and no cycles.

Manifest JSON is intentionally bounded: unknown object keys are skipped,
numbers are integers, and short string escapes (`\"`, `\\`, `\/`, `\n`,
`\r`, `\t`, `\b`, `\f`) are supported. `\uXXXX` escapes are rejected with
`invalid_json` until the manifest reader moves to the full JSON layer.

### 3.2 Core storage implementation (`src/core/store.ast`)

Fixed-capacity loaded store: 64 documents, 512 tabs. Documents own
contiguous ranges `[first, first+count)` in the tab array; tree relations
are global tab indices plus manifest `parent` text. Loading/orphan/file
failures roll back appended tabs and leave the document count unchanged.
The workspace loader skips invalid sibling folders.

| Code | Meaning |
|---:|---|
| 0 | ok |
| 1 | capacity exceeded |
| 2 | invalid JSON |
| 3 | invalid schema/version/required field |
| 4 | duplicate tab id |
| 5 | unknown parent |
| 6 | parent cycle |
| 7 | unsafe file path / unsupported extension |
| 8 | missing body file |
| 9 | missing manifest / I/O failure |

**Inserting a tab** into any loaded document (not only the last one) uses
`sp_tab_add`: validates and appends the new tab, shifts tabs
`[insert_at, new_slot)` right by one, updates shifted parent indices, moves
later documents' `first` offsets by one, then writes the new tab into the
target document's range at `insert_at = doc.first + doc.count`. A
regression suite (`tests/test_store_tabs.ast`) verifies shifted ranges and
manifest saves across three loaded documents.

**Rename / reorder / delete.** `sp_tab_rename` updates only the display title;
`sp_tab_move(dir)` swaps (order, manifest index) rank with the adjacent
sibling, nudging order by ±1 on equal-order ties; `sp_tab_delete` reparents
direct children to the deleted tab's parent, shifts later tabs left,
decrements shifted parent indices and later documents' `first`, lowers the
owning document's count and total tab count, then **recomputes cached depths
for all remaining tabs** (`sp_chain_depth`) because descendants of
reparented children change level. Tests cover rename, sibling reorder,
delete-with-reparent across three docs, and save/reload.

### 3.3 Persistence behavior

- Every edit calls `sp_tab_set_body`: writes the tab file immediately
  (`bopen` truncate + `bwrite_buf` + `bclose`) and updates the in-memory body
  used by search/preview.
- New tabs write their starter body and save the document manifest.
- New documents create `<workspace>/<slug>/.sparta/manifest.json`, a `home`
  tab/`home.md`, and save the manifest; slug collisions get `-2`, `-3`, …
- **Known limitations:** writes are not atomic (no temp+rename), there is no
  file watcher or conflict detection, and undo history is in memory only.
  Editor buffer limit is 16 KiB per tab.

---

## 4. Editing engine (`src/core/editor.ast`)

A pointer-owned buffer (`ed_create`) with no global state:

```
+0  len i32        +4  caret i32      +8  anchor i32
+12 cap i32 (16384) +16 undo_n i32     +20 redo_n i32
+24 text ptr (16 KiB) +32 undo ptr +40 redo ptr
    24 snapshots each, stride 16392: [len i32][caret i32][16384 bytes]
```

Operations: set/text/len, line/column geometry (`ed_line_start`, `ed_end`,
`ed_line_text`, `ed_line_count`, caret line/col), range text extraction, file
load/save, insert string/char/newline/spaces, auto-indent newline
(`ed_enter_auto` inserts newline + current leading spaces), backspace/delete,
select-all/selection delete, caret move left/right (char or word), up/down
preserving column, home/end, document start/end, page up/down, checkpoint
before mutations, undo/redo. App-level internal clipboard stores selected
range text and inserts it back; selection replacement works.
Every mutating edit pushes the pre-edit snapshot, clears redo, and performs
one full-buffer snapshot restore on undo/redo. New edits after undo clear
redo.

**Selection overlay.** `spa_edit_render` records each chunk label that
intersects the selection into a pointer-owned table (`+192`, 512 records:
label id, chunk byte range, caret display offset). After the layout solve,
`spa_sel_overlay` places translucent root highlight rectangles over the
selected glyph runs (clamped to each label's scroll clip rect) using the HUD
advance `0.65 × 14 = 9.1 px` and accounting for the inserted caret glyph.
Highlights render beneath the glyph pass, are bound to action 20 at the chunk
start so clicking still moves the caret, and are reused/repositioned after
scroll-triggered layout solves.

Boundary-safety rule: guarded memory reads are nested conditionals; Asterism
`&` is a normal call and evaluates both operands, so `p > 0 & load(p-1)` is
forbidden. Regression tests cover caret-0 inserts, mid-buffer insert/delete
tail shifts, newline preservation, word/page motion, selection replacement,
undo/redo, and file round-trip.

`ed_text` materializes the whole buffer as an Asterism string; UI rendering
uses per-line extraction with width-aware chunks. The chunk width comes from
`spa_edit_cols(ap)` = `clamp((window_width - 364) / 9 - 7, 28, 88)` so lines
wrap fewer columns in narrower windows and cap at 88 columns at 1280 px.

---

## 5. Hub, navigation and creation

### 5.1 Hub

- One card per loaded document: index, title, 56-char description preview,
  tab count, Asterism page count, open button. Card rows are 250 px high and
  reflow by window width: 3 columns at ≥1100 px, 2 columns at ≥760 px, 1
  column below; the final row pads missing slots with invisible spacers so
  cards keep consistent width.
- Sidebar shows workspace summary, dynamic `N DOCS` / `N TABS`, `New
  Document`, a **Switch to Light / Switch to Dark** theme button, and the
  local-only note.
- Search scans tab titles, document titles, and bodies case-insensitively.
  Ranking keeps title bands above body hits:

```
tab title match:   10000 + (prefix ? 5000 : 0) - position*10 + min(title_occ,5)*50
document title:     5000 + (prefix ? 2500 : 0) - position*10 + min(dococc,5)*50
body match:          100 + min(body_occ,20)*5 - position        (min 1)
```

Hits show band/document overline, tab title, plain snippet (truncated for
display), and `Open`; hub shows top 3 with `+ N MORE`. Snippets are stored
per hit (up to 64). Empty query shows cards; zero hits shows an empty state
with Clear.

### 5.2 Document workspace

- **Sidebar:** Back to Hub, document title, tab count, scrollable full tree
  (all depths with space indentation; current highlighted with theme-aware
  selection fill, active text primary/inactive secondary), theme switch
  button, autosave note.
- **Top bar:** breadcrumb buttons root→current, then `Edit`/`Preview`
  toggle, `Undo`, `Redo` (edit mode only), `Check` (code pages), `New Tab`,
  `Page`.
- **Tab strip:** siblings at the current level, active highlighted.
- **Page heading:** document/level overline, page title, meta line:
  - preview: `PREVIEW / <file> / PLAIN FILE`
  - edit: `EDITING / AUTO-SAVED TO <file>` (or `SAVE FAILED`)
  - Asterism pages append structural ` / SYNTAX OK` or ` / N ISSUES`, then a
    compiler state when applicable: ` / COMPILER OK`, ` / COMPILER ERRORS`,
    ` / CHECKER UNAVAILABLE`, ` / COMPILING...` (background job active), or
    ` / CHECK PENDING` (idle debounce armed).
  - Meta text color is semantic: green success for `COMPILER OK`, red for
    `COMPILER ERRORS` or save failure, amber for structural issues /
    pending / compiling / unavailable checker, secondary otherwise.
- **Body:** scrollable preview (Markdown renderer or code renderer) or
  line-numbered source editor (`> 001  ` active line, `  002  ` others,
  caret `|` inserted at its column, translucent selection highlight behind
  selected text, click chunk to set caret). Preview wrap widths derive from
  the window width: body columns `clamp((w - 350) / 7, 30, 84)`, heading
  columns proportional up to 58, code columns `clamp((w - 340) / 8 - 7, 36,
  94)`. At 1280 px these equal the original 84 / 58 / 94 widths.
- **Semantic text colors.**
  - Markdown preview: leading `#` headings accent, `##` accent-2, `###`
    primary; fenced code blocks between ```` ``` ```` lines render in teal
    at 14 px; body primary.
  - Markdown source: heading lines accent, list lines accent-2, blockquote
    lines secondary, fence lines muted, body primary.
  - Asterism source/preview: comment lines starting with `;` (after leading
    spaces) muted; declaration lines starting with `[F:` accent-2; other
    code primary. (Line-level facets; token-level spans remain future work.)
  - Structural diagnostics amber; compiler error rows red.
  - Overlines accent, titles primary, secondary text secondary, stats/captions
    muted, tree active/inactive rows primary/secondary, buttons use ghost
    primary, primary/active/danger on-accent, subtle secondary.
- **New Tab sheet:** replaces body region while open. Title field, buttons
  `Markdown Page`, `Asterism Code`, `Cancel`; Enter creates Markdown.
  New tab is created as a **child of the current tab**, file slugged from
  title (`sprint-notes.md`), starter body `# title\n\n` or `; title\n`,
  manifest saved, editor opened on it.
- **New Document sheet:** replaces hub content region. Title field,
  `Create Document` / `Cancel`; Enter creates. Document folder slugged,
  starter `home.md`, opened directly in edit mode. Search query cleared.
- **Diagnostic rows:** Asterism pages show up to 5 diagnostics before body:
  `! LINE r:c - unmatched closing bracket|unclosed opening bracket`.
  Clicking a row (in preview or edit) loads edit mode for the tab and places
  the caret at that line start.

### 5.3 Keyboard map

| Key | Hub | Document preview | Document edit | Modal |
|---|---|---|---|---|
| printable | edits search query | — | inserts char (Shift = symbols/uppercase) | edits title |
| Enter | opens first search hit | — | inserts auto-indented newline | confirms (Markdown tab / doc / rename) |
| Backspace | edits query | — | deletes previous byte/selection | edits title |
| Delete | — | — | deletes byte/selection | — |
| Tab | cycles focus | cycles focus | inserts 2 spaces | cycles focus |
| arrows / Home / End | — | — | caret motion (Shift extends selection) | — |
| PageUp / PageDown | — | — | move ~14 lines | — |
| Ctrl+Left / Right | — | — | word caret motion | — |
| Ctrl+Home / End | — | — | document start/end | — |
| Ctrl+A | — | — | select all + visible highlight overlay | — |
| Ctrl+C / X / V | — | — | internal clipboard copy / cut / paste | — |
| Ctrl+Z | — | — | undo + autosave | — |
| Ctrl+Y / Ctrl+Shift+Z | — | — | redo + autosave | — |
| Ctrl+S | — | — | save | — |
| Escape | closes window (Wayland callback) | closes | closes | closes |

Modifier snapshots come from `nrt_wl_key_mods(wl, i)` (bit 0 Ctrl, bit 1
Shift, bit 2 Alt).

### 5.4 Click mapping

Each rebuild zeroes a 2048-byte map from retained node id to `(action,arg)`:

| Action | Meaning |
|---:|---|
| 1 | open document (`arg` = doc index) |
| 2 | open tab (`arg` = global tab index) |
| 3 | back to hub |
| 4 | clear search and focus search |
| 5 | toggle edit/preview (loads editor on entering edit) |
| 6 / 7 | undo / redo when editing |
| 8 | open New Tab modal |
| 9 | open New Document modal (clears query) |
| 10 / 11 | confirm New Tab as Markdown / Asterism |
| 12 | confirm New Document |
| 13 | cancel modal |
| 20 | editor caret to byte offset (`arg`) |
| 21 | jump to diagnostic line (`arg` = 1-based line) |
| 22 | run authoritative compiler check (code pages) |
| 23 | confirm rename |
| 24 | confirm delete page |
| 25 | open Page Actions sheet |
| 26 | open Rename sheet |
| 27 / 28 | move current page up / down among siblings |
| 29 | open Delete confirmation sheet |
| 30 | toggle dark/light theme (`dark.m10theme` ↔ `light.m10theme`) |

Modal ids: 1 New Tab, 2 New Document, 3 Page Actions, 4 Rename, 5 Delete confirm.
While a modal is open only its own confirm/cancel/action codes are accepted.

---

## 6. Application architecture

### 6.1 Process and presentation

- Language: **Asterism**, compiled to native ELF by
  `deps/asterism/bin/asterism-s2`.
- UI: **Accretion** retained scene (layout solver, exact SDF hit-testing,
  input state, 2DGS glows, glyph placements) composited by
  `accretion_ui.nsl` on Vulkan compute.
- Runtime: **Nebula** Vulkan 1.3 + Wayland `xdg-shell`; one 1280×800 window
  presented through `nrt_wl_present_img` (compute image blitted to
  swapchain). No browser engine or C glue.
- Live loop polls Wayland, handles resize/pointer/buttons/scroll/key
  events, rebuilds the scene on state changes, renders/presents. The event
  loop currently renders each frame after events.

### 6.2 Modules

```
src/app.ast                  UI, event loop, key mapping, CLI, UI test
src/core/store.ast           documents, tabs, manifest parse/save, search arming
src/core/search.ast          ranked search + snippets
src/core/editor.ast          multiline buffer, caret, undo/redo, file I/O
src/core/asterism_check.ast  structural checker + asterism-s2 log parser
```

App pointer fields (512 B): doc/tab/mode/focus, UI/GPU/Wayland/theme handles,
click map, search/scroll nodes, viewport, hits, first-frame, editing flag,
editor ptr (128..135), editor_tab (148), modal kind, modal input node,
save state, Asterism result ptr (152), compiler checked tab/status (160/164),
compile due ns (168..175), compile generation/job tab/job generation
(176/180/184), selection records ptr (192), selection overlay base/count/used
(200/204/208). Typed `SpaStrings` holds query, modal, workspace, `tpath`
(current theme path), clipboard, compiler summary and diagnostic list.

### 6.3 Typography, glyph budget and color

Accretion's shader uses a 5×7 bitmap/SDF HUD glyph table, now with a
**1024-glyph placement buffer** (raised from 512 in Accretion `072ad8c`,
which fixed the search view clipping the third hit's action label). Glyphs
carry RGBA color through the existing lane layout; Accretion nodes store
per-node color at bytes +224..+239 via `acc_set_text_color` and expose an
explicit-color flag at +240 so theme defaults do not overwrite semantic
colors. `acc_text_build_all` reads node color instead of hard-coded
near-white.

Sparta layers a semantic role table in `spa_text_role`: primary, secondary,
muted, accent, accent-2, success, warning, danger, on-accent, code. Colors
come from theme tokens (text_primary, text_secondary, accent, accent2,
text_on_accent, danger) with mode-aware success (#62E2A4 dark / #0E7A47
light), warning (#FFC56E dark / #9A5A00 light), and code (#61D6D6 dark /
#0A6B6D light). `spa_theme_text` runs after each scene build and gives any
uncolored visible label the theme's primary ink, so every label works in
both themes. Text remains bitmap HUD styling; true TTF-derived MSDF
typography (variable weights, shaped text, exact measurement) and token-level
colored spans/squiggles remain the next typography milestones. Selection
uses translucent overlay rectangles behind glyphs (accent tint in dark mode,
paler blue in light mode). See `docs/DESIGN_FOUNDATION.md`.

### 6.4 Theme tokens and switching

The app loads `dark.m10theme` or `light.m10theme` via `theme_load` from the
CLI path and stores the active path in `SpaStrings.tpath`. The sidebar theme
button (action 30) calls `spa_theme_other` (swaps the `dark.m10theme` /
`light.m10theme` suffix), loads the sibling theme, destroys the old theme,
stores the new pointer at `ap+64`, updates `tpath`, and rebuilds.

Theme mode drives palette branches in `spa_light`: dark base background
(0.03, 0.04, 0.07) vs light paper base (0.925, 0.95, 0.985) with reduced
glow opacity; card/sidebar tints derive from `glass_tint`; input, ghost
button, subtle button, document body, sidebar tree, active tree rows, and
selection overlays use light/dark branches while primary/active/danger
buttons use accent/danger tokens directly. Border strokes use cool glass
tints in dark mode and soft blue-gray strokes in light mode. Radius and
shadow opacity still come from the theme. Reduced-motion remains a no-op
because scenes rebuild instead of animating.

---

## 7. Asterism mode

**Implemented now:**
- **Structural checker (local, instant):** pointer-owned result buffer via
  `ast_create` / `ast_check_into` (no global regions; avoids compiler region
  conflict); ignores `;` line comments; bracket stack catches unmatched `]`
  and unclosed `[` with line/column. Runs on every Asterism page rebuild
  (including while editing). Meta shows `SYNTAX OK` / `N ISSUES`; up to 5
  rows show `! LINE r:c - message`; click jumps to the line in edit mode.
- **Immediate authoritative check:** `spa_compile_check` runs
  `deps/asterism/bin/asterism-s2 <file> <tmp.out>` through `/bin/sh -c`
  synchronously when opening a code tab, toggling Edit → Preview, or pressing
  `Check`. It cancels any pending debounce and supersedes in-flight jobs via
  the generation counter.
- **Debounced background checks:** edit saves on code pages invalidate the
  compiler result and call `spa_compile_schedule` (due = monotonic
  `clock_ns() + 650 ms`). `spa_compile_tick` runs in the live frame loop:
  when due and no job is active it starts a detached background check
  (`/bin/sh -c '( cc src out >/dev/null 2> log; echo __SPARTA_EXIT:$? >>
  log; echo 1 > done ) &'`), reaps the short outer shell, and records
  `job_tab`/`job_gen`. Subsequent frames poll `stat_mode(done)` without
  blocking; when `done` exists the log is read, result applied only if the
  tab is current and `job_gen == generation`, and temp files are removed
  (through `/bin/rm -f`, because Asterism's `unlink` builtin leaves stale
  `rdx` as `unlinkat` flags). Edits during a job bump the generation and arm
  a new due time; stale results are discarded and the replacement starts
  once due. Tab switches/open/back/create/delete cancel pending work.
- **Multi-diagnostic parser:** `ast_parse_diags(log, maxn)` lives in
  `src/core/asterism_check.ast`, scans every `[ERR:<code>]` group for its
  following `[FAIL:<detail>]`, collapses adjacent duplicates, skips
  `CHECK_FAILED` unless nothing else was reported, caps each line at 100
  chars, and returns newline-separated `CODE: detail` rows (up to 6 shown).
  `spa_compile_apply` sets status (`1` ok, `2` errors, `3` tool fail), the
  first-line summary, and the diagnostic list. Rows render as
  `!! CODE: detail`; missing compiler binary is handled cleanly.
- **Colored diagnostics and facets:** compiler rows red, structural rows
  amber, meta status semantic; comments muted, declarations accent-2,
  Markdown headings/lists/blockquotes/fences colored by role.
- **Page actions:** Rename (display title only), Move Up/Move Down among
  siblings, Delete with confirmation and child reparenting; deleting a
  document's only remaining tab is refused.
- **Editing ergonomics:** auto-indent newline, internal clipboard
  copy/cut/paste over selection, visible selection overlay, responsive
  editor/preview wrap widths and hub card reflow, live dark/light theme
  switch, undo/redo, autosave.

**Planned (editor depth):**
- Token-level colored spans and error squiggles (currently line-level
  colors only), MSDF typography, inline error line jump from compiler
  diagnostics (log currently lacks line numbers).
- Tolerant incremental parse tree with form/call awareness, bracket matching,
  folds.
- System clipboard, IME, mouse drag selection, word delete, search-in-page,
  atomic temp+rename writes, file watcher.

---

## 8. AI architecture (deferred want, not a need)

By explicit user direction AI waits until the app is largely complete.

- **GUI-only configuration:** providers, API keys, base URLs, model entries,
  effort level per model; no environment file or command-line requirement.
- **Effort levels only:** `low`, `medium`, `high`, `xhigh`, `max`; not
  permission levels. Support is per model/adapter and never changes what
  files the app can read.
- **Local-first and explicit:** AI sees only attached context or clearly
  described actions; document files remain authoritative; output is proposed
  text until applied.
- **Transport boundary:** `sparta_ai_transport` interface (request, stream,
  cancel, diagnostics). Linux native HTTP(S) transport; CosmOS backend reuses
  verified Ring-3 TCP/DNS + pure-Asterism TLS 1.3 (`net_stack_srv.ast`,
  `tls13_https_cli.ast`).
- Per-model adapters normalize streaming deltas, usage, effort parameters;
  panel scoped to current tab by default.

---

## 9. Milestones

| # | Slice | State |
|---:|---|---|
| 1 | Spec + repo skeleton + headless store/search + native hub/document preview UI | **done** (2026-12-19) |
| 2 | Multiline editor core, Markdown source+preview, autosave, undo/redo, shortcuts, New Tab / New Document, structural Asterism diagnostics, tab-insertion fix | **done** (2026-12-19) |
| 3 | Authoritative `asterism-s2` checks, auto-indent, internal clipboard, rename/move/delete page actions with depth-safe reparenting | **done** (2026-12-19) |
| 3b | Debounced non-blocking idle compiler checks + multi-diagnostic parsing/display, stale-job discard, visible selection highlight overlay, responsive document wrap widths | **done** (2026-12-19) |
| 3c | Per-node colored glyphs upstream, 1024-glyph budget, semantic text roles, colored diagnostics/facets, live dark/light theme switch, responsive hub card reflow | **done** (2026-12-19) |
| 3d | Remaining editor polish: system clipboard/IME, token-level colored spans/squiggles, atomic writes, file watching, true MSDF typography | next |
| 4 | Repository/code workspaces + CosmOS portability pass | planned |
| 5 | AI panel (deferred want): GUI provider/model settings, effort levels, transport, streaming | after app largely complete |

### Slice 3c acceptance (current)

- Upstream Accretion (`072ad8c`) adds per-node glyph colors
  (`acc_set_text_color`, explicit flag/getter) and a 1024-glyph placement
  buffer; `tests/test_accretion.ast` verifies node color reaches glyph
  placements (`ok accretion_glyph_color=0.8`) and the Accretion live GPU
  suite passes.
- `tools/build.sh` compiles app + 4 headless test binaries.
- `tools/check.sh` passes:
  - `test_core` — load, tree ordering/depth, search ranking, malformed
    manifests/rollback, create/save/reload round-trip.
  - `test_editor` — geometry, motion, word/page, selection, range text,
    middle insert tail shift, auto-indent newline, undo/redo, file round-trip.
  - `test_store_tabs` — tab insertion shift across docs, rename, sibling
    reorder, delete with reparent + depth recompute, reload intact.
  - `test_asterism` — structural diagnostics and compiler log parsing
    (single/multiple errors, maxn, duplicates, wrapper-only, empty).
  - app `--ui-test` — cards/search/edit/undo/redo, internal clipboard,
    selection overlay creation + click mapping, New Tab/Document, Page
    actions, synchronous compiler check, debounced background checks with
    stale-job discard and async diagnostics, and theme toggle dark → light →
    dark (`theme=1`). No `/tmp/sparta_cc_*` files remain.
- `tools/check.sh --gpu` renders 13 offscreen Vulkan frames: 9 dark shots
  plus light-theme hub, document preview, selection, and New Tab sheet.
- Visual QA at 900×700 confirmed two-column hub reflow and document/preview
  wrapping without horizontal clipping.
- Live Wayland smoke run exits 0.

---

## 10. Known limitations / next risks

1. **Asterism compiler diagnostics:** background checks run 650 ms after
   typing pauses; compiler output supplies code/detail text but no line
   numbers, so there is no inline jump for compiler rows; repeated log
   entries are deduplicated. Structural rows are amber and compiler rows red,
   but highlighting is line-level without squiggles or token spans yet.
2. **Bitmap HUD font** remains the biggest visual gap to Tauri-grade polish:
   fixed 5×7 glyphs, white-table-derived monospace advance, no weights or
   shaped kerning; true MSDF typography is still needed. The glyph placement
   budget is now 1024 entries in Accretion.
3. **Editor depth:** internal clipboard only (not system clipboard), no
   input method (IME), no mouse drag selection, Tab inserts spaces instead
   of moving focus in edit mode, click places caret at wrapped chunk start
   not exact column, selection overlay capped at 64 visible chunks and
   relies on monospace 9.1 px advance (will need rework for MSDF), buffer
   capped at 16 KiB, undo snapshots full-buffer. Auto-indent matches leading
   spaces only (no bracket-aware indent). Document wrap widths and hub card
   columns are responsive, but top toolbar/breadcrumb rows can still
   overflow on very narrow windows (<~640 px), and the 1-column hub only
   fits two 250 px rows vertically without scrolling.
4. **Persistence:** not atomic, no file watcher/external-change handling, no
   delete of a document's last tab (refused), no unsaved indicator (autosave
   every edit). Rename changes display title only, not file path. Compiler
   temp cleanup spawns `/bin/rm -f` because Asterism's `unlink` builtin
   passes stale `rdx` as `unlinkat` flags (upstream fix pending).
5. **Dynamic counts/list growth:** hub reflow tested with 3 docs at 1280 and
   900 px; many docs require more vertical space than the fixed content
   region provides (no hub scroll yet) and very long titles still clip.
   Search remains a linear scan with fixed capacities.
6. **Single window; dark and light themes; no dialogs beyond inline modal
   sheets.** Theme invalid paths fall back to no-op on toggle; custom themes
   without a `dark.m10theme`/`light.m10theme` suffix cannot toggle.
7. **AI, repo workspaces, CosmOS portability pass still ahead; AI last.**
8. **Licensing** intentionally undecided; repositories private.
