#!/bin/sh
# Holds the model back once per turn when its last reply breaks the owner's
# reply rules: more than one question, or longer than the word budget.
. "$(dirname "$0")/lib/emit.sh"
input=$(cat)
[ "$(printf '%s' "$input" | jq -r '.stop_hook_active // false')" = "true" ] && exit 0
transcript=$(printf '%s' "$input" | jq -r '.transcript_path // ""')
[ -f "$transcript" ] || exit 0

# Word budget of a reply; longer answers need the owner to have asked.
max_words=150

# Prints the last reply's prose: code fences, inline code and URLs hold
# commands and syntax (Rust's `?`, `?a=1`), not questions or prose.
last_prose() {
  jq -rs '[.[] | select(.type == "assistant") | .message.content[]? | select(.type == "text") | .text] | last // ""' "$1" |
    awk '/^[[:space:]]*```/{f=!f; next} !f' |
    sed -E 's/`[^`]*`//g; s#[a-z]+://[^[:space:]]+##g'
}

prose=$(last_prose "$transcript")
# A question ends in `?` followed by a space or the end of a line.
questions=$(printf '%s\n' "$prose" | grep -Eo '\?([[:space:]]|$)' | wc -l)
words=$(printf '%s' "$prose" | wc -w)

problems=""
[ "$questions" -gt 1 ] && problems="$problems more than one question ($questions);"
[ "$words" -gt "$max_words" ] && problems="$problems $words words (budget $max_words);"
[ -z "$problems" ] && exit 0

emit_stop_block "Your last reply breaks the owner's reply rules:$problems Rewrite it: one question at most, lead with the one-line conclusion, cut recaps, restated rationale and lists nobody asked for. If the owner explicitly asked for detail, keep it and end with no further reply."
