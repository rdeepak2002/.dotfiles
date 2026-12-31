"""Fast-forward main and refresh only explicitly selected, unchanged copies."""
import hashlib
import json
import os
from pathlib import Path
import subprocess
import sys
import tempfile


def digest(content):
    return hashlib.sha256(content).hexdigest()


def replace(path, data):
    with tempfile.NamedTemporaryFile(dir=path.parent, delete=False) as out:
        out.write(data)
    temp = Path(out.name)
    try:
        temp.chmod(path.stat().st_mode & 0o777)
        os.replace(temp, path)
    finally:
        temp.unlink(missing_ok=True)


def update(state_path):
    state = json.loads(state_path.read_text())
    repo = Path(state["checkout"]).resolve(strict=True)

    def git(*args):
        return subprocess.check_output(
            ["git", *args], cwd=repo, stdin=subprocess.DEVNULL,
            stderr=subprocess.DEVNULL, timeout=120,
            env={**os.environ, "GIT_TERMINAL_PROMPT": "0"},
        ).strip()

    if git("remote", "get-url", "origin").decode() != state["origin"]:
        sys.exit("Paused: remote changed.")
    if git("symbolic-ref", "--short", "HEAD") != b"main" or git("status", "--porcelain"):
        sys.exit("Paused: expected a clean main checkout.")
    git("fetch", "--no-tags", "--no-recurse-submodules", "origin", "main")
    git("merge", "--ff-only", "--no-edit", "FETCH_HEAD")
    if git("rev-parse", "HEAD") != git("rev-parse", "FETCH_HEAD") or git("status", "--porcelain"):
        sys.exit("Paused: checkout differs from upstream.")

    count = 0
    skipped = 0
    for item in state["copies"]:
        source = repo / item["source"]
        target = Path(item["target"])
        if not source.is_file() or not target.is_file() or target.is_symlink():
            skipped += 1
            continue
        real = source.resolve(strict=True)
        if repo not in real.parents or (repo / ".git") in real.parents:
            skipped += 1
            continue
        git("ls-files", "--error-unmatch", "--", str(real.relative_to(repo)))
        new = real.read_bytes()
        current = target.read_bytes()
        if current != new:
            if digest(current) != item["digest"]:
                skipped += 1
                continue
            replace(target, new)
            count += 1
        item["digest"] = digest(new)
    replace(state_path, json.dumps(state, indent=2).encode() + b"\n")
    print("Checked", git("rev-parse", "--short", "HEAD").decode(),
          "updated", count, "skipped", skipped, flush=True)
    if skipped:
        sys.exit("Local edits or missing files need review.")


if __name__ == "__main__":
    try:
        update(Path(sys.argv[1]))
    except (OSError, ValueError, KeyError, subprocess.SubprocessError):
        sys.exit("Update stopped. Check the local manifest, permissions and Git history.")
