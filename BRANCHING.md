# Branching

This repository is a private fork of [the-ora/browser](https://github.com/the-ora/browser).

| Branch | Purpose | Rule |
| --- | --- | --- |
| `upstream-main` | Exact copy of `upstream/main` | Fast-forward only. Never commit here. |
| `develop` | Next release: our features and upstream updates | Feature branches merge here with `--no-ff`. |
| `main` | Production line: the released version | Merge from `develop` when a release is ready. |
| `features/<slug>` | One feature | Branch from `develop`. |

## Remotes

- `upstream`: the original project. Fetch only; its push URL is disabled.
- `origin`: the private repository (add it with `git remote add origin <url>`).

## Take an upstream update

```bash
git fetch upstream
git checkout upstream-main && git merge --ff-only upstream/main
git log --oneline develop..upstream-main      # what is new
git checkout develop && git merge upstream-main
```

Then regenerate the project (`xcodegen`), build, and run the tests.

## Keep merges small

- Put fork code in its own folders (`ora/Features/MCP`, `ora/Features/Importer/Sessions`).
- In upstream files, add only short hooks that call into those folders.
