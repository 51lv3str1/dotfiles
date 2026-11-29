#!/bin/sh
# Denies a second Write, Edit or NotebookEdit of a file this session already
# changed until the model has written down the root cause and the defect
# class its change makes impossible: a repeat edit marks a patch on a patch.
# The transcript is written asynchronously, so the markers are looked for
# in every reply text since the last change to that file.
. "$(dirname "$0")/lib/emit.sh"
input=$(cat)
call_id=$(printf '%s' "$input" | jq -r '.tool_use_id // ""')
transcript=$(printf '%s' "$input" | jq -r '.transcript_path // ""')
[ -f "$transcript" ] || exit 0

# Markers the reply text since the file's last change must hold.
MARKERS='ROOT-CAUSE: DEFECT-CLASS:'

# Defines `changes`, over the whole transcript slurped: every content part
# in order, each tool_use flagged when it changed a file. A change is an
# earlier Write, Edit or NotebookEdit whose result was not an error
# (denied, rejected, failed); the one definition every query uses.
CHANGES_DEF='
  def changes:
    [.[] | select(.type == "user") | .message.content[]? | select(.type == "tool_result" and .is_error == true) | .tool_use_id] as $failed
    | [.[] | select(.type == "assistant") | .message.content[]?]
    | map(. + {change: (.type == "tool_use" and .id != $id
        and (.name == "Write" or .name == "Edit" or .name == "NotebookEdit")
        and (.id as $i | $failed | index($i) | not))});
  def target: .input.file_path // .input.notebook_path;
'

# Prints each file path an earlier change touched.
edited_paths() {
  jq -rs --arg id "$call_id" "$CHANGES_DEF"'changes[] | select(.change) | target' "$transcript" | sort -u
}

# Prints every reply text and Bash command written after the last change to
# $1. Prose said just before a tool call may not be in the transcript yet,
# so markers carried by a Bash command count too; hook output never does.
window_text() {
  jq -rs --arg id "$call_id" --arg path "$1" "$CHANGES_DEF"'
    changes as $parts
    | ([$parts | to_entries[] | select(.value.change and (.value | target) == $path) | .key] | max // -1) as $last
    | [$parts | to_entries[] | select(.key > $last) | .value
       | if .type == "text" then .text
         elif .type == "tool_use" and .name == "Bash" then .input.command // empty
         else empty end] | join("\n")
  ' "$transcript"
}

# Prints the earlier-changed path, read from stdin, that the current call
# changes again; prints nothing when it changes none of them.
repeated_path() {
  target=$(printf '%s' "$input" | jq -r '.tool_input.file_path // .tool_input.notebook_path // ""')
  grep -xF "$target"
}

path=$(edited_paths | repeated_path | head -n 1)
[ -n "$path" ] || exit 0
since_last_change=$(window_text "$path")
missing=""
for marker in $MARKERS; do
  printf '%s' "$since_last_change" | grep -qF "$marker" || missing="$missing $marker"
done
[ -z "$missing" ] && exit 0
emit_decision deny "Blocked: this changes a file you already changed this session, the mark of a patch on a patch (missing:$missing). Before retrying, write in your reply: ROOT-CAUSE: the model or assumption that produced the defect, traced in the code; DEFECT-CLASS: the class of defect and how this change makes the whole class impossible, not only this case. If the honest answer is that the previous change was a patch, replace that model instead of adjusting it again."
