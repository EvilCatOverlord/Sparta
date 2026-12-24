# Sparta

**Local-first documents with unlimited nested subtabs**, built natively in
Asterism with Accretion + Nebula on Linux Wayland (current development host). Sparta began as an independent editor ambition within Asterism — a self-hosted text editor to improve speed and quality agentically — and CosmOS Ring-3 is one deployment target, not its sole purpose. Documents stay on disk as
plain Markdown / Asterism files plus a small `manifest.json`. The Asterism
editor lives inside the same tab tree; the AI panel has since shipped (slice 5g, guest transport 5h).

> **Status:** slice 7b is implemented (2026-12-23).
> The hub, ranked search, nested document workspace, editable multiline pages
> with undo/redo + autosave, Markdown/Asterism preview, New Tab / New
> Document / Page Actions flows, system + internal clipboard + auto-indent, fast
> structural diagnostics, debounced background `asterism-s2` checks with
> multi-error diagnostics, a visible selection highlight, responsive
> document/hub layouts, semantic colored typography with token-level syntax
> spans, a live dark/light theme switch, hub card scrolling, durable native
> atomic file replacement, active-file and workspace change watching, external file
> change reload, and a **repository / code workspace** with folders-first
> browsing, in-place editing/autosave, `.ast` compiler checks, live
> folder/file watching, in-app **New File / Rename / Delete** file sheets,
> **New Folder / Rename Folder / Delete Folder** management, a **recursive
> tree view** with **deep recursive watching**, **live case-insensitive
> repository filter**, **Show/Hide Hidden** dot entries, **find-in-page with
> match navigation**, **Ctrl+Backspace/Ctrl+Delete word deletion**, and
> **inline diagnostic squiggles with exact-column jumps**, **exact-column
> mouse caret + drag selection**, **double-click word selection with
> word-granularity dragging**, **triple-click line selection with
> line-granularity dragging**, **Shift+click range extension**, **drag
> auto-scroll**, and > **desktop system clipboard copy/cut/paste**, **JIT console/GUI preview
> of `.ast` pages**, and **uncapped dynamic storage** (documents, tabs and
> nesting depth, page size, search hits, and repository listings all grow
> on demand; `tests/test_nocaps.ast` proves 320 docs, a 600-deep tab
> chain, 400 retained hits, and a 160 KiB edited/saved/reloaded page) all
> work in''
> the native Accretion/Vulkan window. Saves, deletes, renames and
> empty-folder removal use upstream native Asterism filesystem builtins with
> fsync-backed durable writes; only compiler `/bin/sh` checks and test
> `/bin/sleep` waits remain as host commands. A CosmOS portability boundary
> audit guards the OS seams (`docs/COSMOS_PORTABILITY.md`), and the four
> headless core modules also build as a native CosmOS Ring-3 ELF that boots
> under QEMU and passes the core gate over a Ring-3 filesystem persisted to
> **RDFS v2** Object 3 (two-boot reboot verification, `tools/cosmos_check.sh`).

## Screens

Offscreen 1280×800 frames from the current build:

| Hub | Live ranked search |
|---|---|
| ![Sparta hub](docs/screenshots/hub.png) | ![Sparta search](docs/screenshots/search.png) |

| Document workspace | Editable Markdown source |
|---|---|
| ![Document workspace](docs/screenshots/document.png) | ![Markdown editor](docs/screenshots/editor.png) |

| Asterism code page preview | Asterism edit mode + compiler status |
|---|---|
| ![Asterism preview](docs/screenshots/asterism.png) | ![Asterism edit](docs/screenshots/asterism-edit.png) |

| Selection highlight (`Ctrl+A`) | New subpage sheet |
|---|---|
| ![Selection highlight](docs/screenshots/selection.png) | ![New Tab modal](docs/screenshots/new-tab.png) |

Find in page (`Ctrl+F`): match count, highlighted selection, Prev/Next/Close:

![Find in page](docs/screenshots/find.png)

Structural diagnostic squiggle + clickable `LINE r:c` row (document and
repository `.ast` editors):

![Diagnostic squiggle](docs/screenshots/squiggle.png)

Mouse drag selection across `Sparta keeps` (exact-column caret mapping over
the rendered chunk layout):

![Mouse drag selection](docs/screenshots/drag-select.png)

| Repository folder browser | Repository code editor (compiler OK) |
|---|---|
| ![Repository browser](docs/screenshots/repo-list.png) | ![Repository code editor](docs/screenshots/repo-file.png) |

| Repository New File sheet | Repository source preview + compiler diagnostics |
|---|---|
| ![Repository New File sheet](docs/screenshots/repo-new.png) | ![Repository preview](docs/screenshots/repo-preview.png) |

Repository folder actions inside the workspace (New Folder, Rename Folder,
Delete Folder; root hides rename/delete):

![Repository folder actions](docs/screenshots/repo-folder.png)

| Repository recursive tree view | Repository live filter (`ast`) |
|---|---|
| ![Repository tree](docs/screenshots/repo-tree.png) | ![Repository filter](docs/screenshots/repo-filter.png) |

Light theme (switched from the sidebar):

| Light hub | Light Markdown preview |
|---|---|
| ![Light hub](docs/screenshots/light-hub.png) | ![Light document](docs/screenshots/light-document.png) |

| Light selection highlight | Light sheet |
|---|---|
| ![Light selection](docs/screenshots/light-selection.png) | ![Light New Tab](docs/screenshots/light-new-tab.png) |

## Quick start

Dependencies are tracked sibling symlinks in `deps/` (AsterismLang,
Accretion, Nebula). No vendored source, no C glue, no network at runtime.

```bash
tools/build.sh          # compile build/sparta + 4 headless test binaries
tools/check.sh          # all core suites + app probe + both UI tests + portability audit
tools/check.sh --gpu    # also render 23 offscreen Vulkan frames (dark + light + repo + find + squiggle + drag)
tools/check.sh --cosmos # also build + boot the CosmOS Ring-3 core ELF twice (RDFS reboot persistence)
QEMU=/path/to/qemu-system-x86_64 tools/cosmos_check.sh   # CosmOS ring-3 core gate alone
tools/run.sh            # launch the live Wayland window (Esc closes)
tools/run.sh 3          # render three frames and exit (smoke run)
tools/run.sh 3 workspace deps/accretion/bin/themes/dark.m10theme .   # open repo mode on launch
```

Tested against the live Wayland + Vulkan 1.3 environment in the workspace.
The offscreen `--shot` mode writes PPM frames for deterministic visual QA.

## What works now

### Documents & hub
- **Filesystem-native documents.** Each document folder has
  `.sparta/manifest.json` and one plain file per tab (`.md` or `.ast`).
  A tab can own child tabs to any depth; nesting lives in the manifest,
  never in directory structure.
- **Hub.** Cards for each loaded document with titles, descriptions,
  tab/Asterism counts, dynamic document/tab counts, and open actions. Cards
  reflow from 3 → 2 → 1 columns as the window narrows (breakpoints 1100 px
  and 760 px), use a tighter 250 px row height, and live in a clipped scroll
  view so libraries taller than the viewport scroll with the wheel.
- **Workspace watching.** While on the hub, a 500 ms poll hashes workspace
  entries and each document manifest's mtime/size. New, removed, or changed
  document folders reload the workspace automatically and refresh cards and
  counts.
- **Theme switch.** Sidebar buttons on both hub and document views toggle
  between `dark.m10theme` and `light.m10theme` live; the theme path is kept
  in app state and all surfaces, glows, controls, highlights, and text roles
  repaint from semantic tokens.
- **New Document.** Creates a workspace folder + manifest + starter Markdown
  page from a title, then opens it in edit mode.
- **Live ranked search.** Typing filters pages case-insensitively across
  titles, document titles, and bodies. Title matches rank above body-only
  matches with snippets. `Enter` opens the first hit, `Backspace` edits,
  `Tab` moves focus, `Esc` exits.

### Editing
- **Multiline editor buffer** (`src/core/editor.ast`): grow-on-demand byte
  buffer (no size cap), caret byte offset, selection anchor, growable
  snapshot undo/redo stacks, line/word
  motion, insert/newline/backspace/delete, page up/down, file load/save.
- **Edit ↔ Preview** toolbar toggle on every page. Markdown pages edit source
  and preview rendered headings/paragraphs/lists; Asterism pages edit source
  and preview source.
- **Autosave on every edit** to the plain tab file and in-memory search
  index; status is shown in the page meta line and sidebar.
- **Line-numbered editor view** with active-line marker (`>`), visible caret
  (`|`), **translucent highlight behind selected text**, wrapped long lines,
  exact-column click-to-place-caret, and caret-following scroll.
- **Colored source and preview.** Editor and preview lines use semantic text
  roles: Markdown headings render in accent/accent-2, list lines in accent-2,
  blockquotes secondary, code-fence lines teal; Asterism comment lines are
  muted and declarations are accent-2. Markdown code blocks render in teal.
- **Token-level syntax spans.** Accretion now supports up to 32 colored spans
  per label. The source editor highlights Asterism comments (muted), `[Ch:…]`
  and `{{S:…}}` payloads (teal), brackets (accent), declaration/call heads
  (accent-2), and inline Markdown backtick spans (teal); structural checker
  error lines render red until fixed. Span colors follow the active
  dark/light theme.
- **External file changes.** A throttled file poll (300 ms) compares the
  active page's backing file with the in-memory body. External edits are
  adopted into the store without being written back, reloaded into the open
  editor while preserving the caret offset, and invalidate/re-schedule the
  compiler result. Workspace listing/manifest changes are detected at the
  hub by a separate 500 ms watcher; changes to the active document's manifest
  while editing are picked up when returning to the hub.
- **Durable atomic replacement writes.** `sp_write_file` writes a sibling
  `<path>.tmp`, closes it, fsyncs the temp with the native `fsync_path`
  builtin, renames it over the target with the native `rename` builtin
  (Linux `renameat`), then fsyncs the parent directory (best effort) so the
  directory entry is durable. Core tests cover overwrite/truncation, no
  leftover `.tmp`, failed rename-over-directory cleanup and missing-parent
  failure. File delete uses native `unlink`, folder delete native `rmdir`;
  no `/bin/mv`, `/bin/rm` or `/bin/rmdir` spawns remain. The upstream
  AsterismLang compiler (`664d4a1`) adds `rename`/`rmdir`/`fsync_path` and
  zeroes the stale flags register for `unlink`.
- **Responsive document widths.** Editor chunk width and Markdown/Asterism
  preview wrap widths are computed from the current window width, so document
  and hub views stay readable down to compact window sizes. On a 900×700
  window the hub reflows to two columns and document editing/preview still
  fit with no horizontal clipping.
- **Find in page.** `Ctrl+F` or the editing toolbar's `Find` button opens a
  compact find bar between the heading and source: query field (focus kept
  across rebuilds), match counter (`N / M MATCHES` or `NO MATCHES`), `Prev`,
  `Next`, and `Close`. Matching is ASCII case-insensitive substring over the
  whole buffer; the current match is selected with the normal highlight
  overlay and caret-following scroll. Typing re-runs from the first match,
  `Enter` / `Shift+Enter` cycle next/previous with wrap-around, `Escape`
  closes the bar and collapses the selection (Esc still closes the window
  when the find bar is not open), and the query is remembered for the next
  open. Works in document and repository file editing; opening other
  tabs/files, Preview, or deleting a page closes/reset the bar.
- **Word delete.** `Ctrl+Backspace` deletes the word run (and separating
  whitespace) before the caret; `Ctrl+Delete` deletes the word run after it.
  With an active selection both delete the selection; each deletion takes
  one undo checkpoint.
- **Exact-column mouse caret, selection states, auto-scroll.**
  Editor chunk records in `ap+192` cover every rendered chunk (label id,
  buffer chunk range, caret display offset). `spa_editor_offset_at` maps a
  pointer position to a buffer offset: nearest chunk row with pointer Y
  clamped to the scroll clip, nearest 9.1 px glyph boundary after the
  7-glyph gutter, with adjustment for the inserted caret `|`. Pointer-down
  on an action-20 editor chunk uses `spa_editor_pointer_down_mod` with
  `ap+280` state: **1 = character drag**, **2 = word-granularity drag**,
  **3 = line-granularity drag**. Shift+click extends from the existing
  anchor to the clicked offset; a normal press starts state 1.
  `spa_editor_drag_move` uses `ed_set_caret_keep` (anchor preserved) for
  state 1, snaps to whole ASCII words (`alnum`, `_`, `-`) containing the
  pointer via `spa_editor_word_at` for state 2, and snaps to whole lines via
  `spa_editor_line_at` for state 3, keeping the original word or line bounds
  at `ap+308/+312` and selecting the union between anchor and pointer range
  in either direction. Button-up finishes any state and suppresses the
  legacy chunk-start click.
- **Multi-click counts.** The click sample (`ap+284` ms, f32 coords at
  `+296/+300`, `ap+304` click count) uses Nebula's `nrt_wl_btn_time` button
  timestamp: a second press within 420 ms and 6 px selects the word and
  enters state 2 (dragging then extends by words); a third press in the same
  window selects the whole line including its trailing newline via
  `spa_editor_select_line` and enters state 3 (dragging then extends or
  shrinks by whole lines). Shifts/misses reset the click sample.
- **Drag auto-scroll and minimal scroll.** While dragging (state 1, 2 or 3)
  with the pointer above/below the editor scroll clip,
  `spa_editor_autoscroll` scrolls one 26 px row (22 px + 4 px gap) per 40 ms,
  extends the selection to the edge visible row, and rebuilds. Caret-follow
  scroll preserves the current offset when the caret row is comfortably
  visible and otherwise moves just enough to keep a one-row margin, so
  autoscroll and wheel-scrolled views do not snap back. `spa_ui_drag` mirrors
  char drag for tests; UI/repo tests assert drag selection, Shift+click,
  double-click word selection, word-granularity drag, triple-click line
  selection, line-granularity drag/shrink/persistence, and long-file
  auto-scroll with scroll retention.
  `tools/check.sh --gpu` adds `drag.ppm` ->
  `docs/screenshots/drag-select.png` (23 frames).
- **System clipboard (Wayland + internal fallback).** `Ctrl+C` / `Ctrl+X`
  store the selection in the app-internal clipboard and also publish it to
  the desktop selection through Nebula's `nrt_wl_clip_copy`. Upstream Nebula
  binds `wl_data_device_manager` v1 for the seat, creates a
  `wl_data_source`, offers `text/plain;charset=utf-8`, `UTF8_STRING` and
  `text/plain`, and uses the latest input-event serial to call
  `set_selection`; its `send` callback streams the stored UTF-8 bytes to the
  receiving fd and closes it, while `cancelled` destroys a superseded source.
  `Ctrl+V` calls `nrt_wl_clip_paste_str` first when a live Wayland window has
  a text offer: it accepts/receives the offer into a pipe, roundtrips (which
  also serves a self-owned selection via `wl_data_source.send`), polls up to
  300 ms, caps text at 16 KiB, NUL-terminates and duplicates it for the
  editor before freeing. If there is no system text (or no window, as in
  headless tests) it falls back to the app-internal clipboard. Upstream
  `wl_surface.ast` gained clipboard callbacks/generation tracking and
  `nrt_wl_clip_copy` / `nrt_wl_clip_paste_str` / `nrt_wl_clip_has` helpers; the
  AsterismLang closed libc list now includes `pipe2`, `strdup` and `free`
  for that lane. Verified live with the real KDE Wayland compositor in both
  self-copy/paste and two-window cross-client copy/paste, including source
  cancellation when a second client replaces the selection.
- **Diagnostic squiggles + exact-column jumps.** Structural checker errors
  in document code pages and repository `.ast` editors draw a red
  three-segment zigzag under the offending glyph (clamped to the scroll clip,
  following wrapped lines, theme role 8, and the inserted caret glyph; up to
  16 marks share the overlay pool). Diagnostic rows `! LINE r:c - message`
  encode line and column and click-jump to the exact error column in edit
  mode. The repository code editor now runs the instant structural checker
  alongside compiler diagnostics, so broken brackets show red rows, line
  coloring and squiggles before any compiler invocation.
- **Keyboard:**
  - Characters, `Enter`, `Backspace`, `Delete`, `Tab` (inserts 2 spaces)
  - Arrows, `Home`/`End`, `PageUp`/`PageDown`; `Ctrl+Left/Right` word jumps;
    `Ctrl+Home/End` document jumps; `Shift` + motion/Ctrl+A selection;
    `Ctrl+Backspace` / `Ctrl+Delete` delete word runs
  - `Ctrl+Z` undo, `Ctrl+Y` / `Ctrl+Shift+Z` redo, `Ctrl+S` save,
    `Ctrl+A` select all; `Ctrl+C` / `Ctrl+X` / `Ctrl+V` system clipboard
    (Wayland text selection) with internal-clipboard fallback
  - `Ctrl+F` find in page; in the find bar: characters/Backspace edit the
    query, `Enter` next, `Shift+Enter` previous, `Escape` close
  - `Enter` auto-indents to the current line's leading spaces
  - Toolbar `Undo`, `Redo`, `Find` (editing), `Preview`/`Edit`, `Check`, `Run` (JIT preview)
    (code pages), `New Tab`, `Page` buttons
- **New Tab.** Sheet creates a child tab of the current tab as either a
  Markdown page or an Asterism code page; slugged id/file, max sibling order
  + 1, manifest saved, editor opened on the starter body.
- **Page Actions sheet.** Rename the current page (display title in manifest,
  file path unchanged), Move Up / Move Down among siblings, Delete Page with
  confirmation. Deleting reparents child tabs to the deleted page's parent
  and recomputes depths; deleting a document's only tab is refused.
- **Safe tab insertion.** Adding a tab to any earlier document shifts later
  tab ranges and parent indices coherently before saving manifests.

### Repository / code workspaces
- **Open a folder in place.** The hub sidebar adds **Open Repository** (modal
  6) where any local folder path can be opened as a code workspace without
  importing or copying files. An optional 4th `tools/run.sh` argument (or
  7th CLI argument to `build/sparta`) opens repository mode directly.
- **Folder browser.** Directories are listed **folders first**, then files,
  each alphabetically (hidden dot entries skipped unless Show Hidden is
  on; no entry cap).
  Folder rows are accent-colored with a `/` suffix; `Up` navigates to the
  parent, `Back to Hub` returns to the document hub. A growable pointer array (with parallel is-dir flags) tracks the current
  listing for click-to-open. The sidebar's **Show Hidden / Hide
  Hidden** button (action 55) toggles dot entries (such as `.sparta`) in both
  flat and tree listings; the preference persists while browsing and resets
  when opening another repository. `.` and `..` are always skipped.
- **File editing.** Clicking any text file opens it directly in the shared
  editor (Markdown or plain code) with undo/redo, selection overlays, and
  token spans (`.ast`/code) — there is no file-size cap. Edits autosave
  atomically to the original file. `Edit`/`Preview` toggles both ways;
  `Files` returns to the folder listing. Preview renders the first 16 KiB
  (display truncation only); invalid paths show a red error in the
  listing/modal.
- **New File / Rename / Delete.** The folder top bar has **New File** (sheet
  modal 7), and an open file has **Rename** (modal 8) and **Delete** (modal
  9) beside `Files`. New File validates the name (non-empty, ≤120 bytes, no
  leading dot, no `/`, `\` or NUL, no existing file), writes atomically and
  opens the result: `.md` gets `# <stem>` plus a blank line, `.ast` gets a
  minimal compilable `main`, and other names start empty. Rename is prefilled
  with the current basename, moves the file in the same folder with the
  native atomic `rename` builtin, keeps the editor buffer, updates the
  path/signature and rechecks `.ast`; the same name is a no-op. Delete
  confirms the basename, removes the file with native `unlink`, closes it
  and refreshes the listing. Validation or filesystem
  errors render in red inside the open sheet; Enter confirms New File/Rename.
- **Folder actions.** The folder top bar also has **New Folder** (sheet modal
  10: validates the name, creates the directory in the current folder and
  relists), plus **Rename Folder** (modal 11, prefilled with the current
  folder's basename, native `rename` in its parent, updates the current path
  and relists) and **Delete Folder** (modal 12, danger button) whenever the
  current folder is not the repository root. Delete only removes **empty**
  folders via native `rmdir`; non-empty folders keep the sheet open with
  `folder is not empty`. The repository root cannot be renamed or deleted and
  `Up` stops at the root. Enter confirms New Folder/Rename Folder; Delete
  Folder requires the explicit button; Cancel clears the sheet and repo
  message.
- **Repository compiler checks.** `.ast` files ≤16 KiB are compiled with
  `asterism-s2`: synchronously on open, when toggling to Preview, via a
  `Check` button, and debounced 650 ms after edits (including a background
  job). Meta shows `/ COMPILER OK`, `/ COMPILER ERRORS`,
  `/ CHECKER UNAVAILABLE`, `/ COMPILING...` or `/ CHECK PENDING`; preview
  renders up to six `!!` diagnostic rows. Other non-Markdown text files open
  as plain code with token spans but are not compiled as Asterism. Library
  `.ast` files without a `main` report the compiler's `LOWER_MAIN_MISSING`
  error as expected. `.ast` files larger than 16 KiB are not compiled
  automatically (compiler budget gate, not an editing cap); they remain
  fully editable.
- **Recursive tree and live filter.** The folder view adds a browse strip
  under the heading: a `FILTER` text input, an `All Files` / `Folder View`
  toggle (action 49), a `Clear` button when the query is non-empty (action
  50), and a status line (`FLAT FOLDER` / `RECURSIVE TREE` plus
  `/ FILTER: <query>`). Tree view recursively lists folders and files under
  the current folder with relative-path labels (folders keep accent color and
  `/` suffix; sorted folders-first with no entry cap;
  hidden dot entries skipped unless **Show Hidden** is on). Clicking a nested
  file opens it in place and
  `Files` returns to the same tree; clicking a folder enters it in flat folder
  view and clears the filter. Filtering is a live case-insensitive substring
  match over whatever is listed (flat names or relative tree paths), applies
  as you type with focus retained across rebuilds, and clears on entering a
  folder or walking `Up` to a parent. No matches shows `No matching entries`;
  an empty recursive scan shows `No files in this folder tree`.
- **Live watching.** A 300 ms repository watcher runs while browsing or
  viewing a file: folder content changes (add/remove/rename, including new
  folders) relist and re-sort folders-first; in **recursive tree view** a
  recursive signature (directory boundary markers, entry type
  markers, names and bytes; no entry cap) detects
  add/remove/rename changes inside nested subfolders and refreshes the tree
  automatically. External changes to an open file are adopted into the editor
  with caret preservation and rechecked (`.ast` only); deleting an open
  file closes back to the listing with a red message.
  Autosave updates the file signature so idle ticks skip re-reading and never
  clear a clean check. Previews refresh on external changes without
  running the compiler.
- **CosmOS portability boundary + Ring-3 headless core.** `tools/portability_check.py`
  (run by `tools/check.sh`) proves `src/core/*.ast` stays free of
  Accretion/Nebula/Wayland identifiers, confines `/bin/*` shell helpers and
  `/tmp` compiler scratch paths to named boundary functions, and guards
  `src/cosmos/*.ast` to pure ring-3 Exts (`sys_log`, `sys_log_str`,
  `sys_vm_reserve`, `sys_ipc_call`, `sys_shm_op`) with no host paths.
  `docs/COSMOS_PORTABILITY.md` maps every Linux seam to its CosmOS adapter
  and bring-up order. File write/rename/delete/rmdir paths call native
  builtins directly; the only remaining shell commands are `/bin/sh` for
  compiler checks and `/bin/sleep` in test waits.
- **CosmOS Ring-3 core ELF + RDFS v2 persistence (`tools/cosmos_check.sh`).**
  `src/cosmos/runtime.ast` supplies the `rt_*` runtime shim for AsterismLang
  `--emit-ring0-object`: 64 MiB demand-paged ring-3 heap via
  `sys_vm_reserve`, string/substring/compare helpers, and a bounded
  dynamic filesystem (growable entry/handle arrays and file buffers). Its
  complete live state is
  serialized as an SPFS v1 snapshot and written through the rdfs_srv 64 KiB
  SHM transfer window (`sys_ipc_call` + `sys_shm_op`) into **RDFS v2 Object
  3**, then committed with `TXG_COMMIT`; `fsync_path` is the durability
  point, so every `sp_write_file` commit is persisted. On startup the shim
  pings rdfs_srv, attaches SHM, reads Object 3 back, verifies the SPFS header
  and entries, and restores the filesystem before the gate runs. The zero
  blob Object 3 is seeded by `mkrdfs` as the second image file;
  `src/cosmos/runtime_asm.S` adds `rt_streq`. Upstream CosmOS
  `nvme_boot_exec.ast` (`e6797ec`) fixes K94's wait loop to block on the
  child instead of treating `WAIT_NOHANG == 0` as exit and shutting down
  rdfs_srv early. `src/cosmos/sparta_core_r3.ast` imports the four real core
  modules and runs editor, structural checker/log parser, store
  create/nested-tab/save/reload, search ranking and rename/delete/reparent
  checks entirely in Ring-3; the tool compiles one ring0 object, links with
  CosmOS `user/crt0_r3.S` + `user/user.ld` at `0x8000000000`, boots the `-nvbt`
  K94 gate under QEMU **twice on the same NVMe image**: boot 1 creates and
  saves the workspace (`[SPARTA-R3] new_ok=1`), boot 2 reloads it from RDFS
  (`[SPARTA-R3] reload_ok=1`), both logging `[SPARTA-R3] core_ok=1`.
  Remaining CosmOS adapters: compiler job service process, Accretion-B
  presentation/input, and theme assets (the in-process check-job contract
  landed in 4w).
- **Still ahead:** no multi-select in the repository browser (per-row
  Rename/Delete buttons landed in 4v), the repo root is protected,
  binary-looking files within size limits are
  shown as text, external file detection keys on size + 1 s mtime before
  comparing content, and Back to Hub does not restore the previous
  repository view.

### Asterism mode
- **Fast structural checker** (`src/core/asterism_check.ast`) runs on every
  Asterism page rebuild: bracket stack, `;` line comments, line/column
  diagnostics for unmatched closing and unclosed opening brackets. Page meta
  shows `SYNTAX OK` / `N ISSUES` while editing; diagnostics render as
  `! LINE r:c - message` and clicking jumps to that exact line/column in edit
  mode. The same instant rows, line coloring and red squiggles apply while
  editing repository `.ast` files (ahead of/alongside compiler diagnostics).
- **Debounced background compiler checks:** `Check`, toggling Edit → Preview
  on a code page, or opening a code tab runs `deps/asterism/bin/asterism-s2`
  immediately. Editing a code page invalidates the result, marks the meta as
  `CHECK PENDING`, and schedules a check 650 ms after typing pauses. The check
  runs detached (`sh -c '(...) &'` + `.done` marker polled from the frame
  tick), so typing is never blocked; `COMPILING...` is shown while it runs.
  Any edit or tab switch bumps a generation counter and stale results are
  discarded. Temp files are removed through native `unlink`.
- **Multi-diagnostic parsing:** `ast_parse_diags` parses all
  `[ERR:<code>] ... [FAIL:<detail>]` stderr groups, collapses repeated
  diagnostics, ignores the final `CHECK_FAILED` wrapper unless it is the only
  error, and returns up to six `CODE: detail` lines (100 chars each). The page
  shows up to six `!! CODE: detail` rows.
- **Semantic status color:** page meta and diagnostics use real glyph color:
  `COMPILER OK` green, `COMPILER ERRORS`/save failure red, structural issues
  and pending/compiling amber, unavailable checker amber; compiler error
  rows are red and structural rows amber. In the source editor, comments,
  brackets, `[Ch:]`/`{{S:}}` payloads, and declaration heads use token spans;
  structural diagnostic lines turn red and carry a red squiggle under the
  offending glyph until fixed.
- Still planned: MSDF typography for code and input methods (IME via
  `text-input`); rich clipboard formats and drag-and-drop remain out of
  scope.

### Core store & UI foundation
- Schema-aware bounded manifest parser, path traversal/extension rejection,
  duplicate/missing-parent/cycle diagnostics, rollback of failed loads,
  create/save/reload round-trip.
- Theme-driven glass UI in dark and light modes with ambient 2DGS glows,
  accent actions, hover/press/focus states, and an upstream Accretion font
  extension (lowercase + ASCII punctuation, commit `d1bf8c0`; per-node glyph
  colors and a 1024-glyph placement buffer, commit `072ad8c`). Text color is
  stored per node by Accretion and flows through glyph lanes into the
  compositor; Sparta assigns semantic roles (primary, secondary, muted,
  accent, accent-2, success, warning, danger, on-accent, code) from theme
  tokens, with an automatic primary-ink pass for uncolored labels. This
  lifted the old 512-glyph cap that clipped the third search hit's Open
  label.
- **Selection overlay:** editor labels feed a compact record table; after
  layout, translucent highlight rectangles are placed over selected glyph
  runs (clamped to the scroll clip, before glyph rendering) and reused across
  scroll layout solves. Clicking a highlight maps back to the chunk caret.
- Nebula Wayland key events now carry modifier snapshots (Nebula commit
  `d239c05`) so Ctrl/Shift shortcuts work natively.
- Tab management core now covers rename, sibling reorder, and delete with
  child reparenting/depth recomputation.

## Documentation

- [`SPARTA_SPEC.md`](SPARTA_SPEC.md) — vision, superdirectory rules, data
  model, editor engine, search, architecture, Asterism/AI plans, milestones,
  known limitations.
- [`docs/DESIGN_FOUNDATION.md`](docs/DESIGN_FOUNDATION.md) — color, type,
  spacing, radius, elevation, motion, component state matrix, SDF icon plan,
  accessibility, slice-2/3 polish audit.

## Layout

```
src/app.ast                  native UI, event loop, key mapping, CLI, UI test
src/core/store.ast           filesystem-native store + manifest parser + save
src/core/search.ast          ranked search + snippets
src/core/editor.ast          multiline buffer, caret/selection, undo/redo, I/O
src/core/asterism_check.ast  structural checker + asterism-s2 log parser
tests/test_core.ast          store, search, malformed manifests, round-trip
tests/test_editor.ast        buffer, motion, insert/delete, undo/redo, auto-indent, files
tests/test_store_tabs.ast    tab insertion shift, rename, reorder, delete/reparent, adopt
tests/test_asterism.ast      structural diagnostics + compiler log parsing
tests/fixtures/              malformed manifests for diagnostics tests
workspace/                   demo workspace (3 documents, 11 tabs)
docs/                        design foundation + screenshots
tools/                       build / check / run scripts
deps/                        tracked symlinks to sibling repos
```

## Roadmap

1. **Slice 1 (done):** spec, skeleton, headless store/search, native
   hub/document navigation slice.
2. **Slice 2 (done):** editable multiline engine, autosave, undo/redo,
   Markdown source+preview, New Tab / New Document flows, structural
   Asterism diagnostics.
3. **Slice 3 (done):** real `asterism-s2` compiler checks, internal
   clipboard/auto-indent, rename/reorder/delete page actions with depth-safe
   reparenting.
3b. **Slice 3b (done):** debounced non-blocking idle compiler checks with
   generation-based stale-result discard, multi-diagnostic parsing/display,
   visible selection highlight overlay, responsive document wrap widths.
3c. **Slice 3c (done):** per-node colored glyphs (Accretion upstream),
   1024-glyph budget, semantic text roles, live dark/light theme switch with
   palette-aware surfaces, colored diagnostics/status, and responsive hub
   card reflow.
3d. **Slice 3d (done):** Accretion colored text spans (up to 32 per label),
   token-level Asterism/Markdown source highlighting, structural error-line
   coloring, scrollable hub library, external file-change detection/reload
   with caret preservation, store in-memory body adoption.
3e. **Slice 3e (done):** atomic sibling-temp + rename writes (verified no
   `.tmp` left), workspace listing/manifest watcher that reloads the library
   at the hub.
4. **Slice 4 (done):** repository/code workspace mode: Open Repository
   modal + optional CLI/repo arg, folder browser, in-place
   editing/autosave/preview with token spans, size guards and error rows.
4b. **Slice 4b (done):** repository compiler checks (sync, Preview toggle,
   Check button, debounced background, diagnostic rows), folders-first
   ordering, live folder/file watching with caret-preserving adoption and
   read-only preview refresh, stop-flag directory scans.
4c. **Slice 4c (done):** in-app repository New File / Rename / Delete
   sheets with name validation and boilerplate bodies, `.ast`-only compiler
   gating, Repo test coverage and New File screenshot.
4d. **Slice 4d (done):** current-folder New Folder / Rename Folder / Delete
   Folder (empty-only) sheets, repository root protection, `Up` stops at the
   root, folder action GPU frame and repo test coverage.
4e. **Slice 4e (done):** repository recursive tree view + live
   case-insensitive filter with focus retention, Clear/toggle actions,
   tree/filter GPU frames and repo test coverage; CosmOS portability boundary
   audit + `tools/portability_check.py` + `docs/COSMOS_PORTABILITY.md`.
4f. **Slice 4f (done):** editor polish — find-in-page (Ctrl+F/Find bar,
   match count/index, highlight selection, Enter/Shift+Enter wrap, Escape
   close, focus retention) and Ctrl+Backspace/Ctrl+Delete word delete with
   new editor helpers/tests, find GPU frame and doc/repo UI coverage.
4g. **Slice 4g (done):** repository depth II — recursive tree watcher
   signature for live nested add/remove/refresh, sidebar Show/Hide Hidden
   toggle for dot entries in flat/tree listings, repo tests and refreshed
   screenshots (`deepwatch=1 hidden=1`).
4h. **Slice 4h (done):** durable native persistence — upstream AsterismLang
   `rename`/`rmdir`/`fsync_path` builtins + zero-flags `unlink` fix with
   rebuilt certified compiler (255 native tests), temp fsync + native rename
   + parent fsync in `sp_write_file`, native rename/unlink/rmdir for repo file
   and folder actions and compiler cleanup, new core persistence tests and
   narrowed portability shell boundary.
4i. **Slice 4i (done):** editor diagnostics polish — red three-segment
   squiggle underlines for structural error glyphs in document and repository
   `.ast` editors, repository instant structural checker rows, exact-column
   diagnostic row jumps (`line<<16|col`), fixed caret-glyph insertion branch
   for selection/squiggle offsets, UI/repo assertions and squiggle GPU frame.
4j. **Slice 4j (done):** exact-column mouse caret + drag selection — all
   rendered chunks recorded for layout/hit-testing, pointer position mapped
   over rows/glyphs/caret/scroll-clip, live pointer down/move/up drag
   integration with click suppression, `spa_ui_drag` test helper and
   drag-selection UI test, drag GPU frame (`drag-select.png`), docs.
4k. **Slice 4k (done):** editor mouse polish II — double-click word
   selection via Nebula button timestamps (420 ms / 6 px), drag auto-scroll
   at 26 px per 40 ms while pointer is outside the scroll clip, minimal
   caret-follow scroll preserving the viewport, `spa_editor_pointer_down` /
   `spa_editor_autoscroll` / `spa_editor_select_word`, UI and repo tests
   (`dblclick=1 autoscroll=1`).
4l. **Slice 4l (done):** selection model polish — Shift+click range extend,
   double-click word select + word-granularity drag over whole ASCII words,
   triple-click line selection (trailing newline included), click-count
   state, autoscroll for word drag, UI tests (`shift=1 dblclick=1 wordrag=1
   triple=1`).
4m. **Slice 4m (done):** desktop system clipboard + line-granularity drag —
   upstream Nebula `wl_data_device_manager` v1 text selection
   (`nrt_wl_clip_copy` / `nrt_wl_clip_paste_str`, source send/cancel, offer
   mime masks, input serial, 16 KiB cap) integrated into `spa_clip_copy/cut/
   paste` with internal fallback; triple-click state 3 drag extends/shrinks
   whole lines and participates in auto-scroll; UI tests (`linedrag=1`) and
   live self/cross-client clipboard verification.
4n. **Slice 4n (done):** CosmOS Ring-3 headless core bring-up — `deps/cosmos`
   sibling link, `src/cosmos/runtime.ast` ring-3 runtime + bounded in-RAM FS
   shim, `runtime_asm.S`, `sparta_core_r3.ast` core gate over editor/store/
   search/checker, `tools/cosmos_check.sh` (one-object
   `--emit-ring0-object` → CosmOS `user.ld` ELF → `mkrdfs` NVMe image → K94
   `-nvbt` QEMU boot), portability Ext/path audit, `tools/check.sh --cosmos`.
4o. **Slice 4o (done):** CosmOS Ring-3 RDFS v2 persistence + K94 boot fix —
   SPFS v1 snapshot serialization over the rdfs_srv 64 KiB SHM window into
   RDFS Object 3 with TXG_COMMIT on `fsync_path`; startup ping/attach/read/
   restore; upstream CosmOS `e6797ec` blocks in `nvme_boot_exec` before
   shutting down rdfs_srv; `sparta_core_r3.ast` two-phase gate (phase A
   `new_ok=1`, phase B `reload_ok=1` after fresh QEMU reboot on the same NVMe
   image); `tools/cosmos_check.sh` boots the image twice; audit adds
   `sys_ipc_call`/`sys_shm_op`.
4p. **Slice 4p (done):** remove artificial caps — dynamic `ptr_alloc` store
   arrays (doubling growth for documents/tabs/search hits), growable editor
   buffer and undo/redo snapshot stacks with divide-and-conquer range text,
   streaming manifest save (no more O(manifest^2) arena concatenation),
   dynamic repository entry array (flat/tree listings, buffer-direct watcher
   equality and autosave), and len-driven loop bounds throughout; proven by
   `tests/test_nocaps.ast` (320 docs, 600-deep tab chain, 400 search hits,
   160 KiB page edited/saved/reloaded) and a repository scale section
   (flat >48 and tree >120 entries). Also landed since 4o: JIT console/GUI
   preview of `.ast` pages/files (actions 56/57, fork-isolated) and
   Photon-default `tools/cosmos_check.sh`. Upstream CosmOS crt0 now
   sign-extends `rt_ptr_load32` like the native Asterism runtime (the
   manual-array store exposed the zero-extension mismatch).
4q. **Slice 4q (done):** render virtualization — hub card grid, document
   sidebar tree, and breadcrumbs render only a window around the stored
   scroll/current position (spacer panels keep total scroll height exact;
   live wheel rebuilds the window and restores the offset), so 320-doc /
   600-tab workspaces stay bounded in retained nodes; proven by UI-test
   section 17 and nocaps shots. Repo sidebar text/indentation depth capped.
4r. **Slice 4r (done):** editor render virtualization — the edit view
   renders only a caret-centered window of chunk rows (≤160) with spacer
   panels preserving absolute scroll positions, so huge pages stay
   bounded in labels/selection records; proven by UI-test section 18
   (400-line page) and the 160 KiB single-line nocaps shot.
4s. **Slice 4s (done):** CosmOS dynamic FS — the Ring-3 runtime filesystem
   uses doubling `ptr_alloc` entry/handle arrays and growable file buffers
   (no 128-entry / 32-handle / 64 KiB caps; SPFS snapshot budget is now the
   16 MiB arena cap, format unchanged at v1); the two-boot gate proves
   200 created files and a 160 KiB file survive a reboot.
4t. **Slice 4t (done):** repository listing virtualization — flat/tree
   entry rows render as a scroll window (extracted `spa_repo_listing`,
   spacers preserve scroll height; live wheel rebuilds/restores), so
   190+ entry folders stay bounded; proven in repo-UI sec12.
4u. **Slice 4u (done):** repository depth — Delete Folder now removes
   non-empty subtrees recursively (`spa_rm_r`: symlinks unlinked, never
   followed; cursor-safe dirent walk), with updated confirmation copy and
   sec9 coverage (nested files + symlink target preservation).
4v. **Slice 4v (done):** repository row-level actions — every listing row
   carries Rename/Delete buttons (actions 60/61) that open the existing
   sheets against that row (`rowtgt` context generalized through the
   rename/delete handlers); proven in repo-UI sec13.
4w. **Slice 4w (done):** CosmOS compiler check-job contract —
   `rt_job_check`/`rt_job_log` in the Ring-3 runtime run the native
   structural checker in-process and return an asterism-s2-shaped
   diagnostic log + status (1 ok / 2 errors / 3 unavailable) parseable by
   `ast_parse_diags`; gate proves ok/broken/missing jobs in both boots.
4x. **Slice 4x (done):** Accretion stub for Ring-3 (`src/cosmos/acc_stub.ast`)
   — node storage mirroring real Accretion field offsets, layout solver
   (fixed/fill/percent/auto, scroll clipping), hit-testing, focus and
   text-input handling; gate smoke proves layout/click/scroll/focus/
   typing in both boots. Paint-only setters are no-ops (no renderer yet).
4y. **Slice 4y (done):** real app logic on the Ring-3 stub —
   `src/app_core.ast` split out of the Linux wrapper (`src/app.ast` keeps
   renderer/theme/Wayland/main + JIT preview), `src/cosmos/nrt_stub.ast`
   (40 `nrt_*` + 5 `theme_*` inert surface, real `nrt_zero`/`nrt_parse_int`),
   Ring-3 `rt_*` process/argv/clock/stat intrinsics, and an f32-store
   contract fix (`f32_bits` takes the f64 payload; Ring-3 `rt_f32_bits`
   gained `cvtsd2ss`); proven host-side by `tests/test_appstub.ast`
   (hub → doc → edit → type → back through the app's own handlers). The
   in-guest app smoke awaits an upstream ring0 string-init fix (fault
   before `r3_main` at app scale).
4z. **Slice 4z (done):** check-job service process over IPC — the
   CosmOS gate spawns `sparta_check_svc_r3` (RDFS Object 4) with
   endpoint+SHM caps, runs ok/broken/missing jobs through it
   (`jobvia=1`, gate 5e/6e both boots), shuts it down cleanly, and
   falls back to the in-process checker on transport failure; plus
   `LOOP_VAR_ASSIGN` renames for the stricter checker (Sparta core
   `d`→`di`/`dv`; upstream CosmOS `9183aa0`).
5a. **Slice 5a (done):** real app logic in-guest — the CosmOS gate
   now imports `app_core` + `nrt_stub` and drives hub → doc → edit →
   type → back on the stub in both boots (gate 5f/6f), after a
   gate-only stack diet (dispatcher + phase helpers; the 32 KiB
   Ring-3 stack overflowed in layout recursion at a 17 KiB
   `r3_main` frame).
5b. **Slice 5b (done):** real theme assets in-guest — Accretion split
   the pure parser into `theme_core.ast` (`760bc4a`, shots identical);
   the gate links it with real `mem.ast`, streams
   `dark.m10theme`/`light.m10theme` from RDFS Objects 5/6 into the RAM
   FS, runs the app smoke on the real dark theme, and asserts exact
   token bits/modes for both themes in both boots (5g/6g). Further
   Ring-3 stack diet: sequential phase/app helpers + stub
   `acc_place_abs` extraction (solve_node frame 0x4b0→0x2d0).
5c. **Slice 5c (done):** presentation over gpu_srv in-guest — kernel
   nvbt grants the GPU device cap through boot-exec (upstream
   CosmOS `073da0a`); the gate spawns `gpu_srv` (Object 7), renders
   the stub scene into its 64x64 ARGB swapchain, and presents with
   fence verification on VirtIO-GPU (Photon `--vgpu`) in both boots.
5d. **Slice 5d (done):** guest input pump — `guest_input.ast` drains
   the kernel queue (set-1 make/break + extended arrows -> evdev
   codes/mods -> `spa_process_key`; PS/2 mouse packets -> pointer
   move/down/up mirror of the live loop); gate 5i/6i injects
   `x`/shift+`z` (editor grows, `Z` shifted) and a dx=10 mouse
   packet (ctx pointer x f32 == 10.0) in both boots.
5e. **Slice 5e (done):** Nebula text-input v3 + Sparta IME wiring —
   hand-built zwp_text_input descriptors in Nebula (upstream
   `2c24a29`..`4da8121`, synced to Accretion's nested copy),
   `nrt_wl_ime_*` API (focus/surrounding/commit/preedit/delete),
   and `spa_ime_sync` in the live loop (editor commits applied,
   preedit shown in the meta line). Live-verified against KWin
   (bind/enable/surrounding survive); inbound commit/preedit
   events await a locally installed IME engine.
5f. **Slice 5f (done):** MSDF typography in the label path (opt-in) —
   Accretion `67b77ea` adds the MSDF glyph branch to
   `accretion_ui.nsl`, region upload/bind in `renderer_nebula`,
   and pack-metric shaping in `text.ast`; Sparta enables it via
   shot mode 17 (see `docs/screenshots/msdf-hub.png`) or a live
   pack-path arg. Default HUD rendering is bit-identical.
5g. **Slice 5g (done):** AI panel — GUI-only provider/model/
   base/key config in `<ws>/.sparta/ai.json`, detached-curl
   streaming transport, OpenAI/Anthropic/Ollama adapters with
   reasoning-effort mapping (`low`..`max`), attach-current-tab
   context, stop/apply. Proven end-to-end against a local mock
   provider (`tests/mock_ai_server.py`, UI-test section 19);
   in-guest transport reports unavailable until the CosmOS
   HTTP/TLS backend lands.
5h. **Slice 5h (done):** guest AI transport — the ring-3 gate
   spawns CosmOS `net_stack_srv` (RDFS Object 8) and the guest
   app runs a synchronous HTTP/1.1 POST over its IPC socket
   API (DHCP/ARP/DNS/TCP in-service), tokenizing the reply
   with the shared adapters; proven against the host mock via
   Photon SLIRP (10.0.2.2 -> 127.0.0.1) in both boots. HTTPS
   via the tls13 client remains debt. Upstream fixes rode
   along: nvbt NIC init, net service loop repairs, and
   DROPPED_STATEMENT sites across CosmOS kernel/micro10 and
   Photon.
5i. **Slice 5i (done):** MSDF font packs for the office faces
   (Abhaya Libre 400/500/700/800, Alegreya SC 400/500/700,
   Aref Ruqaa Ink 400/700 + Ruqaa Bold, Asul Bold) baked into
   `fonts/`; shot modes 21-31 preview each on the hub. Docs
   housekeeping: SPEC section 11 records the dual-format
   (office WYSIWYG + code) workspace, agent-presence, and
   online-backup roadmap.
5j. **Slice 5j (done):** MSDF is now the default typography
   on Linux (Abhaya Libre Medium pack auto-loaded; HUD
   remains the fallback and the guest rendering). Editor
   metrics migrated to measured pack advances (columns,
   mouse caret mapping, selection/diag overlays, IME rect);
   screenshots refreshed.
5k. **Slice 5k (done):** agent presence — per-instance
   heartbeat records in `<ws>/.sparta/presence/` (id, kind,
   doc/tab, path, activity, ts; 30 s staleness), written by
   the workspace tick and cleared on exit; the document meta
   line shows `/AGENTS: N` for other instances on the same
   tab so agents and the user can avoid colliding.
5l. **Slice 5l (done):** office documents stage 1 — kind-3
   `.rich` tabs (line-format directives + bold/italic/
   underline runs) with a measured rendered view (headings,
   alignment, per-doc font), source editing in the existing
   editor, Office Page creation in the New Tab sheet. Inline
   WYSIWYG editing and per-run fonts are next stages.
5m. **Slice 5m (done):** WYSIWYG stage 2 for office pages —
   click-to-select blocks, formatting toolbar (bold/italic/
   underline toggles, align/head/font cycles, size steps,
   block text edit modal preserving run flags), underline
   overlay rendering, `size=N` directive; rendered-view
   layout fixes (row heights, natural segment widths,
   parse leading-space, serializer). Inline caret editing
   and per-run fonts are next stages.
5n. **Slice 5n (done):** multi-font MSDF — Accretion combined
   packs (merged meta/atlas, per-node font slots) render
   rich bold runs and headings from the real bold pack;
   family switches re-upload GPU font regions. Italic
   packs once italic TTFs are baked.
5o. **Slice 5o (done):** italic slots — Alegreya SC
   MediumItalic/BoldItalic packs baked; rich italic and
   bold-italic runs render from real italic faces via
   4-pack combined loads (Abhaya/Aref have no italics
   upstream and stay regular).
5p. **Slice 5p (done):** slot-aware rich measuring —
   wrap/line widths use the shaped slot's advances
   (spa_text_w_slot), removing bold/italic layout drift.
5q. **Slice 5q (done):** rich inline caret stage 1 —
   click-to-place caret in the rendered view, typing/
   backspace/delete/arrows/Home/End/Enter block-split,
   caret overlay, IME commit/delete routing. No undo or
   drag-selection in caret mode yet.
5r. **Slice 5r (done):** rich caret stage 2 — anchor
   selection (drag, shift+arrows/click), replace-on-type,
   Ctrl+A, word jumps, undo/redo snapshot stacks. Selection
   rects are per-word; no caret blink or Up/Down yet.
5s. **Slice 5s (done):** guest HTTPS — TLS 1.3 transport
   for the CosmOS AI panel (upstream micro10 TLS cores,
   dynamic SNI/port, app records over net_stack_srv).
   No certificate verification yet (documented debt).
5t. **Slice 5t (done):** rich caret polish — 530 ms blink
   with live rebuild, Up/Down row movement, continuous
   (gap-filled, char-clamped) selection rects.
5u. **Slice 5u (done):** synthetic oblique packs — Abhaya,
   Aref Ruqaa, and Asul italic/bold-italic slots baked by
   shearing outlines 12 degrees; every family now fills
   all four rich font slots.
5v. **Slice 5v (done):** workspace side toggle — sidebar
   "Side: All/Office/Code" button filters the document
   tree and tab strip (office = md/rich, code = .ast).
5w. **Slice 5w (done):** guest HTTPS server authentication —
   EC P-256 leaf parsing (SPKI + SAN host/IP) and ECDSA
   CertificateVerify verification in `guest_tls_verify.ast`;
   host vectors in `tests/test_tls_verify.ast`, EC gate cert.
5x. **Slice 5x (done):** hub cards honor the side toggle —
   docs with no tab on the current side are filtered from
   the hub grid (row math over the filtered count).
6a. **Slice 6a (done):** online backup — Backup panel (modal
   13) configures a git remote/branch in
   `<ws>/.sparta/backup.json`; Back up now (plus daily auto)
   commits the workspace and pushes `HEAD:<branch>` via a
   detached git job. Secrets (ai.json, backup.json) git-ignored.
6b. **Slice 6b (done):** backup restore UI — two-phase
   Restore in the Backup panel: fetch + analyze (behind /
   ahead / dirty), confirm stashes current work and resets
   to the remote branch; watcher reloads the workspace.
6c. **Slice 6c (done):** stash list / pop / drop in the
   Backup panel (kinds 3/4/5 jobs); pop/drop auto-refresh
   the list, conflicts keep the stash and report failure.
7a. **Slice 7a (done):** Latin-1 charset — Accretion meta
   stride 128→256 (shader mask 1023, atlas region 512K),
   generator charset cp 32–255; all Sparta packs rebuilt
   (191 glyphs). Single-byte text orientation unchanged.
7b. **Slice 7b (done):** UTF-8 decoding in placement and
   measuring (Accretion + Sparta) with Latin-1 fallback;
   test harnesses split into `src/app_test.ast` so the
   guest binary stays lean.
5. **AI (shipped as slice 5g):** after the app is largely complete —
   GUI-only provider/model config, per-model adapters, reasoning effort
   levels (`low`…`max`), streaming, Linux/CosmOS transport boundary.

## Dependencies / superdirectory

- `../AsterismLang` — language, native compiler `bin/asterism-s2`.
- `../Accretion` — retained SDF UI framework, input, layout, theme, font.
- `../Nebula (Graphics API)` — Vulkan runtime, Wayland surface, shaders.
- `../CosmOS` — native Ring-3 kernel/user linker, `mkrdfs`, rdfs_srv, and the
  K94 `-nvbt` QEMU boot gate used by `tools/cosmos_check.sh` (upstream fix
  `e6797ec`: block on child before shutting down rdfs_srv).

Sparta consumes these through `deps/` symlinks. Upstream work made so far:
- Accretion HUD font bakes lowercase and ASCII punctuation (`d1bf8c0`).
- Accretion nodes carry per-node glyph color (`acc_set_text_color` /
  `acc_text_color_explicit`), the glyph placement buffer is 1024 entries,
  and nodes support up to 32 colored text spans (`acc_text_clear_spans` /
  `acc_text_add_span`) (`072ad8c`, `87995b4`).
- Nebula Wayland key events snapshot held modifiers (`d239c05`); the same
  patch is present in Accretion's nested `deps/nebula` checkout used by
  Accretion's include graph.
- Nebula exposes the Wayland button timestamp (`805438c`, `nrt_wl_btn_time`)
  and system clipboard selection (`74d0ffd`, `wl_data_device_manager` v1,
  `nrt_wl_clip_copy` / `nrt_wl_clip_paste_str` / `nrt_wl_clip_has` /
  `nrt_wl_str_free`); the same copies live in Accretion's nested
  `deps/nebula` checkout.
- AsterismLang adds `pipe2`, `strdup` and `free` to the closed libc list for
  the native clipboard receive/copy lane (`d484204`, certified seed).

## Licensing

No license file yet; repositories are private. Licensing is intentionally
undecided for now.
