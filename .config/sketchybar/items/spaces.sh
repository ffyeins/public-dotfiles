#!/bin/bash

sketchybar --add event aerospace_workspace_change

# One item per AeroSpace workspace. The handler (plugins/aerospace.sh) restyles
# them and keeps each item's display= in sync on every event, so the display
# set here only matters for the first paint.
#
# %{monitor-appkit-nsscreen-screens-id} uses NSScreen ordering, which matches
# sketchybar's display arrangement-id (per `aerospace list-monitors --help`).
#
# Workspace 0 is moved after 9 but before the letter workspaces
# (aerospace sorts 0 first).
ARGS=()
while IFS='|' read -r sid display_id; do
  [ -z "$sid" ] && continue
  ARGS+=(--add item space.$sid center                              \
         --set space.$sid icon="$sid"                              \
                          icon.align=center                        \
                          icon.padding_left=8                      \
                          icon.padding_right=8                     \
                          padding_left=5                           \
                          padding_right=5                          \
                          display="$display_id"                    \
                          background.drawing=on                    \
                          background.color=$UNFOCUSED_BG_COLOR     \
                          label.drawing=off                        \
                          label.font="sketchybar-app-font:Regular:16.0" \
                          label.padding_left=8                     \
                          label.padding_right=8                    \
                          label.y_offset=0                         \
                          click_script="aerospace workspace $sid")
done <<< "$(aerospace list-workspaces --all --format '%{workspace}|%{monitor-appkit-nsscreen-screens-id}' | awk '
  /^0\|/ { zero=$0; next }
  /^[A-Za-z]/ && zero != "" { print zero; zero="" }
  { print }
  END { if (zero != "") print zero }
')"

# Hidden item that runs the event handler. Events:
#   aerospace_workspace_change: workspace switch / window moved (aerospace.toml)
#   front_app_switched, space_windows_change: windows opened or closed
#   system_woke, display_change: monitors may have changed
ARGS+=(--add item space_trigger center \
       --set space_trigger drawing=off \
                           script="$PLUGIN_DIR/aerospace.sh" \
       --subscribe space_trigger aerospace_workspace_change front_app_switched space_windows_change system_woke display_change)

sketchybar "${ARGS[@]}"

# Let the event handler do the initial styling (avoids duplicating its logic here).
# RESET=1: the items were just (re)created, so the handler's saved state is void.
sketchybar --trigger aerospace_workspace_change RESET=1
