#!/usr/bin/env bash
# Build and boot the Sparta headless core as a native CosmOS Ring-3 ELF.
#
# Requires:
#   deps/cosmos/build/kernel.elf   (built from current CosmOS sources, including
#                                   the blocking-wait fix in nvme_boot_exec.ast)
#   QEMU env or PATH (qemu-system-x86_64; KVM optional)
# The ELF is compiled with upstream AsterismLang --emit-ring0-object, linked
# with CosmOS user/crt0_r3.S + the Sparta ring-3 runtime shim, written as
# Object 2 of an RDFS v2 NVMe image with upstream mkrdfs (Object 3 is the
# Sparta FS snapshot blob), then booted twice through the existing -nvbt K94
# gate under QEMU: boot 1 creates/commits workspace state to RDFS Object 3,
# boot 2 reloads it from NVMe and verifies persistence.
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
if [ "$KERNEL" -ot "$COSMOS/user/nvme_boot_exec.ast" ]; then
  echo "sparta_cosmos_r3: stale $KERNEL (older than user/nvme_boot_exec.ast)" >&2
  echo "  rebuild: make -C deps/cosmos build/kernel.elf ASTERISM=$CC" >&2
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

# 3. Build an RDFS v2 NVMe image with the ELF as Object 2 (the -nvbt target)
#    and a 4096-byte zero blob as Object 3 (Sparta persistence snapshot).
"$CC" "$COSMOS/rdfs_v2/mkrdfs.ast" "$OUT/mkrdfs"
truncate -s 4096 "$OUT/sparta_store.bin"
"$OUT/mkrdfs" "$OUT/sparta_boot.img" 4096 "$OUT/sparta_core.elf" "$OUT/sparta_store.bin"

# 4. Boot the existing CosmOS kernel in -nvbt mode (kernel filename marker).
cp "$KERNEL" "$OUT/kernel-nvbt.elf"
KVM_ARGS=()
if [ -r /dev/kvm ] && [ -w /dev/kvm ]; then
  KVM_ARGS=(-enable-kvm -cpu host)
fi

boot_once() {
  label="$1"
  marker="$2"
  log="$OUT/qemu-$label.log"
  set +e
  timeout "${COSMOS_TIMEOUT:-60}" "$QEMU_BIN" "${KVM_ARGS[@]}" \
    -machine q35,kernel-irqchip=split -device intel-iommu -smp 4 -m 128M -net none \
    -kernel "$OUT/kernel-nvbt.elf" \
    -drive "file=$OUT/sparta_boot.img,format=raw,if=none,id=nvme0" \
    -device "nvme,serial=COSMOSNVME0,drive=nvme0" \
    -nographic -no-reboot -device isa-debug-exit,iobase=0xf4,iosize=0x04 \
    > "$log" 2>&1
  qrc=$?
  set -e
  # CosmOS exit code 0 becomes QEMU isa-debug-exit status 1.
  if [ "$qrc" -ne 1 ]; then
    tail -40 "$log" >&2 || true
    echo "FAIL sparta_cosmos_r3 $label qemu_exit=$qrc" >&2
    exit 1
  fi
  if ! grep -aqF "[ASTR-K94] nvme_rdfs_boot_exec=OK" "$log"; then
    tail -40 "$log" >&2 || true
    echo "FAIL sparta_cosmos_r3 $label missing_k94_gate" >&2
    exit 1
  fi
  if ! grep -aqF "[SPARTA-R3] core_ok=1" "$log" ||
     ! grep -aqF "$marker" "$log" ||
     grep -aqF "core_FAIL" "$log"; then
    tail -60 "$log" >&2 || true
    echo "FAIL sparta_cosmos_r3 $label core_checks" >&2
    exit 1
  fi
}

# Boot 1 (fresh image): creates workspace, saves through RDFS Object 3, logs new_ok.
boot_once boot1 "[SPARTA-R3] new_ok=1"
# Boot 2 (same NVMe image, fresh process): loads Object 3 from RDFS and logs reload_ok.
boot_once boot2 "[SPARTA-R3] reload_ok=1"
echo "ok sparta_cosmos_r3 (CosmOS Ring-3 headless core + RDFS reboot persistence gate passed)"
