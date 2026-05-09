#!/usr/bin/env bash
set -euo pipefail

ROOT="$(cd "$(dirname "${BASH_SOURCE[0]}")/.." && pwd)"

bash -n "$ROOT/skill/scripts/live-handoff.sh"
bash -n "$ROOT/skill/scripts/cs"
bash -n "$ROOT/skill/scripts/cl"

tmp="$(mktemp -d)"
trap 'rm -rf "$tmp"' EXIT

mkdir -p "$tmp/.omc/handoffs"
cat > "$tmp/.omc/handoffs/live.md" <<'EOF'
# Live Handoff

## Recent Task Goal
- Smoke test
EOF

(
  cd "$tmp"
  "$ROOT/skill/scripts/cl" --max-chars 500 >/tmp/live-handoff-smoke.out
)

grep -q "Smoke test" /tmp/live-handoff-smoke.out
echo "smoke ok"
