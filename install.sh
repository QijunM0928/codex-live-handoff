#!/usr/bin/env bash
set -euo pipefail

ROOT="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)"
INSTALL_DIR="${INSTALL_DIR:-$HOME/.agents/skills/live-handoff}"

mkdir -p "$INSTALL_DIR"
cp -R "$ROOT/skill/." "$INSTALL_DIR/"
chmod +x "$INSTALL_DIR/scripts/"*

cat <<EOF
Installed live-handoff skill to:
$INSTALL_DIR

Use in Codex:
  cs
  cl
  cs -b
  cl -b
EOF
