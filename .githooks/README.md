# TerraForest Git hooks

## Godot UID sidecars

Godot's `.uid` files are resource identity metadata and belong in version control
with their source files. They are separate from the generated `.godot/` cache.

Enable this repository's pre-commit hook once per checkout:

```sh
git config --local core.hooksPath .githooks
```

Before each commit, the hook stages existing UID sidecars for staged GDScript,
shader, shader-include and GDExtension sources. It also includes newly generated,
untracked UID files whose sources are already tracked. It does not stage unrelated
source changes, import files, ignored build/report output, or loose new resources
that have not been added to Git. It does not invent missing UIDs: let Godot import
new resources before committing them.

Git does not activate cloned hooks automatically. Run the command above in each
new checkout. Explicitly bypassing hooks also bypasses this safeguard.

## Deliver verified work

Follow [Finish and preserve work](../AGENTS.md#finish-and-preserve-work).
Verify the ordinary game or tool entry point. Commit each self-contained
change and push verified work by default. Check the remote URL and outgoing
history before publishing. To avoid a concurrent local commit joining the
push after review, use the reviewed commit ID from `git rev-parse HEAD`.

```powershell
git remote get-url origin
git fetch origin master
$tip = git rev-parse HEAD
git log --oneline "origin/master..$tip"
git push origin "${tip}:refs/heads/master"
git ls-remote origin refs/heads/master
```

Confirm the remote points to the reviewed commit or a descendant. Stop on
divergence, inspect the changes and reconcile safely. Never force the push.
Keep publication separate from pre-commit so a failed check cannot publish
a candidate. Agents own the push and report any failure.

## Local recovery

Make ordinary focused commits as soon as their checks pass. Review
`git status --short`, `git diff` and `git diff --cached` before and after.
When another task has staged changes, `git commit --only -m "..." -- path1 path2`
commits the **whole working files** named, including unstaged hunks. Only use
it for wholly owned tracked paths. Add new files explicitly first. For shared
files prepare and verify only your hunks in a focused index.

Run the following from the Git root. Before long checks or a handoff, save
the smallest coherent change with its blocker and next step. Include source,
tests, new files, UIDs and required data. Never include secrets, player saves,
generated reports or someone else's edits.

```powershell
$tool = 'TerraForest/tools/work_recovery.py'
py -3 -B $tool list
py -3 -B $tool save my-task --reason "Rerun the affected check after the fixture unlocks" --files path1 path2
```

`--files` takes individual repository-relative files, including deletions,
and uses a private index. For a reviewed staged candidate use `--staged`
instead. It captures the **entire** current index, excluding unstaged edits.
For a candidate already prepared in a private index, use
`--base <original-commit> --tree <git-write-tree-id>`. Never commit through
a private index while leaving the shared index based on the previous HEAD.

On pre-commit rejection the hook also tries to save the attempted index
under `rejected` before Git discards a partial commit. It keeps the failure
status. This requires an existing HEAD and a writable, resolved index.
It cannot cover an interruption, a check run outside the hook, an omitted
file or a later commit failure. Save explicitly for those cases.

Use the full key printed by `save` or `list`. Inspect the diff first. If
the files are already present, continue from them and rerun the blocked
check. Only restore after losing the changes and checking for overlap.

```powershell
$key = 'my-task/aaaaaaaaaaaa-bbbbbbbbbbbb'
py -3 -B $tool show $key
git diff "refs/terraforest/recovery/${key}:base" "refs/terraforest/recovery/${key}:work"
py -3 -B $tool check $key
# Only when the files need restoring
py -3 -B $tool apply $key
```

`check` tests application without writing files. `apply` refuses dirty
affected paths and patch conflicts. It leaves the index alone. Review the
result and run the original checks before making a normal commit.

Keys pin two Git trees and a note across normal garbage collection. Saving
the same topic, base and candidate reuses the first key and note. They stay
local until explicitly retired, including after a successful retry. Check
history before assuming an old key is pending. Ordinary branch pushes and
clones omit these refs. A mirror can include them. They cannot protect
against disk loss or preserve external data such as Git LFS payloads.
Use the normal publication steps above as soon as the checks pass.

Run `py -3 -B TerraForest/tools/test_work_recovery.py` to exercise hook
rejection, partial commits and recovery in a disposable repository.

## Large authoring assets

Install Git LFS before working on the [Survivor source](../TerraForest/authoring/lab_survivor/README.md).
With this hooks directory enabled, the pre-push hook uploads referenced LFS
objects before Git updates the remote branch.
