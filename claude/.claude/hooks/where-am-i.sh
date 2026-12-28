#!/bin/sh
# Tells an agent session which machine it runs on and which one Diego is
# writing from, so it doesn't have to check.
#
#   where-am-i.sh        Claude Code and Codex (SessionStart, UserPromptSubmit): plain text
#   where-am-i.sh agy    Antigravity (PreInvocation): injectSteps JSON
#
# Prints the full line at session start, then nothing until Diego switches
# machines. The last known place is kept per session in ~/.cache/where-am-i/.
#
# Runs on every message on every machine: anything missing or broken must end in
# exit 0 with no text (exit 2 would block the message).

format=${1:-text}
input=$(cat 2>/dev/null)

say() {
  if [ "$format" = agy ]; then
    jq -cn --arg m "$1" '{injectSteps: [{systemMessage: {systemMessage: $m}}]}'
  else
    printf '%s\n' "$1"
  fi
  exit 0
}
quiet() {
  [ "$format" = agy ] && echo '{}'
  exit 0
}
lower() { tr '[:upper:]' '[:lower:]'; }

command -v jq >/dev/null 2>&1 || quiet

field() { printf '%s' "$input" | jq -r "$1" 2>/dev/null; }

# Antigravity calls this before every model call; only the first one in a turn
# follows a message from Diego
[ "$format" = agy ] && [ "$(field '.invocationNum // 0')" != 0 ] && quiet

here=$( (scutil --get LocalHostName || hostname -s || uname -n) 2>/dev/null | head -n 1 | lower)

# Where Diego is: the Rex app that owns this pane, else the SSH client
from=
via=
if [ -n "$REX_BLOCK" ]; then
  via=Rex
  rex_bin=$(command -v rex 2>/dev/null || echo "$REX_BIN_DIR/rex")
  owner=$("$rex_bin" --autostart=false --timeout 2s block inspect "$REX_BLOCK" --json 2>/dev/null |
    jq -r '.block.owner // empty' 2>/dev/null)
  [ -n "$owner" ] && from=$("$rex_bin" --autostart=false --timeout 2s client list --json 2>/dev/null |
    jq -r --arg o "$owner" '.clients[] | select(.client_id == $o) | .info
      | if .name == "muxrd" then "his Z Fold (Android, Muxr app)"
        elif (.platform // "" | test("^(ios|iphone|ipad)"; "i")) then "his iPhone (Rex app)"
        else .label // empty | ascii_downcase end' 2>/dev/null)
elif [ -n "$SSH_CONNECTION" ]; then
  via=SSH
  ip=${SSH_CONNECTION%% *}
  # Only tailnet addresses have a name; a LAN one is shown as it is
  from=$(tailscale whois --json "$ip" 2>/dev/null | jq -r '.Node.ComputedName // empty' 2>/dev/null | lower)
  from=${from:-$ip}
fi

id=$(field '.session_id // .conversationId // empty' | tr -cd 'A-Za-z0-9_-')
event=$(field '.hook_event_name // .hookEventName // empty')
dir=${XDG_CACHE_HOME:-$HOME/.cache}/where-am-i
state=$dir/${id:-none}
known=
[ "$event" != SessionStart ] && [ -n "$id" ] && known=$(cat "$state" 2>/dev/null)

if [ -n "$known" ]; then
  # Mid-session: only speak up when he is somewhere else for sure
  { [ -z "$from" ] || [ "$from" = "$known" ]; } && quiet
fi

if [ -n "$id" ]; then
  mkdir -p "$dir" 2>/dev/null
  printf '%s\n' "${from:-unknown}" 2>/dev/null >"$state"
  [ "$event" = SessionStart ] && find "$dir" -type f -mtime +30 -delete 2>/dev/null
fi

if [ -z "$from" ]; then
  place="Can't tell which machine Diego is writing from."
elif [ "$from" = "$here" ]; then
  place="Diego is writing from this same machine."
else
  place="Diego is writing from $from, through $via."
fi

if [ -n "$known" ] && [ "$known" != unknown ]; then
  say "Diego moved (was on $known). $place This replaces the earlier location."
fi
say "This session runs on $here. $place"
