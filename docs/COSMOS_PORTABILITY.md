# Sparta → CosmOS portability pass

Status: **slice 4s boundary audit + Ring-3 headless core with RDFS v2
persistence (2026-12-21)**. Sparta still ships its full UI as a Linux Wayland
+ Vulkan executable, and now also builds its four headless core modules as a
native CosmOS Ring-3 ELF that boots under Photon (default) or QEMU, persists
its filesystem as an SPFS v1 snapshot in RDFS v2 Object 3, and verifies the
reload in a second boot (`tools/cosmos_check.sh`, see "Executed Ring-3 gate"
below). Slice 4p made the core storage dynamic (doubling arrays, growable
editor); doing so exposed an upstream ABI mismatch — CosmOS `crt0_r3.S`
zero-extended `rt_ptr_load32` where the native Asterism runtime
sign-extends — now fixed upstream (`movslq`). This pass names and guards the OS boundaries so
a CosmOS Ring-3 target can replace them without forking the document/editor/UI
logic. `tools/portability_check.py` enforces the boundaries during
`tools/check.sh`. Slice 4h moved all file create/replace/rename/delete/folder
removal paths onto native AsterismLang builtins (`rename`, `rmdir`,
`fsync_path`, fixed `unlink`), so the Linux shell boundary now contains only
compiler checks and test sleeps.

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
  `--shot` drive the Linux app without an interactive compositor.
- **Ring-3 core gate + RDFS v2 persistence:** `src/cosmos/sparta_core_r3.ast`
  + `runtime.ast` + `runtime_asm.S` compile the four core modules with
  `asterism-s2 --emit-ring0-object` and run them in CosmOS Ring-3 (QEMU) over
  a ring-3 syscall-backed heap and bounded filesystem adapter. The adapter
  serializes live files to an SPFS v1 snapshot written through rdfs_srv's
  64 KiB SHM window into RDFS v2 Object 3 and committed with TXG_COMMIT on
  `fsync_path`; on startup it pings/attaches rdfs_srv, reads Object 3 back and
  restores the filesystem. No host libc/POSIX/Wayland symbols are linked.
- **Text/formatting helpers:** path joining/trim/parenting, JSON reading,
  structural checking, Markdown/Asterism preview rendering, and the search
  ranking are pure Asterism string logic.

## Boundary 1 — presentation and input (`src/app.ast`)

| Linux dependency | Where | CosmOS replacement |
|---|---|---|
| Wayland client (`nrt_wl_*`: poll, size, pointer, buttons/button timestamp, scroll, keys, modifiers, clipboard copy/paste, destroy) | `spa_run_live`, `spa_cleanup`, `spa_shot`, `spa_process_key` key producers, editor drag/double-click, `spa_clip_copy/cut/paste` | CosmOS session/input service or Accretion-B window host; keep the same event struct that `spa_process_key`/`spa_handle_click` consume, include pointer button timestamps and input serials, and replace clip copy/paste with a CosmOS clipboard selection service (or accept the internal clipboard fallback) |
| Wayland clipboard selection (`wl_data_device_manager` v1 via Nebula `nrt_wl_clip_copy` / `nrt_wl_clip_paste_str`; offer mime mask, `wl_data_source` send/cancel, `wl_data_offer` accept/receive, pipe2/strdup/free only inside Nebula) | `spa_clip_copy`, `spa_clip_cut`, `spa_clip_paste` when a live window exists; headless tests fall back to the internal clipboard | CosmOS clipboard selection capability/IPC service; keep the same `nrt_wl_clip_*`-shaped adapter returning a string or empty when unavailable so app code stays unchanged |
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
| `unlink` | file delete (`spa_rm_one`), temp cleanup (`spa_rm`, `sp_write_file`) | native RDFS remove; upstream builtin now zeroes the flags register |
| `rename(old,new)` | atomic replace in `sp_write_file`, repo file/folder rename via `spa_mv` | native RDFS atomic rename + durability; Linux `renameat(264)` |
| `rmdir(path)` | empty folder delete (`spa_rmdir`) | native RDFS directory remove; Linux `unlinkat(263, AT_REMOVEDIR)` |
| `fsync_path(path)` | fsync temp file before rename and parent dir after (`sp_write_file`); repo create/rename/delete parent best-effort | RDFS durable sync/commit primitive; Linux openat(257)+fsync(74)+close |
| `proc_spawn` + `wait_status` for `/bin/sh -c '... asterism-s2 ...'` | synchronous and debounced `.ast` checks only | **CosmOS job/compiler service**: submit `(source bytes or RDFS path, mode)` and receive log/completion notification; keep `spa_compile_apply` log parsing unchanged |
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
  (`spa_compile_check`/`spa_compile_start_job` for `/bin/sh` + the compiler
  binary, and `spa_ui_test`/`spa_repo_ui_test` for `/bin/sleep`); no file
  write/rename/delete/rmdir helper is allowed to spawn a shell;
- a `/tmp/...` scratch path appears outside the compiler helper functions
  (`spa_compile_check`, `spa_compile_start_job`, `spa_compile_tick`,
  `spa_compile_cleanup`).

Current report (`python3 tools/portability_check.py --report`):

- core platform builtins reported by `--report`: `readfile`, `bopen`,
  `bwrite_buf`, `bclose`, `stat_mode`, `dirent`, `mkdir`, `unlink`, `rename`,
  `fsync_path`, `ptr_alloc`, `ptr_free` (no `clock_ns`, no
  `nrt_*`/`acc_*`/`theme_*`, no shell); the app helper `spa_rmdir` also calls
  native `rmdir`;
- shell helpers: only `spa_compile_check`/`spa_compile_start_job` (`/bin/sh` +
  `deps/asterism/bin/asterism-s2`) and test sleeps (`/bin/sleep`); no
  `/bin/mv`, `/bin/rm` or `/bin/rmdir` references remain;
- scratch paths only in the compiler helper functions (`spa_compile_check`,
  `spa_compile_start_job`, `spa_compile_tick`, `spa_compile_cleanup`);
- `src/cosmos/*.ast` imports are limited to `runtime.ast` + the four core
  modules, Exts limited to `sys_log`, `sys_log_str`, `sys_vm_reserve`,
  `sys_ipc_call`, `sys_shm_op`, and no `nrt_*`/`acc_*`/`theme_*`, host OS
  calls, `/bin/...` or `/tmp/...` appears (report: `cosmos ring-3 Exts:
  sys_ipc_call=1, sys_log=1, sys_log_str=1, sys_shm_op=1, sys_vm_reserve=1`).

## Boundary 3 — host UX details intentionally left for later

- Linux folder paths and `Local Repository` behaviour are plain strings;
  CosmOS can mount RDFS or a host-shared folder at a path prefix and keep the
  same `spa_repo_*` logic.
- The compiler currently runs the Linux `asterism-s2` binary; CosmOS can either
  host the same compiler in a Ring-3 job process or expose its native
  checker/compiler through the job service.
- Native `fsync_path` is now used on every `sp_write_file` save: temp file
  fsync before the atomic native rename, then best-effort parent-directory
  fsync. CosmOS should map `fsync_path` to a durable RDFS sync/commit call and
  `rename` to an atomic RDFS replace, returning failure if the durable commit
  is not confirmed.
- System clipboard text selection now works on Linux through Nebula's
  Wayland `wl_data_device_manager` v1 implementation (`nrt_wl_clip_copy`,
  `nrt_wl_clip_paste_str`, `nrt_wl_clip_has`, `nrt_wl_clip_rev`,
  `nrt_wl_input_serial`, `nrt_wl_str_free`; upstream Nebula `74d0ffd`,
  AsterismLang `d484204` adds `pipe2`/`strdup`/`free` for that lane). The
  Sparta app still calls only those Nebula helpers and falls back to its
  internal clipboard when no window/service is present, so CosmOS can expose
  a selection service with the same helper contract instead of carrying
  Wayland protocol state. Wayland key repeat and IME remain unimplemented on
  Linux; IME should be designed against the CosmOS input service rather than
  adding more Wayland-only code. Pointer drag selection, exact-column mouse
  caret, double-click word selection, Shift+click, word-granularity drag,
  triple-click line selection with line-granularity drag, and drag
  auto-scroll are app-level logic over the existing pointer move/down/up
  events, the button event timestamp (`nrt_wl_btn_time`), and keyboard
  modifier state (`nrt_wl_kbd_mods`; no new Wayland protocol), so CosmOS only
  needs to feed the same pointer coordinates/edges/timestamps, modifier
  snapshot and input serials.
- The static audit is intentionally conservative; `--report` prints the live
  boundary inventory used when wiring a CosmOS backend.

## Executed Ring-3 gate (slices 4n–4s)

`tools/cosmos_check.sh` (also `tools/check.sh --cosmos`) is the executable
CosmOS backend artifact, not just an audit:

1. **One ring0 object:** `asterism-s2 src/cosmos/sparta_core_r3.ast
   build/test_tmp/cosmos/sparta_core.o --emit-ring0-object`. The source
   imports `runtime.ast` + `editor.ast`/`search.ast`/`asterism_check.ast`/
   `store.ast`, so one object carries the core modules, the runtime shim and
   one `asterism_ring0_init_strings`. `src/cosmos/runtime.ast` supplies
   `rt_ptr_alloc`/`rt_ptr_free` (64 MiB demand-paged arena at `0x8300000000`
   via `sys_vm_reserve`), `rt_strlen`/`rt_byte`/`rt_chr`/`rt_cat`/`rt_sub`/
   `rt_at`, no-op accepting `rt_region_activate`, and a dynamic filesystem
   (`readfile`/`bopen`/`bwrite_buf`/`bclose`/`dirent`/`stat_mode`/`mkdir`/
   `unlink`/`rename`/`rmdir`/`fsync_path`): growable entry/handle arrays and
   file buffers (slice 4s), root `/`, direct-parent checks by stored path.
   `runtime_asm.S` adds `rt_streq` (AsterismLang reserves that intrinsic
   alias); CosmOS `user/crt0_r3.S` supplies `rt_ptr_load*`/`rt_ptr_store*`/
   `rt_str_ptr` and `sys_*` syscall stubs.
2. **Link:** assemble `runtime_asm.S` and upstream `user/crt0_r3.S`, link
   `-T deps/cosmos/user/user.ld -nostdlib -z max-page-size=0x1000` into
   `sparta_core.elf` (EXEC at `0x8000000000`, ~121 KiB).
3. **RDFS v2 image + persisted Object 3:** compile upstream
   `rdfs_v2/mkrdfs.ast` with the host Asterism compiler, create a 4096-byte
   zero `sparta_store.bin`, and write `sparta_core.elf` as Object 2 plus the
   blob as Object 3 of a 4096-block `sparta_boot.img`. Copy
   `deps/cosmos/build/kernel.elf` (must be built from current sources,
   including CosmOS `e6797ec`) to `kernel-nvbt.elf`.
4. **Snapshot persistence protocol:** `rfs_load` runs on the first FS use:
   ping rdfs_srv (`sys_ipc_call(0, 0, 0)` → `0x52444632`), attach the 64 KiB
   SHM window (`op 10`), map it RW at `0x8040000000` with
   `sys_shm_op(1, h, va)`, read Object 3 size (`op 13`) and blocks (`op 12`),
   validate `SPFS` magic `0x53465053`, version 1, and each entry's bounds,
   then restore via `rfs_add` (files get exact-size copied data buffers).
   `rfs_save` serializes `[magic, 1, count, reserved]` + entries
   `[kind, plen+1, dlen, NUL path, data]` (≤16 MiB arena budget), writes Object 3 in
   up-to-16-block SHM chunks (`m0=(3<<8)|11`, `m1=(blk<<16)|nblks`), then
   calls `TXG_COMMIT` (`op 8`). Any mutation sets `dirty`; `rt_fsync_path`
   validates the path and if `rdfs && dirty` calls `rfs_save`, failing (0) if
   the save/commit fails. Thus `sp_write_file`'s temp fsync and parent fsync
   each checkpoint the whole filesystem to NVMe.
5. **Upstream K94 wait fix (`CosmOS/user/nvme_boot_exec.ast`, commit
   `e6797ec`):** the old wait loop treated `PROC_OP_WAIT_NOHANG == 0` as child
   exit, but `0` also means the child is still live; the parent could shut
   down rdfs_srv while the child was still starting (children using handle 0
   got `-9`). The parent now blocks in `PROC_OP_WAIT` (`sys_proc_op:1`) before
   unmapping SHM and shutting down rdfs_srv. The tool checks the kernel is
   newer than this source.
6. **Assertions inside Ring-3 + two boots:** `sparta_core_r3.ast` begins with
   `stat_mode("/ws")`, which triggers `rfs_ensure`/`rfs_init`/`rfs_load`.
   - Boot 1 (fresh image, `/ws` missing) runs phase A: ~80 assertions over
     editor (set-text/line-count/selection/checkpointed delete+undo/insert/
     undo/redo/find/count matches/word delete/save+load), structural checker
     + log parser, store (mkdir/create-doc/nested-tabs/depths/bodies/save/
     manifest/temp-clean/workspace reload), search (body/case/title ≥5000/
     empty) and tab rename/delete/reparent/save/reload/re-search. It logs
     `[SPARTA-R3] core_ok=1` and `new_ok=1`; saves commit SPFS snapshots into
     Object 3 (host disk image md5 changes).
   - Boot 2 (fresh QEMU process, same NVMe image, `/ws` present from
     `rfs_load`) runs phase B: reloads workspace and asserts doc/tab counts,
     titles, kinds, parent/depth, bodies, editor.txt contents, search hits/
     scores and manifest/page file modes; logs `core_ok=1` and `reload_ok=1`.
   - Failures log numeric check codes via `sys_log` and `[SPARTA-R3]
     core_FAIL`. The script requires `[ASTR-K94] nvme_rdfs_boot_exec=OK`,
     `core_ok=1` and the per-boot marker in both logs, QEMU exit 1 (guest
     exit 0), and prints `ok sparta_cosmos_r3 (CosmOS Ring-3 headless core +
     RDFS reboot persistence gate passed)`.
7. **Preconditions and current limits:** requires a current built
   `deps/cosmos/build/kernel.elf` and a VMM backend — Photon by default
   (`COSMOS_VMM=photon`, or `auto` when the Photon binary and `/dev/kvm`
   are available), QEMU preserved via `COSMOS_VMM=qemu` (`QEMU=...` or
   PATH; KVM used when `/dev/kvm` is readable/writable). Slice 4p note:
   the gate initially caught a CosmOS crt0 bug — `rt_ptr_load32`
   zero-extended where Asterism semantics sign-extend i32 loads — which
   the new manual-array store (negative parent sentinels) exposed as a
   Ring-3 page fault; fixed upstream in `user/crt0_r3.S`. Slice 4s made the
   adapter filesystem dynamic (growable arrays/buffers; the gate now
   creates 200 files plus a 160 KiB file and verifies them after reboot).
   The persisted unit is one whole-FS SPFS
   snapshot object (≤16 MiB arena budget; counts/sizes dynamic, no
   symlinks/perms/mtimes), not per-file RDFS objects; RDFS v2 still has no
   general path delete/list/stat, so a per-file namespace would need
   deliberate RDFS extension. Each `fsync_path` writes the snapshot.
   Compiler job service process, Accretion-B presentation/input,
   clipboard/IME and theme assets remain unbridged (the in-process
   check-job contract landed in 4w).

## Suggested bring-up order on CosmOS

1. **Headless core (executed in 4n, persisted in 4o):** the four core modules
   run in Ring-3 and survive a QEMU reboot via the SPFS v1 snapshot in RDFS
   Object 3 (`tools/cosmos_check.sh`). Next: optionally move from the
   whole-FS snapshot to per-file RDFS namespace objects if RDFS gains path
   delete/list/stat, and load the demo workspace from NVMe into the same
   adapter.
2. **Headless UI state (`--ui-test-repo` without draw):** stub landed in
   4x (`src/cosmos/acc_stub.ast`: node array mirroring real Accretion field
   offsets, layout solver with fixed/fill/percent/auto sizing and scroll
   clipping, hit-testing, focus/text-input; paint setters are no-ops).
   Gate smoke (5d/6d) proves layout, click hit-testing, scroll shift, and
   focus/typing. Slice 4y split `src/app_core.ast` out of the Linux
   wrapper, added `src/cosmos/nrt_stub.ast` (window/GPU/theme inert
   surface) and the `rt_*` process/argv/clock/stat intrinsics, and
   proves the real app flow (hub → doc → edit → type → back) host-side
   in `tests/test_appstub.ast`. Slice 5a runs the same flow in-guest
   (gate 5f/6f, `r3_app_smoke`) after splitting the gate entry into
   phase helpers to fit the 32 KiB Ring-3 stack; remaining is actual
   presentation (pixels) over the GPU service.
3. **Filesystem writes:** Linux uses native `rename`/`unlink`/`rmdir`/
   `fsync_path` behind `sp_write_file`, `spa_mv`, `spa_rm_one`, `spa_rmdir`
   (no shell spawns). On CosmOS the headless core maps them onto the RAM FS
   plus `rfs_save`/TXG_COMMIT on `fsync_path` (atomic whole-FS snapshot
   commit in Object 3); per-file RDFS objects can replace the snapshot when
   RDFS exposes enough namespace operations, and compiler scratch files move
   to the job service.
4. **Compiler job service (executed in 4z):** contract landed in 4w —
   `rt_job_check(path)` returns status (1 ok / 2 errors / 3 unavailable)
   and `rt_job_log()` returns an asterism-s2-shaped diagnostic log
   (parseable by `ast_parse_diags`). Slice 4z executes it in a service
   process (`src/cosmos/sparta_check_svc_r3.ast`, RDFS Object 4)
   spawned over IPC with SHM content/log transfer, falling back to
   the in-process checker on transport failure; gate sections 5e/6e
   prove spawn/jobs/shutdown in both boots.
5. **Presentation/input/clipboard:** swap `spa_run_live`/`spa_draw`/
   `spa_cleanup` and key producers to the Accretion-B/CosmOS window and input
   service (including pointer button timestamps and input serials); expose a
   clipboard selection service behind the same `nrt_wl_clip_*` helper shape
   (or let the app use its internal fallback); keep all `spa_build*`,
   `spa_handle_click`, editor and repository code untouched. Slice 5c
   lands the presentation protocol half: the gate spawns `gpu_srv`
   (Object 7) with the inherited GPU cap, renders the stub scene into
   its 64x64 SHM swapchain, presents (fence-verified on VirtIO-GPU
   under Photon `--vgpu`), and shuts it down cleanly in both boots.
   Slice 5d adds the input half: `guest_input.ast` drains
   `SYS_INPUT_POLL` (set-1 keyboard -> evdev codes/mods ->
   `spa_process_key`; PS/2 mouse packets -> pointer move/down/up)
   with gate proof via injected events in both boots.
6. **Themes/assets (parser executed in 5b):** `dark.m10theme`/`light.m10theme`
   ride the boot image as RDFS Objects 5/6, stream into the RAM filesystem
   (`rt_rdfs_fetch`), and parse in-guest with the real Accretion
   `theme_core.ast` parser (upstream split `760bc4a`); gate 5g/6g assert
   exact token bits + modes for both themes in both boots, and the app
   smoke runs on the real dark theme. Remaining: live switching visuals
   once presentation lands.
