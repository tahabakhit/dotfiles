# Set up Pi

Use Pi 1.6 or later and a stable [Dotfiles deployment checkout](../../../docs/setup.md#cut-over-an-existing-host).
Close Pi before changing its settings, then start a fresh session.

## Install the packages

After Pi initializes `~/.pi/agent/settings.json`, a full Dotfiles apply
installs `npm:@tahabakhit/pi-terminal-ui` once using `pi install`. It leaves
existing terminal UI registrations alone. To opt out, set `piTerminalUI = false`
in chezmoi's `[data]` table before applying. For a manual install, use
`pi install npm:@tahabakhit/pi-terminal-ui` and check with `pi list`.

Other Pi extensions are opt-in. Install only the packages you want using Pi’s
native package commands.

## Choose the defaults

Set these keys in `~/.pi/agent/settings.json` or through Pi's settings.
Keep the keys Pi already wrote.

```json
{
  "defaultProvider": "openai-codex",
  "defaultModel": "gpt-6.2-sol",
  "defaultThinkingLevel": "high",
  "defaultTools": ["read", "bash", "edit", "write", "codemode"],
  "extensions": ["builtin:mcp", "builtin:codemode", "+builtin:tool-search", "-builtin:llama.cpp"]
}
```

## Link the personal instructions

After Pi initializes its default home, use chezmoi to render global
instructions and link the provider-specific files to the deploy checkout.

```sh
chezmoi diff -- ~/.pi/agent/AGENTS.md ~/.pi/agent/CODEX.md ~/.pi/agent/CLAUDE.md ~/.pi/agent/agent-guidance.json
chezmoi apply -- ~/.pi/agent/AGENTS.md ~/.pi/agent/CODEX.md ~/.pi/agent/CLAUDE.md ~/.pi/agent/agent-guidance.json
chezmoi verify -- ~/.pi/agent/AGENTS.md ~/.pi/agent/CODEX.md ~/.pi/agent/CLAUDE.md ~/.pi/agent/agent-guidance.json
```

The guidance extension maps OpenAI and Codex models to `CODEX.md`, and
Claude models to `CLAUDE.md`.

## Optional Cowboy workflow

Install `npm:pi-cowboy` and `npm:openwiki` with Pi, and the
[shared skill](skills.md) named `cowboy`. Chezmoi manages the worker templates
in `~/.pi/agent/agents/` and `~/.pi/agent/orchestrators/task-branch.toml`.
Preview these directories and the Pi instructions before a scoped apply.

Keep `~/.pi/agent/pi-cowboy/config.json` local. Select the `task-branch`
orchestrator, a dedicated checkout root, clean Git checkouts and the host's
multiplexer. Disable implicit worker extensions. Use bare `builtin:codemode`
and `builtin:mcp` in Pi's extensions list for Cowboy's explicit launches.
Enable `codemode` alongside the standard tools with `codemode.mode` set to
`only`. The Architect needs the Hindsight extension registered as `pi.js`.
Configure approved web research through MCP. The Claude reviewer needs
Code Mode in the isolated launch environment; verify it rather than relying
on the interactive Claude profile. Set the global Cowboy entry
`harness.claude.env.CLAUDE_CODE_EXPERIMENTAL_CODE_MODE` to the string `"1"`.
Check the worker pane for the experimental Code Mode confirmation on every
launch. The Review template disables bundled skills and nonessential traffic
to prevent Claude account skill sync. This does not block project skills, so
the reviewer is instructed not to invoke skills.
This is not a sandbox: Cowboy's Claude launcher skips permission prompts.
Use it only for trusted checkouts with explicit authorization.

Test in a disposable Git repo from a fresh session. Check the seven roles in
`/cowboy spawn`, model availability, Code Mode, reporting and cleanup. Do not
enable a role if its required tools are unavailable. Worktrees and prompts
are not filesystem or network sandboxes.

## Start a review session

For a session that starts with read-only tools, no MCP, and only Pi
Terminal UI:

```sh
pi --no-extensions --no-mcp \
  -e npm:@tahabakhit/pi-terminal-ui \
  --tools read,grep,find,ls
```

This limits the default tools. It is not a sandbox.

## Move off an older installation

1. Close Pi, save a private copy of `~/.pi/agent/settings.json`, and run
   `pi list`. Record local package filters and the exact old sources.
2. For each local package that moved, run `pi remove <old-source>`. Leave
   third-party packages and any unrelated settings alone.
3. Install Terminal UI from npm if you want it. Reinstall any optional
   packages from their supported sources and restore their filters in
   `pi config`.
4. Run `pi list` and check that there is one registration per package.
   Start a fresh Pi session to verify the provider instructions and extensions.

To roll back, close Pi and restore the saved settings file. Keep the old
source available until the source and package cutovers both pass.
