#!/bin/bash

# Event handler for the hidden space_trigger item (see items/spaces.sh).
#
# Speed design (AeroSpace queries are the main cost, ~11 ms each):
# - $STATE records what every space.<ws> item currently shows
#   (visible|display|icons). Only items whose state changed are sent to
#   sketchybar, so most events end without a sketchybar call.
# - A workspace switch (exec-on-workspace-change passes FOCUSED_WORKSPACE) is
#   applied from $STATE at once, with no AeroSpace query, then verified.
# - Each event queries only what it can change: a switch doesn't move windows,
#   and opening/closing/moving windows doesn't change which workspaces are
#   visible or which display they are on.
# - RESET=1 (the trigger sent by items/spaces.sh at load) ignores $STATE,
#   because the items were just recreated.

STATE="${TMPDIR:-/tmp}/sketchybar-spaces.state"

FAST=""; Q_WS=""; Q_WIN=""
case "$SENDER" in
  aerospace_workspace_change)
    # From exec-on-workspace-change (has FOCUSED_WORKSPACE), a
    # move-node-to-workspace binding or items/spaces.sh (both don't)
    if [ -n "$FOCUSED_WORKSPACE" ]; then FAST=1; Q_WS=1; else Q_WIN=1; fi ;;
  front_app_switched|space_windows_change) Q_WIN=1 ;;
  system_woke|display_change) Q_WS=1; Q_WIN=1 ;;
  *) exit 0 ;;
esac

source "$CONFIG_DIR/colors.sh"

HIGHLIGHT_ARGS=()
DEHIGHLIGHT_ARGS=()

# Load $STATE into ST_VIS_<ws>, ST_DISP_<ws>, ST_ICONS_<ws> and ST_ORDER.
read_state() {
  local ws vis disp icons
  ST_ORDER=""
  [ -r "$STATE" ] || return 1
  while IFS='|' read -r ws vis disp icons; do
    [ -z "$ws" ] && continue
    printf -v "ST_VIS_$ws" '%s' "$vis"
    printf -v "ST_DISP_$ws" '%s' "$disp"
    printf -v "ST_ICONS_$ws" '%s' "$icons"
    ST_ORDER+="$ws "
  done < "$STATE"
  [ -n "$ST_ORDER" ]
}

# Atomic replace, so a concurrent run never reads a half-written file.
write_state() {
  local ws v d i out=""
  for ws in $ST_ORDER; do
    v="ST_VIS_$ws"; d="ST_DISP_$ws"; i="ST_ICONS_$ws"
    out+="$ws|${!v}|${!d}|${!i}"$'\n'
  done
  printf '%s' "$out" > "$STATE.$$" && mv -f "$STATE.$$" "$STATE"
}

# update <ws> <visible> <display> <icons>: if that differs from what the item
# shows, record it and queue the item's --set.
update() {
  local ws=$1 vis=$2 disp=$3 icons=$4
  local v="ST_VIS_$1" d="ST_DISP_$1" i="ST_ICONS_$1"
  [ "${!v}" = "$vis" ] && [ "${!d}" = "$disp" ] && [ "${!i}" = "$icons" ] && return
  printf -v "$v" '%s' "$vis"
  printf -v "$d" '%s' "$disp"
  printf -v "$i" '%s' "$icons"

  # Hide label (app icons) if workspace is empty; widen icon padding to compensate
  local label_drawing=off icon_pad_right=8
  if [ -n "$icons" ]; then
    label_drawing=on
    icon_pad_right=2
  fi
  # display= follows the workspace's current monitor (handles monitor hotplug)
  local common=(display="$disp" label="$icons" label.drawing=$label_drawing icon.padding_right=$icon_pad_right)

  if [ "$vis" = "true" ]; then
    # Visible workspace: white bg, dark text
    HIGHLIGHT_ARGS+=(--set "space.$ws" background.color=$SELECTED_BG_COLOR icon.color=$SELECTED_TEXT_COLOR label.color=$SELECTED_TEXT_COLOR "${common[@]}")
  elif [ -z "$icons" ]; then
    # Empty workspace: dim text
    DEHIGHLIGHT_ARGS+=(--set "space.$ws" background.color=$UNFOCUSED_BG_COLOR icon.color=$EMPTY_TEXT_COLOR label.color=$EMPTY_TEXT_COLOR "${common[@]}")
  else
    # Non-empty, not visible: bright text
    DEHIGHLIGHT_ARGS+=(--set "space.$ws" background.color=$UNFOCUSED_BG_COLOR icon.color=$WHITE label.color=$WHITE "${common[@]}")
  fi
}

# Send queued changes in one call: sin for snappy highlight, tanh for smooth dehighlight
apply() {
  local args=()
  [ ${#HIGHLIGHT_ARGS[@]} -gt 0 ] && args+=(--animate sin 5 "${HIGHLIGHT_ARGS[@]}")
  [ ${#DEHIGHLIGHT_ARGS[@]} -gt 0 ] && args+=(--animate tanh 5 "${DEHIGHLIGHT_ARGS[@]}")
  HIGHLIGHT_ARGS=()
  DEHIGHLIGHT_ARGS=()
  [ ${#args[@]} -gt 0 ] && sketchybar "${args[@]}"
}

# The focused workspace becomes the visible one on its display; nothing else changes.
fast_switch() {
  local f=$FOCUSED_WORKSPACE ws d i
  local fd="ST_DISP_$f"
  fd=${!fd}
  [ -z "$fd" ] && return 1
  for ws in $ST_ORDER; do
    d="ST_DISP_$ws"; i="ST_ICONS_$ws"
    if [ "$ws" = "$f" ]; then
      update "$ws" true "${!d}" "${!i}"
    elif [ "${!d}" = "$fd" ]; then
      update "$ws" false "${!d}" "${!i}"
    fi
  done
}

# No usable state: do everything from scratch
if [ -n "$RESET" ] || ! read_state; then
  FAST=""; Q_WS=1; Q_WIN=1
  ST_ORDER=""
fi

if [ -n "$FAST" ] && fast_switch; then
  apply
  write_state
fi

# Query AeroSpace for what this event can change (in parallel if both)
WS_FORMAT='%{workspace}|%{workspace-is-visible}|%{monitor-appkit-nsscreen-screens-id}'
WIN_FORMAT='%{workspace}|%{app-name}'
if [ -n "$Q_WS" ] && [ -n "$Q_WIN" ]; then
  exec 3< <(aerospace list-workspaces --all --format "$WS_FORMAT")
  ALL_WINDOWS=$(aerospace list-windows --all --format "$WIN_FORMAT") || exit 0
  # read -d '' slurps all lines; returns 1 at EOF, so || true
  read -r -d '' WORKSPACES <&3 || true
  exec 3<&-
elif [ -n "$Q_WS" ]; then
  WORKSPACES=$(aerospace list-workspaces --all --format "$WS_FORMAT")
else
  ALL_WINDOWS=$(aerospace list-windows --all --format "$WIN_FORMAT") || exit 0
fi
# AeroSpace not reachable (e.g. not started yet): leave the bar as it is.
[ -n "$Q_WS" ] && [ -z "$WORKSPACES" ] && exit 0

if [ -n "$Q_WIN" ]; then
  # Only window data needs the (large) icon map
  source "$CONFIG_DIR/plugins/icon_builder.sh"
  build_all_workspace_icons "$ALL_WINDOWS"   # sets WS_ICONS_<ws>
fi

# Re-read: a concurrent run may have changed the items meanwhile
[ -z "$RESET" ] && read_state

if [ -z "$Q_WS" ]; then
  # Visibility and displays didn't change: take them from the state
  WORKSPACES=""
  for ws in $ST_ORDER; do
    v="ST_VIS_$ws"; d="ST_DISP_$ws"
    WORKSPACES+="$ws|${!v}|${!d}"$'\n'
  done
fi

NEW_ORDER=""
while IFS='|' read -r ws vis disp; do
  [ -z "$ws" ] && continue
  if [ -n "$Q_WIN" ]; then i="WS_ICONS_$ws"; else i="ST_ICONS_$ws"; fi
  update "$ws" "$vis" "$disp" "${!i}"
  NEW_ORDER+="$ws "
done <<< "$WORKSPACES"
ST_ORDER=$NEW_ORDER

apply
write_state
