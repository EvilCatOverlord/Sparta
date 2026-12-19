# Sparta

A **local-first alternative to Google Docs** built around **unlimited nesting
of subtabs**: every tab can hold its own subtabs, so a workspace has unbounded
breadth and depth. Sparta also merges the earlier plan for a text editor for
Asterism — written in Asterism — into that same subtab system, and explores
managing code databases and repositories the same way.

> **Status:** new project, begun 2026-12-19. This repository is a baseline only
> — no code or design docs yet. Everything under *Vision* is intent; the
> stack and architecture are not settled.

## Vision

- **Local-first documents.** Documents and workspaces live on disk first; no
  cloud account is required to read, organize, or edit them.
- **Subtabs all the way down.** A level can have as many sibling tabs as you
  need, and any tab can open nested subtabs of its own. Organization is a tree
  you can keep expanding in both directions.
- **The Asterism editor, folded in.** The planned text editor for Asterism
  (implemented in Asterism) is not a separate application — it is what lives
  inside the subtab system.
- **Code and repository workspaces (exploratory).** The same hierarchy may be
  a neat way to manage code databases and repositories, not just prose.

## Open questions for the first design pass

- Storage format: what is a tab on disk, how does nesting map to files, and
  what survives renames or moves?
- Editor scope: plain text first, or Asterism-aware editing from day one?
- Presentation: which UI/compositor layer hosts the workspace?
- Whether the code/repository angle is core from the start or a later mode.
- Licensing: no `LICENSE` file yet — none of the sibling repositories carry
  one either.

## Tentative stack

- **Language:** Asterism (`asterism-s2` from `../AsterismLang`). The editor is
  meant to be written in the language it edits.
- **UI / runtime:** undecided. The natural candidates in this workspace are
  Accretion (UI framework) and Nebula (Vulkan runtime / shader toolchain),
  likely pulled in as local sibling checkouts under `deps/` the way Quasar
  Engine does it.

## Repository layout

Only `README.md` and `.gitignore` exist so far. The source layout will land
with the first design pass.

## Getting started

Nothing to build yet.

## Related projects

- `../AsterismLang` — the language and its self-hosted compiler.
- `../Accretion` — hybrid SDF UI framework.
- `../Nebula (Graphics API)` — native graphics API, shader compiler, MSDF fonts.
