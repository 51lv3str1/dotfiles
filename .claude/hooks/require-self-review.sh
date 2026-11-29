#!/bin/sh
# Blocks a design-gate submission that carries no self-review evidence.
# The denial tells the model to do the review and resubmit, never to ask.
input=$(cat)
tool=$(printf '%s' "$input" | jq -r '.tool_name // ""')
case "$tool" in
  Agent)
    kind=$(printf '%s' "$input" | jq -r '.tool_input.subagent_type // ""')
    [ "$kind" = "design-gate" ] || exit 0
    text=$(printf '%s' "$input" | jq -r '.tool_input.prompt // ""')
    ;;
  SendMessage)
    text=$(printf '%s' "$input" | jq -r '.tool_input.message // ""')
    printf '%s' "$text" | grep -Eq 'PASS ?/ ?BLOCK|PASS or BLOCK' || exit 0
    ;;
  *) exit 0 ;;
esac
missing=""
for marker in SELF-REVIEW: CLAIMS: DUPLICATION: IMPACT: STRUCTURE:; do
  printf '%s' "$text" | grep -q "$marker" || missing="$missing $marker"
done
[ -z "$missing" ] && exit 0
reason="Blocked: gate submission lacks self-review evidence (missing:$missing). Do the review yourself now, do not ask the owner: CLAIMS: every claim in specs/docs/commits/test names checked with rg or a probe; DUPLICATION: rg for an existing helper/const/literal for each new one; IMPACT: rg every changed name and message across src, tests, docs; STRUCTURE: functions <=30 lines, no nested blocks, multi-part bools in named fns, should_X_when_Y names, verb-first summaries. Fix what you find, then resubmit with a SELF-REVIEW: section holding those four labeled results and their command output."
jq -n --arg r "$reason" '{hookSpecificOutput:{hookEventName:"PreToolUse",permissionDecision:"deny",permissionDecisionReason:$r}}'
