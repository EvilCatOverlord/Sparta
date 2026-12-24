#!/usr/bin/env bash
# Build and boot the Sparta headless core as a native CosmOS Ring-3 ELF.
#
# Requires:
#   deps/cosmos/build/kernel.elf   (built from current CosmOS sources, including
#                                   the blocking-wait fix in nvme_boot_exec.ast)
#   A VMM backend selected by COSMOS_VMM:
#     qemu   - QEMU env or PATH (qemu-system-x86_64; KVM optional)
#     photon - ../Photon/build/photon (or $PHOTON; needs /dev/kvm rw).
#              Photon snapshot-copies the NVMe image per boot, so boot2
#              is fed boot1's snapshot copy to preserve RDFS Object 3
#              writes across the two boots.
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
PHOTON_BIN="${PHOTON:-$ROOT/../Photon/build/photon}"
KERNEL="$COSMOS/build/kernel.elf"
VMM="${COSMOS_VMM:-auto}"
# Default: Photon when available (built + /dev/kvm rw), else QEMU.
# Confirmed stable 2026-12-20: two consecutive full two-boot passes.
if [ "$VMM" = auto ]; then
  if [ -x "$PHOTON_BIN" ] && [ -r /dev/kvm ] && [ -w /dev/kvm ]; then
    VMM=photon
  else
    VMM=qemu
  fi
fi

if [ "$VMM" = photon ]; then
  if [ ! -x "$PHOTON_BIN" ]; then
    echo "sparta_cosmos_r3: Photon not found at $PHOTON_BIN (build it first: make -C ../Photon, or set PHOTON=/path/to/photon)" >&2
    exit 2
  fi
  if [ ! -r /dev/kvm ] || [ ! -w /dev/kvm ]; then
    echo "sparta_cosmos_r3: Photon needs /dev/kvm readable+writable" >&2
    exit 2
  fi
elif [ "$VMM" != qemu ]; then
  echo "sparta_cosmos_r3: unknown COSMOS_VMM=$VMM (want photon|qemu|auto)" >&2
  exit 2
fi
if [ "$VMM" = qemu ] && ! command -v "$QEMU_BIN" >/dev/null 2>&1 && [ ! -x "$QEMU_BIN" ]; then
  echo "sparta_cosmos_r3: QEMU not found (set QEMU=/path/to/qemu-system-x86_64, or COSMOS_VMM=photon)" >&2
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

# 2b. Link the check-job service ELF (delivered as RDFS Object 4 and
#     spawned by the gate over IPC; see src/cosmos/sparta_check_svc_r3.ast).
"$CC" "$ROOT/src/cosmos/sparta_check_svc_r3.ast" "$OUT/sparta_check_svc.o" --emit-ring0-object
ld -T "$COSMOS/user/user.ld" -nostdlib -z max-page-size=0x1000 \
  -o "$OUT/sparta_check_svc.elf" \
  "$OUT/crt0_r3.o" "$OUT/runtime_asm.o" "$OUT/sparta_check_svc.o"

# 2c. Build the CosmOS gpu_srv ELF (Object 7; the gate spawns it with
#     the inherited GPU device cap in slot 0 + a fresh endpoint in
#     slot 1 and presents stub frames through its swapchain protocol).
"$CC" "$COSMOS/user/gpu_srv.ast" "$OUT/gpu_srv.o" --emit-ring0-object
( cd "$COSMOS" && as --64 -W -o "$OUT/rdfs_rt.o" user/rdfs_rt.S )
ld -T "$COSMOS/user/user.ld" -nostdlib -z max-page-size=0x1000 \
  -o "$OUT/gpu_srv.elf" \
  "$OUT/crt0_r3.o" "$OUT/rdfs_rt.o" "$OUT/gpu_srv.o"

# 2d. Build the CosmOS net_stack_srv ELF (Object 8; the gate spawns it
#     for the guest AI-transport phase over its IPC socket protocol).
"$CC" "$COSMOS/user/net_stack_srv.ast" "$OUT/net_stack_srv.o" --emit-ring0-object
ld -T "$COSMOS/user/user.ld" -nostdlib -z max-page-size=0x1000 \
  -o "$OUT/net_stack_srv.elf" \
  "$OUT/crt0_r3.o" "$OUT/rdfs_rt.o" "$OUT/net_stack_srv.o"

# 2e. Build the CosmOS session_srv ELF (Object 9; the gate spawns it
#     for the standalone Accretion-B SHM window client phase).
"$CC" "$COSMOS/accretion_b/session_srv.ast" "$OUT/session_srv.o" --emit-ring0-object
ld -T "$COSMOS/user/user.ld" -nostdlib -z max-page-size=0x1000 \
  -o "$OUT/session_srv.elf" \
  "$OUT/crt0_r3.o" "$OUT/rdfs_rt.o" "$OUT/session_srv.o"

# 3. Build an RDFS v2 NVMe image with the ELF as Object 2 (the -nvbt target),
#    a 4096-byte zero blob as Object 3 (Sparta persistence snapshot), and
#    the check-job service ELF as Object 4.
"$CC" "$COSMOS/rdfs_v2/mkrdfs.ast" "$OUT/mkrdfs"
truncate -s 4096 "$OUT/sparta_store.bin"
"$OUT/mkrdfs" "$OUT/sparta_boot.img" 4096 "$OUT/sparta_core.elf" "$OUT/sparta_store.bin" "$OUT/sparta_check_svc.elf" "$ROOT/deps/accretion/bin/themes/dark.m10theme" "$ROOT/deps/accretion/bin/themes/light.m10theme" "$OUT/gpu_srv.elf" "$OUT/net_stack_srv.elf" "$OUT/session_srv.elf"

# 4. Boot the existing CosmOS kernel in -nvbt mode (kernel filename marker).
cp "$KERNEL" "$OUT/kernel-nvbt.elf"
KVM_ARGS=()
if [ -r /dev/kvm ] && [ -w /dev/kvm ]; then
  KVM_ARGS=(-enable-kvm -cpu host)
fi

boot_once() {
  label="$1"
  marker="$2"
  img="${3:-$OUT/sparta_boot.img}"
  if [ "$VMM" = photon ]; then
    # Photon: per-boot outdir; guest serial in $pout/serial.log, host
    # stdout/journal in $log. Exit 1 conflates guest success
    # (isa-debug-exit 0 -> (0<<1)|1) with host setup failure, so the
    # PHOTON FAIL guard + marker greps carry the verdict.
    pout="$OUT/photon-$label"
    log="$OUT/photon-$label.log"
    slog="$pout/serial.log"
    set +e
    timeout -k 2 "${COSMOS_TIMEOUT:-240}" "$PHOTON_BIN" boot \
      --kernel "$OUT/kernel-nvbt.elf" --cmdline kernel-nvbt.elf \
      --cpus 4 --mem-mb 128 --vgpu --nvme "$img" --outdir "$pout" \
      --timeout "${COSMOS_TIMEOUT:-240}" \
      > "$log" 2>&1
    prc=$?
    set -e
    if [ "$prc" -ne 1 ] || grep -aq "PHOTON FAIL" "$log" || [ ! -f "$slog" ]; then
      tail -40 "$log" >&2 || true
      tail -40 "$slog" >&2 || true
      echo "FAIL sparta_cosmos_r3 $label photon_exit=$prc" >&2
      exit 1
    fi
    if ! grep -aqF "[ASTR-K94] nvme_rdfs_boot_exec=OK" "$slog"; then
      tail -40 "$slog" >&2 || true
      echo "FAIL sparta_cosmos_r3 $label missing_k94_gate" >&2
      exit 1
    fi
    if ! grep -aqF "[SPARTA-R3] core_ok=1" "$slog" ||
       ! grep -aqF "$marker" "$slog" ||
       grep -aqF "core_FAIL" "$slog"; then
      tail -60 "$slog" >&2 || true
      echo "FAIL sparta_cosmos_r3 $label core_checks" >&2
      exit 1
    fi
    return 0
  fi
  log="$OUT/qemu-$label.log"
  set +e
  timeout "${COSMOS_TIMEOUT:-240}" "$QEMU_BIN" "${KVM_ARGS[@]}" \
    -machine q35,kernel-irqchip=split -device intel-iommu -smp 4 -m 128M -net none \
    -kernel "$OUT/kernel-nvbt.elf" \
    -drive "file=$img,format=raw,if=none,id=nvme0" \
    -device "nvme,serial=COSMOSNVME0,drive=nvme0" \
    -nographic -no-reboot -device virtio-gpu-pci -device isa-debug-exit,iobase=0xf4,iosize=0x04 \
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

# Host mock AI provider for the guest-transport phase (slice 5h):
# the guest net stack dials 10.0.2.2:18765, aliased to 127.0.0.1.
python3 "$ROOT/tests/mock_ai_server.py" 18765 &
MOCK_PID=$!
openssl req -x509 -newkey ec -pkeyopt ec_paramgen_curve:P-256 -nodes -days 2 -keyout "$OUT/mock-tls-key.pem" -out "$OUT/mock-tls-cert.pem" -subj "/CN=10.0.2.2" -addext "subjectAltName=IP:10.0.2.2" >/dev/null 2>&1
python3 "$ROOT/tests/mock_ai_server.py" 18443 "$OUT/mock-tls-cert.pem" "$OUT/mock-tls-key.pem" &
MOCK_TLS_PID=$!
trap 'kill $MOCK_PID $MOCK_TLS_PID 2>/dev/null || true' EXIT
sleep 1

# Boot 1 (fresh image): creates workspace, saves through RDFS Object 3, logs new_ok.
boot_once boot1 "[SPARTA-R3] new_ok=1"
# Boot 2 (same NVMe image, fresh process): loads Object 3 from RDFS and logs reload_ok.
# QEMU writes the image in place; Photon snapshot-copies per boot, so
# boot2 consumes boot1's snapshot copy (which carries the Object 3 writes).
if [ "$VMM" = photon ]; then
  boot_once boot2 "[SPARTA-R3] reload_ok=1" "$OUT/photon-boot1/nvme-snapshot.img"
else
  boot_once boot2 "[SPARTA-R3] reload_ok=1"
fi
echo "ok sparta_cosmos_r3 (CosmOS Ring-3 headless core + RDFS reboot persistence gate passed)"
