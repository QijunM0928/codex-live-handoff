---
name: live-handoff
description: Save and load compact Codex session handoffs. Use when the user says cs, cl, live-handoff, handoff, context switch, export context, transfer context, 准备切会话, 导出上下文, 载入上下文, 读取交接, or 交接.
argument-hint: "cs [-b|-s name] | cl [-b|-s name] | save/load"
level: 2
triggers:
  - cs
  - cl
  - live-handoff
  - handoff
  - context switch
  - export context
  - transfer context
  - 准备切会话
  - 导出上下文
  - 载入上下文
  - 读取交接
  - 交接
---

# Live Handoff

Create and load compact cross-session handoffs for Codex App and Codex CLI.

Use this explicit skill workflow when hooks are unavailable or unreliable. It
keeps two files:

- `.omc/handoffs/latest.md`: detailed cold backup from `continues inspect`
- `.omc/handoffs/live.md`: compact recent-task handoff loaded into new sessions

For branch or PR work, use scoped live handoffs:

```text
.omc/handoffs/scopes/<scope>/live.md
```

## Fast Commands

Before ending the old session:

```bash
bash scripts/cs
```

At the start of the new session:

```bash
bash scripts/cl
```

Branch-scoped:

```bash
bash scripts/cs -b
bash scripts/cl -b
```

Explicit scope:

```bash
bash scripts/cs -s pr-123
bash scripts/cl -s pr-123
```

When invoking from an agent, resolve `scripts/*` relative to the directory that
contains this `SKILL.md`. For example:

```bash
bash /path/to/live-handoff/scripts/cs -b
bash /path/to/live-handoff/scripts/cl -b
```

## Behavior

`cs` saves:

1. A detailed `latest.md` using `npx --yes continues inspect`.
2. A compact `live.md` focused on the most recent non-handoff user task.

`cl` loads:

1. The compact `live.md`.
2. A short instruction to continue from that handoff and avoid old transcripts.

Do not read old session transcripts unless `live.md` is insufficient.

## Options

- `-b`, `--branch`: use current git branch as scope
- `-s`, `--scope <name>`: use explicit scope
- `--session <id>`: inspect a specific Codex session
- `--preset minimal|standard|verbose|full`: detailed handoff preset
- `--max-chars <n>`: load output cap, default `8000`
- `--live-max-chars <n>`: compact live cap, default `6000`

Environment:

- `CODEX_HANDOFF_DIR`: default `.omc/handoffs`
- `CODEX_HANDOFF_LATEST`: default `.omc/handoffs/latest.md`
- `CODEX_HANDOFF_LOAD_MAX_CHARS`: default `8000`
- `CODEX_HANDOFF_LIVE_MAX_CHARS`: default `6000`
