#!/bin/sh
. "$(dirname "$0")/lib/emit.sh"
# Holds the model back once per turn, before it stops, until every factual
# claim in its reply is backed by a tool result from this turn.
input=$(cat)
active=$(printf '%s' "$input" | jq -r '.stop_hook_active // false')
[ "$active" = "true" ] && exit 0
reason="Before you stop: list every factual claim in your last reply (about files, code, commands, machines, accounts, repos, tools, what someone said). Each one must be backed by a tool result from this turn that you can point to (command output, file:line). Any claim without that evidence: verify it now with a tool call, or rewrite it as 'not verified' and say what you would check. An explanation of why something is so is a claim too. If every claim is already backed, end with no further reply."
emit_stop_block "$reason"
