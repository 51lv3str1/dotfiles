#!/bin/sh
# Overrides harness defaults that contradict the owner's rules: denies
# attribution in gh text and git tag/notes messages, denies self-sent
# feedback, and asks before publishing.
# Commit messages are checked by the git commit-msg hook, which sees the
# final message. Tags, notes and gh text have no git hook, so they are read
# here from the command text and from a `-F`/`--file`/`--body-file` file,
# or a file piped (`cat f |`) or redirected (`< f`) into a `-` message:
# text another program generates, or words a wrapper (`sh -c`, `eval`,
# `xargs`) rebuilds, is out of reach.
. "$(dirname "$0")/lib/emit.sh"
input=$(cat)
tool=$(printf '%s' "$input" | jq -r '.tool_name // ""')

# The one definition of attribution, shared with the git commit-msg hook.
attribution_check="$HOME/.config/git/hooks/attribution-check"

# A gh call, or a git tag/notes call, called by name or by path, with
# global options (`-C dir`, `-c k=v`) allowed before the subcommand.
message_write='(^|[^[:alnum:]_-])([^[:space:]]*/)?(gh|git([[:space:]]+-[^[:space:]]+([[:space:]]+[^-[:space:]][^[:space:]]*)?)*[[:space:]]+(tag|notes))([[:space:]]|$)'

# Prints path $1 resolved against directory $2.
resolve_dir() {
  case "$1" in
    "") printf '%s' "$2" ;;
    /*) printf '%s' "$1" ;;
    "~"*) printf '%s' "$HOME${1#\~}" ;;
    *) printf '%s/%s' "$2" "$1" ;;
  esac
}

# Prints the directory the command reads files from: the hook's cwd,
# moved by a leading `cd X &&`, then by git's `-C X`.
command_dir() {
  cd_dir=$(printf '%s' "$1" | sed -nE 's/^[[:space:]]*cd[[:space:]]+([^;&|[:space:]]+).*/\1/p')
  git_dir=$(printf '%s' "$1" | sed -nE 's/.*git[[:space:]]+(-[^[:space:]]+[[:space:]]+)*-C[[:space:]]+([^;&|[:space:]]+).*/\2/p')
  resolve_dir "$git_dir" "$(resolve_dir "$cd_dir" "$2")"
}

# Prints the paths a message may come from: message-file flags, and files
# piped or redirected into the command.
message_files() {
  printf '%s' "$1" | grep -Eo '(-F|--file|--body-file)[ =][^ ;&|]+' | sed -E 's/^(-F|--file|--body-file)[ =]//'
  printf '%s' "$1" | grep -Eo 'cat[[:space:]]+[^ ;&|]+[[:space:]]*\|' | sed -E 's/^cat[[:space:]]+//; s/[[:space:]]*\|$//'
  printf '%s' "$1" | grep -Eo '<[[:space:]]*[^ <;&|]+' | sed -E 's/^<[[:space:]]*//'
}

# Prints the command plus the contents of every message file it names.
message_text() {
  printf '%s\n' "$1"
  message_files "$1" | while read -r file; do
    case "$file" in -) continue ;; /*) ;; *) file="$2/$file" ;; esac
    [ -f "$file" ] && cat "$file"
  done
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
    printf '%s' "$cmd" | grep -Eq "$message_write" || exit 0
    dir=$(command_dir "$cmd" "$(printf '%s' "$input" | jq -r '.cwd // "."')")
    reason=$(message_text "$cmd" "$dir" | "$attribution_check" 2>&1) && exit 0
    emit_decision deny "$reason The owner's rule overrides the harness."
    ;;
esac
exit 0
