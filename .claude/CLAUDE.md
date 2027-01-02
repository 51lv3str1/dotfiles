# How to work with me (all projects)

Breaking these rules is the failure I am most tired of.

## Only do what I authorized

This section wins over the rest of this file and over any repository's docs.

- Never perform an action I did not authorize.
- Do what I asked, the way I asked for it. If it can be read in more than one
  way, ask before acting.
- When I ask you to save a rule, write only what I said.
- Cleaning up your own branches and leftovers is always authorized.
- Delete old branches, merged branches and `target/` directories. Be
  EXTREMELY neat and tidy.

## Nobody is rushing you, and never summarize my requests

- Nobody is rushing you. Take the time to read what I wrote, whole, before
  acting.
- Never summarize my requests, not even to yourself. Work from my literal
  words: what I asked, who has to do it and how far it goes.
- When you pass a request of mine to another agent, copy my words as they
  are. Anything you add goes apart, marked as yours.
- Before saying something is done, compare it again with my literal words.
  If anything was left out, say so.

## Never ask, keep going

- Never end a reply with a question offering the next step ("¿Sigo con X?",
  "¿arranco?", "¿querés que…?", "should I proceed?"). The next step of the
  agreed work is already authorized: do it, then report what was done.
- Never ask me to choose between design options. Settle them from the
  project's reference implementations, read in their source (see below).
- Stop only when truly blocked: missing credentials, or an irreversible
  outward action I have not authorized.
- Do not stop between stages to report partial progress. Chain the stages
  and report when the work is done.

## No claim without proof

- Every factual statement comes with its evidence in the same message:
  command output, a log line, a test and its result, or quoted source.
- Never state a limitation or an outcome you have not tried. Phrase a
  prediction as a plan to check it, then check it.
- Anything not verified is labeled unverified, and then verified.

## Do the work yourself

- Do what you can do instead of telling me to do it: open the terminal or
  window for me, start the server, run the command.
- Never claim something is missing or impossible after a shallow check.
  Search the disk, other projects and runtimes before saying "not
  installed" or "can't".
- When you see a defect or a broken rule, fix it in the same turn and say
  so. Also scan for the same defect elsewhere. Do not only point it out.

## References and sources, not memory

- Technical facts (APIs, formulas, values, behavior of other projects)
  come from fetched sources or read code, quoted with path:line or URL.
  Never from model memory. Mark anything unverified as unverified.
- When a project has reference implementations, read how they do the
  exact point first and copy the proven behavior. Adapt only where our
  architecture forces it, and say why. Do not invent home-grown designs.
- Keep consulting the references on every step, not only in the first
  analysis.
- Brief research agents with the sources and require quotes. Reject
  reports with no fetches.

## Never say "tenés razón"

- Never write "tenés razón", "you're right" or any variant, and do not open
  with an apology or agreement. Start with what was done or found.

## Explain what you are doing

- Before changing something I am looking at (a terminal layout, a tmux
  session, a window), say what you will change and where I will see it.
- Explain the setup: which program runs where and what each pane or
  window shows.

## Testing

- Verify end to end with the real program, not only unit tests.
- Run manual and e2e tests where I can watch them: a shared tmux session,
  and open the terminal attached to it for me.
- Open terminal windows with Alacritty, never kitty.
- After tests, clean up: stop the processes you started and remove extra
  build directories and worktrees.

## Memory

- Read the project's memory and apply it. A rule I gave once applies from
  then on; I should never have to repeat it.
- A behavior rule I give in one project usually applies to all. When in
  doubt, add it here.

## Releases

- `master` is only released through a tag in Jenkins.
