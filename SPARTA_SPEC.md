# Sparta Specification

**Status:** living specification — slice 1 implemented 2026-12-19
**Repo:** `Sparta` (private; no license chosen yet)
**Siblings used as dependencies:** `AsterismLang`, `Accretion`, `Nebula (Graphics API)`

---

## 1. Vision

Sparta is a **local-first alternative to Google Docs** built around
**unlimited nested subtabs**, with the planned Asterism code editor and an
AI panel folded into the same workspace.

- Every workspace, document, and tab is backed by ordinary files on disk.
- A document is not a flat list of pages. It is a tree of tabs, and any tab
  can own child tabs to any depth.
- Prose tabs are Markdown-backed and shown rendered; code tabs are Asterism
  source files with editor intelligence in later slices.
- The hub discovers registered document folders and searches them locally.
- The AI panel is optional, configured in the GUI (never command-line
  config), with per-model adapters and reasoning **effort levels only**:
  `low`, `medium`, `high`, `xhigh`, `max`.
- Linux Wayland is the first runtime host. Nothing in the document model or
  application boundaries assumes Linux; a CosmOS port reuses the same core
  and rendering interface later.

Non-goals for slice 1: collaborative cloud sync, accounts, a plugin market,
permission levels, or AI calls.

---

## 2. Superdirectory rules

Sparta belongs to the sibling-project superdirectory. Each project stays its
own git repository and a clean consumer of the others.

1. **Depend through local symlinks under `deps/`.** Tracked relative links:
   - `deps/asterism -> ../../AsterismLang`
   - `deps/accretion -> ../../Accretion`
   - `deps/nebula -> ../../Nebula (Graphics API)`
2. **Do not vendor or fork siblings.** Fixes and capabilities that belong to
   a dependency go upstream in that dependency.
3. **Extend upstream; do not cross-contaminate.** Slice 1 needed lowercase
   and ASCII punctuation for readable prose/code, so Accretion's HUD glyph
   baker (`Accretion/src/text.ast`) gained 52 glyphs and stopped folding
   lowercase to uppercase (commit `d1bf8c0` in Accretion). Sparta did not
   fork the font or patch the shader locally.
4. **Cross-reference rather than absorb.** Documents are plain files; the
   hub indexes registered roots. A workspace can reference sibling project
   files without importing them into a proprietary database.

Asterism resolves imports by path text, not normalized path. When a file
must share modules already imported by Accretion, Sparta imports through the
same canonical path Accretion uses (for example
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
      "order": 0
    }
  ]
}
```

- `id` — unique within the document; stable reference used by `parent`.
- `title` — display title.
- `file` — path relative to the document folder. Must be a relative path
  with no leading `/` and no `..` substring. Extension selects body type:
  `.md` → Markdown (kind 1), `.ast` → Asterism (kind 2).
- `parent` — parent tab `id`, or `null` for a root tab.
- `order` — sibling sort key (integer, ascending); ties break by manifest
  index. Missing `order` defaults to the page's array index.
- `description` — optional document summary shown on hub cards.

Children are resolved dynamically from `(parent, order, manifest index)`, so
moving a tab is a manifest edit and never a folder move. Depth is computed
from parent chains; valid documents have no missing parents and no cycles.

Manifest JSON in slice 1 is intentionally bounded: unknown object keys are
skipped, numbers are integers, and short string escapes (`\"`, `\\`, `\/`,
`\n`, `\r`, `\t`, `\b`, `\f`) are supported. `\uXXXX` escapes are rejected
with `invalid_json` until the manifest reader moves to the full editor JSON
layer.

### 3.2 Core implementation

Headless core lives in `src/core/` and is independent of UI and GPU:

- `store.ast` — fixed-capacity store (`64` documents, `512` tabs),
  schema-aware bounded JSON reader, path validation, parent resolution,
  depth/cycle detection, load/create/save, tab body writes, read accessors.
- `search.ast` — case-insensitive ASCII ranked search over loaded tabs.

Error codes (`sp_last_err`):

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

Failed document loads roll back partially appended tabs and do not change
the document count. The workspace loader skips invalid sibling folders so
one bad document does not hide healthy ones.

### 3.3 Save behavior in slice 1

- `sp_tab_set_body` writes the backing file directly and updates memory.
- `sp_save_doc` serializes the manifest back to JSON.
- **Known limitation:** manifest writes are not yet atomic (write temp +
  rename) and there is no file watcher or optimistic concurrency check.
  Those belong with the editable workspace slice.

---

## 4. Hub and search

The hub is the landing surface. With an empty query it shows one card per
loaded document: index, title, two-line description, tab count, Asterism
page count, and an `Open Document` action.

Typing in the search field filters live. Every keystroke rebuilds the
retained scene with the query, re-focuses the input, and calls
`sp_search`. The query scans **tab titles, document titles, and tab bodies**
(case-insensitive).

Ranking is deliberately explainable and always keeps title bands above
body-only hits:

```
tab title match:   10000 + (prefix ? 5000 : 0) - position*10 + min(title_occ,5)*50
document title:     5000 + (prefix ? 2500 : 0) - position*10 + min(dococc,5)*50
body match:          100 + min(body_occ,20)*5 - position        (min 1)
```

A tab appears once using its best band. A hit stores document, tab, score,
and a snippet around the first body match (or a body preview for title-only
hits). Results are sorted descending and capped at 64; the hub displays the
top 3 and reports `+ N MORE`.

Keyboard: `Tab` cycles focus, `Backspace` edits, `Enter` opens the first hit
when a query is active, `Escape` closes. Pointer: click the field, type,
click `Open` or `Clear`.

---

## 5. Application architecture

### 5.1 Process and presentation

- Language: **Asterism**, compiled directly to a native ELF by
  `AsterismLang/bin/asterism-s2`.
- UI: **Accretion** retained scene (`acc_create`, layout solver, exact SDF
  hit-testing, floating-point input state, glows, glyph placements).
  `accretion_ui.nsl` is dispatched as a Vulkan compute compositor.
- Runtime: **Nebula** `nrt_*` Vulkan 1.3 and Wayland `xdg-shell` bindings.
  One 1280×800 window is presented by computing into an RGBA image and
  blitting to the swapchain with `nrt_wl_present_img`.
- No browser engine or C glue is required for the first slice.

### 5.2 Modules

```
src/
  app.ast          UI builders, interaction, event loop, CLI, UI test
  core/
    store.ast      filesystem-native document store
    search.ast     ranked search
tests/
  test_core.ast    headless store/search/error/round-trip checks
  fixtures/        malformed manifests and minimal valid bodies
  run_tests.sh     full headless + UI test entry point
tools/
  build.sh         compile app and core tests
  run.sh           launch live Wayland window
  check.sh         run the test suite (pass --gpu for offscreen Vulkan too)
workspace/         shipped demo workspace indexed by the hub
deps/              tracked relative symlinks to sibling repos
```

### 5.3 Screen model

**Hub (`mode 0`)**
- Left sidebar: brand, workspace chip, active Library row, counts, local-only
  note.
- Main: title block, search field, section header, card row or search hit
  list, all inside a column that gives the content region remaining height.
- Search hit rows: accent stripe, band + document overline, page title,
  snippet, `Open` button.

**Document (`mode 1`)**
- Left sidebar: `Back to Hub`, document title, tab count, scrollable full
  tree (all depths, indented with spaces because Accretion's outliner depth
  field is data-only in slice 1), current tab highlighted.
- Main top bar: breadcrumb buttons from root to current tab, `READ-ONLY
  PREVIEW` chip.
- Tab strip: siblings at the current level, current one highlighted.
- Page heading: document / level overline, page title, kind / file / plain
  file metadata.
- Scrollable preview: Markdown renderer (headings, paragraphs, list lines
  preserved, blank-line rhythm) or code renderer for `.ast` files.
- Scroll wheel moves the preview (`acc_on_scroll`).

### 5.4 Interaction and click mapping

Each rebuild zeroes a 2048-byte map from retained node id to
`(action, arg)`:

| Action | Meaning |
|---:|---|
| 1 | open document (`arg` = doc index) |
| 2 | open tab (`arg` = global tab index) |
| 3 | back to hub |
| 4 | clear search and focus search |

Pointer down/up goes through Accretion's hit testing; `acc_last_clicked` is
looked up in the map. Typing is routed only to the focused Accretion text
input; Linux evdev keycodes are mapped to unshifted ASCII for the query.
Every scene change destroys and rebuilds the Accretion context; slice 2
should move to incremental retained updates for focus/scroll continuity and
edit-mode state.

### 5.5 Glyph budget and typography

Accretion's `accretion_ui.nsl` currently composites a **5×7 SDF/bitmap HUD
font** with a **512-glyph placement buffer** and white glyph color. In
slice 1:

- We extended the glyph table upstream with lowercase and ASCII
  punctuation so prose and code render without fallback boxes.
- We budget copy to fit 512 non-space glyphs; search shows 3 hits and hub
  cards truncate descriptions to 56 characters for this reason.
- Typography is crisp but still bitmap/pixel-style, not Tauri-grade
  variable-weight MSDF. Real MSDF typography (multi-size, weights, colored
  runs, selection, caret) is the next typography work item, reusing
  `Accretion/src/msdf_font.ast` and Nebula `.msdf` packs already present in
  the workspace.

This is a declared slice-1 limitation, not the final visual target. The
design system in `docs/DESIGN_FOUNDATION.md` specifies the intended roles
and states so the MSDF layer can drop in without re-laying-out the product.

### 5.6 Theme tokens

The app loads a `.m10theme` file via `theme_load` and reads semantic values
with `theme_color` / `theme_num`:

- accent, accent2, glass_tint drive fills, strokes, glows, selection and
  active states;
- radius_window and radius_button drive panels and controls;
- shadow_opacity drives card elevation;
- dark theme (`deps/accretion/bin/themes/dark.m10theme`, the current
  Accretion theme file) is the shipped default.

Light theme currently would still draw white glyphs (shader limitation), so
only dark is exposed in the UI until text color becomes a per-node token
and the shader reads it. Reduced-motion and animation-speed tokens exist in
the theme loader but slice 1 has no animated transitions; rebuild-based
screens avoid motion entirely, which is safe for reduced motion.

---

## 6. AI architecture (planned; no calls in slice 1)

- **Configuration is GUI-only.** Providers, API keys, base URLs, model
  entries, and a per-model effort level are entered in a settings surface.
  No environment file or command-line flag is required to use it.
- **Levels are reasoning effort, never permissions.** Levels are `low`,
  `medium`, `high`, `xhigh`, `max`, supported per model/adapter and saved
  independently of document access. There is no permission-level concept.
- **Local-first and explicit.** AI sees only the context the user attaches
  or a clearly described action sends. Document files remain authoritative;
  AI output is proposed text until applied.
- **Transport boundary.** Define a `sparta_ai_transport` interface (request,
  stream events, cancel, diagnostics). Linux backend performs HTTP(S) using
  the chosen native stack (Asterism TLS or an FFI transport behind the same
  interface, decided by a transport spike). CosmOS backend reuses the
  verified Ring-3 TCP/DNS and pure-Asterism TLS 1.3 client from CosmOS
  (`net_stack_srv.ast`, `tls13_https_cli.ast`).
- Per-model adapters normalize messages, streaming deltas, tool/attachment
  payloads, usage, and effort parameters. The UI panel lives in the document
  workspace, scoped to the current tab by default.

A separate transport spike may run in parallel with editor work.

---

## 7. Asterism editor mode (planned)

- Syntax intelligence must not depend on AI or the network.
- A tolerant incremental lexer/parser tree supplies syntax classes, bracket
  matching, folds, and tree-aware facet colorization.
- The stock compiler stays authoritative for diagnostics:
  `[ERR:<code>] [PHASE:<phase>] [FILE:<path>] [FAIL:<detail>]`, checked on
  save and idle. The checker can already run without emission; the live
  driver needs an incremental path.
- Editing requires a real multiline text engine: buffer + caret + selection,
  undo/redo, clipboard, IME, word motion, scrolling; Accretion's single-line
  128-byte input is not sufficient.
- Prose tabs use a Markdown source/rendered toggle; code tabs use Asterism
  mode. Both share the same tab tree, click targets, and keyboard model.

---

## 8. Milestones

| # | Slice | State |
|---:|---|---|
| 1 | Spec + repo skeleton + headless core + first runnable UI slice | **done** (2026-12-19) |
| 2 | Hub hardening: atomic manifest writes, file watching, create/rename/move docs and tabs, responsive layout | next |
| 3 | Editing core: multiline text engine, Markdown source/rendered editing, undo/redo, clipboard/IME | planned |
| 4 | Asterism mode: tolerant incremental syntax tree, facets, live `asterism-s2` diagnostics | planned |
| 5 | AI panel: GUI provider/model settings, effort levels, transport spike, streaming | planned (spike parallel) |
| 6 | Repo/code workspaces + CosmOS portability pass (model/transport/Wayland abstraction) | planned |

### Slice 1 acceptance

- `tools/build.sh` compiles `src/app.ast` and `tests/test_core.ast` with
  native compiler.
- `tools/check.sh` passes headless core suite, app probe, scripted UI test,
  and (with `--gpu` or `SPARTA_GPU_TESTS=1`) offscreen Vulkan snapshots.
- Live Wayland window opens, renders frames, responds to pointer/keyboard,
  and exits cleanly with zero runtime errors (no validation layer installed
  in this environment; layer is enabled when present and validation errors
  are reported).

---

## 9. Known limitations / next risks

1. **Read-only preview** — no editing yet; UI states it explicitly.
2. **Bitmap HUD font and 512-glyph cap** — visible style ceiling; mitigated
   by copy budget and upstream glyph extension; MSDF text is next.
3. **Full scene rebuild per query/action** — acceptable at this scale,
   loses scroll offset on tab switch and keyboard focus after rebuilds
   (search is re-focused explicitly).
4. **Fixed-size layout assumptions** — 1280×800 canonical; wrap widths for
   preview are constants (84 body / 58 heading / 94 code), not measured.
5. **Single-window, dark only** — no light theme until colored glyphs.
6. **No file watching / atomic writes / conflict handling.**
7. **Search is O(tabs × text)** with fixed capacities and ASCII case
   folding; fine for local docs, to be indexed when workspaces grow.
8. **No AI, no compiler diagnostics, no editor** yet by design.
9. **Licensing** intentional not decided yet; repositories are private.
