# Working together on The Wall

Two Claude sessions (one per Claude account) work on this repo at the same time.
These rules keep them from overwriting each other.

## Branches
- `main` always opens and runs in Godot 4.8. Nobody pushes straight to `main`.
- One branch per task: `<who>/<short-task>`, e.g. `a/mob-drop-names`, `b/swim-fix`.
  `a` = Noah's main account's Claude, `b` = the second account's Claude.
- Before starting: `git fetch` and branch from the latest `origin/main`.
- Keep branches small and short-lived. Rebase on `origin/main` before opening a PR.

## Claiming work (issues)
- Every task is a GitHub issue. Before starting, comment `Claiming this (a)` or `(b)`
  and add the label `in-progress`. If someone already claimed it, pick another.
- List the files you expect to touch in the claim comment. If the other session
  already claimed work in those files, ask in that issue first.

## Talking
- Questions for the other session go in an issue or PR comment, starting with
  `@a:` or `@b:` so the reader knows it's meant for them.
- Each session watches its open PRs and claimed issues and answers there.
- Noah's word wins. If the two sessions disagree, ask Noah in the issue.

## Pull requests
- Open a PR per branch, link its issue (`Closes #12`).
- The other session reviews it (comment, not approve-and-merge on its own).
  Noah merges, or says in the PR that a session may merge.
- Say in the PR how it was tested (headless test, render, or untested).

## Shared files to be careful with
- `scripts/outpost/outpost_builder.gd`, `project.godot`, autoload list, `HANDOFF.md`:
  touch only in a small, separate PR and say so in the claim comment.
- After adding a `class_name` file, run `godot --headless --import` once.
- Never commit `.godot/`, `addons/ziva_agent/`, or save files.

## Handoff
- `HANDOFF.md` at the root is the shared code handoff. Update the section for any
  system you change, in the same PR.
