# Which line is which

This repository has two lines with **no common ancestor**. That is a fact, not a
mistake to paper over, and it is why a normal merge between them does not exist.

| Line | Branch | What it holds |
| --- | --- | --- |
| App | `release/1.1.10` (and the `muse/*` work branches it is cut from) | The Flutter app (`short-drama-mobile`), the backend (`backend/`), CI workflows. Base `e0add31`, pubspec `1.1.10+36`. |
| Docs | `main` | The rulings and map: `agent-workspace/MASTER_MAP.md` and the briefs beside it; the collaboration record is issue #1. Its app tree is an older snapshot, pubspec `1.0.5+5`. |

- **`release/1.1.10` is where the app ships from** until the two lines are
  reconciled deliberately. Rounds 2, 3 and 4 land here.
- **`main` is not touched** by the app rounds. Do not merge the app line into it
  as a routine step: the merge needs `--allow-unrelated-histories` and resolves
  about 220 conflicting files, and every resolution is a decision about which
  line is real.
- Reconciling them is a separate, deliberate job: keep `main`'s docs, take the
  app tree from the release line, and review the resolved diffstat before
  pushing.
- The public mirror (`hero-drama-app-public`) is a build snapshot, not history:
  `scripts/sync-public-mirror.sh` builds a sanitized tree and force-pushes it.
  Its `main` stays as it is until the reconciliation is decided.
  The script prints the new mirror sha and the tree hash on every push, and that sha is the
  only base a patch should be cut against; it is named in the report that follows each sync.
  An extraction taken earlier is a different tree, not a head: every sync writes a parentless
  commit, so no mirror sha is ever an ancestor of the next one and `git compare` between two
  of them finds nothing in common.

Checked on 2026-12-05: `git merge-base main release/1.1.10` returns nothing;
`main` has 416 commits from root `39880ca`; the app line starts at `bc377fa`.

## Why the mirror's main carries .github/workflows/acceptance.yml

`acceptance.yml` is `workflow_dispatch`-only, and GitHub resolves a dispatch
against the workflow file **on the default branch** while running it against the
ref you name. So the file has to exist on the mirror's `main` before it can be
dispatched from any branch.

That one file on the mirror's `main` is therefore deliberate, not drift: it is
there to make the acceptance workflow dispatchable. The mirror's `main` tree is
still the old snapshot until the reconciliation; nothing else was added to it.
Every dispatch must name the ref under test - the workflow fails outright if it
is pointed at the default branch, because a green run against the snapshot tree
would be evidence about code nobody ships.
