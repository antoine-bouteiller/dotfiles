# Sandboxed Bash and protected paths

Zaly's Bash sandbox denies writes to `.claude/commands`, `.claude/agents`, `.vscode`, `.idea`, `.mcp.json`,
`.gitconfig`, `.gitmodules` and shell rc files at any depth under the working directory, and to `.git/hooks` and
`.git/config`. Neither config nor `request_permission` lifts this: the request reports approval, yet the deny still wins.

A Git command that rewrites the working tree (checkout, switch, rebase, reset, merge, pull, cherry-pick, stash pop)
stops partway when it must change one of these files. The target's other files are then left on top of the old HEAD.
Before running one, list the protected files that differ between HEAD and each commit it checks out (for a rebase,
the new base as well as the result):

```sh
git diff --name-only HEAD <target> -- ':(glob)**/.claude/commands/**' ':(glob)**/.claude/agents/**' \
  ':(glob)**/.vscode/**' ':(glob)**/.idea/**' ':(glob)**/.mcp.json'
```

If it lists any, do the history work in a temporary worktree outside the working directory
(`git worktree add --detach /tmp/<name> <base>`), push or update refs from there, and give the user the command that
updates the original worktree. If a command already stopped partway, confirm the stray changes match the target before
restoring HEAD's tree.
