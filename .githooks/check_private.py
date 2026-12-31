"""Local review aid. Never print matched content, object names or filenames."""
import collections
import math
import os
import re
import subprocess
import sys

LIMIT = 2 * 1024 * 1024
OID = re.compile(rb"(?:[0-9a-f]{40}|[0-9a-f]{64})")
TOKEN = re.compile(r"[A-Za-z0-9_+/=-]{24,}")
RULES = {
    "private key": r"-----BEGIN (?:[A-Z0-9 ]+ )?PRIVATE KEY-----",
    "access token": r"\b(?:gh[pousr]_|github_pat_|xox[baprs]-|sk-(?:proj-)?|AKIA|ASIA)[\w-]{14,}",
    "credential assignment": r"""(?i)\b(?:password|passwd|api[_-]?key|access[_-]?token|client[_-]?secret|secret[_-]?key|authorization)\b["']?\s*[:=]\s*["']?[^\s"'$]{6,}""",
    "embedded login": r"(?i)\b[a-z][\w+.-]*://[^\s/:@]+:[^\s/@]+@",
    "private link": r"(?i)\b(?:docs|drive|contacts)\.google\.com/(?:[^\s]*)",
    "personal path": r"(?i)(?:/(?:users|home)/[^/\s]+/|[a-z]:\\users\\[^\\\s]+\\)",
    "email": r"(?i)\b[\w.+-]+@[\w.-]+\.[a-z]{2,}\b",
    "telephone": r"(?<!\w)(?:\+[1-9]\d{7,14}|(?:\+?1[ .-]?)?\(?\d{3}\)?[ .-]\d{3}[ .-]\d{4})(?!\w)",
    "identifier": r"(?i)(?:\b\d{3}-\d{2}-\d{4}\b|\b[A-Z]?\d{8,12}\b|[PI]<[A-Z]{3}[A-Z<]{5,})",
    "street address": r"(?i)\b\d{1,6}\s+(?:[\w.-]+\s+){1,5}(?:street|st|road|rd|avenue|ave|blvd|lane|ln|drive|dr)\b",
}
PRIVATE_NAME = re.compile(
    r"(?i)^(?:\.env(?:\..*)?|id_(?:rsa|ed25519)|.*\.(?:key|p12|pem|pfx|kdbx|vcf)|"
    r"(?:credentials|auth|settings\.local|client_secret[^/]*)\.json|.*\.bak(?:\..*)?)$"
)


class Blocked(Exception):
    pass


def git(*args):
    return subprocess.run(
        ["git", "--no-replace-objects", *args], check=True,
        stdin=subprocess.DEVNULL, stdout=subprocess.PIPE, stderr=subprocess.DEVNULL,
        env={**os.environ, "GIT_NO_LAZY_FETCH": "1"},
    ).stdout


def inspect(data, source):
    if b"\0" in data or len(data) > LIMIT:
        raise Blocked("binary or oversized " + source)
    for number, line in enumerate(data.decode("utf-8").splitlines(), 1):
        for reason, pattern in RULES.items():
            if re.search(pattern, line):
                raise Blocked(f"{reason} in {source}, line {number}")
        for token in TOKEN.findall(line):
            counts = collections.Counter(token)
            entropy = sum((n / len(token)) * math.log2(len(token) / n)
                          for n in counts.values())
            hexadecimal = re.fullmatch(r"[a-fA-F0-9]+", token)
            if entropy >= (3.5 if hexadecimal else 4.5):
                raise Blocked(f"high entropy in {source}, line {number}")


def check_name(name):
    inspect(name, "path component")
    if PRIVATE_NAME.fullmatch(name.decode("utf-8")):
        raise Blocked("sensitive filename")


def check_id(oid):
    if not OID.fullmatch(oid):
        raise Blocked("invalid object reference")
    return oid.decode("ascii")


def read_object(kind, oid):
    if int(git("cat-file", "-s", oid)) > LIMIT:
        raise Blocked("oversized object")
    return git("cat-file", kind, oid)


def staged():
    changed = set(git("diff", "--cached", "--no-ext-diff", "--no-renames",
                      "--name-only", "--diff-filter=ACMT", "-z").split(b"\0"))
    changed.discard(b"")
    for record in git("ls-files", "--stage", "-z").split(b"\0"):
        if not record:
            continue
        meta, path = record.split(b"\t", 1)
        mode, raw, stage = meta.split()
        if stage != b"0":
            raise Blocked("unmerged index")
        if path not in changed:
            continue
        changed.remove(path)
        for part in path.split(b"/"):
            check_name(part)
        if mode not in (b"100644", b"100755", b"120000"):
            raise Blocked("unsupported index entry")
        inspect(read_object("blob", check_id(raw)), "staged blob")
    if changed:
        raise Blocked("incomplete index scan")


def outgoing():
    if git("rev-parse", "--is-shallow-repository").strip() != b"false":
        raise Blocked("incomplete history")
    seen = set()
    for record in sys.stdin.buffer:
        local, raw_new, remote, raw_old = record.split()
        new, old = check_id(raw_new), check_id(raw_old)
        if not new.strip("0"):
            continue  # ref deletion
        inspect(local, "local ref")
        inspect(remote, "remote ref")
        git("rev-parse", "--verify", new + "^{commit}")
        revisions = [new]
        if old.strip("0"):
            git("rev-parse", "--verify", old + "^{commit}")
            revisions.append("^" + old)
        for raw in git("rev-list", "--objects", "--no-object-names", *revisions).splitlines():
            oid = check_id(raw)
            if oid in seen:
                continue
            seen.add(oid)
            kind = git("cat-file", "-t", oid).strip().decode("ascii")
            if kind == "tree":
                for item in git("ls-tree", "-z", oid).split(b"\0"):
                    if item:
                        meta, name = item.split(b"\t", 1)
                        if meta.startswith(b"160000 "):
                            raise Blocked("submodule content unavailable")
                        check_name(name)
            elif kind == "blob":
                inspect(read_object(kind, oid), "outgoing blob")
            elif kind in ("commit", "tag"):
                header, sep, message = read_object(kind, oid).partition(b"\n\n")
                if not sep:
                    raise Blocked("missing object header separator")
                if kind == "tag":
                    for line in header.splitlines():
                        if line.startswith(b"tag "):
                            inspect(line, "tag name")
                inspect(message, kind + " message")
            else:
                raise Blocked("unsupported object")


if __name__ == "__main__":
    try:
        {"pre-commit": staged, "pre-push": outgoing}[sys.argv[1]]()
    except Blocked as error:
        sys.exit(f"Review required ({error}). Inspect locally. No matched data shown.")
    except Exception:
        sys.exit("Scan incomplete. Check Git objects, permissions and UTF-8 encoding locally.")
