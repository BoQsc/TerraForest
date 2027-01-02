# SPDX-License-Identifier: 0BSD
"""Pin a reviewed Git candidate locally without making a commit or moving HEAD."""
import argparse
from datetime import datetime, timezone
import json
import os
from pathlib import Path
import re
import subprocess
import sys


PREFIX = "refs/terraforest/recovery/"


def git(*args, data=None, env=None):
    return subprocess.check_output(["git", "--literal-pathspecs", *args], input=data, env=env)


def oid(name):
    return git("rev-parse", "--verify", "--end-of-options", name).decode().strip()


def selected_tree(base, files):
    # git add handles attributes, executable bits, additions and removals. Never
    # borrow the shared index, even when another person has staged the same path.
    from staged_runtime import temporary_build
    for name in files:
        path = Path(name)
        if (path.is_absolute() or path.drive or ".." in path.parts or path.is_dir()
                or not path.parts or path.parts[0].lower() == ".git"):
            raise ValueError(f"Expected an individual repository-relative file: {name}")
    with temporary_build("checks/work_recovery", 16) as folder:
        env = dict(os.environ, GIT_INDEX_FILE=str(folder / "candidate.index"))
        git("read-tree", base, env=env)
        git("add", "--", *files, env=env)
        tree = git("write-tree", env=env).decode().strip()
        paths = git("diff", "--no-renames", "--name-only", "-z", base, tree).split(b"\0")[:-1]
        if {Path(os.fsdecode(path)) for path in paths} - {Path(name) for name in files}:
            raise ValueError("Selection includes additional files. Specify exact file names.")
        return tree


def save(args):
    if not re.fullmatch(r"[a-z0-9][a-z0-9_-]{0,47}", args.topic):
        raise ValueError("Use a short lowercase topic with letters, digits, hyphens or underscores")
    if not args.reason.strip():
        raise ValueError("Describe the blocker or the next check")
    if args.tree and not args.base:
        raise ValueError("Supply the original --base commit for the reviewed tree")
    commit = oid((args.base or "HEAD") + "^{commit}")
    base = oid(commit + "^{tree}")
    if args.files:
        work = selected_tree(commit, args.files)
    elif args.tree:
        work = oid(args.tree + "^{tree}")
    else:
        work = git("write-tree").decode().strip()
    if base == work:
        raise ValueError("No changes to preserve")
    # Pin both trees so the complete diff survives ordinary Git garbage
    # collection. Unchanged subtrees and staged blobs are already in Git.
    key = f"{args.topic}/{commit[:12]}-{work[:12]}"
    ref = PREFIX + key
    if not git("for-each-ref", "--format=%(refname)", ref):
        note = json.dumps(dict(commit=commit, reason=args.reason,
                               saved=datetime.now(timezone.utc).isoformat()), sort_keys=True)
        blob = git("hash-object", "-w", "--stdin", data=note.encode()).decode().strip()
        entries = (f"040000 tree {base}\tbase\n100644 blob {blob}\tnote.json\n"
                   f"040000 tree {work}\twork\n")
        tree = git("mktree", data=entries.encode()).decode().strip()
        git("update-ref", ref, tree, "0" * len(tree))
    if oid(ref + ":work") != work or oid(ref + ":base") != base:
        raise ValueError("Recovery reference collision")
    print(f"Saved locally (uncommitted): {key}")
    print(f"Review with py -3 -B TerraForest/tools/work_recovery.py show {key}")


def inspect(key, action):
    if not re.fullmatch(r"[a-z0-9_-]+/[0-9a-f]{12}-[0-9a-f]{12}", key):
        raise ValueError("Use the full recovery key printed by list")
    ref = PREFIX + key
    note = json.loads(git("show", ref + ":note.json"))
    print(key, note["saved"], note["reason"], flush=True)
    if action == "list":
        return
    base, work = oid(ref + ":base"), oid(ref + ":work")
    diff = ["diff", "--no-ext-diff", "--no-textconv", "--no-renames", base, work]
    if action == "show":
        print(git(*diff, "--stat").decode(errors="replace").rstrip())
        return
    # Refuse even a cleanly mergeable patch over someone else's pending work.
    names = [os.fsdecode(p) for p in git(*diff, "--name-only", "-z").split(b"\0")[:-1]]
    if git("status", "--porcelain", "-z", "--untracked-files=all", "--ignored", "--", *names):
        raise ValueError("A recovered path has local changes. Inspect the saved diff instead.")
    # Keep binary data out of shell pipelines. Git apply never stages the files.
    patch = git(*diff, "--binary", "--full-index", "--no-color", "--default-prefix")
    git("apply", "--check", "--whitespace=nowarn", "-", data=patch)
    if action == "apply":
        git("apply", "--whitespace=nowarn", "-", data=patch)
        print("Restored to the working tree. Review and verify before committing.")
    else:
        print("Patch applies cleanly. No files changed.")


def main():
    parser = argparse.ArgumentParser(description=__doc__)
    commands = parser.add_subparsers(dest="action", required=True)
    pin = commands.add_parser("save", help="preserve only the reviewed candidate")
    pin.add_argument("topic")
    pin.add_argument("--reason", required=True)
    pin.add_argument("--base", help="original commit (required with --tree)")
    source = pin.add_mutually_exclusive_group(required=True)
    source.add_argument("--staged", action="store_true", help="entire current Git index")
    source.add_argument("--tree", help="reviewed tree ID, e.g. from a private index")
    source.add_argument("--files", nargs="+", help="whole files relative to the repository root")
    commands.add_parser("list")
    for name in ("show", "check", "apply"):
        commands.add_parser(name).add_argument("key")
    args = parser.parse_args()
    os.chdir(os.fsdecode(git("rev-parse", "--show-toplevel").rstrip(b"\n")))
    if args.action == "save":
        save(args)
    elif args.action == "list":
        for ref in git("for-each-ref", "--format=%(refname)", PREFIX).decode().splitlines():
            inspect(ref[len(PREFIX):], "list")
    else:
        inspect(args.key, args.action)


if __name__ == "__main__":
    try:
        main()
    except (ValueError, RuntimeError, OSError, subprocess.CalledProcessError) as error:
        sys.exit(f"Recovery failed: {error}")
