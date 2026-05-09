#!/usr/bin/env bash
set -euo pipefail

PRESET="verbose"
OUTPUT="${CODEX_HANDOFF_LATEST:-.omc/handoffs/latest.md}"
SESSION_ID=""
USE_ALL=0
MODE="save"
WRITE_LIVE=0
SCOPE=""
MAX_CHARS="${CODEX_HANDOFF_LOAD_MAX_CHARS:-8000}"
LIVE_MAX_CHARS="${CODEX_HANDOFF_LIVE_MAX_CHARS:-6000}"
HANDOFF_DIR="${CODEX_HANDOFF_DIR:-.omc/handoffs}"

usage() {
  cat <<'USAGE'
Usage:
  live-handoff save [options]
  live-handoff load [options]
  live-handoff [--write] [options]
  live-handoff --load [options]

Options:
  -w, --write                 Save compact live.md in addition to latest.md.
  -l, --load                  Load live.md into the current context.
  -b, --branch                Scope by current git branch.
  -s, --scope <name>          Scope by explicit name.
  --session <id>              Use a specific Codex session id.
  --preset <name>             continues preset: minimal, standard, verbose, full.
  --output <path>             Detailed handoff output path.
  --all                       Search all sessions, not only current directory.
  --max-chars <n>             Max chars printed by load mode.
  --live-max-chars <n>        Max chars written to compact live.md.

Short forms:
  cs [-b|-s name]             Save latest.md and compact live.md.
  cl [-b|-s name]             Load compact live.md.
USAGE
}

safe_scope_name() {
  node -e '
const raw = process.argv[1] || "";
const cleaned = raw.trim().replace(/[^A-Za-z0-9._-]+/g, "-").replace(/^[.-]+|[.-]+$/g, "").slice(0, 80);
process.stdout.write(cleaned || "default");
' "$1"
}

resolve_scope() {
  if [[ -z "$SCOPE" ]]; then
    printf ''
    return 0
  fi
  if [[ "$SCOPE" == "branch" ]]; then
    local branch
    branch="$(git branch --show-current 2>/dev/null || true)"
    [[ -n "$branch" ]] || branch="no-branch"
    safe_scope_name "$branch"
    return 0
  fi
  safe_scope_name "$SCOPE"
}

live_path() {
  local resolved_scope
  resolved_scope="$(resolve_scope)"
  if [[ -n "$resolved_scope" ]]; then
    printf '%s/scopes/%s/live.md' "$HANDOFF_DIR" "$resolved_scope"
  else
    printf '%s/live.md' "$HANDOFF_DIR"
  fi
}

write_compact_live() {
  local source_md="$1"
  local target_md="$2"
  local abs_output="$3"
  local abs_live="$4"

  node - "$source_md" "$target_md" "$abs_output" "$abs_live" "$SESSION_ID" "$SCOPE" "$LIVE_MAX_CHARS" "$(pwd)" <<'NODE'
const fs = require("fs");

const [sourcePath, targetPath, absOutput, absLive, sessionId, scope, maxCharsRaw, workspace] = process.argv.slice(2);
const maxChars = Number(maxCharsRaw) || 6000;
const source = fs.readFileSync(sourcePath, "utf8");

function section(name) {
  const escaped = name.replace(/[.*+?^${}()|[\]\\]/g, "\\$&");
  const re = new RegExp(`(?:^|\\n)## ${escaped}\\n+([\\s\\S]*?)(?=\\n## |\\n# |$)`, "m");
  const m = source.match(re);
  return m ? m[1].trim() : "";
}

function tableValue(label) {
  const re = new RegExp(`\\| \\*\\*${label.replace(/[.*+?^${}()|[\]\\]/g, "\\$&")}\\*\\* \\| ([^|]+)\\|`);
  const m = source.match(re);
  return m ? m[1].trim() : "";
}

function stripNoise(text) {
  const block = (tag) => new RegExp(`<${tag}[^>]*>[\\s\\S]*?<\\/${tag}>`, "g");
  return text
    .replace(/```[\\s\\S]*?```/g, "")
    .replace(block("skill"), "")
    .replace(block("system-reminder"), "")
    .replace(block("ctx-switch-live-handoff"), "")
    .replace(block("codex-rolling-handoff"), "")
    .replace(block("turn_aborted"), "")
    .replace(block("hook_prompt"), "")
    .trim();
}

function entries(role) {
  const out = [];
  const re = new RegExp(`### ${role}[^\\n]*\\n+([\\s\\S]*?)(?=\\n### |\\n## |$)`, "g");
  for (const m of source.matchAll(re)) out.push({ index: m.index || 0, text: m[1] || "" });
  return out;
}

function isHandoffText(text) {
  return /^ctx-switch|^ctxs\b|^ctxl\b|^cs\b|^cl\b|^live-handoff/i.test(text)
    || /ctx-switch|ctxs -b|ctxl -b|cs -b|cl -b|live-handoff|handoff|交接|切会话|已保存.*handoff/i.test(text);
}

function recentGoalEntry() {
  const useful = entries("User")
    .map((entry) => ({ ...entry, text: stripNoise(entry.text).trim() }))
    .filter((entry) => entry.text)
    .filter((entry) => !isHandoffText(entry.text))
    .filter((entry) => !/^<[^>]+>[\s\S]*<\/[^>]+>$/.test(entry.text));
  return useful.length ? useful[useful.length - 1] : null;
}

function assistantStateAfter(goalEntry) {
  const start = goalEntry ? goalEntry.index : 0;
  const useful = entries("Assistant")
    .filter((entry) => entry.index > start)
    .map((entry) => stripNoise(entry.text).trim())
    .filter(Boolean)
    .filter((text) => !isHandoffText(text));
  return {
    latest: useful.length ? useful[useful.length - 1] : "",
    all: useful.join("\n"),
  };
}

function lines(text, limit = 12) {
  return text
    .split(/\n+/)
    .map((line) => line.trim())
    .filter(Boolean)
    .filter((line) => !line.startsWith("### Lifecycle"))
    .filter((line) => !line.startsWith("{"))
    .slice(0, limit);
}

function verificationLines(text) {
  return lines(text, 20)
    .filter((line) => /test|测试|verify|验证|success|成功|installed|安装|enabled|启用|切换|passed|failed/i.test(line))
    .slice(-6);
}

function filesModified() {
  const files = new Set();
  for (const m of source.matchAll(/(?:^|\n)(?:[-*]\s+)?((?:\/Users\/|\.\/|[A-Za-z0-9_.-]+\/)[^\n`|]*\.[A-Za-z0-9]{1,8})(?=$|\n|\s)/g)) {
    const value = m[1].trim();
    if (!value.includes(".omc/handoffs") && !value.includes(".jsonl")) files.add(value);
  }
  return [...files].slice(0, 12);
}

function bulletize(items, fallback = "- None recorded.") {
  if (!items.length) return fallback;
  return items.map((item) => `- ${item.replace(/\s+/g, " ").trim()}`).join("\n");
}

function clip(text, n) {
  text = text.replace(/\s+\n/g, "\n").trim();
  if (text.length <= n) return text;
  return text.slice(0, Math.max(0, n - 20)).trimEnd() + "\n...[trimmed]";
}

const summary = stripNoise(section("Summary").replace(/^>\s?/gm, ""));
const current = stripNoise(section("Current State"));
const changed = filesModified();
const goalEntry = recentGoalEntry();
const stateAfterGoal = assistantStateAfter(goalEntry);
const cleanSummary = /ctx-switch|ctxs|ctxl|cs|cl|live-handoff|handoff|交接|切会话/i.test(summary) ? "" : summary;
const goal = (goalEntry && goalEntry.text) || cleanSummary || tableValue("Thread Name") || "Continue the latest active task from this project.";
const state = stateAfterGoal.latest || current || "No recent assistant state extracted. Use Source handoff if needed.";
const verification = verificationLines(stateAfterGoal.all);
const blockers = [];
if (goalEntry && source.slice(goalEntry.index).includes("<turn_aborted>")) {
  blockers.push("The task was interrupted after the recent goal; verify whether any background commands are still running before continuing.");
}

const repo = tableValue("Repository");
const branch = (repo.match(/`([^`]+)`/) || [])[1] || "";

let doc = `# Live Handoff

Updated: ${new Date().toISOString()}
Workspace: ${workspace}
${scope ? `Scope: ${scope}\n` : ""}${branch ? `Branch: ${branch}\n` : ""}Source session: ${sessionId}
Source handoff: ${absOutput}

## Recent Task Goal
${clip(goal, 900)}

## Current State
${bulletize(lines(state, 8), "- No current state extracted.")}

## Changed Files
${bulletize(changed)}

## Verification
${bulletize(verification, "- Not extracted automatically. Check Source handoff if verification details matter.")}

## Blockers / Risks
${bulletize(blockers, "- None extracted automatically. Carry forward only if mentioned in Current State.")}

## Next Steps
- Continue from the Recent Task Goal and Current State above.
- Prefer project files and this live handoff over old session transcripts.
- Open Source handoff only if this compact live handoff is insufficient.

## Cold References
- Detailed handoff: ${absOutput}
- Live handoff: ${absLive}
`;

if (doc.length > maxChars) {
  doc = doc.slice(0, Math.max(0, maxChars - 140)).trimEnd() + `\n\n...[live handoff trimmed to ${maxChars} chars]\n\n## Cold References\n- Detailed handoff: ${absOutput}\n- Live handoff: ${absLive}\n`;
}

fs.writeFileSync(targetPath, doc, "utf8");
NODE
}

if [[ $# -gt 0 ]]; then
  case "$1" in
    save)
      MODE="save"
      WRITE_LIVE=1
      shift
      ;;
    load)
      MODE="load"
      shift
      ;;
  esac
fi

while [[ $# -gt 0 ]]; do
  case "$1" in
    --load|-l)
      MODE="load"
      shift
      ;;
    --live|--write|-w)
      WRITE_LIVE=1
      shift
      ;;
    --scope|-s)
      SCOPE="${2:-}"
      shift 2
      ;;
    --branch|-b)
      SCOPE="branch"
      shift
      ;;
    --max-chars)
      MAX_CHARS="${2:-}"
      shift 2
      ;;
    --live-max-chars)
      LIVE_MAX_CHARS="${2:-}"
      shift 2
      ;;
    --preset)
      PRESET="${2:-}"
      shift 2
      ;;
    --session)
      SESSION_ID="${2:-}"
      shift 2
      ;;
    --output)
      OUTPUT="${2:-}"
      shift 2
      ;;
    --all)
      USE_ALL=1
      shift
      ;;
    -h|--help)
      usage
      exit 0
      ;;
    *)
      echo "Unknown argument: $1" >&2
      usage >&2
      exit 2
      ;;
  esac
done

case "$PRESET" in
  minimal|standard|verbose|full) ;;
  *)
    echo "Invalid --preset: $PRESET" >&2
    exit 2
    ;;
esac

for numeric in "$MAX_CHARS" "$LIVE_MAX_CHARS"; do
  case "$numeric" in
    ''|*[!0-9]*)
      echo "Invalid numeric argument: $numeric" >&2
      exit 2
      ;;
  esac
done

if [[ "$MODE" == "load" ]]; then
  LIVE_PATH="$(live_path)"
  ABS_LIVE="$(node -e 'const path=require("path"); process.stdout.write(path.resolve(process.argv[1]))' "$LIVE_PATH")"
  if [[ ! -f "$LIVE_PATH" ]]; then
    cat <<EOF
No live handoff found at:
${ABS_LIVE}

To create it in the previous session, run:
live-handoff save${SCOPE:+ --scope $SCOPE}
EOF
    exit 1
  fi

  node -e '
const fs = require("fs");
const path = process.argv[1];
const max = Number(process.argv[2]);
let text = fs.readFileSync(path, "utf8");
if (text.length > max) {
  text = text.slice(0, Math.max(0, max - 90)).trimEnd() + "\n...[truncated by live-handoff load; inspect the file directly if needed]\n";
}
console.log(`<live-handoff path="${path}">`);
console.log(text.trimEnd());
console.log("</live-handoff>");
console.log("");
console.log("Instruction:");
console.log("Continue from this handoff. Do not read old session transcripts unless this live handoff is insufficient. First state the continuation point you understand, then proceed with the next user instruction.");
' "$ABS_LIVE" "$MAX_CHARS"
  exit 0
fi

mkdir -p "$(dirname "$OUTPUT")"

if [[ -z "$SESSION_ID" ]]; then
  LIST_ARGS=(list --source codex --limit 20 --json)
  [[ "$USE_ALL" -eq 1 ]] && LIST_ARGS+=(--all)

  SESSIONS_JSON="$(npx --yes continues "${LIST_ARGS[@]}")"
  SESSION_ID="$(printf '%s' "$SESSIONS_JSON" | node -e '
const fs = require("fs");
const input = fs.readFileSync(0, "utf8");
let sessions;
try {
  sessions = JSON.parse(input);
} catch (err) {
  console.error("Failed to parse continues JSON:", err.message);
  process.exit(3);
}
if (!Array.isArray(sessions) || sessions.length === 0) {
  console.error("No Codex sessions found. Try --all or pass --session <id>.");
  process.exit(4);
}
const cwd = process.cwd();
const exact = sessions.find(s => s.cwd === cwd);
const chosen = exact || sessions[0];
if (!chosen || !chosen.id) {
  console.error("No usable Codex session id found.");
  process.exit(5);
}
process.stdout.write(chosen.id);
')"
fi

npx --yes continues inspect "$SESSION_ID" --preset "$PRESET" --write-md "$OUTPUT" >/tmp/live-handoff-continues.log

ABS_OUTPUT="$(node -e 'const path=require("path"); process.stdout.write(path.resolve(process.argv[1]))' "$OUTPUT")"

LIVE_INFO=""
if [[ "$WRITE_LIVE" -eq 1 ]]; then
  LIVE_PATH="$(live_path)"
  mkdir -p "$(dirname "$LIVE_PATH")"
  ABS_LIVE="$(node -e 'const path=require("path"); process.stdout.write(path.resolve(process.argv[1]))' "$LIVE_PATH")"
  write_compact_live "$OUTPUT" "$LIVE_PATH" "$ABS_OUTPUT" "$ABS_LIVE"
  LIVE_INFO="
Live handoff:
${ABS_LIVE}
"
fi

cat <<EOF
live-handoff complete

Session ID:
$SESSION_ID

Detailed handoff:
${ABS_OUTPUT}
${LIVE_INFO}

Load in the new Codex session:
live-handoff load${SCOPE:+ --scope $SCOPE}
EOF
