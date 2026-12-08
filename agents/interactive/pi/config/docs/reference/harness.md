# Pi Config reference

## Settings and instructions

Pi's `pi install`, `pi remove` and `pi config` write package entries and filters to its settings. [Set up Pi](../../../../../docs/how-to/pi-profiles.md) lists the default settings and links the [`profile/`](../../profile/) files `AGENTS.md`, `CODEX.md`, `CLAUDE.md` and `agent-guidance.json` into the agent directory.

Pi normally reads its config from `~/.pi/agent`; set `PI_CODING_AGENT_DIR` to test elsewhere. The guidance extension maps OpenAI and Codex models to `CODEX.md`, and Claude and Claude Code models to `CLAUDE.md`. The installed guidance extension may use `$HOME/.pi/agent` for its own global file lookup.

## Upgrade and rollback

See [Set up Pi](../../../../../docs/how-to/pi-profiles.md#move-off-an-older-installation). Update third-party packages with `pi update`.
