# codex-live-handoff

Low-token live handoffs for Codex App and Codex CLI.

Codex sessions can get too large to transfer cleanly into a new session. This
skill avoids carrying old transcripts forward by writing a compact `live.md`
that focuses on the latest active task.

## What It Does

- Saves a detailed cold backup at `.omc/handoffs/latest.md`.
- Saves a compact live handoff at `.omc/handoffs/live.md`.
- Supports branch/PR scopes at `.omc/handoffs/scopes/<scope>/live.md`.
- Loads the compact handoff into a new session with `cl`.
- Works in Codex App because it is an explicit skill/script workflow, not a hook.

## Requirements

- Node.js
- Bash
- `npx --yes continues`
- Codex session history available locally

## Install

```bash
git clone https://github.com/YOUR_NAME/codex-live-handoff.git
cd codex-live-handoff
bash install.sh
```

By default this installs the skill to:

```text
~/.agents/skills/live-handoff
```

Override:

```bash
INSTALL_DIR=~/.codex/skills/live-handoff bash install.sh
```

## Usage

Before ending a session:

```text
cs
```

Start a new session:

```text
cl
```

For branch/PR work:

```text
cs -b
cl -b
```

For explicit scope:

```text
cs -s pr-123
cl -s pr-123
```

If your Codex environment does not auto-trigger short skill names, invoke the
skill name explicitly:

```text
live-handoff cs -b
live-handoff cl -b
```

## File Model

```text
.omc/handoffs/latest.md
.omc/handoffs/live.md
.omc/handoffs/scopes/<branch-or-scope>/live.md
```

`latest.md` may be long and is for fallback inspection. `live.md` is compact and
is the default new-session entry point.

## Tuning

```bash
export CODEX_HANDOFF_DIR=.omc/handoffs
export CODEX_HANDOFF_LOAD_MAX_CHARS=8000
export CODEX_HANDOFF_LIVE_MAX_CHARS=6000
```

## Notes

Codex CLI hooks can work, but Codex App/Desktop may not trigger CLI hook files.
This project intentionally uses explicit commands so the same workflow works in
Codex App and CLI.
