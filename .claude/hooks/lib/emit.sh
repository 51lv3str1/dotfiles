# Prints a hook's answer to Claude Code as the JSON it reads on stdout.
# Sourced by every shell hook; each function prints one answer shape.

# Allows, asks about or denies a PreToolUse call: $1 is the decision
# (allow, ask or deny), $2 the reason shown to the model.
emit_decision() {
  jq -n --arg d "$1" --arg r "$2" \
    '{hookSpecificOutput:{hookEventName:"PreToolUse",permissionDecision:$d,permissionDecisionReason:$r}}'
}

# Adds $1 to the model's context before a PreToolUse call runs.
emit_context() {
  jq -n --arg m "$1" '{hookSpecificOutput:{hookEventName:"PreToolUse",additionalContext:$m}}'
}

# Keeps the model from stopping, telling it $1.
emit_stop_block() {
  jq -n --arg r "$1" '{decision:"block",reason:$r}'
}

# Blocks after a PostToolUse call already ran, telling the model $1.
emit_post_block() {
  emit_stop_block "$1"
}
