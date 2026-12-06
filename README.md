# Schlep

Persistent, pay-as-you-go cloud boxes that run Claude Code, driven from a Claude Code plugin.
Launch plan: https://claude.ai/artifact/6H7dxjNnZKThKsK2dA3fGv

## Layout

| Path | What |
| --- | --- |
| `.claude-plugin/`, `skills/` | The `schlep` Claude Code plugin (`/schlep:up`, `ls`, `login`, `sleep`, `down`) |
| `src/schlep/detect.py` | Autodetects repo, stack, setup, tests, Docker, env var names; picks a box size |
| `src/schlep/cli.py` | `schlep` CLI the skills call |
| `src/schlep/api/` | FastAPI control plane, Postgres models, credit ledger, metering |
| `src/schlep/api/providers/` | `BoxProvider` backends: `fake` (local) and `sprites` (Fly Sprites) |

## Run locally

```bash
uv venv && uv pip install -e '.[dev]'
docker compose up -d db            # or any local Postgres
cp .env.example .env
python -m schlep.api.initdb
uvicorn schlep.api.main:app --reload
curl -XPOST localhost:8000/v1/dev/users -H 'content-type: application/json' -d '{"github_login":"me"}'
export SCHLEP_API=http://localhost:8000 SCHLEP_TOKEN=<token>
schlep detect && schlep up
```

Try the plugin: `claude --plugin-dir /path/to/schlep`, then `/schlep:up`.

Tests: `pytest` (SQLite by default; set `SCHLEP_TEST_DATABASE_URL` to run against Postgres).

## Compliance rules (from Anthropic's Claude Code legal page)

- Install Claude Code only with the official installer; never modify it or remove sign-in methods.
- Users sign in on the box themselves via Anthropic's flow. The control plane never reads `~/.claude`.
- Bill compute only. Never pay for, resell or proxy Claude usage.
- Say "runs Claude Code" in plain text; never use Claude or Anthropic in our names or logos.
