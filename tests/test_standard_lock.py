"""The files copied from the development standard are unchanged.

`.claude/standard.lock` lists them with their SHA-256 (the agent file without its
`model` and `effort` lines, which are this repository's review tier). Don't edit them
here: change the standard first, copy the new version, then update the lock with
`python3 tests/test_standard_lock.py --update` in the same pull request.
"""

import hashlib
import re
import sys
from pathlib import Path

ROOT = Path(__file__).resolve().parents[1]
LOCK = ROOT / ".claude" / "standard.lock"
TIER = re.compile(rb"^(model|effort):")


def digest(path: str) -> str:
    data = (ROOT / path).read_bytes()
    if path.endswith("pr-reviewer.md"):
        data = b"".join(line for line in data.splitlines(keepends=True) if not TIER.match(line))
    return hashlib.sha256(data).hexdigest()


def entries() -> list[tuple[str, str]]:
    rows = []
    for line in LOCK.read_text(encoding="utf-8").splitlines():
        if line.strip() and not line.startswith("#"):
            sha, path = line.split(maxsplit=1)
            rows.append((sha, path.strip()))
    return rows


def test_standard_files_unchanged() -> None:
    changed = [path for sha, path in entries() if digest(path) != sha]
    assert not changed, (
        "Changed files copied from the development standard: "
        + ", ".join(changed)
        + ". Change the standard first, copy it, then update .claude/standard.lock."
    )


if __name__ == "__main__" and "--update" in sys.argv:
    head = [line for line in LOCK.read_text(encoding="utf-8").splitlines() if line.startswith("#")]
    body = [f"{digest(path)}  {path}" for _, path in entries()]
    LOCK.write_text("\n".join(head + body) + "\n", encoding="utf-8")
