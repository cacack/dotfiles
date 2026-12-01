# Claude Code is pinned by mise (config.desktop.toml): block its own updater,
# including `claude update`, but keep plugin marketplaces auto-updating.
export DISABLE_UPDATES=1
export FORCE_AUTOUPDATE_PLUGINS=1

# Ignore mouse clicks (keep wheel scrolling), so a click that only focuses the
# pane does not pick the option under the pointer in a choice picker.
export CLAUDE_CODE_DISABLE_MOUSE_CLICKS=1
