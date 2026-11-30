#!/bin/bash
# Read-only guard for the pr-reviewer agent (Bash tool only).
# Reads the tool call as JSON on stdin. Exit 2 blocks the command and shows stderr to the agent.
block() { echo "Blocked: $1" >&2; exit 2; }

command -v jq >/dev/null 2>&1 || block "jq is not installed, so the command cannot be checked"
cmd=$(jq -r '.tool_input.command // empty') || block "the command could not be read"
[ -n "$cmd" ] || block "no command to check"

# No chaining, pipes, redirection, substitution or line breaks.
case "$cmd" in
  *';'*|*'&'*|*'|'*|*'<'*|*'>'*|*'`'*|*'$('*|*$'\n'*) block "chaining, pipes, redirection, substitution and line breaks are not allowed" ;;
esac

# Options that write files or run other programs.
case "$cmd" in
  *" --output"*|*" --ext-diff"*|*" --textconv"*|*" --open-files-in-pager"*|*" --exec"*|*" -O"*) block "this option can write files or run programs" ;;
esac

# git grep runs a program for -O and --open-files-in-pager, also when bundled
# (-lO) or abbreviated (--open-f).
case "$cmd" in
  "git grep "*)
    set -f
    for arg in $cmd; do
      case "$arg" in --op*|-[!-]*O*) block "git grep -O and --open-files-in-pager can run programs" ;; esac
    done ;;
esac

# gh: --web (-w) opens a browser, --watch waits without end; also bundled (-cw)
# or with a value (-w=true).
case "$cmd" in
  "gh "*)
    set -f
    for arg in $cmd; do
      case "$arg" in
        --web*|--watch*) block "gh --web and --watch are not allowed" ;;
        --*) ;;
        -*w*) block "gh --web and --watch are not allowed" ;;
      esac
    done ;;
esac

# Only these commands.
case "$cmd" in
  "git status"|"git status "*|"git diff"|"git diff "*|"git log"|"git log "*|"git show "*|"git grep "*|"git ls-tree "*|"git merge-base "*|"git rev-parse "*) exit 0 ;;
  "git fetch origin") exit 0 ;;
  "gh pr view "*|"gh pr diff "*|"gh pr checks "*|"gh issue view "*) exit 0 ;;
  "ls"|"ls "*|"grep "*) exit 0 ;;
esac
block "only read-only git, gh, ls and grep commands are allowed"
