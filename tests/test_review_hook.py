"""The pr-reviewer agent's read-only hook (.claude/hooks/readonly-bash.sh) blocks commands
that could write files or run programs, and allows the reading commands the agent needs.
The cases include the bypasses found in its reviews. Needs bash and jq: skipped without
them, except in CI, where their absence fails the test instead of hiding it.
"""

import json
import os
import re
import shutil
import subprocess
from pathlib import Path

import pytest

ROOT = Path(__file__).resolve().parent.parent
HOOK = ROOT / ".claude" / "hooks" / "readonly-bash.sh"
MISSING = not (shutil.which("jq") and shutil.which("bash"))
pytestmark = pytest.mark.skipif(
    MISSING and not os.environ.get("CI"), reason="the hook needs bash and jq"
)


def run_input(payload: str) -> int:
    return subprocess.run(
        ["bash", str(HOOK)], input=payload, text=True, capture_output=True, check=False
    ).returncode


def run(command: str) -> int:
    return run_input(json.dumps({"tool_input": {"command": command}}))


def test_bash_and_jq_are_available_in_ci() -> None:
    assert not (MISSING and os.environ.get("CI")), "bash and jq are needed in CI"


BLOCKED: list[str] = [
    "git log x\rrm x",
    'git diff "--output=/tmp/x"',
    "git diff '--output=/tmp/x'",
    "git diff --o\\utput=/tmp/x",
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
    "git log && rm x",
    "grep a < x",
    "git log `touch x`",
    "git diff --exec=x",
    "git grep --op foo",
    "gh pr view 1 -w",
    "gh pr view 1 -w=true",
    "gh pr checks 1 --watch",
]

ALLOWED: list[str] = [
    "git grep -E foo feature/x",
    "git diff -O order.txt HEAD",
    "git fetch origin",
    "git diff origin/develop...feature/x",
    "git log origin/develop..feature/x",
    "git show feature/x:README.md",
    'git grep -e "a b" -e c feature/x',
    "git ls-tree -r feature/x",
    "git status --short",
    "git merge-base origin/develop HEAD",
    "gh pr view 3 --json title,body",
    "gh pr diff 3",
    "ls .claude",
    'grep -n "foo bar" README.md',
    "git rev-parse --short HEAD",
    "git diff",
    "git log",
    "ls",
    "git diff --cached origin/develop",
    "gh pr checks 3",
    "gh issue view 3",
    "grep -w foo README.md",
]


@pytest.mark.parametrize("command", BLOCKED)
def test_hook_blocks(command: str) -> None:
    assert run(command) == 2


@pytest.mark.parametrize("command", ALLOWED)
def test_hook_allows(command: str) -> None:
    assert run(command) == 0


def test_hook_blocks_input_without_a_command() -> None:
    assert run_input("{}") == 2
    assert run("") == 2


def test_hook_blocks_malformed_input() -> None:
    assert run_input("not json") == 2


def test_hook_blocks_without_jq(tmp_path: Path) -> None:
    payload = json.dumps({"tool_input": {"command": "git log"}})
    result = subprocess.run(
        ["/bin/bash", str(HOOK)],
        input=payload,
        text=True,
        capture_output=True,
        check=False,
        env={"PATH": str(tmp_path)},
    )
    assert result.returncode == 2


def agent_command() -> str:
    text = (ROOT / ".claude" / "agents" / "pr-reviewer.md").read_text(encoding="utf-8")
    match = re.search(r"command: '([^']+)'", text)
    assert match is not None
    return match.group(1)


def run_agent_command(project_dir: str, command: str) -> int:
    return subprocess.run(
        ["sh", "-c", agent_command()],
        input=json.dumps({"tool_input": {"command": command}}),
        text=True,
        capture_output=True,
        check=False,
        env={**os.environ, "CLAUDE_PROJECT_DIR": project_dir},
    ).returncode


def test_the_agents_hook_command_runs_the_hook() -> None:
    assert run_agent_command(str(ROOT), "git status") == 0
    assert run_agent_command(str(ROOT), "git push") == 2


def test_the_agents_hook_command_blocks_when_the_hook_is_missing() -> None:
    assert run_agent_command("/nonexistent", "git status") == 2
