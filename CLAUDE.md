# Ora fork

## Record each upstream decision the fork changes

If the fork decides to behave differently from a choice upstream made on purpose, add an entry
to `docs/fork/UPSTREAM-DECISIONS.md` in the same branch as the change.

- Before you call a behaviour upstream's choice, check `upstream/main` and its history
  (`git log upstream/main -S…`), issues and PRs. Name the commits that show it.
- An entry has: upstream behaviour, evidence, fork behaviour, reason, the fork branch, and the date.
- Before an upstream merge, read the file: an upstream change to one of these behaviours is a
  conflict to resolve, not to take as is.

**Why:** the user wants to check back later which upstream choices the fork overrides, and why.
