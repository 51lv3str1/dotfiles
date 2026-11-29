#!/bin/sh
# Overrides harness defaults that contradict the owner's rules: denies a
# git or gh write whose message carries an attribution trailer or
# signature, denies self-sent feedback, and asks before publishing.
. "$(dirname "$0")/lib/emit.sh"
input=$(cat)
tool=$(printf '%s' "$input" | jq -r '.tool_name // ""')

# Forms an attribution takes in a commit, PR or issue text; bare words such
# as a `.claude/` path are not attribution and must pass.
signature='co-authored-by:|generated (with|by) |🤖|noreply@anthropic\.com'

# Prints the command plus the contents of any message file it passes
# (`-F`/`--file` for git, `--body-file` for gh), where a trailer can hide.
message_text() {
  printf '%s\n' "$1"
  printf '%s' "$1" | grep -Eo '(-F|--file|--body-file)[ =][^ ;&|]+' |
    sed -E 's/^(-F|--file|--body-file)[ =]//' |
    while read -r file; do [ -f "$file" ] && cat "$file"; done
}

case "$tool" in
  SendFeedback)
    emit_decision deny "Blocked: never send feedback unless the owner asked for it in that same message."
    ;;
  Artifact|mcp__claude_ai_Claude_Docs__*)
    action=$(printf '%s' "$input" | jq -r '.tool_input.action // "publish"')
    case "$action" in read|list|quickstart) exit 0 ;; esac
    emit_decision ask "Publishing sends content to an external service; the owner approves it."
    ;;
  Bash)
    cmd=$(printf '%s' "$input" | jq -r '.tool_input.command // ""')
    printf '%s' "$cmd" | grep -Eq 'git (commit|tag|notes)|gh (pr|issue|release) |gh api' || exit 0
    message_text "$cmd" | grep -Eiq "$signature" || exit 0
    emit_decision deny "Blocked: attribution found (a Co-Authored-By trailer, a 'Generated with' line, a bot emoji or a vendor noreply address). The owner's rule overrides the harness: remove it and retry."
    ;;
esac
exit 0
