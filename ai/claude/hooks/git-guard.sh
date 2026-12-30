#!/usr/bin/env bash
# Stops Claude from changing git history. It never prompts: a blocked command
# tells Claude why, and Claude carries on.
#
#   1. git push, mr commit/push/update: always blocked. Even a clone in /tmp can
#      push to GitHub, and mr acts on every repo.
#   2. git commit, merge, rebase, ...: blocked, unless the command writes out a
#      temp path to work in (cd /tmp/... or git -C /tmp/...).
#   3. Everything else is left to auto mode.
#
# It only matches text. It can't see inside scripts, it lets through a command
# that visits /tmp and then commits somewhere else, and it also blocks a command
# that merely mentions one of these.

block() { echo "$1" >&2; exit 2; }

cmd=$(jq -r '.tool_input.command // ""') || block "git-guard: can't read the command (is jq installed?)"
cmd=${cmd//$'\\\n'/ }              # join lines that end in a backslash

start='(^|[^[:alnum:]_-])'         # so "legit push" doesn't match
options=$'( +-[^|;&\n]*)? +'       # as in: git -C "some dir" --no-pager push
end='([^[:alnum:]_-]|$)'           # so "merge-base" doesn't match

always="$start(git${options}push|mr$options(commit|ci|record|push|up|update))$end"
history="${start}git$options(commit|ci|cm|pull|merge|rebase|cherry-pick|revert|reset|am|subtree|update-ref|filter-[a-z]+)$end"
in_temp=$'(cd|-C) +["\']?(/private)?(/tmp|/var/folders)/'

if [[ $cmd =~ $always ]]; then
  block "git push and mr commit/push/update are reserved for the user, in any repo."
elif [[ $cmd =~ $history && ! $cmd =~ $in_temp ]]; then
  block "Changing git history is reserved for the user. In a throwaway repo, write out its path: cd /tmp/... or git -C /tmp/..."
fi
