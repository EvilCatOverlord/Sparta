#!/usr/bin/env bash
# Run the headless core suite, app probe, scripted UI test, and optional GPU shots.
# Usage: tools/check.sh [--gpu]
set -euo pipefail
ROOT=$(CDPATH= cd -- "$(dirname -- "$0")/.." && pwd)
cd "$ROOT"

"$ROOT/tools/build.sh"

rm -rf build/test_tmp
mkdir -p build/test_tmp/roundtrip
./build/test_core

./build/sparta --probe

ACC="$ROOT/deps/accretion/bin"
THEME="$ACC/themes/dark.m10theme"
./build/sparta --ui-test "$THEME" workspace

want_gpu=0
if [ "${1:-}" = "--gpu" ] || [ "${SPARTA_GPU_TESTS:-0}" = "1" ]; then
  want_gpu=1
fi
if [ "$want_gpu" = "1" ]; then
  SPV="$ACC/shaders/accretion_ui.spv"
  NREF="$ACC/shaders/accretion_ui.nref"
  OUT=build/test_tmp/shots
  mkdir -p "$OUT"
  ./build/sparta --shot "$OUT/hub.ppm" "$SPV" "$NREF" "$THEME" workspace 0 0 0 ""
  ./build/sparta --shot "$OUT/search.ppm" "$SPV" "$NREF" "$THEME" workspace 0 0 0 "asterism"
  ./build/sparta --shot "$OUT/document.ppm" "$SPV" "$NREF" "$THEME" workspace 1 0 1 ""
  ./build/sparta --shot "$OUT/asterism.ppm" "$SPV" "$NREF" "$THEME" workspace 1 0 3 ""
  for f in hub search document asterism; do
    test "$(wc -c < "$OUT/$f.ppm")" -ge 3000000
  done
  echo "ok sparta_gpu_shots (4 offscreen frames)"
fi

echo "ok sparta_checks"
