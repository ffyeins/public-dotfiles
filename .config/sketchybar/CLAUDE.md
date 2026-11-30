# Sketchybar Configuration

[SketchyBar](https://felixkratz.github.io/SketchyBar/) bar that shows
[AeroSpace](https://github.com/nikitabobko/AeroSpace) workspaces with app icons.
It only shows workspaces. Nothing else is enabled.

The native macOS menu bar is **not** hidden (`_HIHideMenuBar = 0`), so this bar
sits *below* it (items report `y=24` on the built-in display). It is a second
strip, not a menu-bar replacement. AeroSpace's `gaps.outer.top` (main = 32)
leaves room for it.

**The visual design is final.** Changes should be optimization, bug fixes or
cleanup only, unless the user asks otherwise.

## Files

- `sketchybarrc`: entry point. Sets bar and item defaults, then sources
  `items/spaces.sh`. `items/front_app.sh` is commented out (disabled on
  purpose).
- `colors.sh`: color exports.
  - Workspace items use `WHITE`, `EMPTY_TEXT_COLOR`, `SELECTED_BG_COLOR`,
    `SELECTED_TEXT_COLOR` and `UNFOCUSED_BG_COLOR`.
  - `BAR_COLOR`, `ITEM_BG_COLOR` and `ACCENT_COLOR` only feed the item
    defaults and the disabled front_app item.
  - The bar color (`0x15000000`) is hard-coded in `sketchybarrc`.
- `items/spaces.sh`: runs once at load.
  1. `aerospace list-workspaces --all --format
     '%{workspace}|%{monitor-appkit-nsscreen-screens-id}'` gives every
     workspace and its display.
  2. Adds one `space.<ws>` item per workspace, all at `center`. Workspace `0`
     is moved after `9`.
  3. Adds the hidden `space_trigger` item, subscribed to
     `aerospace_workspace_change front_app_switched space_windows_change
     system_woke display_change`, with `plugins/aerospace.sh` as its script.
  4. Triggers `aerospace_workspace_change RESET=1` once, so the handler does
     the initial styling from scratch.
- `plugins/aerospace.sh`: the event handler. See "Handler design" below.
- `plugins/icon_builder.sh`: `build_all_workspace_icons` turns `list-windows`
  output into `WS_ICONS_<ws>` globals (deduped, max 5 icons, no overflow
  marker). An icon string is non-empty exactly when the workspace has windows.
  It skips the `icon_map` lookup for repeated apps and full workspaces.
- `plugins/icon_map_fn.sh`: generated `icon_map` function (see Fonts). It
  sets `icon_result` to a `:ligature:`, with `:default:` for unknown apps.
- `plugins/front_app.sh`: handler for the disabled front_app item.

## Item styling

The workspace number is the item's `icon` (Roboto Mono Bold 16). App icons
are the `label` (sketchybar-app-font 16). Pills are 24 px tall with 5 px
corner radius.

| State | Background | Text |
|---|---|---|
| Visible on some monitor | `SELECTED_BG_COLOR` opaque white | `SELECTED_TEXT_COLOR` 75% black |
| Not visible, has windows | `UNFOCUSED_BG_COLOR` 25% dark teal | `WHITE` |
| Not visible, empty | `UNFOCUSED_BG_COLOR` | `EMPTY_TEXT_COLOR` 38% white |

Every visible workspace gets the same style. There is no separate style for
the focused one.

Color format is `0xAARRGGBB`. Animation durations are frames at 60 Hz
(`5` = 83 ms).

## AeroSpace integration

`~/dotfiles/.config/aerospace/aerospace.toml` (and `aerospace-work/`) fire
`aerospace_workspace_change` in two places:

- from `exec-on-workspace-change`;
- after each `move-node-to-workspace` binding, because moving a window doesn't
  change the focused workspace.

The `FOCUSED_WORKSPACE`/`PREV_WORKSPACE` values they pass are unused.

Each `startup.sh` runs `brew services restart sketchybar` after AeroSpace
starts. This matters because sketchybar's login launch can come up before the
AeroSpace server.

`%{monitor-appkit-nsscreen-screens-id}` is documented by AeroSpace as matching
the NSScreen ordering sketchybar uses for `display=`.

## Bash

Scripts run under macOS `/bin/bash` 3.2:

- No associative arrays: `declare -A` is an error.
- Non-numeric array subscripts silently become index 0. Per-workspace data
  uses dynamic variable names (`printf -v`, `${!var}`) instead.
- `[[ ]]` and process substitution are fine.

## Handler design (`plugins/aerospace.sh`)

Each `aerospace` CLI call costs about 11 ms (about 6 ms of that is client
startup), and AeroSpace may still be busy right after a switch. So the
handler avoids AeroSpace queries wherever it can.

**State file.** `$TMPDIR/sketchybar-spaces.state` holds one
`ws|visible|display|icons` line per item, recording what each item currently
shows. sketchybar's `TMPDIR` is the per-user `/var/folders/.../T/`. Only
items whose state changed are sent, in one call:

- `--animate sin 5` for items that become visible;
- `--animate tanh 5` for the rest.

Most events (an app switch, for example) send nothing at all. The file is
replaced atomically (write to a temp file, then `mv`).

**Fast path.** `exec-on-workspace-change` passes `FOCUSED_WORKSPACE`, so
the handler applies the switch straight from the state file, with no query:
the focused workspace becomes the visible one on its display. Then it
verifies with one `list-workspaces` query. A wrong guess is corrected about
13 ms later, within a frame.

**Queries per event.** Each event queries only what it can change:

| Event | Queries |
|---|---|
| Switch (`FOCUSED_WORKSPACE` set) | `list-workspaces` (verify only) |
| `aerospace_workspace_change` without it (move-node bindings), `front_app_switched`, `space_windows_change` | `list-windows` |
| `display_change`, `system_woke`, `RESET=1`, missing state | both, in parallel |

The icon map (1,860 lines) is only sourced when window data is queried.

**`RESET=1`.** `items/spaces.sh` sends this at load, because it recreates
the items with default styling. It makes the handler ignore the state file.
Trigger variables apply to that one event only (tested: `FOCUSED_WORKSPACE`
and `RESET` don't carry over to later events).

**Measured** (2026-11-30, 30 runs, sketchybar stubbed). The old handler did
2 queries for every event and took about 33 ms before its sketchybar call.

| Case | Time |
|---|---|
| Switch, until first sketchybar call | 7–13 ms |
| Switch, whole run with verify | ~21 ms |
| Window or app event | ~23 ms |
| Monitor event | ~33 ms |

Bash micro-optimizations don't matter at this scale. A former "compile into
one file" build step measured 0 ms gain and was removed.

## Known limitations

- An item changed from outside the handler (a manual `sketchybar --set`)
  stays wrong until its state changes or the bar reloads, because unchanged
  items aren't re-sent. To force a full re-send, run `sketchybar --trigger
  aerospace_workspace_change RESET=1`.
- A workspace that doesn't exist when the bar loads gets no item until the
  next reload. All configured workspaces exist at load.
- Workspace names must be valid shell variable-name characters (state is
  kept in `ST_*_<ws>` / `WS_ICONS_<ws>` variables).
- `front_app_switched` usually changes nothing: `space_windows_change` covers
  window open and close, and with diffing an app switch sends nothing. It
  still costs about 23 ms of background CPU per app switch. It's kept as a
  safety net; remove it only after testing app launches that AeroSpace routes
  to another workspace.
- `display_change` is documented as "active display changed", not hotplug.
  Hotplug is still handled: monitor events, `system_woke` and every workspace
  switch (its verify query) re-check displays and re-set `display=`. Window
  and app events reuse displays from the state file.
- `PREV_WORKSPACE` (passed by `aerospace.toml`) is unused.

## Fonts / updating app icons

`icon_map_fn.sh` and the installed font must come from the **same**
`kvndrsslr/sketchybar-app-font` version. Currently both are **v3.0.5**: the
font from the Homebrew cask `font-sketchybar-app-font`, and the map from that
release's `icon_map.sh` asset.

When the cask is upgraded:

1. Check the version with `brew list --cask --versions font-sketchybar-app-font`.
2. Download `icon_map.sh` from
   `https://github.com/kvndrsslr/sketchybar-app-font/releases/download/v<version>/icon_map.sh`.
3. Replace the function in `plugins/icon_map_fn.sh` with the part between
   `### START-OF-ICON-MAP` and `### END-OF-ICON-MAP`, renaming `__icon_map` to
   `icon_map`.
4. Update the version in the header comment.
5. Run `sketchybar --reload`.

A map older than the font mostly works. Icons upstream has renamed won't
render until the map is synced.

## Reloading

Run `sketchybar --reload`. After changing `aerospace.toml`, also reload
AeroSpace (service mode: alt-shift-; then esc).
