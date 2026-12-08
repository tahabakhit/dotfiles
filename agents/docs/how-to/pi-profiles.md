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
  "defaultTools": ["read", "bash", "edit", "write", "+codemode"],
  "extensions": ["+builtin:mcp", "+builtin:codemode", "+builtin:tool-search", "-builtin:llama.cpp"]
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
