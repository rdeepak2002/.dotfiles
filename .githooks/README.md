# Local privacy checks for dotfiles

**Draft, disabled by default.** Both entry points are ordinary non-executable files. Nothing in the installer activates them. They require Git with `rev-list --no-object-names` and Python 3.9 or newer. They use the standard library and local Git objects. No findings are uploaded.

## Review before activation

Read all three proposed files, including any later changes. A hooks directory can run arbitrary code with your account’s permissions. Inspect the effective configuration and existing hooks first from the checkout root.

```sh
git config --show-origin --get-all core.hooksPath
git rev-parse --git-path hooks
ls -la "$(git rev-parse --git-path hooks)"
ls -la .githooks
cat .githooks/pre-commit .githooks/pre-push .githooks/check_private.py
```

No output from the first command normally means no override. Stop if another hooks path or active hooks exist. Setting the path replaces hook discovery for this clone and may affect its linked worktrees. Reconcile any existing hooks first. Prefer testing in an isolated clone with synthetic fixtures after approval. Include a staged-only secret with a clean working file, a secret removed by a later commit, a new branch, an annotated tag, a binary, and clean files.

## Proposed activation after explicit approval

Only for a clone with no prior override or active hooks, from the repository root:

```sh
chmod u+x .githooks/pre-commit .githooks/pre-push
git config --local core.hooksPath .githooks
git config --show-origin --get core.hooksPath
```

These commands change the checkout’s file modes and local Git configuration. The mode changes can show up in the diff. Leave the Python file non-executable. To undo this specific activation, assuming the original state above and no subsequent edits:

```sh
git config --local --unset core.hooksPath
chmod u-x .githooks/pre-commit .githooks/pre-push
```

## What gets checked

- **Before commit** the draft checks changed staged paths and their complete index blobs, including symlink targets. It ignores deleted files and unstaged changes. It cannot see the final commit message.
- **Before push** it reads every ref update from Git, skipping deletions. For an existing ref it walks objects reachable from the new tip excluding the old tip. For a new ref it walks the entire reachable history. This can be slow or flag historical material. It checks new blobs, tree entry names, ref names, commit messages and tag messages, including changes removed before the tip. Missing base objects, shallow history, unsupported refs and scan errors block the operation.
- **Signals** include common credential formats, contact details, some ID and address formats, private cloud URLs, personal paths and sensitive filenames. For token-like strings of at least 24 characters, Shannon entropy of 4.5 bits per character triggers review, or 3.5 for hexadecimal. The first finding stops the scan with a category and, where useful, a line number. Values and filenames stay out of the diagnostic.
- **Limits** include a 2 MiB cap on inspected blobs and messages including headers. NUL bytes, non-UTF-8 content and unsupported entries such as submodules block inspection. There is no OCR, archive expansion, LFS payload inspection, remote audit or author identity check.

## Manual review stays necessary

No pattern or entropy threshold can identify all private material. Names, unusual IDs, low-entropy passwords, split or encoded values, private paths and text in images can escape detection. Hashes, lockfiles, examples and signed tags may trigger false alarms. A modified client, skipped hooks, other clones or web edits can bypass local checks. Previously published objects remain in history. The pre-push hook runs after Git contacts the remote.

Before committing, review `git status --short --untracked-files=all`, `git diff --cached --name-status`, `git diff --cached`, and the message. Before pushing, check the destination and inspect each outgoing commit, including intermediate changes and tags. For an existing branch use `git log --patch <old-tip>..<new-tip>` with the verified tips. For a new branch review its entire reachable history. Keep private information outside the repository. Stop on a finding, review it locally and correct the source. Never paste a match into an issue or commit message.
