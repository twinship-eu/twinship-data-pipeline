"""The pr-reviewer agent's read-only hook (.claude/hooks/readonly-bash.sh) blocks
commands that could write files or run programs, and allows the reading commands the
agent needs. The cases include the bypasses found in its reviews."""

import json
import shutil
import subprocess
from pathlib import Path

import pytest

HOOK = Path(__file__).resolve().parent.parent / ".claude" / "hooks" / "readonly-bash.sh"
pytestmark = pytest.mark.skipif(
    not (shutil.which("jq") and shutil.which("bash")), reason="the hook needs bash and jq"
)


def run(command):
    payload = json.dumps({"tool_input": {"command": command}})
    return subprocess.run(
        ["bash", str(HOOK)], input=payload, text=True, capture_output=True
    ).returncode


BLOCKED = [
    'git diff "--output=/tmp/x"',
    "git diff '--output=/tmp/x'",
    "git diff --out\\put=/tmp/x",
    "git diff\t--output=/tmp/x",
    "git diff -U3$IFS--output=/tmp/x",
    "git diff ${IFS}--output=x",
    "git diff {--output=/tmp/x,HEAD}",
    "git diff --out=/tmp/x",
    "git diff --ext-diff",
    "git diff --ext",
    "git show --textc HEAD",
    'git grep "-O/bin/sh" foo',
    "git grep -lO foo",
    "git grep --open-f foo",
    "ls =(touch x)",
    "ls *(e:'touch x':)",
    "gh pr checks 1 -cw",
    "gh pr view 1 --web",
    "gh run watch 1",
    "git log | head",
    "git log; rm x",
    "git log > x",
    "git log $(touch x)",
    "git -C /tmp log",
    "rm -rf x",
    "git push",
    "git commit -m x",
    "git checkout main",
    "git log\nrm x",
]
ALLOWED = [
    "git fetch origin",
    "git diff origin/develop...feature/x",
    "git log origin/develop..feature/x",
    "git show feature/x:README.md",
    'git grep -e "a b" -e c feature/x',
    "git ls-tree -r feature/x",
    "git status --short",
    "git merge-base origin/develop HEAD",
    "git grep -E foo feature/x",
    "gh pr view 3 --json title,body",
    "gh pr diff 3",
    "ls .claude",
    'grep -n "foo bar" README.md',
    "git rev-parse --short HEAD",
]


@pytest.mark.parametrize("command", BLOCKED)
def test_hook_blocks(command):
    assert run(command) == 2


@pytest.mark.parametrize("command", ALLOWED)
def test_hook_allows(command):
    assert run(command) == 0
