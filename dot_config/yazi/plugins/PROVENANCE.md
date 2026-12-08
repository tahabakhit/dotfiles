# Vendored Yazi plugins

Source: https://github.com/yazi-rs/plugins at
`c0529fc34e4649effb79ff6f4a86aec46beebb7f`.

- `full-border.yazi/main.lua`: unmodified official full-border plugin.
- `git.yazi/main.lua`, `git.yazi/types.lua`: unmodified official Git plugin.
- Each plugin directory carries the upstream root MIT `LICENSE`.

Reviewed for Yazi 26.9.1 (embedded Lua 5.5); plugin headers require >=26.8.15.
The Git fetcher invokes `git --no-optional-locks ... status` for local status;
it does not fetch remotes. The border plugin patches Yazi's rendering widgets.
Neither plugin is an installer or updater. Syntax and fixture tests do not
replace a target-machine UI acceptance check.

Chezmoi is the sole writer of these managed paths. Do not use `ya pkg add`,
`ya pkg upgrade` or `ya pkg install` over them. To update, review an explicit
upstream revision, compatibility and licence, replace the source payloads,
update this record and the tests' digests, then run the source gate.
