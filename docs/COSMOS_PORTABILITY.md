# Sparta → CosmOS portability pass

Status: **slice 4e boundary audit (2026-12-19)**. Sparta still ships as a Linux
Wayland + Vulkan executable; this pass names and guards the OS boundaries so a
CosmOS Ring-3 target can replace them without forking the document/editor/UI
logic. `tools/portability_check.py` enforces the boundaries during
`tools/check.sh`.

## What is already portable

- **Language/runtime:** all application and core logic is plain Asterism
  compiled directly to native ELF by `deps/asterism/bin/asterism-s2`. There is
  no C glue, no POSIX/Pthreads, no libc, no dynamic library loading, and no
  network at runtime.
- **Document model:** a document is a folder with `.sparta/manifest.json` and
  one plain `.md`/`.ast` file per page; repository browsing reads and writes
  plain files in place. There is no database or hidden cache.
- **Core modules are presentation-free:** `src/core/store.ast`,
  `editor.ast`, `search.ast`, and `asterism_check.ast` import no Accretion,
  Nebula or Wayland code and never call `nrt_*`, `acc_*` or `theme_*`.
- **Rendering/UI state:** Accretion scene nodes, layout, hit-testing, theme
  roles, and glyph placement are retained in-process and rebuilt from plain
  state; the same `spa_build*` functions can target another Accretion backend.
- **Headless entry points:** `--probe`, `--ui-test`, `--ui-test-repo` and
  `--shot` already drive the app without an interactive compositor, which gives
  a deterministic CosmOS bring-up target once file/process builtins exist.
- **Text/formatting helpers:** path joining/trim/parenting, JSON reading,
  structural checking, Markdown/Asterism preview rendering, and the search
  ranking are pure Asterism string logic.

## Boundary 1 — presentation and input (`src/app.ast`)

| Linux dependency | Where | CosmOS replacement |
|---|---|---|
| Wayland client (`nrt_wl_*`: poll, size, pointer, buttons, scroll, keys, modifiers, destroy) | `spa_run_live`, `spa_cleanup`, `spa_shot`, `spa_process_key` key producers | CosmOS session/input service or Accretion-B window host; keep the same event struct that `spa_process_key`/`spa_handle_click` consume |
| Vulkan + Nebula window/GPU (`nrt_ctx_*`, `nrt_image_*`, `nrt_buf_*`, `nrt_cmd_*`, `nrt_wl_present_img`, `nrt_write_ppm_rgba8`) | `spa_run_live` frame loop, `spa_draw`, `spa_shot`, `spa_cleanup` | CosmOS Nebula/Accretion-B ring presentations; the app only requires "record scene → present" and an offscreen readback for tests |
| Accretion renderer imports | top of `src/app.ast`: `renderer_nebula.ast`, `theme.ast`, `wl_surface.ast` | Accretion-B compatible renderer/theme backend; `spa_theme_text`, role tables, and all `spa_build*` should stay unchanged |
| Linux evdev keycodes and US shift table (`spa_evdev_to_ascii`, `spa_ascii_shift`, raw key numbers in `spa_editor_key`/`spa_modal_key`/`spa_process_key`) | key handling in `src/app.ast` | feed translated ASCII + named actions (left/right/up/down/home/end/page/backspace/delete/enter/tab/escape, Ctrl/Shift bits) from the CosmOS input bridge, or keep evdev translation in a thin backend |
| Theme files from `deps/accretion/bin/themes/*.m10theme` loaded by `theme_load` | `spa_run_live`, `spa_shot`, UI tests, `spa_toggle_theme` | ship the two token files as RDFS assets or mapped ROM blobs and keep `theme_*` accessors behind the Accretion-B adapter |
| HUD bitmap font / glyph rasterization inside Accretion | Accretion renderer | Accretion-B font pack; no Sparta source owns glyph rasterization |

Wayland and Vulkan identifiers appear only in `src/app.ast` (checked: zero in
`src/core/*.ast`). `spa_run_live` is the only live frame loop; `spa_draw` is the
only GPU submission path.

## Boundary 2 — filesystem, directories, processes and time

`src/core/store.ast`, `editor.ast`, `asterism_check.ast` and `src/app.ast`
call these Asterism runtime builtins directly. The audit report
(`python3 tools/portability_check.py --report`) lists the exact call sites.

| Builtin / host path | Used for | CosmOS seam |
|---|---|---|
| `readfile`, `bopen`, `bwrite_buf`, `bclose`, `stat_mode`, `stat_size`, `stat_mtime` | manifests, page files, repo files, compiler logs, watch signatures | RDFS v2 file service via a `sp_*`/`spa_*` filesystem adapter; watch signatures need mtime/ns or change counters |
| `dirent` | workspace listing, repo folder/tree scan, folder watcher | RDFS directory enumeration returning names + type/stat in one call ideally (current scan calls `stat_mode` on joined children) |
| `mkdir` (493 mode) | new document/page/tab/repo folders, test fixtures | RDFS create-directory operation |
| `unlink` (only error cleanup in `sp_write_file`; tests create fixtures) | temp cleanup helper inside atomic writes | native RDFS remove; current Asterism `unlink` builtin has a stale-`rdx` flags bug on Linux and is avoided in app paths |
| `proc_spawn` + `wait_status` for `/bin/sh -c '... asterism-s2 ...'` | synchronous and debounced `.ast` checks | **CosmOS job/compiler service**: submit `(source bytes or RDFS path, mode)` and receive log/completion notification; keep `spa_compile_apply` log parsing unchanged |
| `proc_spawn` for `/bin/mv -f`, `/bin/rm -f`, `/bin/rmdir` | atomic file replacement (`sp_write_file`, `spa_mv`), file delete (`sp_rm_one`), empty folder delete (`spa_rmdir`) | native RDFS atomic **rename**, remove and directory-remove calls. These three helpers are the only places allowed to reference `/bin/mv`, `/bin/rm`, `/bin/rmdir` |
| `/bin/sleep` in `spa_ui_test`/`spa_repo_ui_test` | only test waits for background compile jobs | timer/wait syscall or test scheduler |
| `/tmp/sparta_cc_*` and `/tmp/sparta_cc_job_*` in `spa_compile_check`, `spa_compile_start_job`, `spa_compile_tick`, `spa_compile_cleanup` | compiler output, stderr, done marker | per-job buffers/handles in the CosmOS job service; no global `/tmp` |
| `clock_ns` | debounce/cooldown timers and watcher polling | CosmOS monotonic clock/timer capability; only comparisons/subtractions are used |
| `ptr_alloc`, `ptr_free` | editor buffers, scene/editor/ring-buffer allocations | CosmOS heap / EDMM-backed allocator; arena strings use the same runtime |
| `getpid` (via `spa_pid_tag`) | unique compiler log names | job-service handle/id instead |
| `argc`/`argv`/`put` | CLI entry, probe/test report output | Ring-3 entry shim and debug/log IPC; CLI parsing itself is plain Asterism |

### Shell/OS confinement enforced by the audit

`tools/portability_check.py` decodes `[Ch:...]` literals in generated sources
and fails if:

- a core module imports anything outside `store.ast`/`editor.ast`/
  `search.ast`/`asterism_check.ast`, or calls `nrt_*`/`acc_*`/`theme_*`;
- a `/bin/...` command is referenced outside the allowed boundary helpers
  (`spa_rm`, `spa_rm_one`, `spa_mv`, `spa_rmdir`, `spa_compile_check`,
  `spa_compile_start_job`, `sp_write_file`, and the two UI test sleep calls);
- a `/tmp/...` scratch path appears outside the compiler helper functions
  (`spa_compile_check`, `spa_compile_start_job`, `spa_compile_tick`,
  `spa_compile_cleanup`).

Current report (`python3 tools/portability_check.py --report`):

- core platform builtins: `readfile`, `bopen`, `bwrite_buf`, `bclose`,
  `stat_mode`, `stat_size`, `stat_mtime`, `dirent`, `mkdir`, `unlink`,
  `proc_spawn`, `wait_status`, `ptr_alloc`, `ptr_free` (no `clock_ns`, no
  `nrt_*`/`acc_*`/`theme_*`, no shell);
- shell helpers: `spa_rm`/`spa_rm_one` (`/bin/rm`), `spa_mv` (`/bin/mv`),
  `spa_rmdir` (`/bin/rmdir`), `sp_write_file` (`/bin/mv`),
  `spa_compile_check`/`spa_compile_start_job` (`/bin/sh` +
  `deps/asterism/bin/asterism-s2`), test sleeps (`/bin/sleep`);
- scratch paths only in the four compiler helper functions.

## Boundary 3 — host UX details intentionally left for later

- Linux folder paths and `Local Repository` behaviour are plain strings;
  CosmOS can mount RDFS or a host-shared folder at a path prefix and keep the
  same `spa_repo_*` logic.
- The compiler currently runs the Linux `asterism-s2` binary; CosmOS can either
  host the same compiler in a Ring-3 job process or expose its native
  checker/compiler through the job service.
- Native `fsync` is not used anywhere yet (Linux writes rename a sibling temp
  with `/bin/mv -f`); CosmOS should use a durable RDFS replace/rename call
  with explicit sync semantics.
- Wayland key repeat, pointer drag selection, IME, and system clipboard are
  not implemented on Linux either; they should be designed against the
  CosmOS input service rather than adding more Wayland-only code.
- The static audit is intentionally conservative; `--report` prints the live
  boundary inventory used when wiring a CosmOS backend.

## Suggested bring-up order on CosmOS

1. **Headless core (`--probe`):** RDFS-backed `readfile`/`stat`/`dirent`/
   `mkdir`/`unlink` adapters; load the demo workspace and run `test_core`,
   `test_editor`, `test_store_tabs`, `test_asterism` in a Ring-3 process.
2. **Headless UI state (`--ui-test-repo` without draw):** stub the presentation
   boundary (no-op GPU/window) and run the existing scripted UI tests, which
   exercise every state transition and hit-test mapping.
3. **Filesystem writes:** native RDFS rename/remove/rmdir + durable replace
   behind `sp_write_file`, `spa_mv`, `spa_rm_one`, `spa_rmdir`; remove `/tmp`
   scratch files via the job service.
4. **Compiler job service:** run `asterism-s2` (or the native checker) as a
   service, return log + exit marker, keep `spa_compile_apply` and the
   debounced job state machine unchanged.
5. **Presentation/input:** swap `spa_run_live`/`spa_draw`/`spa_cleanup` and
   key producers to the Accretion-B/CosmOS window and input service; keep all
   `spa_build*`, `spa_handle_click`, editor and repository code untouched.
6. **Themes/assets:** load `dark.m10theme`/`light.m10theme` through the CosmOS
   asset service and confirm live theme switching with the same token roles.
