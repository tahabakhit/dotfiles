-- Key bindings (tmux-style prefix ctrl+b) and per-project palette actions.
rex.bind("ctrl+t", "client.tab.new")
rex.bind("ctrl+e", "client.tab.new")
rex.bind("alt+right", "client.tab.next")
rex.bind("alt+left", "client.tab.previous")
rex.bind("ctrl+b>r", "client.config.reload")
rex.bind("ctrl+b>ctrl+b", "pane.send_key", { key = "ctrl+b" })

require("projects")

