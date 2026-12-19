#!/usr/bin/env bash
# Launch the native Accretion/Vulkan Wayland Sparta window.
# Usage: tools/run.sh [max_frames] [workspace_dir] [theme_file] [repo_dir]
# max_frames 0 (default) runs interactively until the window is closed or Esc.
# repo_dir (optional) opens the app directly in repository workspace mode.
set -euo pipefail
ROOT=$(CDPATH= cd -- "$(dirname -- "$0")/.." && pwd)
cd "$ROOT"

"$ROOT/tools/build.sh" >/dev/null

ACC="$ROOT/deps/accretion/bin"
SPV="$ACC/shaders/accretion_ui.spv"
NREF="$ACC/shaders/accretion_ui.nref"
THEME="$ACC/themes/dark.m10theme"
FRAMES="${1:-0}"
WORKSPACE="${2:-$ROOT/workspace}"
THEME="${3:-$THEME}"
REPO="${4:-}"

exec "$ROOT/build/sparta" "$SPV" "$NREF" "$THEME" "$FRAMES" "$WORKSPACE" "$REPO"
