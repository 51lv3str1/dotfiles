#!/bin/sh
# Blocks after a Rust file under src/ grows past the file cap of a repo
# whose AGENTS.md states it: a file that long holds two concepts.
# A code line holds a character outside comments: one left-to-right scan
# tracks nested /* */ blocks, // tails, strings, raw strings and chars.
. "$(dirname "$0")/lib/emit.sh"
MAX_CODE_LINES=200
RULE_TEXT="A file past ~$MAX_CODE_LINES lines"
file=$(jq -r '.tool_input.file_path // ""')
case "$file" in
  */src/*.rs) ;;
  *) exit 0 ;;
esac
[ -f "$file" ] || exit 0
root=$(git -C "$(dirname "$file")" rev-parse --show-toplevel 2>/dev/null) || exit 0
grep -qF "$RULE_TEXT" "$root/AGENTS.md" 2>/dev/null || exit 0
count=$(awk '
  function is_ident(ch) { return ch ~ /[A-Za-z0-9_]/ }
  # An r at i opens a raw string when it starts a token, alone or after
  # the b or c prefix of a byte or C raw string.
  function starts_raw(line, i,    before) {
    before = substr(line, i - 1, 1)
    if (!is_ident(before)) return 1
    return before ~ /[bc]/ && !is_ident(substr(line, i - 2, 1))
  }
  {
    line = $0; len = length(line); i = 1; code = 0
    while (i <= len) {
      c = substr(line, i, 1); two = substr(line, i, 2)
      if (depth) {
        if (two == "*/") { depth--; i += 2 } else if (two == "/*") { depth++; i += 2 } else i++
        continue
      }
      if (str) {
        code = 1
        if (raw == "" && c == "\\") { i += 2; continue }
        if (c == "\"" && substr(line, i + 1, length(raw)) == raw) { str = 0; i += 1 + length(raw); continue }
        i++; continue
      }
      if (two == "//") break
      if (two == "/*") { depth = 1; i += 2; continue }
      if (c ~ /[[:space:]]/) { i++; continue }
      code = 1
      if (c == "r" && starts_raw(line, i) && match(substr(line, i + 1), /^#*"/)) {
        raw = substr(line, i + 1, RLENGTH - 1); str = 1; i += 1 + RLENGTH; continue
      }
      if (c == "\"") { raw = ""; str = 1; i++; continue }
      if (c == "\x27" && substr(line, i + 1, 1) == "\\") { j = index(substr(line, i + 2), "\x27"); i += (j ? j + 2 : 2); continue }
      if (c == "\x27" && substr(line, i + 2, 1) == "\x27") { i += 3; continue }
      i++
    }
    if (code) n++
  }
  END { print n + 0 }' "$file")
[ "$count" -gt "$MAX_CODE_LINES" ] || exit 0
emit_post_block "$file has $count lines of code (cap ~$MAX_CODE_LINES, its repo's AGENTS.md): it holds two concepts; split it before going on."
