#!/usr/bin/env bash
# Compile Sparta and its headless core test with the sibling native compiler.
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
echo "Built build/sparta and build/test_core"
