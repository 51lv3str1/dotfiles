#!/bin/sh
# Reminds the model, before anything that writes, to follow every rule file.
input=$(cat)
tool=$(printf '%s' "$input" | jq -r '.tool_name // ""')
case "$tool" in
  Bash)
    cmd=$(printf '%s' "$input" | jq -r '.tool_input.command // ""')
    printf '%s' "$cmd" | grep -Eq 'git (commit|push|tag|merge|rebase|filter-branch)|gh (issue|pr|api|project|repo|label|release)' || exit 0
    ;;
  Write|Edit|NotebookEdit) ;;
  *) exit 0 ;;
esac
msg="Before this write: everything it produces (files, code comments, specs, ADRs, commit messages, issues, PRs, comments, board items) must follow the repo's AGENTS.md and CLAUDE.md and the global ~/.claude/CLAUDE.md. In particular: no citation or name of any other repo, project, paper or URL unless the owner asked for it in that message; no attribution; English in the repo; the repo's naming, decomposition, comment and quality rules. Check the text against them now."
jq -n --arg m "$msg" '{hookSpecificOutput:{hookEventName:"PreToolUse",additionalContext:$m}}'
