"""The commit guard (.claude/hooks/commit-guard.sh) lets a safe commit on a work branch
through, asks about everything else, and denies commits on develop and main. The cases
are in tests/test_commit_guard.sh (a temporary repository). Needs bash, git and jq:
skipped without them, except in CI, where their absence fails the test.
"""

import os
import shutil
import subprocess
from pathlib import Path

import pytest

SCRIPT = Path(__file__).resolve().parent / "test_commit_guard.sh"
MISSING = not all(shutil.which(c) for c in ("bash", "git", "jq"))


def test_commit_guard_cases() -> None:
    if MISSING:
        if os.environ.get("CI"):
            pytest.fail("bash, git and jq are needed in CI")
        pytest.skip("the commit guard's test needs bash, git and jq")
    result = subprocess.run(["bash", str(SCRIPT)], text=True, capture_output=True, check=False)
    assert result.returncode == 0, result.stdout + result.stderr
