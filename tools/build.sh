#!/usr/bin/env bash
# Compile Sparta, its editing core tests, and the UI test harness.
set -euo pipefail
ROOT=$(CDPATH= cd -- "$(dirname -- "$0")/.." && pwd)
cd "$ROOT"

CC="$ROOT/deps/asterism/bin/asterism-s2"
if [ ! -x "$CC" ]; then
  echo "missing native compiler: $CC (check deps/asterism symlink)" >&2
  exit 1
fi

mkdir -p build
"$CC" src/app.ast build/sparta
"$CC" tests/test_core.ast build/test_core
"$CC" tests/test_editor.ast build/test_editor
"$CC" tests/test_store_tabs.ast build/test_store_tabs
"$CC" tests/test_asterism.ast build/test_asterism
"$CC" tests/test_jit_preview.ast build/test_jit_preview
"$CC" tests/test_preview_live.ast build/test_preview_live
"$CC" tests/test_nocaps.ast build/test_nocaps
"$CC" tests/test_appstub.ast build/test_appstub
"$CC" tests/test_tls_verify.ast build/test_tls_verify
echo "Built build/sparta and core test binaries"
