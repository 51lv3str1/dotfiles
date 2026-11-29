#!/bin/sh
. "$(dirname "$0")/lib/emit.sh"
# Blocks a design-gate submission, a commit, a push or a merge that carries
# no self-review evidence. The denial tells the model to do the review and
# resubmit, never to ask.

# Commands that publish work: a commit, a push or a merge.
publish_pattern='(^|[;&|[:space:]])(git( -C [^[:space:]]+)? (commit|push)|gh pr merge)([[:space:]]|$)'

# Bash commands that may write a file: editors run as scripts, file
# utilities, git commands that rewrite the tree, and any redirect that is
# not to /dev/null or another descriptor. A false match only asks for a
# fresh review; a miss would let a stale one pass.
writes='git (rm|mv|apply|checkout|restore) |sed -i|python3? |perl |\btee |\b(cp|mv|rm|touch|install) |>>? *(?!/dev/null|&)\S'

# Prints what the assistant itself wrote after the last file change in the
# transcript at $1: its prose and its Bash commands. Prose said just before a
# tool call is not in the transcript yet, so a review also counts when a Bash
# command carries it. Hook messages and denials quote the markers and are not
# the assistant's, so they never count. A command carrying the review is not
# a change, though its text names write commands.
review_since_last_change() {
  [ -r "$1" ] || return 0
  jq -rs --arg writes "$writes" '
    def blocks: if (.message.content | type) == "array" then .message.content[] else empty end;
    def bash_write: (.input.command // "") | test($writes) and (test("SELF-REVIEW:") | not);
    def change: .type == "assistant" and any(blocks; .type == "tool_use" and
      ((.name | test("^(Write|Edit|NotebookEdit)$")) or (.name == "Bash" and bash_write)));
    . as $all
    | ([range(length) | select($all[.] | change)] | last // -1) as $last
    | $all[$last + 1:][] | select(.type == "assistant") | blocks
    | if .type == "text" then .text
      elif .type == "tool_use" and .name == "Bash" then .input.command // empty
      else empty end' "$1" 2>/dev/null
}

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
  Bash)
    cmd=$(printf '%s' "$input" | jq -r '.tool_input.command // ""')
    printf '%s' "$cmd" | grep -Eq "$publish_pattern" || exit 0
    text=$(review_since_last_change "$(printf '%s' "$input" | jq -r '.transcript_path // ""')")
    ;;
  *) exit 0 ;;
esac
missing=""
for marker in SELF-REVIEW: CLAIMS: DUPLICATION: IMPACT: STRUCTURE:; do
  printf '%s' "$text" | grep -q "$marker" || missing="$missing $marker"
done
[ -z "$missing" ] && exit 0
reason="Blocked: this gate submission, commit, push or merge lacks self-review evidence (missing:$missing). Do the review yourself now, do not ask the owner: CLAIMS: every claim in specs/docs/commits/test names checked with rg or a probe; DUPLICATION: rg for an existing helper/const/literal for each new one; IMPACT: rg every changed name and message across src, tests, docs; STRUCTURE: functions <=30 lines, no nested blocks, multi-part bools in named fns, should_X_when_Y names, verb-first summaries. Fix what you find, then resubmit with a SELF-REVIEW: section holding those four labeled results and their command output."
emit_decision deny "$reason"
