#!/usr/bin/env bash
# Repository test entry point. Delegates to tools/check.sh.
set -euo pipefail
ROOT=$(CDPATH= cd -- "$(dirname -- "$0")/.." && pwd)
exec "$ROOT/tools/check.sh" "$@"
