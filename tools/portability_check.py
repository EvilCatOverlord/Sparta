#!/usr/bin/env python3
"""Static CosmOS portability boundary audit for Sparta.

Sparta's document logic is plain Asterism with no C glue or libc. The Linux
build still touches three OS boundaries:

  1. presentation/input: Wayland + Nebula Vulkan + Accretion (src/app.ast and
     the three imports at its top);
  2. filesystem/directory builtins: readfile/stat/dirent/bopen/mkdir/unlink,
     plus the upstream native rename/rmdir/fsync_path file-operation builtins;
  3. host commands: /bin/sh (asterism-s2 checks), /bin/sleep (UI test waits)
     and /tmp compiler scratch files. File writes/deletes/renames no longer
     spawn /bin/mv, /bin/rm or /bin/rmdir.

This audit keeps the two halves honest:

  * src/core/*.ast must stay free of nrt_*/acc_*/theme_* identifiers and
    presentation imports;
  * shell commands and /tmp scratch paths in generated application/core
    sources must remain confined to the named boundary helpers documented in
    docs/COSMOS_PORTABILITY.md.

Run with --report to print the boundary inventory. Exits non-zero on drift.
"""
import glob
import os
import re
import sys

ROOT = os.path.dirname(os.path.dirname(os.path.abspath(__file__)))
CH_RE = re.compile(r"\[Ch:((?:\d|\\)+)\]")
FUNC_RE = re.compile(r"^\[F:([A-Za-z0-9_]+)@")

# Shell commands (and the compiler binary path) and the only functions allowed
# to reference them.
ALLOWED_BIN = {
    "spa_compile_check": {"sh", "asterism-s2"},
    "spa_compile_start_job": {"sh", "asterism-s2"},
    "spa_ai_send": {"sh", "curl"},
    "spa_bk_start": {"sh", "git"},
    "spa_ui_test": {"sleep"},
    "spa_repo_ui_test": {"sleep"},
}

# Functions allowed to use /tmp/sparta_cc* scratch paths.
ALLOWED_TMP = {
    "spa_jit_apply",
    "spa_compile_check",
    "spa_compile_start_job",
    "spa_compile_tick",
    "spa_compile_cleanup",
    "spa_ai_send",
    "spa_ai_tick",
    "spa_bk_start",
    "spa_bk_tick",
}

# Non-pure OS builtins that core modules may call (documented platform seam).
CORE_PLATFORM_BUILTINS = {
    "readfile", "bopen", "bwrite_buf", "bclose",
    "stat_mode", "stat_size", "stat_mtime", "dirent",
    "mkdir", "unlink", "rename", "rmdir", "fsync_path",
    "proc_spawn", "wait_status", "ptr_alloc", "ptr_free",
}

LOCAL_CORE_IMPORTS = {"store.ast", "editor.ast", "search.ast", "asterism_check.ast"}
CORE_FILES = sorted(glob.glob(os.path.join(ROOT, "src/core/*.ast")))

# CosmOS Ring-3 backend bring-up sources: pure Asterism compiled with
# --emit-ring0-object. Only the ring-3 syscall bridge Exts are permitted.
COSMOS_FILES = sorted(glob.glob(os.path.join(ROOT, "src/cosmos/*.ast")))
COSMOS_ALLOWED_IMPORTS = {
    "runtime.ast", "acc_stub.ast", "nrt_stub.ast", "guest_input.ast", "guest_ai.ast", "guest_tls_verify.ast", "../../deps/accretion/src/theme_core.ast", "../app_core.ast", "../core/editor.ast", "../core/search.ast",
    "../core/asterism_check.ast", "../core/store.ast",
    # TLS 1.3 crypto core (guest HTTPS transport, slice 5s): upstream
    # micro10 packs imported read-only; m10_vm carries the canonical
    # sys_vm_reserve Ext declaration for combined TUs.
    "../../deps/cosmos/micro10/tls13_core.ast", "../../deps/cosmos/micro10/x25519_core.ast",
    "../../deps/cosmos/micro10/m10_vm.ast",
}
COSMOS_ALLOWED_EXTS = {"sys_log", "sys_log_str", "sys_vm_reserve", "sys_ipc_call", "sys_shm_op",
                     "sys_ep_create", "sys_proc_spawn_elf_caps", "sys_ipc_recv",
                     "sys_ipc_reply_to", "sys_proc_op", "sys_cap_info", "sys_input_poll", "sys_input_inject",
                     "sys_clock_ns"}


def decode_ch(line):
    def sub(m):
        return "".join(chr(int(v)) for v in re.findall(r"\d+", m.group(1)) if 0 <= int(v) < 128)
    return CH_RE.sub(sub, line)


def scan_functions(path):
    """Yield (function_name, line_no, raw_line) for every source line."""
    func = None
    with open(path, encoding="utf-8") as fh:
        for n, raw in enumerate(fh, 1):
            m = FUNC_RE.match(raw)
            if m:
                func = m.group(1)
            yield func, n, raw


def main():
    report = "--report" in sys.argv[1:]
    errors = []
    inventory = {"core_platform": {}, "shell": {}, "tmp": {}}

    # 1. Core modules: pure Asterism, no presentation, documented platform builtins only.
    for path in CORE_FILES:
        rel = os.path.relpath(path, ROOT)
        text = open(path, encoding="utf-8").read()
        for m in re.finditer(r"^\[Import:([^\]]+)\]", text, re.M):
            target = m.group(1)
            base = os.path.basename(target)
            if base not in LOCAL_CORE_IMPORTS:
                errors.append(f"{rel}: non-core import {target}")

        func = None
        for line in text.split("\n"):
            m = FUNC_RE.match(line)
            if m:
                func = m.group(1)
            stripped = line.lstrip()
            if stripped.startswith(";"):
                continue
            decoded = decode_ch(line)
            if re.search(r"\[C:(nrt_|acc_|theme_)", decoded):
                errors.append(f"{rel}:{func or '-'}: presentation/OS identifier in core")
            for m in re.finditer(r"\[C:([A-Za-z0-9_]+)", decoded):
                name = m.group(1)
                if name in CORE_PLATFORM_BUILTINS:
                    inventory["core_platform"][name] = inventory["core_platform"].get(name, 0) + 1
                elif name.startswith(("nrt_", "acc_", "theme_")):
                    errors.append(f"{rel}:{func or '-'}: disallowed builtin {name}")

    # 1b. CosmOS Ring-3 backend sources: pure ring-3 syscall seam only.
    cosmos_exts = {}
    for path in COSMOS_FILES:
        rel = os.path.relpath(path, ROOT)
        text = open(path, encoding="utf-8").read()
        for m in re.finditer(r"^\[Import:([^\]]+)\]", text, re.M):
            if m.group(1) not in COSMOS_ALLOWED_IMPORTS:
                errors.append(f"{rel}: non-cosmos/core import {m.group(1)}")
        for m in re.finditer(r"\[Ext:([A-Za-z0-9_]+):", text):
            name = m.group(1)
            cosmos_exts[name] = cosmos_exts.get(name, 0) + 1
            if name not in COSMOS_ALLOWED_EXTS:
                errors.append(f"{rel}: disallowed ring-3 Ext {name}")
        # acc_stub.ast *defines* the Accretion API surface for Ring-3, so it
        # legitimately calls its own acc_* helpers; other cosmos sources must not.
        if rel in ("src/cosmos/acc_stub.ast", "src/cosmos/sparta_core_r3.ast", "src/cosmos/guest_input.ast"):
            banned = r"\[(?:C|Ext):(?:nrt_(?!zero\b)|theme_(?!(?:load|mode|color|num|destroy)\b)|sys_(?!log|log_str|vm_reserve|ipc_call|shm_op|ep_create|proc_spawn_elf_caps|ipc_recv|ipc_reply_to|proc_op|cap_info|input_poll|input_inject|clock_ns))"
        else:
            banned = r"\[(?:C|Ext):(?:nrt_|acc_|theme_|sys_(?!log|log_str|vm_reserve|ipc_call|shm_op|ep_create|proc_spawn_elf_caps|ipc_recv|ipc_reply_to|proc_op|cap_info|input_poll|input_inject|clock_ns))"
        if re.search(banned, text):
            errors.append(f"{rel}: disallowed host/presentation/OS identifier")
        if re.search(r"/bin/|/tmp/", text):
            errors.append(f"{rel}: host shell/tmp path in ring-3 backend")
        for bad in ("[Ext:open", "[Ext:read", "[Ext:write", "[Ext:close", "[Ext:syscall"):
            if bad in text:
                errors.append(f"{rel}: host libc/syscall Ext {bad}")

    # 2. Application/core shell and scratch path confinement.
    for rel in ["src/app.ast", "src/core/store.ast"]:
        path = os.path.join(ROOT, rel)
        for func, n, raw in scan_functions(path):
            stripped = raw.lstrip()
            if stripped.startswith(";"):
                continue
            decoded = decode_ch(raw)
            for m in re.finditer(r"/bin/([A-Za-z0-9_.-]+)", decoded):
                cmd = m.group(1)
                inventory["shell"].setdefault(func or "-", set()).add(cmd)
                allowed = ALLOWED_BIN.get(func or "-", set())
                if cmd not in allowed:
                    errors.append(f"{rel}:{n}: /bin/{cmd} outside allowed boundary helper ({func})")
            for m in re.finditer(r"/tmp/[A-Za-z0-9_.-]+", decoded):
                inventory["tmp"].setdefault(func or "-", set()).add(m.group(0))
                if func not in ALLOWED_TMP:
                    errors.append(f"{rel}:{n}: /tmp scratch path outside compiler helpers ({func})")

    if report:
        print("Sparta portability inventory")
        print("  core platform builtins:", ", ".join(
            f"{k}={v}" for k, v in sorted(inventory["core_platform"].items())))
        print("  shell boundaries:")
        for fn in sorted(inventory["shell"]):
            print(f"    {fn}: " + ", ".join("/bin/" + c for c in sorted(inventory["shell"][fn])))
        print("  compiler scratch boundaries:")
        for fn in sorted(inventory["tmp"]):
            print(f"    {fn}: " + ", ".join(sorted(inventory["tmp"][fn])))
        print("  cosmos ring-3 Exts:", ", ".join(
            f"{k}={v}" for k, v in sorted(cosmos_exts.items())))

    if errors:
        for e in errors:
            print("PORTABILITY_ERROR:", e, file=sys.stderr)
        return 1
    print("ok sparta_portability core_pure=1 shell_confined=1 wayland_confined=1")
    return 0


if __name__ == "__main__":
    sys.exit(main())
