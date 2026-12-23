# Sparta Specification

**Status:** living specification — slice 4p (uncapped dynamic storage) implemented 2026-12-21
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

Growable loaded store: documents, tabs, and search hits live in doubling
`ptr_alloc` arrays owned by `SpState` (manual layouts: SpTab stride 64,
SpDoc/SpHit stride 32; the 128/64/64 initial capacities are hints only and
growth fails only on allocation failure). Documents own
contiguous ranges `[first, first+count)` in the tab array; tree relations
are global tab indices plus manifest `parent` text. Loading/orphan/file
failures roll back appended tabs and leave the document count unchanged.
The workspace loader skips invalid sibling folders.

| Code | Meaning |
|---:|---|
| 0 | ok |
| 1 | allocation failure while growing a store array |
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

**External body adoption.** `sp_tab_adopt_body(tab, body)` replaces only the
in-memory `.body` string without touching disk; the test suite confirms the
file on disk stays unchanged. The app's external-change watcher uses it when
the backing file differs from the loaded body.

### 3.3 Persistence behavior

- Every edit calls `sp_tab_set_body`: writes the tab file immediately and
  updates the in-memory body used by search/preview.
- **Durable atomic replacement:** `sp_write_file` writes a sibling
  `<path>.tmp` (`bopen` truncate + `bwrite_buf` + `bclose`), fsyncs the temp
  through the upstream native `fsync_path` builtin, renames it over the
  target with the native `rename` builtin (Linux `renameat`; existing targets
  are replaced atomically), then fsyncs the parent directory best-effort.
  Temp write/fsync/rename failures unlink the temp and return 0. Core tests
  cover truncating overwrites, no leftover `.tmp`, failed rename-over-
  directory cleanup and missing-parent failure.
- New tabs write their starter body and save the document manifest.
- New documents create `<workspace>/<slug>/.sparta/manifest.json`, a `home`
  tab/`home.md`, and save the manifest; slug collisions get `-2`, `-3`, …
- **Known limitations:** directory fsync after the atomic rename is
  best-effort (a failure there does not roll back the saved file); active-file
  and hub workspace watchers are polling-based (see §6.5), and undo history
  is in memory only. The hub retains the top 64 ranked search hits and
  repository preview displays the first 16 KiB — display/top-K limits, not
  storage caps; hub/sidebar rendering is not yet virtualized.

---

## 4. Editing engine (`src/core/editor.ast`)

A pointer-owned buffer (`ed_create`) with no global state:

```
+0  len i32        +4  caret i32      +8  anchor i32
+12 cap i32 (16384 initial, doubles) +16 undo_n i32  +20 redo_n i32
+24 text ptr (cap bytes) +32 undo stack ptr +40 redo stack ptr
+48/+52 undo/redo stack capacities (24 initial, double; growable arrays of
snapshot pointers). Each snapshot is its own allocation:
[len i32][caret i32][8 reserved][bytes]. Text/line extraction is
divide-and-conquer (`ed_range_rec`), so multi-KiB ranges do not cost
O(n^2) arena bytes; `ed_equals_str` compares without materializing.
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

**Find and word-delete helpers (slice 4f).** `ed_find_from(bp, needle, from)`
returns the first ASCII case-insensitive occurrence at/after byte offset
`from` (or -1 for an empty needle/out-of-range start/no match);
`ed_find_prev(bp, needle, before)` searches backwards for the last match
starting strictly before `before`; `ed_count_matches(bp, needle)` counts
non-overlapping matches (bounded by a 16,384-iteration loop);
`ed_select_range(bp, start, end)` clamps/swaps and writes anchor=start,
caret=end so the normal selection overlay highlights the range;
`ed_delete_word(bp, dir)` deletes an existing selection, otherwise takes one
undo checkpoint and removes the adjacent word run plus separation whitespace
(`dir < 0` = Ctrl+Backspace, `dir >= 0` = Ctrl+Delete) using
`ed_left`/`ed_right` word motion with `keep=1` followed by
`ed_delete_selection`. `ed_lower` is the shared ASCII lowercasing helper.
Regression tests in `tests/test_editor.ast` cover forward/backward matches,
wrap boundaries, empty/missing needles, counts, clamped selection range text,
left/right word deletion and undo restoration.

**Find-in-page (app layer).** `SpaStrings.find` holds the last query (≤120
bytes); `ap+248` is the find input node (-1 when absent), `ap+252` the open
flag, `ap+256` the match count and `ap+260` the current match index (-1 when
none). `spa_find_open` only acts while editing in mode 1 or 2, sets
`find_open=1`, and either resets counts for an empty query or finds the first
match at/after the caret (wrapping to 0), selects it via `spa_find_sel` and
requests focus (`ap+12`). `spa_find_edit` truncates to 120 bytes, stores the
query, picks the first match from 0 (or count=0/index=-1 with no selection
change), requests focus and rebuilds. `spa_find_step(dir)` selects the next
match from `ed_sel_end` (wrapping) or previous from `before=sel_start`
(wrapping to the last), recomputes count/index and requests focus so
Enter/Next/Prev do not drop the input focus. `spa_find_close` collapses any
selection to its end, clears open/count/index/focus and node id, retaining
the query; `spa_find_reset` is the state reset used when loading tabs/files,
toggling Preview, deleting a page or opening a repository file;
`spa_find_escape` closes + rebuilds and returns 1 only when the bar is open
in edit mode with no modal (the live key loop consumes Escape in that case
instead of exiting, while Escape still closes the window otherwise).
`spa_edit_or_find_key` intercepts keys while the bar is open: Escape closes,
Ctrl+F refocuses, Backspace edits the query through `acc_on_backspace`,
Enter / Shift+Enter steps next/previous, printable text comes from
`acc_on_char` (focus must be on the find input), otherwise keys fall back to
`spa_editor_key`. `spa_find_strip` renders a 44 px bar under the heading with
`FIND` label, focused text input, `TYPE TO FIND` / `NO MATCHES` /
`i / N MATCHES` status (red when no matches), `Prev` (52), `Next` (53), and
`Close` (54) buttons; it is shown only while editing with no modal in both
document and repository file views. `spa_build` resets `ap+248=-1` at the
start of each rebuild and focus priority is modal input → find input
(`ap+248`) → hub search / repo filter. The editor toolbar adds a `Find`
button (action 51) while editing. `Ctrl+F` is keycode 33 in the editor's Ctrl
branch; `Ctrl+Backspace` (key 14) and `Ctrl+Delete` (key 111) call
`ed_delete_word` and autosave when changed.

**Diagnostic squiggles and exact-column jumps (slice 4i).** `ap+272` holds a
pointer to a 512-byte diagnostic-mark table (`spa_diag_ensure`, reset count
per edit render via `spa_diag_add`): count at +0 and up to 16 records stride
16 (`+0 lid i32`, `+4 glyph index in the label text`). While rendering each
line/chunk in `spa_edit_render` on code pages (`kind==2`), every structural
checker entry whose `(line,col)` falls in that chunk records the containing
label and the 0-based glyph position after the 7-character line-number
prefix, wrapping, and any inserted caret `|` glyph (caret before the error
shifts the squiggle right by one glyph). The shared overlay pool (`ap+200`
base, `+204` count, `+208` used; max 64 nodes / 250 scene nodes) is now
allocated through `spa_ov_alloc` and reset at the start of every
`spa_sel_overlay` pass: selection highlights are placed first, then
`spa_diag_overlay` draws each structural error as a three-segment red zigzag
under the offending glyph (segments 3.2 px wide / 2 px tall, middle raised
2 px, role-8 error color at alpha 0.95, radius 0.8), clamped to the label's
scroll clip, skipping offscreen/clipped marks. Squiggle nodes bind action 20
with the label's chunk start so clicking one never swallows caret input;
unused pool nodes are hidden every pass and the table is freed in
`spa_cleanup` (512 bytes). The caret-glyph end-of-line branch in
`spa_edit_render` now wraps both assignments in `[Seq:...]` (previous
multi-statement branch silently ran the else assignment at non-end caret
positions and could shift selection/squiggle offsets wrong).

The repository `.ast` editor now runs the same instant structural checker on
`ed_text(bp)` before `spa_edit_render`, shows `spa_diag_render` rows when
errors exist (ahead of/alongside `spa_compile_render`), and therefore gets
red error lines, squiggle marks and clickable rows without waiting for a
compiler run. Diagnostic rows bind action 21 with `arg = line<<16 | col`;
`spa_handle_click` decodes both fields, clamps `col-1` to the line length,
and enters edit mode if needed, placing the caret at the exact error column
(not line start). `spa_shot` mode 14 inserts an unmatched `]` at line 2 of
the `Document Shape` code page in a disposable shot workspace for the
`squiggle.png` GPU frame.

**Exact-column mouse caret and drag selection (slice 4j).** `spa_edit_render`
now records every rendered chunk (not just selection-intersecting chunks) in
the `ap+192` table: count at +0, stride-16 records `+0 lid`, `+4 chunk buffer
start`, `+8 chunk buffer end`, `+12 caret display offset (-1 none)`; the
selection overlay intersects each chunk range with the selection as before.
`spa_editor_offset_at(ap, px, py)` maps a pointer position to a buffer byte
offset: it scans the chunk records, picks the row whose label vertical center
is nearest the pointer Y after clamping Y to the label's scroll clip
(`acc_node_ptr` fields 76/84 y/h, 108/116 clip y/h), then measures X from the
code start `lx + 10 + 7*9.1` (7 gutter glyphs) with the 9.1 px monospace
advance: nearest boundary = count of thresholds `gx + 4.55 + 9.1*k` (k from
0 to display length−1) not exceeding px. Display boundaries are converted to
buffer offsets through the chunk's caret display offset when the caret `|`
is inserted (before/at caret maps unchanged, after caret shifts by one),
then added to the chunk buffer start and clamped to `ed_len`. Returns -1 when
no records exist.

`ap+280` is `drag_active` (reset by `spa_editor_drag_begin`). On live pointer
button down, after `acc_on_pointer_down`, `spa_editor_drag_begin(ap, hit, px,
py)` starts a drag only in mode 1/2 while editing with no modal and when the
hit node's click action is 20; it maps the exact offset via
`spa_editor_offset_at`, calls `ed_set_caret` (anchor=caret), sets
`drag_active=1`, and the live loop rebuilds. On pointer motion,
`spa_editor_drag_move` maps the new position and calls `ed_set_caret_keep`
(anchor preserved; works in either drag direction) returning 1 only when the
caret offset changed (caller rebuilds; `ui` is refreshed before later same-
frame handling). On button up, `spa_editor_drag_end` applies the final
pointer offset, clears `drag_active`, returns 1 when a drag was active, and
the live loop rebuilds and suppresses the legacy action-20 click; normal
non-editor clicks still dispatch through `spa_handle_click`. A click without
motion now places the caret at the exact column because begin/end use the
same mapping. `spa_ui_drag(ap, ui, x0, y0, x1, y1)` mirrors this sequence for
tests. (Slice 4k adds drag auto-scroll when the pointer leaves the scroll
clip; see the next paragraph.) `spa_shot` mode 15 opens
`Start Here`, drags across `Sparta keeps` on line 3 using computed label
geometry, and renders `drag.ppm` -> `docs/screenshots/drag-select.png`.

**Double-click word selection, drag auto-scroll and minimal scroll (slice
4k).** Upstream Nebula exposes `nrt_wl_btn_time(wl)` (left-button Wayland
client timestamp stored at NrtWl `+844`, cleared with input edges). The live
pointer-down path now calls `spa_editor_pointer_down(ap, hit, px, py, now_ms)`
instead of `spa_editor_drag_begin` directly. It applies the same editor hit
gating as a drag, maps the exact offset, then checks the previous editor
click (`ap+284` ms, f32 coordinates at `+296/+300`): if `last >= 0`, the time
delta is 0..420 ms, `now_ms != 0`, both axis deltas are ≤6 px, and
`spa_editor_select_word(ap, off)` finds a word, it sets `ap+280 = 2`
(word-selected-awaiting-up), resets `last_click_ms = -1`, and returns 1.
Otherwise it calls `spa_editor_drag_begin` (state 1, resets `ap+288` scroll
gate) and stores the new click time/position. `spa_editor_select_word`
materializes `ed_text`, requires `ed_is_word` (ASCII alnum plus `_`/`-`) at
the offset, scans backward/forward with stop flags up to 16384 bytes, calls
`ed_select_range(start,end)` and returns 1. Live button-up calls
`spa_editor_drag_end`: state 2 clears without remapping (preserving the word
selection) and returns 1 so the click is suppressed and the overlay rebuilt;
state 1 applies the final pointer offset and clears; state 0 returns 0.
`spa_editor_drag_move` and `spa_editor_autoscroll` act only in state 1 at
this slice (4k/4l/4m later expand them to states 1–3).

**Drag auto-scroll.** `spa_editor_autoscroll(ap, ui, px, py, now_ns)` runs
once per live frame while dragging. It reads the first chunk label's scroll
clip (`cly/clh`); returns 0 when the pointer Y is inside the clip; enforces a
40 ms gate via `ap+288`; scrolls the editor scroll view by ±26 px (22 px row
+ 4 px panel gap) with `acc_on_scroll` (which re-solves layout); extends the
selection through `spa_editor_drag_move` using the clamped pointer (edge
visible row); and returns 1 when the scroll offset or caret changed. The
live loop rebuilds and refreshes `ui` when it returns 1. **Minimal
caret-follow scroll:** `spa_edit_scroll` still counts the caret row `vis`,
but now reads current scroll offset `cur` and viewport height `vh` from the
scroll view node; `row = 26*vis`, `rowbot = row+26`. If `row < cur+26` it
targets `max(0,row-26)`; else if `rowbot > cur+vh-26` it targets
`rowbot-(vh-26)`; otherwise it keeps `cur` unchanged. It calls
`acc_scroll_set` + `acc_layout_solve` only when the target differs, so
wheel-scrolled/auto-scrolled views no longer snap back to a caret-3-rows-from-
top position while the caret stays visible. Wheel scrolling still
repositions selection/squiggle overlays via `spa_sel_overlay`.

**Selection model polish: Shift+click, word drag, triple-click line (slice
4l).** `ap+280` drag state now has four values: `0` none, `1` character
drag, `2` word-granularity drag, `3` line drag (initial press selects the
line; slice 4m extends dragging by whole lines). The click
sample is `ap+284` last click ms, f32 coords `+296/+300`, and `ap+304` click
count. `spa_editor_pointer_down_mod(ap, hit, px, py, now_ms, shift)` is the
live pointer-down entry (`spa_editor_pointer_down` wraps it with shift=0;
the live loop passes Shift from `nrt_wl_kbd_mods(wl)` bit 1). After the
existing editor hit gating and exact offset mapping:
- **Shift+click** (`shift != 0`): calls `ed_set_caret_keep(bp, off)` (keeps
  the existing anchor, extending or shrinking the range), enters state 1,
  resets `drag_scroll_ns` and clears the click sample.
- **Same-point press** (`dt` 0..420 ms, |dx|,|dy| ≤ 6 px, `now_ms != 0`):
  increments `click_count`; count 2 calls `spa_editor_select_word(ap, off)`
  (which finds the word via `spa_editor_word_at`, stores the original word
  bounds at `ap+308/+312`, selects start..end, returns 1), sets state 2 and
  records the sample; count ≥3 calls `spa_editor_select_line(ap, off)` (line
  via `ed_line_of`/`ed_line_start`/`ed_line_end_of`, including the trailing
  newline when present), sets state 3, resets the sample, and returns 1.
  If word/line selection fails, it falls back to a normal char drag.
- **Normal press**: `spa_editor_drag_begin` (state 1), stores last click time,
  coordinates, and count 1.
`spa_editor_word_at(ap, off)` materializes `ed_text`, requires an
`ed_is_word` byte (ASCII alnum, `_` or `-`; an offset immediately after a
word binds to its last byte), scans both boundaries with stop flags up to
16384 bytes, writes `ap+316/+320` and returns 1. `spa_editor_drag_move` in
state 2 calls `spa_editor_word_at` at the mapped pointer offset, computes
`n0 = min(anchor_start, word_start)` and `n1 = max(anchor_end, word_end)`
from the stored original word bounds (`ap+308/+312`), and calls
`ed_select_range(n0,n1)` only when the selected range changes; moving back
over the original word shrinks to it, and moving over whitespace leaves the
selection unchanged. State 3 (extended by 4m) extends/shrinks over whole
lines via `spa_editor_line_at`. `spa_editor_drag_end` clears state 3 and
state 2 without remapping (selection preserved) and returns 1; state 1
applies the final pointer offset; state 0 returns 0.
`spa_editor_autoscroll` accepts states 1, 2 or 3, so word- and line-granularity
drags also scroll at the clip edges. The UI test asserts Shift+click from caret 20
to 26 selects `" keeps"`, double-click selects `"Sparta"` (count 2), moving
the pointer to the end of `"keeps"` while in state 2 extends to
`"Sparta keeps"` (14..26) and persists after button-up, and a third press
within the click window selects the whole line (14..66, 52 chars with
trailing newline).

**System clipboard and line-granularity drag (slice 4m).** Upstream Nebula
`74d0ffd` adds system clipboard selection over the core
`wl_data_device_manager` v1 protocol and AsterismLang `d484204` adds `pipe2`,
`strdup` and `free` to the closed libc Ext list for its receive/send lane.
NrtWl layout (2048 bytes) grows clipboard fields at `+1184`:
`+1184` data_device_manager, `+1192` data_device, `+1200` clip_source,
`+1208` clip_buf ptr (32 KiB), `+1216` clip_len, `+1220` clip_cap, `+1224`
selection offer, `+1232` pending offer, `+1240` selection mime mask, `+1244`
pending mime mask, `+1248` latest input serial, `+1252` selection revision,
and `+1264` pollfd scratch (fd/events/revents). The xdg arena adds listener
tables at `+2304` (`wl_data_offer`), `+2336` (`wl_data_device`) and `+2400`
(`wl_data_source`). Mime mask bits: 1 `text/plain;charset=utf-8`,
2 `UTF8_STRING`, 4 `text/plain;charset=UTF-8`, 8 `text/plain` (preference in
that order). Registry handling binds `wl_data_device_manager` version 1 and,
once both manager and seat exist, calls `get_data_device`; the data device
tracks `data_offer`/offer mime events and promotes the selected offer in
`selection` (incrementing `clip_rev`, releasing superseded offers with
`wl_data_offer.destroy`). Keyboard enter/key and pointer button callbacks
record the latest input serial for `set_selection`/`accept`.
- **Copy:** `nrt_wl_clip_copy(wl, text) -> i32` caps text at 32767 bytes,
  copies it to the shared `clip_buf`, releases any current source, creates a
  new `wl_data_source`, adds its listener, offers the three MIME strings and
  calls `wl_data_device.set_selection(source, input_serial)` + flush. Its
  `send` callback loops `write(fd, ...)` over the stored bytes and closes
  the fd; `cancelled` destroys and clears the source; target/dnd events are
  no-ops. `nrt_wl_clip_has`, `nrt_wl_clip_rev` and `nrt_wl_input_serial`
  expose selection state for tests.
- **Paste:** `nrt_wl_clip_paste_str(wl, cap) -> s` returns an empty literal
  when there is no text offer; otherwise it creates a `pipe2(O_CLOEXEC)`,
  calls `wl_data_offer.accept(serial, mime)` then
  `wl_data_offer.receive(mime, write_fd)`, and roundtrips. The roundtrip
  flushes the fd and also dispatches our own `wl_data_source.send` when the
  selection belongs to this client (self-copy). It closes our write end, then
  polls/reads up to `cap-1` bytes (300 ms first wait, then 40 ms slices,
  capped at 64 polls/32767 bytes), NUL-terminates, duplicates the buffer with
  libc `strdup`, closes the read end and returns the new string.
  `nrt_wl_str_free(s)` releases it with libc `free`. `nrt_wl_destroy` drops
  clipboard proxies and frees `clip_buf`.
- **Sparta integration:** `spa_clip_copy` and `spa_clip_cut` still store the
  selection in `SpaStrings.clip` and, when `ap+40` is nonzero, also call
  `nrt_wl_clip_copy` with the range text. `spa_clip_paste` prefers
  `nrt_wl_clip_paste_str(wl, 16384)` whenever the live window has text,
  inserts it with `ed_insert_str`, frees it and returns that result;
  when there is no system text or no live window (headless suites) it falls
  back to the internal clipboard. Thus headless tests remain deterministic
  while the live app shares text with other Wayland clients.
- **Line-granularity drag:** `spa_editor_line_at(ap, off)` computes the whole
  0-based line via `ed_len`, `ed_line_of`, `ed_line_start` and
  `ed_line_end_of`, includes the trailing newline when present, writes
  bounds to `ap+316/+320` and returns 1. `spa_editor_select_line` calls it,
  saves the original line bounds as the drag anchor at `ap+308/+312` and
  calls `ed_select_range`. `spa_editor_drag_move` in state 3 maps the
  pointer offset, calls `spa_editor_line_at`, unions `min(anchor_start,
  line_start)..max(anchor_end, line_end)` (works in either direction;
  dragging back to the anchor line shrinks to that line) and returns 1 only
  when the selection changes. `spa_editor_drag_end` clears state 3 without
  remapping so the final range survives button-up; autoscroll accepts states
  1, 2 and 3, so a line drag outside the scroll clip also scrolls.
- **Verification:** `--ui-test` (`... triple=1 linedrag=1`) triple-clicks
  line 2 (`Sparta keeps ...`, bytes 14..66), then in state 3 drags to the
  line `- One tab is one Markdown or Asterism file.` via the chunk label
  whose buffer range contains byte 70, asserting selection 14..111 (97 bytes,
  byte 52 is the blank-line newline, text contains `- One tab`); drags back
  to the anchor pointer and asserts 14..66; drags to line 4 again and calls
  `spa_editor_drag_end`, asserting state 0 and selection still 14..111.
  `tools/check.sh` also exercises internal copy/paste after the selection
  tests. Live verification was run outside `check.sh` against KDE Wayland:
  one Sparta window copied and pasted its own selection, a second window
  pasted text owned by the first, and a replacement copy by the second
  cancelled the first source without error.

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
  cards keep consistent width. Rows live inside a clipped `acc_scroll_view`
  (`hub_scroll_node` at `ap+212`); the live loop forwards wheel deltas to it
  in hub mode so libraries taller than the viewport scroll. A 500 ms hub
  workspace watcher (§6.5) reloads the library when document folders or
  manifests change on disk.
- Sidebar shows workspace summary, dynamic `N DOCS` / `N TABS`, `New
  Document`, `Open Repository` (modal 6), a **Switch to Light / Switch to
  Dark** theme button, and the local-only note.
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
  toggle, `Undo`, `Redo` (edit mode only), `Check` + `Run` (code pages), `New Tab`,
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
    code primary. In the source editor, token spans additionally color
    `[Ch:…]` and `{{S:…}}` payloads teal, brackets accent, declaration/call
    heads accent-2, and inline Markdown backtick spans teal. Structural
    diagnostic lines use danger red and skip token spans until fixed.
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
| Backspace | edits query | — | deletes previous byte/selection (find bar: edits find query) | edits title |
| Delete | — | — | deletes byte/selection | — |
| Tab | cycles focus | cycles focus | inserts 2 spaces | cycles focus |
| arrows / Home / End | — | — | caret motion (Shift extends selection) | — |
| PageUp / PageDown | — | — | move ~14 lines | — |
| Ctrl+Left / Right | — | — | word caret motion | — |
| Ctrl+Backspace / Delete | — | — | delete adjacent word run | — |
| Ctrl+Home / End | — | — | document start/end | — |
| Ctrl+A | — | — | select all + visible highlight overlay | — |
| Ctrl+C / X / V | — | — | system clipboard copy/cut/paste (Wayland selection) with internal fallback | — |
| Ctrl+Z | — | — | undo + autosave | — |
| Ctrl+Y / Ctrl+Shift+Z | — | — | redo + autosave | — |
| Ctrl+S | — | — | save | — |
| Ctrl+F | — | — | open/focus find bar | — |
| Enter / Shift+Enter (find bar) | — | — | next / previous match (wrap) | — |
| Escape | closes window (Wayland callback) | closes | closes window unless find bar is open (closes find bar) | closes |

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
| 5 | toggle edit/preview (loads editor on entering edit; repo uses `spa_toggle_view`) |
| 6 / 7 | undo / redo when editing |
| 8 | open New Tab modal |
| 9 | open New Document modal (clears query) |
| 10 / 11 | confirm New Tab as Markdown / Asterism |
| 12 | confirm New Document |
| 13 | cancel modal |
| 20 | editor caret to byte offset (`arg`) |
| 21 | jump to diagnostic line/column (`arg` = `line << 16 \| col`; col clamped to line length) |
| 22 | run authoritative compiler check (document code pages and ≤16 KiB `.ast` repository files) |
| 23 | confirm rename |
| 24 | confirm delete page |
| 25 | open Page Actions sheet |
| 26 | open Rename sheet |
| 27 / 28 | move current page up / down among siblings |
| 29 | open Delete confirmation sheet |
| 30 | toggle dark/light theme (`dark.m10theme` ↔ `light.m10theme`) |
| 31 | confirm Open Repository modal (`arg` unused; reads `modal` string) |
| 32 | open repository entry by sorted-listing index (`arg`) |
| 33 | repository `Up` (file → its listing, folder → parent folder) |
| 34 | repository `Files` (close open file back to its listing) |
| 36 | open Open Repository sheet from hub sidebar |
| 37 | open repository New File sheet (modal 7) |
| 38 | confirm New File (`spa_repo_new_file`) |
| 39 | open repository Rename File sheet prefilled with basename (modal 8) |
| 40 | confirm Rename File (`spa_repo_rename_file`) |
| 41 | open repository Delete File confirm sheet (modal 9) |
| 42 | confirm Delete File (`spa_repo_delete_file`) |
| 43 | open repository New Folder sheet (modal 10; folder view only) |
| 44 | confirm New Folder (`spa_repo_new_folder`) |
| 45 | open repository Rename Folder sheet prefilled with basename (modal 11; non-root folder view only) |
| 46 | confirm Rename Folder (`spa_repo_rename_folder`) |
| 47 | open repository Delete Folder confirm sheet (modal 12; non-root folder view only) |
| 48 | confirm Delete Folder (`spa_repo_delete_folder`) |
| 49 | toggle repository recursive tree view (`ap+240`) and relist |
| 50 | clear repository filter (`rfilter`) and focus the filter input |
| 51 | open/focus find-in-page bar (editing in document or repository file view) |
| 52 | select previous find match (wrap) |
| 53 | select next find match (wrap) |
| 54 | close find bar and collapse selection |
| 55 | toggle repository hidden dot entries (`ap+264`) and relist when in folder view |
| 56 | run JIT preview of the current `.ast` page/file (`spa_jit_apply`; fork-isolated in-process compile + captured run, output shown in diagnostic rows) |

Modal ids: 1 New Tab, 2 New Document, 3 Page Actions, 4 Rename page, 5 Delete
page confirm, 6 Open Repository, 7 New File, 8 Rename File, 9 Delete File
confirm, 10 New Folder, 11 Rename Folder, 12 Delete Folder confirm. Action 13
cancels any open modal; in repository mode it also clears `lmsg` and the
modal string. While a modal is open only its own confirm/cancel/action codes
are accepted: 7/8/10/11 accept Enter (confirm) and actions 38/40/44/46 + 13,
9 accepts actions 42 + 13 and 12 accepts actions 48 + 13 (Enter is not
mapped for destructive delete sheets 9 and 12).

### 5.5 Repository / code workspace

`mode` (`ap+8`) is `0` hub, `1` document workspace, `2` repository
workspace. Repository state lives in `SpaStrings`: `rpath` (current folder),
`rentries` (newline-separated sorted visible entries), `rfile` (open file
full path, empty while browsing). `ap+232` holds the i64 repository signature:
for a folder listing a hash of all `dirent` names, for an open file the
`stat_size`/`stat_mtime` signature (`size * 1000003 + mtime`, masked to 61
bits), `SpaStrings.rroot` stores the repository root path used for root
guards, and `SpaStrings.rfilter` holds the repository filter query (≤120
bytes). `ap+240` is the view mode (`0` flat folder, `1` recursive tree),
`ap+244` is the filter text-input node id (`-1` when the browse strip is not
shown), and `ap+264` toggles hidden dot entries (`0` hidden, `1` shown;
reset to 0 by `spa_repo_open`). Optional CLI `argv[6]` / `tools/run.sh` fourth argument opens
repository mode on launch via `spa_repo_open`.

- **Open:** action 36 opens modal 6 (`spa_modal_open_repo`), a sheet with a
  folder-path input and `Open Folder` (action 31) / `Cancel` (action 13).
  `spa_repo_open(ap, path)` trims trailing slashes, validates `stat_mode`
  exists and has `S_IFMT == S_IFDIR`, sets mode 2, clears modal/editing/save
  state and compiler state (`ap+160=-1`, `ap+164=0`, cancel pending
  debounce/generation), sets `rroot = rpath = p`, and calls `spa_repo_list`.
  Failures set `lmsg`
  (`folder path is empty`, `folder not found`, `path is not a folder`)
  shown red in the modal, and return 0. Enter in modal 6 confirms.
- **Listing:** `spa_repo_list` scans `dirent(rpath, k)` for `k < 4096` with a
  `stop` flag that ends the scan at the first empty name (Asterism `[Break]`
  in this nested branch is a no-op and kept iterating all 4096 slots, so
  directory scans now use stop flags). It computes the folder hash
  (`h = h*131 + len`, each byte `h = h*131 + byte`, `h = h*131 + 47`),
  skips empty names and names starting `.`, keeps up to 48 visible entries,
  and inserts each into `rentries` **folders first, then files, each ASCII
  lexicographic** (`spa_repo_is_dir` stats `spa_path_join(rpath, name)`).
  The hash is stored at `ap+232`. `spa_build_repo` renders each entry as a
  fill-width subtle button with action 32 + index; folders get a `/` suffix
  and accent text, files primary text. `Empty folder` appears when
  `rentries` is empty; `lmsg` (if set by a failed open/size guard/file
  operation) renders red above the list. Folder top bar has `New File`
  (action 37), `New Folder` (action 43), `Up` (action 33; `spa_path_parent`
  or closes an open file, returns 0 at `rroot`), and — only when
  `rpath != rroot` — `Rename Folder` (action 45) and `Delete Folder` (action
  47, danger); top bar label shows `REPOSITORY / FOLDER`. The sidebar adds a
  `Show Hidden` / `Hide Hidden` button (action 55): toggling flips `ap+264`
  and, when in folder view, calls `spa_repo_list`; in file view the flag is
  only stored so the next `Files`/listing uses it. When hidden entries are
  shown, dot names other than `.` and `..` are listed in flat mode and
  included in recursive scans (including `.sparta` folders and manifests);
  `.`/`..` are always skipped via `spa_repo_dot_name`. In folder view only
  (`rfile` empty), a browse strip sits between the heading and the scroll
  view: `FILTER` label, text input bound to `rfilter` (node stored at
  `ap+244`, Accretion caps input at 120 bytes), `All Files` / `Folder View`
  toggle button (action 49; active style when in tree mode), optional `Clear`
  button (action 50, shown when `rfilter` is non-empty), and a status label
  (`FLAT FOLDER` or `RECURSIVE TREE`, plus ` / FILTER: <query>` when
  filtering). `spa_repo_list` is view-aware: flat mode scans the top directory into a
  growable entry-pointer array (hash at `ap+232`); tree mode stores the
  recursive tree signature `spa_repo_tree_sig(ap)` at `ap+232` and runs
  `spa_repo_tree_scan`, a queue walk over relative directory paths
  (symlinked directories are listed but not descended) that inserts folders
  and files (dot entries skipped unless `ap+264` is 1) with relative-path
  names (`folder/file`, folder entries sorted first, then files, both ASCII
  lexicographic). Both modes then apply `spa_repo_apply_filter` when
  `rfilter` is non-empty: it keeps entries whose text contains the query
  using `spa_contains_ci` (ASCII case-insensitive substring; empty query
  keeps all). The listing render loop accepts every entry; empty states are
  `No matching entries` when filtering and `No files in this folder tree`
  for an empty recursive scan (otherwise `Empty folder`).
- **Opening entries:** `spa_repo_enter_entry(ap, idx)` reads entry `idx`
  from the dynamic entry array, joins the name to `rpath`, stats it; folders
  become the new `rpath`, clear file/editing/message/check state and relist;
  files of any size call `spa_repo_open_file`. `spa_repo_open_file`
  validates, stores `rfile`, clears `lmsg`/diagnostics via
  `spa_repo_reset_check` (cancel debounce/generation, `ap+160=-1`,
  `ap+164=0`, clear `ldiag`), stores the file signature at `ap+232`, and
  loads the file into the shared editor (`spa_repo_load_editor`,
  editing=1, editor_tab=-1) regardless of size. Only `.ast`
  files (`spa_repo_ast(ap)`: rfile length ≥4 and ends with `.ast`) of
  ≤16 KiB run a synchronous `spa_compile_check` after load; other
  non-Markdown text files open as plain code with token spans but no
  compiler, and larger read-only files are never compiled automatically.
- **File view:** `rfile` non-empty switches to `REPOSITORY / FILE`: title is
  the file basename. Top bar shows `Edit`/`Preview` (action 5) only when the
  file, `Check` (action 22) and `Run` (action 56) only for `.ast` files ≤16 KiB (compiler budget gate), `Find`
  (action 51) while editing the buffer, and always `Rename` (action 39),
  `Delete` (action 41) and `Files` (action 34). The shared find-in-page bar,
  helper state and key handling from §4 apply to editable repository files
  exactly as in document editing; opening/changing files, Files/Up/delete
  and Preview reset the find bar.
  `spa_toggle_view` implements action 5 for document and repository modes:
  in repository edit→preview it sets editing=0, save_state=0, runs a
  synchronous compile check only when `spa_repo_ast`, and clears the modal;
  preview→edit reloads the editor from disk via `spa_repo_load_editor`.
  Meta shows editing/autosave or preview
  status and, for `.ast`, appends compiler status (`COMPILER OK`, `COMPILER
  ERRORS`, `CHECKER UNAVAILABLE`, `COMPILING...`, `CHECK PENDING`). Preview
  renders Markdown via `spa_md_render` or plain code via `spa_code_render`
  with the same responsive wrap widths as document preview; for `.ast`,
  `spa_compile_render` renders diagnostics when the checked target matches
  `-2`. Editing reuses `spa_editor_key`, `spa_edit_render`, selection
  overlay, and token spans; `spa_editor_save` branches on mode 2 to atomic
  buffer-direct `sp_write_file_buf(rfile, editor_ptr, editor_len)` (no
  whole-buffer string materialization), updates `ap+232`, and for `.ast` sets
  `save_state` and schedules the debounced check (no tab manifest). `Files`
  (action 34) clears `rfile`/editing/save, clears message and check state,
  and calls `spa_repo_list` to refresh the listing and hash.
- **New File / Rename / Delete:** `spa_repo_name_err(name)` returns an empty
  string for valid names or a message for: empty name, `>120` bytes, leading
  dot, or any `/` (47), `\` (92) or NUL byte. All three sheets
  are rendered on `main` by `spa_build_repo` early-returning when modal
  7/8/9/10/11/12 is open; each shows `lmsg` in red, input modals (7/8/10/11)
  autofocus their text field via
  `ap+140`, and action 13 clears the modal, modal string and (in mode 2)
  `lmsg`.
  - **New File** (`spa_modal_new_file`, action 37/38, Enter in modal 7):
    `spa_repo_new_file(ap)` validates `modal` as a name in `rpath`, rejects
    an existing path (`file already exists`), builds the body with
    `spa_repo_new_body(name)` — `.md` → `# <stem>\n\n` (stem minus 3
    bytes), `.ast` → `; <stem>\n[F:main@1:i32:\n  [Seq:\n    [X:0]]]\n`
    (stem minus 4 bytes), anything else empty — writes atomically via
    `sp_write_file` (failure `unable to create file`), clears
    lmsg/modal/modal string and modal=0, then opens the new path with
    `spa_repo_open_file` (or falls back to `spa_repo_list`). A new `.ast`
    opens editable and compiles clean synchronously. `rentries` refreshes on
    the next `Files`/watcher tick.
  - **Rename File** (`spa_modal_rename_file`, action 39/40, Enter in modal
    8): action 39 prefills `modal` with `spa_path_base(rfile)`.
    `spa_repo_rename_file(ap)` validates the new name; same-as-basename
    closes the sheet as a successful no-op; an existing target is rejected
    with `file already exists`; otherwise `spa_mv(old, np)` calls the native
    atomic `rename` builtin and best-effort fsyncs the parent (failure
    `unable to rename file` keeps the sheet open for correction). On success it updates
    `rfile=np`, clears lmsg/modal/modal string and modal=0, stores
    `ap+232 = spa_repo_file_sig(np)`, resets check state, and for `.ast`
    ≤16 KiB runs a synchronous `spa_compile_check`. The editor buffer,
    undo history and read-only state are preserved (works for previews too).
  - **Delete File** (`spa_modal_delete_file`, action 41/42; modal 9 has no
    input and Enter does not confirm): `spa_repo_delete_file(ap)` removes
    the open `rfile` with `spa_rm_one(old)` (native `unlink` + parent fsync;
    failure `unable to delete file` keeps the sheet open), then clears `rfile`/lmsg/modal/
    modal string, sets modal=0, editing=0, save_state=0, resets check state
    and calls `spa_repo_list` so the folder listing and hash are current.
    Returns 1 on success, 0 on failure.
  - **Folder actions** (folder view only, i.e. `rfile` empty; action 43/45/47
    are guarded by `rlen==0` and 45/47 additionally by `rpath != rroot`):
    - **New Folder** (`spa_modal_new_folder`, actions 43/44, Enter in modal
      10): `spa_repo_new_folder(ap)` validates `modal` with
      `spa_repo_name_err`, rejects an existing path with `already exists`,
      creates the directory via `spa_mkdir(path)` (native `mkdir(path, 493)`,
      verifies `stat_mode` is a directory, then best-effort fsyncs the parent;
      failure `unable to create folder`), clears lmsg/modal/modal string and
      modal=0, calls
      `spa_repo_list` (folder appears sorted folders-first) and returns 1/0.
      It stays in the current folder; it does not auto-enter the new folder.
    - **Rename Folder** (`spa_modal_rename_folder`, actions 45/46, Enter in
      modal 11): action 45 prefills `modal` with `spa_path_base(rpath)`.
      `spa_repo_rename_folder(ap)` rejects `rpath == rroot` (`cannot rename
      the repository root`), validates the new name, treats the same
      basename as a closing no-op, requires `par = spa_path_parent(rpath)`
      to differ from `rpath` (`cannot rename this folder`), joins the new
      path under `par` and rejects existing targets (`already exists`), then
      calls `spa_mv(old, np)` (native atomic `rename` + parent fsync, failure
      `unable to rename folder`). On success it sets `rpath = np`, clears
      `rfile`, lmsg, modal
      and modal string, sets modal=0, editing=0, save_state=0, resets check
      state, reloads `spa_repo_list` for the renamed folder, and returns 1.
    - **Delete Folder** (`spa_modal_delete_folder`, actions 47/48; modal 12
      has no input, Enter is not mapped; action 47 stores the basename in
      `modal` only for display): `spa_repo_delete_folder(ap)` rejects
      `rpath == rroot` (`cannot delete the repository root`), requires a
      distinct parent (`cannot delete this folder`), and checks emptiness
      with `spa_repo_dir_empty(cur)` — a stop-flag `dirent` scan that skips
      `.` / `..` via `spa_repo_dot_name` and returns 1 only when no other
      entry exists. Non-empty folders set `folder is not empty` and keep the
      sheet open. Otherwise `spa_rmdir(cur)` calls the native `rmdir` builtin
      and best-effort fsyncs the parent (failure `unable to delete folder`);
      on success it
      moves `rpath = par`, clears rfile/lmsg/modal/modal string, sets modal=0,
      editing=0, save_state=0, resets check state, reloads `spa_repo_list`
      for the parent and returns 1.
    Folder rename/delete act on the **currently open folder** or on a
    listing row (per-row Rename/Delete buttons set the `rowtgt` context
    that the same sheets/handlers consume); folder delete is recursive
    (`spa_rm_r`, symlinks unlinked never followed). `spa_build_repo` renders
    sheets 10/11/12 via early return just like 7/8/9.
  Rename/delete act on the open file/folder or on a listing row (row
  buttons, slice 4v); multi-select is not implemented.
- **Tree/filter interactions and focus:** opening a folder from either view
  clears `rfilter`, sets `ap+240=0` and lists its flat contents; opening a
  file keeps the current tree/filter so `Files` (action 34) returns to the
  same filtered/tree listing; `Up` to a parent clears `rfilter` and keeps the
  tree flag; `spa_repo_open` resets both pieces of view state. Clicking the
  filter input focuses it through Accretion (`ap+244` node id); typed ASCII
  keys route through `spa_process_key` in mode 2 when not editing: Backspace
  removes the last `rfilter` byte and any `acc_on_char` hit appends the
  character inside the positive-`ch` branch, calling
  `spa_repo_filter_edit(ap, q)` which truncates to 120 bytes, stores the
  filter, relists, sets the `ap+12` focus request and rebuilds. `spa_build`
  resets `ap+244=-1` before building and, when `ap+12` is non-zero, focuses
  `ap+96` in mode 0 or `ap+244` in mode 2 via `acc_input_sync_flags`, so focus
  survives each rebuild while typing. Action 49 toggles `ap+240` and relists;
  action 50 clears `rfilter`, requests focus and relists. Renaming a file uses
  `spa_path_parent(old)` (not `rpath`) to build its target path, so files
  opened from a nested tree rename in their own folder; folder actions still
  operate on the current `rpath`. `spa_repo_tree_sig(ap)` is a BFS
  hash over the tree (no entry cap) mixing a
  `D` marker plus the queued relative directory path bytes (so contents of
  different directories cannot hash alike), then for every non-dot entry a
  type marker (`/` for directory, `.` for file), name length and name bytes.
  `spa_repo_list` stores it at `ap+232` in tree mode; `spa_repo_watch_tick`
  selects the tree signature when `ap+240==1` or the flat top-directory hash
  otherwise, so nested adds/removes/renames refresh the recursive tree live
  within the 300 ms gate.
- **Repository compiler checks:** `spa_compile_schedule`, `spa_compile_check`,
  `spa_compile_start_job`, `spa_compile_tick`, and `spa_compile_render`
  generalize a checked/job target: `>=0` document tab, `-2` repository file,
  `-1` none. A repository compile target requires mode 2, non-empty `rfile`,
  and `spa_repo_ast(ap)` (only `.ast` files); non-`.ast` code files never
  compile. `spa_compile_check` derives `src=rfile`, target `-2`, and runs
  synchronously on editable `.ast` open, Preview toggle, the `Check` button
  (action 22), rename, and external-change adoption. The 650 ms debounced
  background job flow is shared (detached shell, done marker, gen check):
  job target `-2` is applied only if still in mode 2 with the same open
  `.ast` buffer and matching generation; stale results are discarded. Status
  is stored at `ap+160=-2` / `ap+164`; `ldiag` and `lmsg` feed
  `spa_compile_render` (up to six `!!` rows) in preview. The `Run` button
  (action 56, `spa_jit_apply` in `src/jit_preview.ast`) instead compiles
  and executes the same target in-process via the upstream JIT binder:
  execution happens in a forked child (compiler arena resets cannot
  clobber editor state) whose previewed program is itself fork-isolated
  with captured, capped output; the child writes compiler diagnostics,
  a `STATUS=<exit code | 256+signal>` line, and program output to a
  `/tmp` scratch file that `spa_jit_apply` displays through the same
  diagnostic rows (`RUN OK` / `RUN EXIT n` / `RUN SIGNAL n`). GUI
  embedding uses the upstream preview-session protocol (SPEC 1.1.5 in
  AsterismLang): the host owns an RGBA8 framebuffer and a 64-slot event
  block, opening runs the module's region initialization then its
  optional `pv_init(w,h)`, and each frame delivers queued
  key/pointer/resize/quit/text events to `pv_frame(events,fb,w,h)`.
  Displaying the framebuffer in a pane uses Accretion image nodes
  (kind 7, `acc_add_image_node` + `acc_gpu_set_preview`; GPU-verified
  in Accretion's suite section 16). The `GUI` button (action 57,
  `spa_gui_apply`) toggles a session: it compiles in-process (arena
  snapshot/restore keeps editor strings intact), opens a 320x240
  session, and `spa_gui_tick` (called from the host loop beside the
  compiler tick) pumps frames and uploads to the GPU preview image;
  the pane node is created in document and repository views while a
  session is active (fill-width, 240px tall). Pointer motion/press
  over the node and key presses queue `jit_preview_event` records
  (node-local scaled coordinates); pane size changes queue resize
  events (type 3) from the tick; ESC closes the session instead of
  exiting; navigating to a different source closes it via the tick's
  path check. Verified headlessly by
  ui-test scenario 16 (session open, frame pumps, framebuffer pixels,
  exit-on-status) inside `tools/check.sh`. `.ast` files
  >16 KiB are not compiled automatically, and library `.ast` files without
  `main` report the compiler's `LOWER_MAIN_MISSING` error.
  `spa_repo_reset_check` runs on open/navigation/file close/rename/delete.
- **Watchers:** `spa_watch_tick` routes mode 2 (when no modal is open) to
  `spa_repo_watch_tick(ap, now)` using the shared 300 ms `ap+216` gate.
  Folder view: the current view signature — `spa_repo_tree_sig(ap)` in tree
  mode, `spa_repo_dir_sig(rpath)` in flat mode (both include hidden entries
  in their hash so hidden changes do not get missed while shown) — is
  compared with `ap+232`; a difference calls `spa_repo_list` and returns 1. File view: stats `rfile`; if missing,
  sets `lmsg` (`file was removed from disk`), closes the file, resets check
  state, relists, and returns 1. Otherwise it compares `spa_repo_file_sig(rfile)` with
  `ap+232`; equal signatures return 0 without reading the file (idle ticks
  are cheap and do not disturb a clean check). On signature change it stores
  the new signature, then:
  - for files with an editor buffer, reads the file and compares it
    buffer-directly (`ed_equals_str`); if different, adopts disk text with `ed_set_text`
    preserving the caret offset clamped to the new length, sets
    save_state=0, resets compiler state, and marks changed;
  - otherwise (no editor buffer) resets
    compiler state and marks changed so the preview rebuilds from disk;
  - when changed and the file is `.ast` ≤16 KiB, schedules the debounce in
    edit mode and runs a synchronous check; returns 1.
  `spa_editor_save` updates `ap+232` after a successful write and schedules
  the debounced check only for `.ast`, so autosave does not look like an
  external edit. The document active-file watcher and workspace watcher still
  run only in modes 1 and 0.
- **Back to Hub:** sidebar action 3 clears mode/editing and returns to the
  document hub; repository browsing never copies files into the workspace.
- **Known limits:** rename/delete operate on the open file/folder or a
  single listing row (no multi-select); folder delete
  is recursive and the repository root is protected; folder actions are
  hidden/disabled at the root and `Up` stops at the root; the filter is a
  120-byte case-insensitive substring (no glob/regex); binary-looking files
  are shown as text; only `.ast` files ≤16 KiB are compiled (compiler
  budget gate; other non-Markdown text files are plain code; `.ast` >16 KiB
  and `.md` are not compiled) but files of any size remain editable; file
  change detection uses a 1-second
  mtime + size signature before comparing content, so a same-size edit
  landing in the same second can be missed; the repository watcher runs only
  while no modal is open; `Back to Hub` does not restore the previous
  repository view.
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
(200/204/208), hub scroll node (212), external-watch last check ns (216..223),
workspace-watch last check ns (224..231), repository signature i64
(232..239; folder name hash or open-file size/mtime signature), repository
view mode i32 at +240 (`0` flat, `1` tree), repository filter input node
at +244 (`-1` when absent), find input node at +248 (`-1` when closed/absent),
find open flag at +252, find match count at +256, find current match index
at +260 (`-1` none), repository hidden entries toggle at +264 (`0` hide
dot entries, `1` show them), diagnostic-mark record pointer at +272
(`diag_recs`, 16-byte records ×16), editor drag state at +280 (`0` none,
`1` char drag, `2` word drag, `3` line drag), last editor click time at
+284, drag autoscroll time gate i64 at +288..295, last click x/y f32 at
+296/+300, click count at +304, word/line-drag anchor bounds at +308/+312,
and `word_at`/`line_at` scratch bounds at +316/+320. `ap+192` selection
records now describe every rendered chunk. Compiler checked/job targets use `-2` for a repository
file (`-1` none). Typed `SpaStrings` holds query, modal, workspace, `tpath`
(current theme path), `wssig` (workspace watch signature), repository
path/entries/open-file, `rroot` (repository root path for root guards),
`rfilter` (repository filter query), `find` (find-in-page query), clipboard,
compiler summary and diagnostic list.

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
typography (variable weights, shaped text, exact measurement) and squiggle
decorations remain the next typography milestones.

**Spans.** Accretion `87995b4` adds per-node colored text spans:
`acc_text_clear_spans`, `acc_text_add_span(ctx,nid,start,end,r,g,b,a)` (max
32 spans, 24 bytes each in a pointer-owned 768-byte table at node `+248`
with count at `+244`). `acc_text_place_run` selects the first matching span
for each byte index, otherwise the node's base color; span buffers are freed
in `acc_destroy`. Sparta's source editor adds spans via `spa_facet_code`
(comments, `[Ch:]`/`{{S:}}` payloads, brackets, directive heads) and
`spa_facet_md` (inline backtick spans), using the same role palette.

Selection uses translucent overlay rectangles behind glyphs (accent tint in
dark mode, paler blue in light mode). See `docs/DESIGN_FOUNDATION.md`.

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

### 6.5 External change watching

The live loop calls `spa_watch_tick(ap)` before `spa_compile_tick` and before
drawing. At most once per 300 ms (`clock_ns` against `ap+216`) while in
document mode with no modal open, it stats and reads the active tab's backing
file, compares it with the in-memory body, and if they differ:

1. adopts the change regardless of size (the editor buffer grows on demand);
2. calls `sp_tab_adopt_body` so the store/search body matches disk without
   writing the file back;
3. if editing, reloads the editor buffer with `ed_set_text` (which clears
   undo/redo) and restores the previous caret offset clamped by
   `ed_set_caret`;
4. for code pages, cancels/invalidates compiler state and schedules a
   debounced check in edit mode or runs a synchronous check in preview;
5. returns 1 so the live loop rebuilds the UI.

The UI test writes an external change to the active code file, runs
`spa_watch_tick`, and verifies body/editor adoption, compiler invalidation,
and pending check scheduling.

**Workspace watching.** While in hub mode with no modal open, `spa_ws_tick`
runs at most every 500 ms (`ap+224`). `spa_ws_sig` builds a signature string
from the workspace root `dirent` entries and each non-dot folder's
`.sparta/manifest.json` mtime/size (truncated to 31 bits via `sp_i2s`). The
first check stores the baseline in `SpaStrings.wssig`; later differing
signatures call `sp_load_workspace`, replace the store contents, update the
baseline, and return 1 so the live loop rebuilds the hub. The UI test creates
`ext-doc/.sparta/manifest.json` + `home.md` externally, ticks the watcher,
and verifies doc count increments by one (`wswatch=1`). Manifest changes are
detected on the next hub tick, not while editing a document; deleted docs
and renames likewise appear after returning to the hub.

**Repository watching.** In mode 2 with no modal open, `spa_watch_tick`
delegates to `spa_repo_watch_tick(ap, now)` under the same 300 ms
`ap+216` gate (see §5.5). Folder view compares an integer hash of `dirent`
names with `ap+232` and relists when entries are added/removed/renamed.
File view first checks `stat_size`/`stat_mtime` against `ap+232`, skipping
disk reads on idle ticks; on change it reads and adopts the content into
the editor with caret preservation (clearing undo), rechecks code ≤16 KiB,
or refreshes the preview without compiling; only `.ast` files are rechecked. Autosave updates
`ap+232` so its own writes are not treated as external changes. The UI repo
suite tests external file adoption, external file addition, external folder
addition with folders-first ordering, and an idle tick after autosave that
leaves a clean check untouched (`repowatch=1`). The repo UI suite also drives
the New File / Rename / Delete sheets through their real buttons and validates
name rules, boilerplate contents and post-delete listing refresh
(`repofiles=1`). In recursive tree mode the watcher compares
`spa_repo_tree_sig(ap)` (bounded recursive BFS hash with directory boundary
markers and entry type/name bytes) stored at `ap+232`, so nested adds,
removes and renames refresh the tree within the same 300 ms tick; the repo
UI suite adds and removes `welcome/watch-note.md` from outside and verifies
the tree listing updates and returns to the baseline (`deepwatch=1`). The
sidebar `Show Hidden` / `Hide Hidden` button toggles `ap+264`; the suite
checks flat and tree listings include/exclude `.sparta` and
`.sparta/manifest.json` (`hidden=1`).

### 6.6 CosmOS portability boundary

Sparta's core logic is plain Asterism with no libc/C glue and no Wayland or
Accretion imports in `src/core/*.ast`. The Linux build touches three guarded
boundaries documented in `docs/COSMOS_PORTABILITY.md`:

1. **Presentation/input** in `src/app.ast`: Nebula `nrt_wl_*` / `nrt_ctx_*` /
   `nrt_image_*` / `nrt_buf_*` / `nrt_cmd_*` calls confined to `spa_run_live`,
   `spa_draw`, `spa_cleanup` and `spa_shot`, plus the Accretion renderer/theme
   and Wayland surface imports; Linux evdev key translation lives in
   `spa_evdev_to_ascii`/`spa_ascii_shift` and the key handlers,
   `nrt_wl_btn_time` supplies the button timestamp used for double-click
   detection, and `nrt_wl_clip_copy`/`nrt_wl_clip_paste_str` bridge the
   system text selection. CosmOS targets replace these with the Accretion-B
   ring window/GPU and input service (including button timestamps and a
   clipboard selection service/bridge) while keeping every
   `spa_build*`/`spa_handle_click`/editor/repository function.
2. **Filesystem/directory builtins** (`readfile`, `bopen`/`bwrite_buf`/`bclose`,
   `stat_mode`/`stat_size`/`stat_mtime`, `dirent`, `mkdir`, `unlink`,
   `rename`, `rmdir`, `fsync_path`, `proc_spawn`/`wait_status`,
   `ptr_alloc`/`ptr_free`, `clock_ns`): on Linux these call native
   AsterismLang builtins (`rename(at)`/`unlinkat`/`openat`+`fsync`/`close`,
   with `unlink` zeroing flags); in `--emit-ring0-object` mode they lower to
   `rt_*` runtime symbols that the CosmOS target supplies. Slice 4n supplies
   them in `src/cosmos/runtime.ast` with a ring-3 heap, bounded filesystem
   and RDFS v2 snapshot persistence (slice 4o: SPFS v1 checkpoint written to
   Object 3 through the 64 KiB SHM transfer window and committed with
   TXG_COMMIT on `fsync_path`; loaded/restored on startup); a compiler job
   service, Accretion-B presentation/input and theme assets are the next
   CosmOS adapters.
3. **Host commands and scratch state:** only `/bin/sh` +
   `deps/asterism/bin/asterism-s2` (compiler checks), `/bin/sleep` (UI test
   waits) and `/tmp/sparta_cc*` compiler scratch files remain, confined to
   named helper functions (`spa_compile_check`, `spa_compile_start_job`,
   `spa_compile_tick`, `spa_compile_cleanup`, the two UI test sleeps and
   `spa_ui_test`/`spa_repo_ui_test`). File writes/renames/deletes/folder
   removal no longer spawn `/bin/mv`, `/bin/rm` or `/bin/rmdir`.

`tools/portability_check.py` (run from `tools/check.sh`) decodes `[Ch:...]`
literals and fails on core presentation imports/identifiers, any `/bin/...`
reference outside the allowed helper map, any `/tmp/...` path outside the
compiler helpers, and any `src/cosmos/*.ast` import/Ext/path outside the
ring-3 seam (`sys_log`, `sys_log_str`, `sys_vm_reserve`, `sys_ipc_call`,
`sys_shm_op` only). `--report` prints the current boundary inventory. Slices
4n–4o now have a real headless core Ring-3 executable persisted across QEMU
reboots through RDFS v2 (see §6.7); remaining bring-up order is compiler job
service → Accretion-B presentation/input → RDFS theme assets.

### 6.7 CosmOS Ring-3 backend bring-up + RDFS v2 persistence (slices 4n–4o)

The four presentation-free core modules compile and run inside CosmOS Ring-3
and now persist their filesystem across a real reboot through RDFS v2:

- **Runtime shim (`src/cosmos/runtime.ast`):** imported into the same
  `--emit-ring0-object` compilation unit as the core modules, so local
  `rt_*` labels bind directly and one `asterism_ring0_init_strings` exists
  per ELF. `rt_ptr_alloc`/`rt_ptr_free` reserve a 64 MiB demand-paged arena
  at `0x8300000000` via `sys_vm_reserve` (bump allocation with top-rewind
  free); `rt_strlen`, `rt_byte`, `rt_chr`, `rt_cat`, `rt_sub`, `rt_at`,
  `rt_region_activate` (accepting no-op) implement the string/pointer runtime
  calls lowered from Asterism builtins. `src/cosmos/runtime_asm.S` supplies
  `rt_streq` because AsterismLang reserves that intrinsic alias and forbids
  defining it as a function symbol; `crt0_r3.S` supplies `rt_ptr_load*`/
  `rt_ptr_store*`/`rt_str_ptr` and the `sys_*` syscall stubs. Ring-3 Exts
  used: `sys_vm_reserve`, `sys_log`, `sys_log_str`, `sys_ipc_call`,
  `sys_shm_op` — no libc/POSIX/Wayland.
- **Dynamic filesystem adapter (slice 4s):** growable `ptr_alloc` arrays
  hold entries (40-byte records: kind/plen/dlen/cap/path/data) and open
  handle slots (handle ids from 1; 0 is failure), doubling on demand from
  128/32 hints, plus root `/`; file buffers grow on write (doubling from a
  4 KiB hint) with `bopen` truncating/creating, `bwrite_buf`
  appending (1/0), `bclose` closing, `readfile` returning a NUL-terminated
  heap copy or empty string, `dirent` returning direct child names
  (excluding dots) in insertion order, `stat_mode` returning 16384 for
  directories and 32768 for files (-1 missing), `mkdir`/`unlink`/`rename`/
  `rmdir` with direct-parent checks, and `fsync_path` validating file or
  parent existence. Mutations set `rfs_hdr.dirty`; `fsync_path` is the
  durability point.
- **RDFS v2 persistence (slice 4o):** the K94 child receives handle 0 =
  `rdfs_srv` endpoint. On first FS use, `rfs_init` sets up root, then
  `rfs_load` pings rdfs_srv (`op 0` → `0x52444632`), attaches the 16-page
  (64 KiB) SHM transfer window (`op 10` + `sys_shm_op(1, handle, xv)` RW at
  `0x8040000000`), reads Object 3's size (`op 13`) and blocks (`op 12`) into
  a heap buffer, validates the SPFS v1 header (`magic 0x53465053`, version
  1) plus per-entry bounds, and restores entries via `rfs_add`
  (files get exact-size data buffers with copied bytes). Startup with a blank
  Object 3 (seeded as a 4096-byte zero blob by `mkrdfs`) leaves the FS empty.
  `rfs_save` serializes header `[magic, ver=1, count, reserved]` + entries
  `[kind i32, plen+1 i32, dlen i32, NUL-terminated path, data bytes]` (root
  skipped, total ≤16 MiB arena budget), writes Object 3 (`op 11`, `m0=(3<<8)|11`,
  `m1=(blk<<16)|nblks`) in up-to-16-block SHM chunks, then calls `op 8`
  TXG_COMMIT and clears `dirty`; any error fails `fsync_path` (returns 0).
  Because `sp_write_file` fsyncs the temp, renames and fsyncs the parent,
  every durable save checkpoints both temp and final filesystem state to
  NVMe. RDFS path lookup/list is not required: the adapter deliberately
  persists one SPFS snapshot object alongside the ELF (upstream RDFS v2
  still has no general path delete/list/stat).
- **Upstream CosmOS K94 fix (`e6797ec`):** `user/nvme_boot_exec.ast` used a
  `PROC_OP_WAIT_NOHANG` poll loop where `0` means both “child still live” and
  “child exited 0”; it could immediately shut down `rdfs_srv` while the
  child was still running. It now blocks in `PROC_OP_WAIT` (`sys_proc_op:1`)
  before unmapping SHM/shutting down rdfs_srv. The Sparta tool checks
  `kernel.elf` is newer than this source.
- **Core gate (`src/cosmos/sparta_core_r3.ast`):** `r3_main` starts by
  checking `stat_mode("/ws")` (which triggers load). Phase 1 (fresh image)
  runs ~80 assertions over the real core modules: editor create/set
  text/line count/range selection/checkpointed delete+undo/insert
  char+undo+redo/case-insensitive find+count matches/word delete+undo/save+
  load file; structural checker valid/`]`/unclosed openings with
  line/column/code and compiler-log dedupe; store `mkdir`/`sp_create_doc`/
  nested `sp_tab_add` depth/body set/`sp_save_doc`/manifest and temp cleanup/
  reset + `sp_load_workspace`; search body hit, case-insensitive
  `PLAIN FILES`, title-score ≥5000 for `shape`, empty/miss zero; tab
  rename/delete reparenting/depth/save/reload and search of the reloaded
  deep body. It logs `[SPARTA-R3] core_ok=1` and `new_ok=1`. Phase 2 (fresh
  QEMU process on the same NVMe image) sees `/ws` after `rfs_load` restores
  the SPFS snapshot, resets and reloads the workspace, and asserts doc/tab
  counts, titles, kinds, parents, depths, bodies, editor.txt contents,
  search results/scores, and manifest/page file modes; it logs
  `[SPARTA-R3] core_ok=1` and `reload_ok=1`. Failures log numeric check
  codes via `sys_log` before `[SPARTA-R3] core_FAIL`.
- **Build + two-boot tool (`tools/cosmos_check.sh`, also
  `tools/check.sh --cosmos`):** compiles `sparta_core_r3.ast` with
  `deps/asterism/bin/asterism-s2 ... --emit-ring0-object`, assembles
  `runtime_asm.S` and upstream `deps/cosmos/user/crt0_r3.S`, links with
  `deps/cosmos/user/user.ld` (`-nostdlib -z max-page-size=0x1000`) into an
  EXEC at `0x8000000000`, compiles upstream `mkrdfs.ast`, creates a
  4096-byte zero `sparta_store.bin`, writes `sparta_core.elf` (≈121 KiB) as
  Object 2 and the blob as Object 3 of a 4096-block RDFS v2 NVMe image, and
  boots the same image twice via QEMU with KVM when available and the K94
  `-nvbt` path. Boot 1 must log `[ASTR-K94] nvme_rdfs_boot_exec=OK`,
  `[SPARTA-R3] core_ok=1`, `new_ok=1`; boot 2 must log all of those with
  `reload_ok=1` and no `core_FAIL`. Requires QEMU (`QEMU=...` or PATH) and a
  current built `deps/cosmos/build/kernel.elf` (checked against
  `nvme_boot_exec.ast` mtime).
- **Dependency + audit:** `deps/cosmos -> ../../CosmOS` is a tracked sibling
  symlink. `tools/portability_check.py` adds `src/cosmos/*.ast` checks:
  imports limited to `runtime.ast` and the four core modules, Exts limited to
  `sys_vm_reserve`/`sys_log`/`sys_log_str`/`sys_ipc_call`/`sys_shm_op`, no
  `nrt_`/`acc_`/`theme_`/host OS identifiers, no `/bin/` or `/tmp/` paths,
  and reports `cosmos ring-3 Exts: sys_ipc_call=1, sys_log=1,
  sys_log_str=1, sys_shm_op=1, sys_vm_reserve=1`.
- **Verification:** `tools/check.sh --cosmos` passes all Linux suites and
  prints `ok sparta_cosmos_r3 (CosmOS Ring-3 headless core + RDFS reboot
  persistence gate passed)`. Boot logs show `[ASTR-K17] nvme_ns ...`,
  `[SPARTA-R3] core_ok=1`, `new_ok=1` (boot 1), `reload_ok=1` (boot 2), and
  `[ASTR-K94] nvme_rdfs_boot_exec=OK`; both QEMU exits are 1 (guest exit 0).
  The host disk image md5 changes after boot 1 (RDFS Object 3 + TXG commit)
  and is the source of boot 2's restored filesystem.
- **Debt / next adapters:** one snapshot object (≤16 MiB arena budget;
  entry/handle/file sizes dynamic); no per-file RDFS path objects, permissions, symlinks,
  mtimes, snapshots UI or crash-consistency beyond the all-files snapshot
  commit; `fsync_path` commits on each call so writes are heavier than
  per-file metadata; compiler check jobs run in-process via
  `rt_job_check`/`rt_job_log` (slice 4w contract; service process pending),
  Accretion-B presentation/input,
  clipboard/IME and theme files are not yet bridged on CosmOS; headless core
  tests do not call the Wayland clipboard path.

**Slice 4y addendum (real app logic on the Ring-3 stub):** the app logic
moved verbatim to `src/app_core.ast` (the Linux wrapper `src/app.ast`
keeps renderer/theme/Wayland imports, `main`, and the JIT-preview
import), `src/cosmos/nrt_stub.ast` supplies the inert window/GPU/theme
surface (real `nrt_zero`/`nrt_parse_int`), and `src/cosmos/runtime.ast`
gained the `rt_argc`/`rt_argv`/`rt_clock_ns`/`rt_proc_spawn`/
`rt_wait_status`/`rt_put`/`rt_readlink`/`rt_symlink`/`rt_stat_mtime`/
`rt_stat_size` intrinsics. An f32-store contract bug was fixed in the
stub (`f32_bits` takes an f64 payload — `acc_store_f32` passes its f64
through directly, and Ring-3 `rt_f32_bits` gained `cvtsd2ss`); before
the fix every solver rect read back 0 when hit-tested. Proof is
host-side in `tests/test_appstub.ast` (hub → doc → edit → type → back
through `spa_build`/`spa_ui_click`/`spa_process_key` on the stub);
the in-guest app smoke is blocked on an upstream
`asterism_ring0_init_strings` fault at app scale (pre-`r3_main`,
entry-probe verified) and lands with that fix. Linux `--ui-test` and
all GPU shots are unchanged after the split.

**Slice 4z addendum (check-job service process):** `rt_job_check` now
executes in a spawned service process (`src/cosmos/sparta_check_svc_r3.ast`,
delivered as RDFS Object 4, endpoint+SHM caps, op0 job / op1 shutdown)
with the in-process checker as fallback; `hdr.jobvia` records service
execution and gate sections 5e/6e prove it in both boots. The stricter
checker (`LOOP_VAR_ASSIGN`) required `d`→`di`/`dv` renames in
`store.ast`/`editor.ast` and upstream CosmOS `9183aa0` (`t`→`tt` in
`idx_stage` so `mkrdfs` builds).

**Slice 5a addendum (app logic in-guest):** the 4y in-guest blocker is
gone (entry-probe verified); gate sections 5f/6f run `r3_app_smoke`
(hub → doc → edit → type → back through `spa_build`/`spa_ui_click`/
`spa_process_key` on the stub) in both boots. The 32 KiB Ring-3 stack
required a gate-only diet: `r3_main` is now a tiny dispatcher over
`r3_phase1`/`r3_phase2`/`r3_tail1` helpers (peak frame along the app
call path drops ~10 KiB; layout recursion itself is unchanged).
Presentation pixels, theme assets, IME and MSDF remain.

**Slice 5b addendum (real theme assets in-guest):** Accretion split the
pure `.m10theme` parser into `theme_core.ast` (upstream `760bc4a`;
Linux shots identical). The Ring-3 gate links it (real `mem.ast`:
`nrt_zero`/`nrt_parse_int`/`nrt_streq`/`nrt_store_f32`), the 4y theme
stubs are deleted, `runtime.ast` gained real `rt_num`/`rt_cstr_len`
plus inert buffered-file stubs and `rt_rdfs_fetch`, and the theme
files ride the boot image as RDFS Objects 5/6, stream into the RAM FS,
load in the app smoke, and pass exact token-bit/mode assertions
(dark accent #4FA3F7 etc.) in both boots (5g/6g). Stack diet continued
(sequential smoke halves; stub `acc_place_abs`). Pixels, IME, MSDF
remain.

**Slice 5c addendum (presentation over gpu_srv):** the nvbt boot path
discovers the PCI GPU and grants its kind-13 device cap through
boot-exec to the gate child (upstream CosmOS `073da0a`). The gate
spawns `gpu_srv` (RDFS Object 7) with that cap + a fresh endpoint,
renders the stub scene (hit-tested, theme-token colors) into the
64x64 ARGB swapchain, presents via op3 with fence readback (op4) on
VirtIO-GPU under Photon `--vgpu`, and reaps exit 81 in both boots.
Full-resolution rendering, real Accretion-B SDF/MSDF painting, live
input, IME and MSDF typography remain.

**Slice 5d addendum (guest input pump):** `src/cosmos/guest_input.ast`
drains `SYS_INPUT_POLL` events into the live-loop handlers:
set-1 makes dispatch as evdev codes with tracked ctrl/shift mods
(breaks update mods only; `0xE0` arrows map to 103/105/106/108),
and 3-byte PS/2 mouse packets drive pointer move/down/up with the
same drag/click calls as `spa_run_live`. Gate 5i/6i injects
`x`/shift+`z` (verified in the editor buffer, `Z` shifted) and a
dx=10 mouse packet (ui ctx pointer x == 10.0f) in both boots.
Hardware-device input, IME, and MSDF typography remain.

**Slice 5e addendum (Nebula text-input v3):** Nebula implements a
hand-rolled zwp_text_input_manager_v3 client (unstable-v2 wire;
descriptors built in the xdg arena, listeners for enter/leave/
preedit/commit/delete-surrounding) with an `nrt_wl_ime_*` API;
Sparta's live loop enables it on editor/modal focus, mirrors
surrounding text on change, applies commit/delete events, and
shows preedit in the meta line. Verified live against KWin
(bind/enable/surrounding/commit survive; version 2 advertised).
Inbound IME events need a local IME engine (fcitx5) to exercise.

**Slice 5f addendum (MSDF typography, opt-in):** Accretion's label
path gains an MSDF branch (`accretion_ui.nsl` msdf_meta/msdf_atlas
BDA regions + median-coverage sampling; `acc_gpu_set_msdf_font`
uploads from an `msdf_font` pack; `text.ast` shapes with pack
advances/kerning via `acc_set_msdf_font`) — upstream `67b77ea`.
Sparta enables it via shot mode 17 or a live pack-path argument
(font pointer at ap+488, applied per-build to the ui ctx and to
the GPU context); default HUD rendering stays bit-identical
(verified AE 0), MSDF hub shot differs ~1.5% of pixels with sane
stats. Making MSDF the default remains debt.

---

## 7. Asterism mode

**Implemented now:**
- **Structural checker (local, instant):** pointer-owned result buffer via
  `ast_create` / `ast_check_into` (no global regions; avoids compiler region
  conflict); ignores `;` line comments; bracket stack catches unmatched `]`
  and unclosed `[` with line/column. Runs on every Asterism page rebuild
  (including while editing) and on every repository `.ast` editor rebuild
  (repo rows render above the editor alongside compiler rows when present).
  Meta shows `SYNTAX OK` / `N ISSUES` (document pages); up to 5 rows show
  `! LINE r:c - message`; click jumps to the exact line and column in edit
  mode (action 21 `line<<16|col`). In document and repository `.ast` editing,
  each visible structural error glyph also draws a red three-segment squiggle
  underline beneath it, clamped to the scroll clip and aligned across wrapped
  chunks, the inserted caret glyph, and dark/light theme role 8.
- **Immediate authoritative check:** `spa_compile_check` runs
  `deps/asterism/bin/asterism-s2 <file> <tmp.out>` through `/bin/sh -c`
  synchronously when opening a code tab or editable repository `.ast` file
  ≤16 KiB, toggling Edit → Preview, pressing `Check`, or renaming an open
  `.ast`, plus after an external edit is adopted. It cancels any pending
  debounce and supersedes in-flight jobs via the generation counter.
  Repository targets use `-2` and are gated by `spa_repo_ast`; other
  non-Markdown text files stay plain code, and read-only `.ast` >16 KiB is not
  compiled automatically.
- **Debounced background checks:** edit saves on document code pages and
  editable repository `.ast` files invalidate the compiler result and call
  `spa_compile_schedule` (due = monotonic `clock_ns() + 650 ms`; repo job
  target `-2`). `spa_compile_tick` runs in the live frame loop:
  when due and no job is active it starts a detached background check
  (`/bin/sh -c '( cc src out >/dev/null 2> log; echo __SPARTA_EXIT:$? >>
  log; echo 1 > done ) &'`), reaps the short outer shell, and records
  `job_tab`/`job_gen`. Subsequent frames poll `stat_mode(done)` without
  blocking; when `done` exists the log is read, result applied only if the
  target (current tab or open repository file) is still current and
  `job_gen == generation`, and temp files are removed through native `unlink`
  (upstream zero-flags fix). Edits during a job bump the generation and arm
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
  Markdown headings/lists/blockquotes/fences colored by role. Source-editor
  token spans color Asterism `[Ch:…]`/`{{S:…}}` payloads, brackets, and
  directive heads, and Markdown inline backticks. Structural diagnostic
  lines turn danger red and draw a red squiggle under the offending glyph
  until fixed.
- **Page actions:** Rename (display title only), Move Up/Move Down among
  siblings, Delete with confirmation and child reparenting; deleting a
  document's only remaining tab is refused.
- **Editing ergonomics:** auto-indent newline, system clipboard
  copy/cut/paste over selection (Wayland text selection with internal
  fallback), visible selection overlay, source token
  spans, structural error-line coloring, external file-change reload,
  responsive editor/preview wrap widths and hub card reflow, live dark/light
  theme switch, undo/redo, autosave, Ctrl+Backspace/Ctrl+Delete word delete,
  find-in-page with match count, wrap-around Enter/Shift+Enter, Escape close,
  highlight selection and retained input focus, exact-column mouse caret
  placement, mouse drag selection in either direction with click suppression
  over the rendered chunk layout, Shift+click range extension, drag
  auto-scroll beyond the scroll clip (char, word and line drag; discrete
  26 px rows, 40 ms gate), double-click word selection with
  word-granularity drag (420 ms / 6 px, alnum + `_`/`-`), triple-click line
  selection including the trailing newline with line-granularity dragging,
  system clipboard copy/cut/paste with internal fallback, and minimal
  caret-follow scroll that preserves the current viewport while the caret
  stays visible.

**Planned (editor depth):**
- MSDF typography and inline error line/column jumps from compiler
  diagnostics (log currently lacks line numbers; structural squiggles and
  exact-column jumps are done).
- Tolerant incremental parse tree with form/call awareness, bracket matching,
  folds.
- Input methods (IME via a text-input protocol) and rich clipboard formats
  / drag-and-drop (word delete, search-in-page, drag selection, Shift+click,
  word drag, line drag, auto-scroll, double-click word selection,
  triple-click line selection, system clipboard text, exact-column mouse
  caret, atomic temp+rename writes and manifest/workspace watching are
  done).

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

### 8.1 Implemented transport (slice 5g)

- Detached `curl` job per request (scratch body/header files,
  streamed `.out`, exit marker, done file); polled per frame.
  The API key travels in the header file, never argv.
- Adapters: OpenAI-compatible (`reasoning_effort`, xhigh/max
  clamp to high), Anthropic (`thinking.budget_tokens`
  [1024/4096/16000/32000/64000], `max_tokens` raised at
  effort >= 2), Ollama (`options.num_predict`
  [1024/4096/16384/32768/-1]). Effort levels are exactly
  `low/medium/high/xhigh/max` and only shape the request.
- Config persists GUI-only in `<ws>/.sparta/ai.json`
  (provider, effort, attach, base, model, key). Attached
  context is the current tab body (<= 32 KiB) with explicit
  `[Current document]` / `[Request]` markers. Responses are
  proposed text until Apply inserts them at the caret.
- In-guest (CosmOS) the panel/config operate over the
  `net_stack_srv` IPC socket API: one synchronous HTTP/1.1
  POST per send (16 KiB SHM, chunked send/recv, tokenized
  with the same adapters). HTTPS shipped in slice 5s
  (TLS 1.3 via the upstream micro10 cores); slice 5w adds
  server authentication: the leaf certificate must carry an
  EC P-256 key and a SAN dNSName/iPAddress matching the
  configured host, and the CertificateVerify signature is
  verified under the leaf key over the transcript hash
  (`src/cosmos/guest_tls_verify.ast`). There is still no
  chain/trust-anchor validation — the endpoint is
  user-configured, so first-contact trust is explicit, but
  impersonation by a different key or a cert for another
  host is rejected. With no endpoint
  configured the guest send reports transport unavailable
  (only http:// and https:// schemes are supported).

---

### 8.2 Online backup (slice 6a)

Local workspace files stay authoritative. The Backup panel
(modal 13, sidebar button) configures a git remote URL or
local path plus branch in `<ws>/.sparta/backup.json`
(GUI-only, like the AI config). Back up now — or automatically
once a day when the watcher tick notices 24 h since the last
success — runs a detached git job: init the workspace repo if
needed, commit everything (`.sparta/ai.json`,
`.sparta/backup.json`, and presence files are git-ignored so
secrets never enter history), and push `HEAD:<branch>` to the
`sparta-backup` remote when one is configured (a missing local
bare repository is created). Restore (slice 6b) is two-phase
and never silent: the first press fetches and reports
behind/ahead/dirty counts; a confirming second press stashes
current work (`git stash -u`, recoverable) and resets the
workspace to `sparta-backup/<branch>` brings the worktree to the remote
state and the watcher reloads the workspace. The panel also
lists git stashes and can pop or drop the latest (slice 6c);
pop conflicts leave the stash intact and report failure.
Status shows in the panel. In-guest the transport is
unavailable (hook reports it); Linux first.

## 9. Milestones

| # | Slice | State |
|---:|---|---|
| 1 | Spec + repo skeleton + headless store/search + native hub/document preview UI | **done** (2026-12-19) |
| 2 | Multiline editor core, Markdown source+preview, autosave, undo/redo, shortcuts, New Tab / New Document, structural Asterism diagnostics, tab-insertion fix | **done** (2026-12-19) |
| 3 | Authoritative `asterism-s2` checks, auto-indent, internal clipboard, rename/move/delete page actions with depth-safe reparenting | **done** (2026-12-19) |
| 3b | Debounced non-blocking idle compiler checks + multi-diagnostic parsing/display, stale-job discard, visible selection highlight overlay, responsive document wrap widths | **done** (2026-12-19) |
| 3c | Per-node colored glyphs upstream, 1024-glyph budget, semantic text roles, colored diagnostics/facets, live dark/light theme switch, responsive hub card reflow | **done** (2026-12-19) |
| 3d | Colored text spans upstream (32/label), token-level source syntax highlighting, structural error-line color, scrollable hub, external file-change watcher/reload, store body adoption | **done** (2026-12-19) |
| 3e | Atomic sibling-temp + rename writes, workspace listing/manifest watcher with hub reload | **done** (2026-12-19) |
| 3f | Editor polish deferred (IME, true MSDF typography; system clipboard landed in 4m, error squiggles in 4i, native rename/fsync in 4h) | carried into 4p |
| 4 | Repository/code workspace: Open Repository sheet + optional CLI repo arg, sorted folder browsing, in-place edit/autosave/preview with token spans, 16 KiB edit / 64 KiB preview size guards, error rows | **first pass done** (2026-12-19) |
| 4b | Repository compiler checks (sync/Preview/Check/debounced, diagnostics), folders-first listing, live folder/file watcher with caret adoption and read-only preview refresh, stop-flag directory scans | **done** (2026-12-19) |
| 4c | Repository New File / Rename / Delete sheets with name validation and boilerplate bodies, `.ast`-only compiler gating, real-button repo test flows, New File screenshot | **done** (2026-12-19) |
| 4d | Repository current-folder New Folder / Rename Folder / Delete Folder (empty-only) sheets, repository root path guard, `Up` stop at root, folder action GPU frame | **done** (2026-12-19) |
| 4e | Repository recursive tree view + live case-insensitive filter with focus retention and tree/filter tests; CosmOS portability boundary audit (`tools/portability_check.py`, `docs/COSMOS_PORTABILITY.md`) | **done** (2026-12-19) |
| 4f | Editor polish: find-in-page bar with match count/index + wrap navigation + Escape/focus retention, Ctrl+Backspace/Ctrl+Delete word delete, editor find helpers/tests, find GPU frame | **done** (2026-12-19) |
| 4g | Repository depth II: bounded recursive tree signature + deep tree watcher, sidebar Show/Hide Hidden dot-entry toggle in flat/tree listings, repo tests | **done** (2026-12-19) |
| 4h | Durable native persistence: upstream AsterismLang `rename`/`rmdir`/`fsync_path` builtins + zero-flags `unlink` fix, fsynced atomic saves, native repo rename/delete/rmdir and compiler cleanup, core persistence tests, narrowed shell boundary | **done** (2026-12-19) |
| 4i | Editor diagnostics polish: red three-segment squiggles under structural error glyphs in document and repo `.ast` editors, repo instant checker rows, exact-column diagnostic jumps (`line<<16\|col`), shared overlay pool allocator, caret-branch fix, tests + squiggle GPU frame | **done** (2026-12-19) |
| 4j | Exact-column mouse caret + drag selection: every rendered chunk recorded for hit-testing, pointer-to-offset mapping over rows/glyphs/caret/scroll clip, live pointer down/move/up drag with click suppression, `spa_ui_drag` helper + UI test, drag GPU frame | **done** (2026-12-19) |
| 4k | Editor mouse polish II: double-click word selection via Nebula button timestamps, drag auto-scroll (26 px / 40 ms), minimal caret-follow scroll preserving viewport, UI/repo tests (`dblclick=1 autoscroll=1`) | **done** (2026-12-19) |
| 4l | Selection model polish: Shift+click range extend, word-granularity double-click drag, triple-click line selection incl. newline, click-count state, autoscroll for word drag, UI test coverage (`shift=1 dblclick=1 wordrag=1 triple=1`) | **done** (2026-12-19) |
| 4m | System clipboard text selection via upstream Nebula `wl_data_device_manager` v1 + AsterismLang libc lane (`pipe2`/`strdup`/`free`), Sparta copy/cut/paste integration with internal fallback, line-granularity drag in state 3 (extend/shrink + autoscroll), UI test (`linedrag=1`), live self/cross-client clipboard verification | **done** (2026-12-19) |
| 4n | CosmOS Ring-3 headless core bring-up: `deps/cosmos` link, `src/cosmos/runtime.ast` ring-3 runtime + bounded in-RAM FS, `runtime_asm.S` `rt_streq`, `sparta_core_r3.ast` ~80 assertions over editor/checker/store/search, `tools/cosmos_check.sh` one-object ring0 ELF → CosmOS `user.ld` → `mkrdfs` NVMe image → K94 `-nvbt` QEMU boot, portability Ext/path audit, `tools/check.sh --cosmos` | **done** (2026-12-19) |
| 4o | CosmOS Ring-3 RDFS v2 persistence + reboot gate: SPFS v1 snapshot serialize/restore over rdfs_srv 64 KiB SHM window into Object 3 (`sys_ipc_call`/`sys_shm_op`), TXG_COMMIT on `fsync_path`, startup ping/attach/load validation, upstream CosmOS `e6797ec` blocking child wait in `nvme_boot_exec`, two-phase `sparta_core_r3.ast` (`new_ok`/`reload_ok`), two-boot `tools/cosmos_check.sh`, audit Exts | **done** (2026-12-19) |
| 4p | CosmOS Ring-3 adapters III: compiler/check job service bridge, Accretion-B presentation/input + theme assets; remaining editor polish: input method (IME), MSDF typography | next |
| 5 | AI panel (deferred want): GUI provider/model settings, effort levels, transport, streaming | after app largely complete |

### Slice 4o acceptance (current)

- Upstream CosmOS `e6797ec` (`user/nvme_boot_exec.ast`) blocks in
  `PROC_OP_WAIT` before shutting down rdfs_srv; kernel rebuilt and used by
  the gate.
- `deps/cosmos -> ../../CosmOS` tracked; `tools/portability_check.py` passes
  and reports `cosmos ring-3 Exts: sys_ipc_call=1, sys_log=1,
  sys_log_str=1, sys_shm_op=1, sys_vm_reserve=1` with
  `ok sparta_portability core_pure=1 shell_confined=1 wayland_confined=1`.
- `tools/cosmos_check.sh` (and `tools/check.sh --cosmos` with `QEMU=...`):
  - compiles the single ring0 object + runtime asm + upstream `crt0_r3.S`
    and links the 121 KiB EXEC ELF at entry `0x8000000000`;
  - builds upstream `mkrdfs` and a 4096-block NVMe image with
    `sparta_core.elf` as Object 2 and a 4096-byte zero `sparta_store.bin` as
    Object 3;
  - boot 1 (fresh image) runs phase A: all ~80 editor/checker/store/search
    assertions, creates a document with nested tabs, saves pages/manifest
    through `sp_write_file` (temp write → fsync/SPFS commit → native
    rename → parent fsync/SPFS commit), reloads workspace, renames/deletes/
    reparents, saves again; logs `[SPARTA-R3] core_ok=1` + `new_ok=1` and
    `[ASTR-K94] nvme_rdfs_boot_exec=OK`; QEMU exit 1;
  - boot 2 (fresh QEMU process, same NVMe image) attaches rdfs_srv SHM,
    reads Object 3 (`size=4096`, magic `0x53465053`, count 8), restores all
    entries, runs phase B: reload workspace and assert doc/tab counts,
    titles, kinds, parent/depth, source bodies, editor.txt, search body/
    title hits and scores, and manifest/page file modes; logs
    `[SPARTA-R3] core_ok=1` + `reload_ok=1` and K94 OK; QEMU exit 1;
  - prints `ok sparta_cosmos_r3 (CosmOS Ring-3 headless core + RDFS reboot
    persistence gate passed)`.
- `tools/check.sh --gpu --cosmos` passes all Linux core/editor/store/
  asterism/UI/repo/portability checks, 23 GPU frames, and the CosmOS gate;
  all existing tracked screenshots remain pixel-identical; live Wayland
  smoke exits 0 in dark, light, and repository modes.

---

## 10. Known limitations / next risks

1. **Asterism compiler diagnostics:** background checks run 650 ms after
   typing pauses; compiler output supplies code/detail text but no line
   numbers, so there is no inline jump or squiggle for compiler rows;
   repeated log entries are deduplicated. Structural rows are amber and
   compiler rows red; source token spans, red structural error lines, an
   instant structural checker in both document code pages and repository
   `.ast` editing, exact line/column diagnostic jumps, and red squiggle
   underlines for structural error glyphs exist (compiler errors still are
   not mapped to lines).
2. **Bitmap HUD font** remains the biggest visual gap to Tauri-grade polish:
   fixed 5×7 glyphs, white-table-derived monospace advance, no weights or
   shaped kerning; true MSDF typography is still needed. The glyph placement
   budget is now 1024 entries in Accretion.
3. **Editor depth:** system clipboard is Wayland `wl_data_device_manager`
   v1 selection text only (UTF-8 text/plain/UTF8_STRING; max 32 KiB copy,
   16 KiB paste, no rich formats/images/drag-and-drop), internal clipboard
   remains the fallback; IME wiring exists (slice 5e: Nebula text-input v3,
   surrounding/commit/preedit/delete hooks; survival live-verified, inbound
   paths not yet exercised end-to-end for lack of a locally installed IME
   engine, preedit shown in the meta line not inline at the caret), Tab inserts spaces instead
   of moving focus in edit mode, drag auto-scroll is discrete (one 26 px row
   per 40 ms frame while outside the scroll clip, no momentum), word
   selection/drag treats ASCII alnum + `_`/`-` as words, line drag moves by
   whole `\n`-terminated lines (no soft-wrap triple-click), multi-click
   requires the pointer to stay within 6 px and 420 ms, and pointer mapping
   assumes the 7-glyph gutter + 9.1 px monospace advance (will need rework
   for MSDF). Selection highlights and structural
   squiggles share a 64-node overlay pool (selection capped at 64 visible
   chunks, squiggles at 16 marks), undo snapshots are full-buffer copies.
   Auto-indent matches leading spaces only (no bracket-aware
   indent). Token spans are capped at 32 per label and only the source
   editor applies them (preview stays line-level). Find-in-page is ASCII
   case-insensitive substring search only (no regex/whole-word/selection-only
   modes), capped at 120 query bytes, available only while editing (not in
   preview).
   Document wrap widths and hub column layouts are responsive and the hub
   scrolls, but top toolbar/breadcrumb rows (now with Find added) can still
   overflow on very narrow windows (<~640 px).
4. **Persistence:** writes use sibling-temp + native `fsync_path` on the
   temp + native atomic `rename` + best-effort parent-directory fsync; a
   parent fsync failure is ignored. The active page is polled every 300 ms;
   a keystroke arriving between external write and poll can overwrite the
   external edit. The hub
   polls workspace/manifest changes every 500 ms and reloads only at the hub
   (not while editing). No deletion of a document's last tab (refused), no
   unsaved indicator (autosave every edit). Rename changes display title
   only, not file path. Compiler temp cleanup uses native `unlink`.
5. **Dynamic counts/list growth:** storage is uncapped (slice 4p) and hub
   cards, the sidebar tree, and breadcrumbs are window-virtualized
   (slice 4q: spacer panels preserve scroll height; live wheel rebuilds
   the window and restores the offset). The editor view renders a
   caret-centered window of chunk rows (slice 4r, spacers preserve
   absolute positions), very long card titles still clip,
   and search remains a linear scan (hub shows the top 64 ranked hits).
   The workspace watcher signature scans root entries linearly.
6. **Single window; dark and light themes; no dialogs beyond inline modal
   sheets.** Theme invalid paths fall back to no-op on toggle; custom themes
   without a `dark.m10theme`/`light.m10theme` suffix cannot toggle.
7. **Repository workspace:** folders-first flat listing and recursive tree
   have no entry caps (dynamic entry array, window-virtualized rendering
   since slice 4t; symlinked directories are listed but not descended);
   filter is a 120-byte ASCII case-insensitive substring
   (no glob/regex); rename/delete operate on the open file/folder or a
   single listing row (no multi-select) and use
   native `rename`/`unlink`/`rmdir`; folder delete is recursive and the
   repository root cannot be renamed/deleted (`Up` stops there); files of
   any size edit (preview displays the first 16 KiB); binary files can
   appear as text; only `.ast` files ≤16 KiB are compiled automatically
   (compiler budget gate; other non-Markdown text files are plain code;
   library `.ast` files without `main` report `LOWER_MAIN_MISSING`; `.ast`
   >16 KiB and `.md` are not compiled); file change detection compares a
   1-second mtime + size
   signature before reading content (same-size same-second external edits
   can be missed); the repo watcher runs only while no modal is open; Back
   to Hub does not restore the previous repository view. **CosmOS Ring-3
   runs the four headless core modules as a native ELF and persists their
   bounded filesystem as an SPFS v1 snapshot in RDFS v2 Object 3 across QEMU
   reboots (§6.7); compiler job service process, Accretion-B
   presentation/input and theme assets remain to be bridged.**
8. **Remaining ahead:** MSDF as the default typography (packs exist,
   opt-in today), inline IME preedit + inbound IME verification, compiler
   diagnostic line mapping, rich/WYSIWYG document formatting (dual-format
   documents + agent presence + online backup are roadmap items, section
   11), HTTPS for guest AI (tls13 client), full-resolution CosmOS
   presentation, and the fb_smoke_wm.elf link-rule gap upstream.
9. **Licensing** intentionally undecided; repositories private.

## 11. Roadmap: dual-format documents, WYSIWYG, agent presence, backup

Decided 2026-12-22 (slice 5i housekeeping):

- **Two document formats in parallel, one workspace.** Code
  documents keep today's plain `.md`/`.ast` tabs with checkers;
  office documents are kind-3 `.rich` tabs (stage 1 shipped:
  line-format directives + `**bold**`/`*italic*`/`__underline__`
  runs, source editing in the existing editor, measured
  rendered view with heading sizes, alignment, per-doc font
  family; stage 2 shipped in slice 5m: block selection,
  formatting toolbar (bold/italic/underline/align/kind/
  font/size), block text edit modal, underline overlay,
  `size=N` directive; slice 5q adds stage-1 inline caret
  editing in the rendered view (click-to-place, type/
  backspace/arrows/Home/End/Enter-split, IME commit routing;
  slice 5r adds selection/drag/undo/redo/word-jumps). Per-run weights shipped in slice 5n:
  Accretion combined MSDF packs + per-node font slots render
  bold runs/headings from the real bold pack; slice 5o adds
  italic/bold-italic slots for Alegreya SC (true italics);
  slice 5u adds synthetic-oblique packs (12 degree shear)
  for Abhaya/Aref/Asul, which have no italic faces.
  A single toggle flips the workspace between the document
  side and the code side (shipped slice 5v: sidebar
  Side button filters tree + tab strip + hub cards); both live in the same project tree
  (e.g. engine design docs on the office side, the engine code
  in hierarchical code tabs on the code side, benchmark notes
  kept with the documents rather than among code files).
  Neither format replaces the other; conversion stays
  explicit and user-driven.
- **Fonts:** MSDF packs must cover the office faces (Abhaya
  Libre 500/700/800, Alegreya SC, Aref Ruqaa Ink/Bold, Asul
  Bold) before WYSIWYG typography can land; packs bake from
  real TTFs via `Accretion/tools/gen_msdf_pack.py` into
  `fonts/` at the repo root. Charset is Latin-1
  (slice 7a: cp 32–255, 191 glyphs after the baker skips
  DEL/C1 controls). Text decodes as UTF-8 in placement and
  measuring (slice 7b) with single-byte Latin-1 fallback for
  invalid sequences; codepoints above 255 render as '?'
  until wider planes land.
- **Agent presence (collaboration, agent-first):** shipped
  in slice 5k — per-instance heartbeat records in
  `<ws>/.sparta/presence/` (id, kind, doc/tab, path,
  activity, ts; 30 s staleness). Sparta writes its own from
  the workspace tick (tab/doc change or 4 s), clears it on
  exit, and shows same-tab others in the document meta line
  (`/AGENTS: N`); external agents read the same files to
  avoid collisions. Hub-wide presence and soft locks are
  later refinements; human multi-user collaboration builds
  on the same record.
- **Online backup:** deferred design item (provider-agnostic,
  local-first files stay authoritative; backup is a copy,
  not a sync dependency).
