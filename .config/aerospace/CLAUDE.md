# AeroSpace config

- `aerospace.toml`: the config (`~/.config/aerospace` links here).
- `startup.sh`: run by `after-startup-command`; opens iTerm and Firefox
  windows and moves them to their workspaces. Notes in `tmux-startup.md`.
- `../aerospace-work/`: the work variant, with the same workspaces and
  bindings. Ask whether a change should go there too.
- `../sketchybar/`: shows the workspaces; see its `CLAUDE.md`.

## Use docs for the installed version

The website documents the latest release, which can be ahead of the
installed one. Check `aerospace --version` first (0.20.3-Beta as of
2026-12-18, when the latest was 0.22.2-Beta).

Docs that match the installed version:

- `man aerospace-<command>` or `aerospace <command> --help`
- `/Applications/AeroSpace.app/Contents/Resources/default-config.toml`
- Guide at a tag:
  `https://github.com/nikitabobko/AeroSpace/blob/v<version>/docs/guide.adoc`

Not in 0.20.3 (added in 0.21 or 0.22):

- Shell operators (`;`, `&&`, `||`, `|`) in bindings. Use an array of
  commands instead.
- `if = 'test ...'` in `on-window-detected`, and the `test`, `test-not`,
  `true`, `false`, `eval` and `echo` commands. Use `[[on-window-detected]]`
  with `if.app-id`, `if.window-title-regex-substring`, etc.
- `auto-reload-config`, `focus-follows-mouse`, `subscribe`, `run-callback`,
  `reload-config --warnings-as-errors`.
- `layout --workspace`, `--root`, `--fail-if-noop`,
  `--for-next-detected-window`. In 0.20.3, `layout` exits 1 when the window
  already has that layout.

## Documentation references

Main docs

- Guide: https://nikitabobko.github.io/AeroSpace/guide
- Commands: https://nikitabobko.github.io/AeroSpace/commands
- Goodies: https://nikitabobko.github.io/AeroSpace/goodies
- Default config: https://github.com/nikitabobko/AeroSpace/blob/main/docs/config-examples/default-config.toml
- i3-like config example: https://github.com/nikitabobko/AeroSpace/blob/main/docs/config-examples/i3-like-config-example.toml
- Doc sources (AsciiDoc): https://github.com/nikitabobko/AeroSpace/tree/main/docs
- Repo: https://github.com/nikitabobko/AeroSpace
- Releases: https://github.com/nikitabobko/AeroSpace/releases

Key guide sections

- Config location: https://nikitabobko.github.io/AeroSpace/guide#config-location
- Binding modes: https://nikitabobko.github.io/AeroSpace/guide#binding-modes
- Key mapping: https://nikitabobko.github.io/AeroSpace/guide#key-mapping
- config-version: https://nikitabobko.github.io/AeroSpace/guide#config-version
- Tree / layouts: https://nikitabobko.github.io/AeroSpace/guide#tree
- Normalization: https://nikitabobko.github.io/AeroSpace/guide#normalization
- Floating windows: https://nikitabobko.github.io/AeroSpace/guide#floating-windows
- Virtual workspaces: https://nikitabobko.github.io/AeroSpace/guide#emulation-of-virtual-workspaces
- Callbacks: https://nikitabobko.github.io/AeroSpace/guide#callbacks
- on-window-detected: https://nikitabobko.github.io/AeroSpace/guide#on-window-detected-callback
- Environment variables: https://nikitabobko.github.io/AeroSpace/guide#environment-variables
- Multiple monitors: https://nikitabobko.github.io/AeroSpace/guide#multiple-monitors
- Dialog heuristics: https://nikitabobko.github.io/AeroSpace/guide#dialog-heuristics
- Socket protocol: https://nikitabobko.github.io/AeroSpace/guide#socket-protocol
- Deprecations: https://nikitabobko.github.io/AeroSpace/guide#deprecations

Commands

Every command has an anchor on the commands page:
`https://nikitabobko.github.io/AeroSpace/commands#<command>`, for example
https://nikitabobko.github.io/AeroSpace/commands#move-node-to-workspace.

Commands (latest release; check `man` for the installed version): balance-sizes, close,
close-all-windows-but-current, config, debug-windows, echo, enable, eval,
exec-and-forget, false, flatten-workspace-tree, focus, focus-back-and-forth,
focus-monitor, fullscreen, join-with, layout, list-apps, list-exec-env-vars,
list-modes, list-monitors, list-windows, list-workspaces,
macos-native-fullscreen, macos-native-minimize, mode, move, move-mouse,
move-node-to-monitor, move-node-to-workspace, move-workspace-to-monitor,
reload-config, resize, run-callback, split, subscribe, summon-workspace, swap,
test, test-not, trigger-binding, true, volume, workspace,
workspace-back-and-forth.

## Working on this config

- Validate: `aerospace reload-config --dry-run --no-gui` (no output and exit
  0 means OK). Apply: `aerospace reload-config --no-gui`.
- See how AeroSpace treats open windows:
  `aerospace list-windows --all --format '%{window-layout} | %{app-bundle-id} | %{window-title}'`
- To add a workspace, change four places: `persistent-workspaces`,
  `[workspace-to-monitor-force-assignment]`, `alt-<key> = 'workspace X'` and
  the `alt-shift-<key>` move binding with its sketchybar trigger. Then
  reload AeroSpace and run `sketchybar --reload`. Sketchybar only shows
  workspaces that exist when it loads.

## Floating windows

Windows tile by default; exceptions float. AeroSpace floats windows without
an enabled fullscreen button (most dialogs and settings windows) on its own,
except for apps exempted in `isDialogHeuristic`
(`Sources/AppBundle/model/AxUiElementWindowType.swift`). Of the installed
apps, those are iTerm2, kitty, Alacritty, VS Code, Chrome and Activity
Monitor.

Rules for `on-window-detected`:

- An app whose windows are all small: match on app ID alone.
- An app with both kinds of windows: app ID plus an anchored title regex.
- Never match on title alone. Firefox window titles are the active tab's
  title, so a page called "Settings" would float a browser window.
- Some windows get their title only after they appear, so test each title
  rule. Rules run only on new windows: close and reopen the window to test.

`alt-shift-f` floats or re-tiles the focused window, but AeroSpace forgets
that once the window closes. When the same window needs floating again, add
a rule for it. Scripts to remember manually floated windows were considered
and rejected: the window tiles before the script floats it (visible
flicker), and only the app or title can be remembered, not the window.

This directory is copied to the public dotfiles repo on sync. Don't store
window titles or anything private here.
