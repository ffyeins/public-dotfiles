#!/bin/bash
source "$CONFIG_DIR/plugins/icon_map_fn.sh"

# Build icon strings for ALL workspaces in one pass from pre-fetched window data.
# Input: output of `aerospace list-windows --all --format '%{workspace}|%{app-name}'`
# Sets globals: WS_ICONS_<ws> (space-separated, deduplicated, at most 5 icons;
# non-empty exactly when the workspace has windows, since icon_map always
# returns an icon) and WS_ICON_COUNT_<ws>.
# Uses printf -v for dynamic variable assignment (no eval, no subprocess).
build_all_workspace_icons() {
  local all_windows="$1"
  local seen=$'\n' ws app var_icons var_count current_icons current_count sep

  while IFS='|' read -r ws app; do
    [ -z "$ws" ] && continue

    # Skip the icon_map lookup for an app already handled on this workspace
    [[ "$seen" == *$'\n'"$ws|$app"$'\n'* ]] && continue
    seen+="$ws|$app"$'\n'

    var_icons="WS_ICONS_${ws}"
    var_count="WS_ICON_COUNT_${ws}"
    current_icons="${!var_icons}"
    current_count="${!var_count:-0}"
    [ "$current_count" -ge 5 ] && continue

    icon_map "$app"
    # Different apps can share an icon (e.g. :default:); icons are
    # colon-delimited, so the substring test can't false-match.
    if [[ "$current_icons" != *"$icon_result"* ]]; then
      sep=""
      [ -n "$current_icons" ] && sep=" "
      printf -v "WS_ICONS_${ws}" "%s%s%s" "$current_icons" "$sep" "$icon_result"
      printf -v "WS_ICON_COUNT_${ws}" "%d" "$(( current_count + 1 ))"
    fi
  done <<< "$all_windows"
}
