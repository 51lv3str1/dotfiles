#!/bin/sh
# Before the model hands a blocked or failed tool call back to the owner,
# makes it check whether the owner already asked for that action.
. "$(dirname "$0")/lib/emit.sh"
. "$(dirname "$0")/lib/reread.sh"
event=$(jq -r '.hook_event_name // "PostToolUseFailure"')
emit_event_context "$event" "A tool call was blocked or failed. $reread_rule"
