#!/usr/bin/env bash
# Build and boot the Sparta headless core as a native CosmOS Ring-3 ELF.
#
# Requires:
#   deps/cosmos/build/kernel.elf   (built CosmOS kernel; see docs/COSMOS_PORTABILITY.md)
#   QEMU env or PATH (qemu-system-x86_64; KVM optional)
# The ELF is compiled with upstream AsterismLang --emit-ring0-object, linked
# with CosmOS user/crt0_r3.S + the Sparta ring-3 runtime shim, written into an
# RDFS v2 NVMe image with upstream mkrdfs, then executed by the existing
# -nvbt K94 boot gate under QEMU. No CosmOS kernel changes are required.
set -euo pipefail
ROOT=$(CDPATH= cd -- "$(dirname -- "$0")/.." && pwd)
cd "$ROOT"

CC="$ROOT/deps/asterism/bin/asterism-s2"
COSMOS="$ROOT/deps/cosmos"
QEMU_BIN="${QEMU:-qemu-system-x86_64}"
KERNEL="$COSMOS/build/kernel.elf"

if ! command -v "$QEMU_BIN" >/dev/null 2>&1 && [ ! -x "$QEMU_BIN" ]; then
  echo "sparta_cosmos_r3: QEMU not found (set QEMU=/path/to/qemu-system-x86_64)" >&2
  exit 2
fi
if [ ! -x "$CC" ]; then
  echo "sparta_cosmos_r3: missing native compiler: $CC" >&2
  exit 2
fi
if [ ! -f "$KERNEL" ]; then
  echo "sparta_cosmos_r3: missing $KERNEL" >&2
  echo "  build it first: make -C deps/cosmos build/kernel.elf ASTERISM=$CC" >&2
  exit 2
fi

OUT="$ROOT/build/test_tmp/cosmos"
rm -rf "$OUT"
mkdir -p "$OUT"

# 1. Compile the headless core + ring-3 runtime shim as a single relocatable
#    ring0 object (one asterism_ring0_init_strings, local runtime bindings).
"$CC" "$ROOT/src/cosmos/sparta_core_r3.ast" "$OUT/sparta_core.o" --emit-ring0-object
as --64 -W -o "$OUT/runtime_asm.o" "$ROOT/src/cosmos/runtime_asm.S"
( cd "$COSMOS" && as --64 -W -o "$OUT/crt0_r3.o" user/crt0_r3.S )

# 2. Link the freestanding Ring-3 ELF at CosmOS user.ld location.
ld -T "$COSMOS/user/user.ld" -nostdlib -z max-page-size=0x1000 \
  -o "$OUT/sparta_core.elf" \
  "$OUT/crt0_r3.o" "$OUT/runtime_asm.o" "$OUT/sparta_core.o"

# 3. Build an RDFS v2 NVMe image with the ELF as Object 2 (the -nvbt target).
"$CC" "$COSMOS/rdfs_v2/mkrdfs.ast" "$OUT/mkrdfs"
"$OUT/mkrdfs" "$OUT/sparta_boot.img" 4096 "$OUT/sparta_core.elf"

# 4. Boot the existing CosmOS kernel in -nvbt mode (kernel filename marker).
cp "$KERNEL" "$OUT/kernel-nvbt.elf"
KVM_ARGS=()
if [ -r /dev/kvm ] && [ -w /dev/kvm ]; then
  KVM_ARGS=(-enable-kvm -cpu host)
fi

set +e
timeout "${COSMOS_TIMEOUT:-60}" "$QEMU_BIN" "${KVM_ARGS[@]}" \
  -machine q35,kernel-irqchip=split -device intel-iommu -smp 4 -m 128M -net none \
  -kernel "$OUT/kernel-nvbt.elf" \
  -drive "file=$OUT/sparta_boot.img,format=raw,if=none,id=nvme0" \
  -device "nvme,serial=COSMOSNVME0,drive=nvme0" \
  -nographic -no-reboot -device isa-debug-exit,iobase=0xf4,iosize=0x04 \
  > "$OUT/qemu.log" 2>&1
qrc=$?
set -e

# CosmOS exit code 0 becomes QEMU isa-debug-exit status 1.
if [ "$qrc" -ne 1 ]; then
  tail -40 "$OUT/qemu.log" >&2 || true
  echo "FAIL sparta_cosmos_r3 qemu_exit=$qrc" >&2
  exit 1
fi
if ! grep -aqF "[ASTR-K94] nvme_rdfs_boot_exec=OK" "$OUT/qemu.log"; then
  tail -40 "$OUT/qemu.log" >&2 || true
  echo "FAIL sparta_cosmos_r3 missing_k94_gate" >&2
  exit 1
fi
if ! grep -aqF "[SPARTA-R3] core_ok=1" "$OUT/qemu.log" || grep -aqF "core_FAIL" "$OUT/qemu.log"; then
  tail -60 "$OUT/qemu.log" >&2 || true
  echo "FAIL sparta_cosmos_r3 core_checks" >&2
  exit 1
fi
echo "ok sparta_cosmos_r3 (CosmOS Ring-3 headless core gate passed)"
