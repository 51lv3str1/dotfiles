#!/usr/bin/env python3
"""Find duplicated code and duplicated flows in a git repo's Rust files.

Two scans run over the tracked and untracked (not ignored) `.rs` files:

- copies: blocks of at least MIN_COPY_LINES lines that are the same once
  whitespace and comments are dropped;
- flows: blocks of at least MIN_FLOW_LINES statement lines (MIN_TEST_FLOW_LINES
  when a copy lives under a `tests/` dir) that are the
  same once variables, strings and numbers are masked: the functions,
  methods and macros a block calls stay, so a copy that calls the same
  things in the same order under other names matches. Declarative lines (attributes, struct fields,
  enum variants, lone delimiters) are left out of this scan: they repeat
  by nature.

Only blocks with at least one copy touching a line changed against HEAD
are reported, so old duplication elsewhere never blocks new work.

As a PreToolUse hook (--hook) it reads the tool call on stdin and denies a
`git commit` while either scan finds something. Run without --hook from a
repo to print the findings against HEAD, or against a given base revision
(`clone_scan.py origin/dev`).
"""
import collections
import json
import pathlib
import re
import subprocess
import sys

MIN_COPY_LINES = 6
MIN_FLOW_LINES = 6
# Tests repeat the arrange-act-assert shape by design, so a flow there
# must run longer before it counts as a copy.
MIN_TEST_FLOW_LINES = 10

IDENT = re.compile(r"\b[A-Za-z_][A-Za-z0-9_]*\b(?!\s*[(!])")
STRING = re.compile(r'"(?:[^"\\]|\\.)*"')
NUMBER = re.compile(r"\b\d[\d_]*\b")
KEYWORDS = set(
    """as async await break const continue crate dyn else enum extern false fn for if impl in
    let loop match mod move mut pub ref return self Self static struct super trait true type
    unsafe use where while Some None Ok Err""".split()
)
TRIVIAL = {"", "{", "}", "(", ")", "[", "]", "};", "),", "})", "],", "},", "]);", "));"}
DECLARATIVE = re.compile(
    r"^(#!?\[.*\]?|(pub(\([a-z]+\))? )?I: .*,?|I,|I \{|I\(|I \{ I: I \},?|I::I \{|\.\.|I: I"
    r"|(pub(\([a-z]+\))? )?(const|static) I: .*|\|? ?(Self|I)::I( \{ \.\. \}|\(I\))?( => .*)?,?)$"
)
SKIPPED_PREFIXES = ("use ", "pub use ", "pub(crate) use ", "mod ", "pub mod ", "pub(crate) mod ", "pub(super) mod ", "#[path", "//")


def git(repo, *args):
    return subprocess.run(
        ["git", "-C", str(repo), *args], capture_output=True, text=True, check=True
    ).stdout


def rust_files(repo):
    listed = git(repo, "ls-files", "--cached", "--others", "--exclude-standard", "*.rs")
    return [repo / name for name in listed.splitlines() if (repo / name).is_file()]


def changed_lines(repo, base):
    """Returns, per file, the line numbers that differ from `base`; a file
    git does not track yet counts as wholly changed, as None."""
    changed: dict[pathlib.Path, set[int] | None] = collections.defaultdict(set)
    path = None
    for line in git(repo, "diff", base, "-U0", "--no-color", "--", "*.rs").splitlines():
        if line.startswith("+++ "):
            path = None if line == "+++ /dev/null" else repo / line[6:]
        elif line.startswith("@@") and path is not None:
            start, _, count = line.split("+", 1)[1].split(" ", 1)[0].partition(",")
            first, length = int(start), int(count or 1)
            lines = changed[path]
            if lines is not None:
                lines.update(range(first, first + length))
    for name in git(repo, "ls-files", "--others", "--exclude-standard", "*.rs").splitlines():
        changed[repo / name] = None
    return changed


def normalize(line, masked):
    text = line.strip()
    if not text or text.startswith(SKIPPED_PREFIXES):
        return ""
    text = text.split(" //", 1)[0].strip()
    if masked:
        text = STRING.sub("S", text)
        text = NUMBER.sub("N", text)
        text = IDENT.sub(lambda m: m.group(0) if m.group(0) in KEYWORDS else "I", text)
        if DECLARATIVE.match(text):
            return ""
    return "" if text in TRIVIAL else text


def kept_lines(path, masked):
    lines = path.read_text(errors="replace").splitlines()
    kept = []
    for number, raw in enumerate(lines, 1):
        text = normalize(raw, masked)
        if text:
            kept.append((number, text))
    return kept


def touches(changed, path, first, last):
    lines = changed.get(path, set())
    return lines is None or any(first <= n <= last for n in lines)


def duplicates(files, changed, size, masked, root):
    """Returns each repeated block of `size` kept lines once, as its
    locations, when one of them touches a changed line."""
    kept = {path: kept_lines(path, masked) for path in files}
    places = collections.defaultdict(list)
    for path, lines in kept.items():
        for at in range(len(lines) - size + 1):
            block = tuple(text for _, text in lines[at : at + size])
            places[block].append((path, lines[at][0], lines[at + size - 1][0]))
    found, covered = [], set()
    for block, locations in places.items():
        locations = apart(locations)
        if len(locations) < 2 or locations[0] in covered:
            continue
        if not any(touches(changed, *location) for location in locations):
            continue
        covered.update(locations)
        found.append(
            [f"{p.relative_to(root)}:{first}-{last}" for p, first, last in locations]
        )
    return merged(found)


def apart(locations):
    """Returns `locations` without the ones that overlap an earlier one in
    the same file: a run of alike lines matches itself shifted by one."""
    kept = []
    for path, first, last in locations:
        if not any(p == path and first <= l and f <= last for p, f, l in kept):
            kept.append((path, first, last))
    return kept


def merged(found):
    """Drops a finding whose every location sits inside another finding's
    locations, so one long copy is reported once."""
    def spans(finding):
        out = []
        for location in finding:
            name, _, lines = location.rpartition(":")
            first, last = map(int, lines.split("-"))
            out.append((name, first, last))
        return out

    kept = []
    for finding in sorted(found, key=len, reverse=True):
        mine = spans(finding)
        inside = any(
            all(any(n == m and a <= f and l <= b for m, a, b in spans(other)) for n, f, l in mine)
            for other in kept
        )
        if not inside:
            kept.append(finding)
    return kept


def scan(repo, base="HEAD"):
    files = rust_files(repo)
    changed = changed_lines(repo, base)
    copies = duplicates(files, changed, MIN_COPY_LINES, False, repo)
    product = [path for path in files if "tests" not in path.relative_to(repo).parts]
    flows = duplicates(product, changed, MIN_FLOW_LINES, True, repo)
    flows += duplicates(files, changed, MIN_TEST_FLOW_LINES, True, repo)
    return copies, merged(flows)


def report(copies, flows):
    out = []
    for title, found in (("Duplicated code", copies), ("Duplicated flows", flows)):
        if found:
            out.append(f"{title}:")
            out.extend("  " + "  =  ".join(locations) for locations in found)
    return "\n".join(out)


def repo_of(command, cwd):
    """Returns the repo a `git commit` in `command` runs in: the last
    `cd <dir>` or `git -C <dir>` before it, else `cwd`."""
    before = command.split("git commit", 1)[0]
    dirs = re.findall(r"(?:\bcd|\bgit -C)\s+(\"[^\"]+\"|'[^']+'|\S+)", before)
    target = pathlib.Path(cwd)
    if dirs:
        target = target / pathlib.Path(dirs[-1].strip("\"'")).expanduser()
    top = subprocess.run(
        ["git", "-C", str(target), "rev-parse", "--show-toplevel"],
        capture_output=True,
        text=True,
    )
    return pathlib.Path(top.stdout.strip()) if top.returncode == 0 else None


def hook():
    call = json.load(sys.stdin)
    command = call.get("tool_input", {}).get("command", "")
    if call.get("tool_name") != "Bash" or not re.search(r"\bgit\b[^|;&]*\bcommit\b", command):
        return 0
    repo = repo_of(command, call.get("cwd", "."))
    if repo is None:
        return 0
    found = report(*scan(repo))
    if not found:
        return 0
    reason = (
        "Blocked: this commit would add duplicated code or a duplicated flow.\n"
        + found
        + "\nRedesign so each piece of logic and each flow exists once: extract the shared "
        "helper or generalize the existing one, then commit. Do not reword or reorder the "
        "copy to slip past the scan, and do not ask the owner to allow it."
    )
    print(json.dumps({
        "hookSpecificOutput": {
            "hookEventName": "PreToolUse",
            "permissionDecision": "deny",
            "permissionDecisionReason": reason,
        }
    }))
    return 0


def main():
    if "--hook" in sys.argv:
        return hook()
    repo = pathlib.Path(git(pathlib.Path.cwd(), "rev-parse", "--show-toplevel").strip())
    base = sys.argv[1] if len(sys.argv) > 1 else "HEAD"
    found = report(*scan(repo, base))
    print(found or "No duplicated code or flow touches the changed lines.")
    return 1 if found else 0


sys.exit(main())
