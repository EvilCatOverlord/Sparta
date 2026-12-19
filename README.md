# Sparta

**Local-first documents with unlimited nested subtabs**, built natively in
Asterism with Accretion + Nebula on Linux Wayland. The planned Asterism code
editor and AI panel live inside the same tab tree; there is no cloud
account requirement and files stay on disk as plain Markdown, Asterism, and
a small `manifest.json`.

> **Status:** slice 1 is implemented and runnable (2026-12-19). The hub,
> ranked local search, document workspace, breadcrumb/level tab navigation,
> nested tree, Markdown preview and Asterism code preview all work in a
> native Accretion/Vulkan window. Editing, live compiler diagnostics, AI,
> and MSDF typography are the next slices. The app currently labels
> documents `READ-ONLY PREVIEW`.

## Screens

Offscreen 1280×800 frames from this slice:

| Hub | Live ranked search |
|---|---|
| ![Sparta hub](docs/screenshots/hub.png) | ![Sparta search](docs/screenshots/search.png) |

| Nested document workspace | Asterism code page |
|---|---|
| ![Document workspace](docs/screenshots/document.png) | ![Asterism code preview](docs/screenshots/asterism.png) |

## Quick start

Dependencies are tracked sibling symlinks in `deps/` (AsterismLang,
Accretion, Nebula). No vendored source, no C glue, no network at runtime.

```bash
tools/build.sh          # compile build/sparta + build/test_core
tools/check.sh          # headless core + app probe + scripted UI test
tools/check.sh --gpu    # also render 4 offscreen Vulkan snapshots
tools/run.sh            # launch the live Wayland window (Esc closes)
tools/run.sh 3          # render three frames and exit (smoke run)
```

Tested against the live Wayland + Vulkan 1.3 environment in the workspace.
The offscreen `--shot` mode writes PPM frames for deterministic visual QA.

## What works in slice 1

- **Filesystem-native documents.** Each document folder has
  `.sparta/manifest.json` and one plain file per tab (`.md` or `.ast`).
  A tab can own child tabs to any depth; nesting lives in the manifest,
  never in directory structure.
- **Hub.** Cards for the shipped workspace with document titles,
  descriptions, tab/Asterism counts, and open actions.
- **Live ranked search.** Typing filters pages case-insensitively across
  titles, document titles, and bodies. Title matches always rank above
  body-only matches; results carry plain snippets. `Enter` opens the first
  hit, `Backspace` edits, `Tab` moves focus, `Esc` exits.
- **Document workspace.** Breadcrumb trail, level-scoped tab strip, full
  nested tree in the sidebar, page metadata, scrollable preview.
- **Rendered Markdown preview** (headings, paragraphs, list lines, blank
  rhythm) and a distinct **Asterism code preview** (real ASCII glyphs for
  brackets/punctuation, monospace rhythm).
- **Safe core.** Schema-aware bounded manifest parser, path traversal and
  extension rejection, duplicate/parent/cycle diagnostics, rollback of
  failed loads, create/save/reload round-trip.
- **Theme-driven dark glass UI** with ambient 2DGS glows, accent actions,
  hover/press/focus states, and a font extension made upstream in Accretion
  (lowercase + ASCII punctuation, commit `d1bf8c0`).

## Documentation

- [`SPARTA_SPEC.md`](SPARTA_SPEC.md) — vision, superdirectory rules, data
  model, search ranking, architecture, AI/edit/Asterism plans, milestones,
  known limitations.
- [`docs/DESIGN_FOUNDATION.md`](docs/DESIGN_FOUNDATION.md) — color, type,
  spacing, radius, elevation, motion, component state matrix, SDF icon
  plan, accessibility and slice-1 polish audit.

## Layout

```
src/app.ast            native UI, event loop, key mapping, CLI, UI test
src/core/store.ast     filesystem-native store + manifest parser + save
src/core/search.ast    ranked search + snippets
tests/test_core.ast    headless acceptance checks
tests/fixtures/        malformed manifests for diagnostics tests
workspace/             demo workspace (3 documents, 11 tabs)
docs/                  design foundation
tools/                 build / check / run scripts
deps/                  tracked symlinks to sibling repos
```

## Storage example

```
workspace/welcome/
  .sparta/manifest.json
  start.md
  nested.md       (child of start)
  deep.md         (child of nested — level 3)
  shape.ast       (Asterism code tab)
  roadmap.md
```

Manifest v1: `{version, title, description, pages:[{id,title,file,parent,order}]}`.
See `SPARTA_SPEC.md` §3 for validation rules and error codes.

## Dependencies / superdirectory

- `../AsterismLang` — language, native compiler `bin/asterism-s2`.
- `../Accretion` — retained SDF UI framework, input, layout, theme, font.
- `../Nebula (Graphics API)` — Vulkan runtime, Wayland surface, shaders.

Sparta consumes these through `deps/` symlinks. Upstream work made for
Sparta so far: Accretion HUD font now bakes lowercase and ASCII punctuation
(`Accretion/src/text.ast`, commit `d1bf8c0`).

## Roadmap

1. **Slice 1 (done):** spec, skeleton, headless core, native hub/document
   navigation slice, tests, design foundation.
2. **Slice 2:** editable workspace — multiline text engine, Markdown
   editing/source toggle, file watching, atomic manifest writes,
   create/rename/move docs and tabs, responsive layout.
3. **Slice 3:** Asterism mode — tolerant incremental lexer/parser tree,
   live `asterism-s2` diagnostics, facets, brackets, editor tools.
4. **Slice 4:** AI panel — GUI-only provider/model configuration, per-model
   adapters, reasoning effort levels (`low`…`max`), streaming; transport
   abstraction with Linux native HTTP(S) and CosmOS TCP/TLS reuse.
5. **Slice 5:** repository/code workspaces and CosmOS portability pass.

## Licensing

No license file yet; repositories are private. Licensing is intentionally
undecided for now.
