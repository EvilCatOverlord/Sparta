# Sparta

**Local-first documents with unlimited nested subtabs**, built natively in
Asterism with Accretion + Nebula on Linux Wayland. Documents stay on disk as
plain Markdown / Asterism files plus a small `manifest.json`. The Asterism
editor lives inside the same tab tree; the AI panel is intentionally deferred
until the app itself is largely complete.

> **Status:** slice 2 is implemented and runnable (2026-12-19). The hub,
> ranked search, nested document workspace, **editable multiline pages with
> undo/redo + autosave**, Markdown/Asterism preview, New Tab and New Document
> flows, and live **structural Asterism diagnostics** all work in the native
> Accretion/Vulkan window.

## Screens

Offscreen 1280×800 frames from the current build:

| Hub | Live ranked search |
|---|---|
| ![Sparta hub](docs/screenshots/hub.png) | ![Sparta search](docs/screenshots/search.png) |

| Document workspace | Editable Markdown source |
|---|---|
| ![Document workspace](docs/screenshots/document.png) | ![Markdown editor](docs/screenshots/editor.png) |

| Asterism code page preview | Asterism edit mode + syntax check |
|---|---|
| ![Asterism preview](docs/screenshots/asterism.png) | ![Asterism edit](docs/screenshots/asterism-edit.png) |

New subpage sheet:

![New Tab modal](docs/screenshots/new-tab.png)

## Quick start

Dependencies are tracked sibling symlinks in `deps/` (AsterismLang,
Accretion, Nebula). No vendored source, no C glue, no network at runtime.

```bash
tools/build.sh          # compile build/sparta + 4 headless test binaries
tools/check.sh          # all core suites + app probe + scripted UI test
tools/check.sh --gpu    # also render 8 offscreen Vulkan frames
tools/run.sh            # launch the live Wayland window (Esc closes)
tools/run.sh 3          # render three frames and exit (smoke run)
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
  tab/Asterism counts, dynamic document/tab counts, and open actions.
- **New Document.** Creates a workspace folder + manifest + starter Markdown
  page from a title, then opens it in edit mode.
- **Live ranked search.** Typing filters pages case-insensitively across
  titles, document titles, and bodies. Title matches rank above body-only
  matches with snippets. `Enter` opens the first hit, `Backspace` edits,
  `Tab` moves focus, `Esc` exits.

### Editing
- **Multiline editor buffer** (`src/core/editor.ast`): 16 KiB cap, caret
  byte offset, selection anchor, 24-level snapshot undo/redo, line/word
  motion, insert/newline/backspace/delete, page up/down, file load/save.
- **Edit ↔ Preview** toolbar toggle on every page. Markdown pages edit source
  and preview rendered headings/paragraphs/lists; Asterism pages edit source
  and preview source.
- **Autosave on every edit** to the plain tab file and in-memory search
  index; status is shown in the page meta line and sidebar.
- **Line-numbered editor view** with active-line marker (`>`), visible caret
  (`|`), wrapped long lines, click-to-place-caret at chunk starts, and
  caret-following scroll.
- **Keyboard:**
  - Characters, `Enter`, `Backspace`, `Delete`, `Tab` (inserts 2 spaces)
  - Arrows, `Home`/`End`, `PageUp`/`PageDown`; `Ctrl+Left/Right` word jumps;
    `Ctrl+Home/End` document jumps; `Shift` + motion/Ctrl+A selection
  - `Ctrl+Z` undo, `Ctrl+Y` / `Ctrl+Shift+Z` redo, `Ctrl+S` save,
    `Ctrl+A` select all
  - Toolbar `Undo`, `Redo`, `Preview`/`Edit`, `New Tab` buttons
- **New Tab.** Sheet creates a child tab of the current tab as either a
  Markdown page or an Asterism code page; slugged id/file, max sibling order
  + 1, manifest saved, editor opened on the starter body.
- **Safe tab insertion.** Adding a tab to any earlier document shifts later
  tab ranges and parent indices coherently before saving manifests.

### Asterism mode (first diagnostic step)
- Tolerant structural checker (`src/core/asterism_check.ast`) runs on every
  Asterism page rebuild: bracket stack, `;` line comments, line/column
  diagnostics for unmatched closing and unclosed opening brackets.
- Page meta shows `SYNTAX OK` or `N ISSUES`; diagnostics render at the top of
  the page as `! LINE r:c - message`; clicking a diagnostic loads edit mode
  and places the caret at that line.
- This is intentionally fast and compiler-independent. Authoritative
  `asterism-s2` phase/type diagnostics and richer facet colorization remain
  the next Asterism work item.

### Core store & UI foundation
- Schema-aware bounded manifest parser, path traversal/extension rejection,
  duplicate/missing-parent/cycle diagnostics, rollback of failed loads,
  create/save/reload round-trip.
- Theme-driven dark glass UI with ambient 2DGS glows, accent actions,
  hover/press/focus states, and an upstream Accretion font extension
  (lowercase + ASCII punctuation, Accretion commit `d1bf8c0`).
- Nebula Wayland key events now carry modifier snapshots (Nebula commit
  `d239c05`) so Ctrl/Shift shortcuts work natively.

## Documentation

- [`SPARTA_SPEC.md`](SPARTA_SPEC.md) — vision, superdirectory rules, data
  model, editor engine, search, architecture, Asterism/AI plans, milestones,
  known limitations.
- [`docs/DESIGN_FOUNDATION.md`](docs/DESIGN_FOUNDATION.md) — color, type,
  spacing, radius, elevation, motion, component state matrix, SDF icon plan,
  accessibility, slice-2 polish audit.

## Layout

```
src/app.ast                  native UI, event loop, key mapping, CLI, UI test
src/core/store.ast           filesystem-native store + manifest parser + save
src/core/search.ast          ranked search + snippets
src/core/editor.ast          multiline buffer, caret/selection, undo/redo, I/O
src/core/asterism_check.ast  tolerant bracket/comment structural checker
tests/test_core.ast          store, search, malformed manifests, round-trip
tests/test_editor.ast        buffer, motion, insert/delete, undo/redo, files
tests/test_store_tabs.ast    multi-document tab insertion/shift regression
tests/test_asterism.ast      structural checker diagnostics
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
3. **Slice 3 (next):** Asterism mode depth — authoritative `asterism-s2`
   diagnostics on save/idle, tolerant incremental parse tree/facets,
   selection/cut/copy/paste, atomic writes + file watching, rename/move tabs,
   dynamic wrap widths and remainder-of-app polish.
4. **Slice 4:** repository/code workspaces, CosmOS portability pass.
5. **AI (deferred want, not a need):** after the app is largely complete —
   GUI-only provider/model config, per-model adapters, reasoning effort
   levels (`low`…`max`), streaming, Linux/CosmOS transport boundary.

## Dependencies / superdirectory

- `../AsterismLang` — language, native compiler `bin/asterism-s2`.
- `../Accretion` — retained SDF UI framework, input, layout, theme, font.
- `../Nebula (Graphics API)` — Vulkan runtime, Wayland surface, shaders.

Sparta consumes these through `deps/` symlinks. Upstream work made so far:
- Accretion HUD font bakes lowercase and ASCII punctuation (`d1bf8c0`).
- Nebula Wayland key events snapshot held modifiers (`d239c05`); the same
  patch is present in Accretion's nested `deps/nebula` checkout used by
  Accretion's include graph.

## Licensing

No license file yet; repositories are private. Licensing is intentionally
undecided for now.
