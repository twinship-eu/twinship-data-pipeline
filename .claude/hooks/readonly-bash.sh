#!/bin/bash
# Read-only guard for the pr-reviewer agent (Bash tool only).
# Reads the tool call as JSON on stdin. Exit 2 blocks the command and shows stderr to the agent.
block() { echo "Blocked: $1" >&2; exit 2; }

command -v jq >/dev/null 2>&1 || block "jq is not installed, so the command cannot be checked"
cmd=$(jq -r '.tool_input.command // empty') || block "the command could not be read"
[ -n "$cmd" ] || block "no command to check"

# No chaining, pipes, redirection, substitution, variables, braces, parentheses or line
# breaks: braces can build an option ({--output=x,HEAD}), and zsh runs commands from
# =(...) and glob qualifiers *(e:...:).
case "$cmd" in
  *';'*|*'&'*|*'|'*|*'<'*|*'>'*|*'`'*|*'$'*|*'{'*|*'}'*|*'('*|*')'*|*$'\n'*|*$'\r'*) block "chaining, pipes, redirection, substitution, variables, braces, parentheses and line breaks are not allowed" ;;
esac

# The shell removes quotes and backslashes and splits on tabs before git sees the
# arguments, so the checks below look at a copy without them ("--out\put" is --output).
plain=$(printf '%s' "$cmd" | tr -d "\"'\\" | tr '\t' ' ')

# Options that write files or run other programs, also abbreviated (git accepts
# unique prefixes such as --out, --ext, --textc).
case "$plain" in
  *" --out"*|*" --ext"*|*" --textc"*|*" --open"*|*" --exec"*|*" -O"*) block "this option can write files or run programs" ;;
esac

# git grep runs a program for -O and --open-files-in-pager, also when bundled
# (-lO) or abbreviated (--open-f).
case "$plain" in
  "git grep "*)
    set -f
    for arg in $plain; do
      case "$arg" in --op*|-[!-]*O*) block "git grep -O and --open-files-in-pager can run programs" ;; esac
    done ;;
esac

# gh: --web (-w) opens a browser, --watch waits without end; also bundled (-cw)
# or with a value (-w=true).
case "$plain" in
  "gh "*)
    set -f
    for arg in $plain; do
      case "$arg" in
        --web*|--watch*) block "gh --web and --watch are not allowed" ;;
        --*) ;;
        -*w*) block "gh --web and --watch are not allowed" ;;
      esac
    done ;;
esac

# Only these commands.
case "$plain" in
  "git status"|"git status "*|"git diff"|"git diff "*|"git log"|"git log "*|"git show "*|"git grep "*|"git ls-tree "*|"git merge-base "*|"git rev-parse "*) exit 0 ;;
  "git fetch origin") exit 0 ;;
  "gh pr view "*|"gh pr diff "*|"gh pr checks "*|"gh issue view "*) exit 0 ;;
  "ls"|"ls "*|"grep "*) exit 0 ;;
esac
block "only read-only git, gh, ls and grep commands are allowed"
