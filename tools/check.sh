#!/usr/bin/env bash
# Run headless core suites, app probe, scripted UI test, and optional GPU frames.
# Usage: tools/check.sh [--gpu]
set -euo pipefail
ROOT=$(CDPATH= cd -- "$(dirname -- "$0")/.." && pwd)
cd "$ROOT"

"$ROOT/tools/build.sh"

rm -rf build/test_tmp
mkdir -p build/test_tmp/roundtrip
cp -R workspace build/test_tmp/tabs_ws
cp -R workspace build/test_tmp/ui_workspace
cp -R workspace build/test_tmp/repo_workspace
cp -R workspace build/test_tmp/appstub_ws

./build/test_core
./build/test_editor
./build/test_store_tabs
./build/test_asterism
./build/test_jit_preview
./build/test_preview_live
./build/test_nocaps
./build/test_appstub
./build/test_tls_verify

./build/sparta --probe

ACC="$ROOT/deps/accretion/bin"
THEME="$ACC/themes/dark.m10theme"
mkdir -p build/test_tmp/ui_workspace/.sparta
printf '%s' '{"provider":0,"effort":2,"attach":1,"base":"http://127.0.0.1:18765/v1","model":"mock-1","key":"testkey"}' > build/test_tmp/ui_workspace/.sparta/ai.json
python3 tests/mock_ai_server.py 18765 & echo $! > build/test_tmp/mock_ai.pid
sleep 1
./build/sparta --ui-test "$THEME" build/test_tmp/ui_workspace
kill $(cat build/test_tmp/mock_ai.pid) 2>/dev/null || true
./build/sparta --ui-test-repo "$THEME" build/test_tmp/repo_workspace
python3 "$ROOT/tools/portability_check.py"

want_gpu=0
want_cosmos=0
if [ "${SPARTA_GPU_TESTS:-0}" = "1" ]; then
  want_gpu=1
fi
for arg in "$@"; do
  case "$arg" in
    --gpu) want_gpu=1 ;;
    --cosmos) want_cosmos=1 ;;
    *) echo "usage: tools/check.sh [--gpu] [--cosmos]" >&2; exit 2 ;;
  esac
done
if [ "$want_gpu" = "1" ]; then
  SPV="$ACC/shaders/accretion_ui.spv"
  NREF="$ACC/shaders/accretion_ui.nref"
  OUT=build/test_tmp/shots
  mkdir -p "$OUT"
  cp -R workspace build/test_tmp/shot_ws
  ./build/sparta --shot "$OUT/hub.ppm" "$SPV" "$NREF" "$THEME" workspace 0 0 0 ""
  ./build/sparta --shot "$OUT/search.ppm" "$SPV" "$NREF" "$THEME" workspace 0 0 0 "asterism"
  ./build/sparta --shot "$OUT/document.ppm" "$SPV" "$NREF" "$THEME" workspace 1 0 1 ""
  ./build/sparta --shot "$OUT/asterism.ppm" "$SPV" "$NREF" "$THEME" workspace 1 0 3 ""
  ./build/sparta --shot "$OUT/editor.ppm" "$SPV" "$NREF" "$THEME" workspace 2 0 0 ""
  ./build/sparta --shot "$OUT/selection.ppm" "$SPV" "$NREF" "$THEME" workspace 5 0 0 ""
  ./build/sparta --shot "$OUT/code.ppm" "$SPV" "$NREF" "$THEME" workspace 2 0 3 ""
  ./build/sparta --shot "$OUT/modal-tab.ppm" "$SPV" "$NREF" "$THEME" workspace 3 0 0 "Sprint Notes"
  ./build/sparta --shot "$OUT/modal-doc.ppm" "$SPV" "$NREF" "$THEME" workspace 4 0 0 "Field Notes"
  LIGHT="$ACC/themes/light.m10theme"
  ./build/sparta --shot "$OUT/hub-light.ppm" "$SPV" "$NREF" "$LIGHT" workspace 0 0 0 ""
  ./build/sparta --shot "$OUT/document-light.ppm" "$SPV" "$NREF" "$LIGHT" workspace 1 0 0 ""
  ./build/sparta --shot "$OUT/selection-light.ppm" "$SPV" "$NREF" "$LIGHT" workspace 5 0 0 ""
  ./build/sparta --shot "$OUT/modal-tab-light.ppm" "$SPV" "$NREF" "$LIGHT" workspace 3 0 0 "Sprint Notes"
  ./build/sparta --shot "$OUT/repo-list.ppm" "$SPV" "$NREF" "$THEME" workspace 6 0 0 "."
  ./build/sparta --shot "$OUT/repo-file.ppm" "$SPV" "$NREF" "$THEME" workspace 7 0 0 ".|workspace/asterism-guide/hello.ast"
  ./build/sparta --shot "$OUT/repo-preview.ppm" "$SPV" "$NREF" "$THEME" workspace 8 0 0 ".|src/core/search.ast"
  ./build/sparta --shot "$OUT/repo-new.ppm" "$SPV" "$NREF" "$THEME" workspace 9 0 0 "."
  ./build/sparta --shot "$OUT/repo-folder.ppm" "$SPV" "$NREF" "$THEME" workspace 10 0 0 "workspace"
  ./build/sparta --shot "$OUT/repo-tree.ppm" "$SPV" "$NREF" "$THEME" workspace 11 0 0 "workspace"
  ./build/sparta --shot "$OUT/repo-filter.ppm" "$SPV" "$NREF" "$THEME" workspace 12 0 0 "workspace"
  ./build/sparta --shot "$OUT/find.ppm" "$SPV" "$NREF" "$THEME" workspace 13 0 0 "tab"
  ./build/sparta --shot "$OUT/squiggle.ppm" "$SPV" "$NREF" "$THEME" build/test_tmp/shot_ws 14 0 3 ""
  ./build/sparta --shot "$OUT/drag.ppm" "$SPV" "$NREF" "$THEME" workspace 15 0 0 ""
  for f in hub search document asterism editor selection code modal-tab modal-doc hub-light document-light selection-light modal-tab-light repo-list repo-file repo-preview repo-new repo-folder repo-tree repo-filter find squiggle drag; do
    test "$(wc -c < "$OUT/$f.ppm")" -ge 3000000
  done
  echo "ok sparta_gpu_shots (23 offscreen frames)"
fi

if [ "$want_cosmos" = "1" ]; then
  "$ROOT/tools/cosmos_check.sh"
fi

echo "ok sparta_checks"
