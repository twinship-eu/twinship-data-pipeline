#!/bin/bash
# Read-only guard for the pr-reviewer agent (Bash tool only).
# Reads the tool call as JSON on stdin. Exit 2 blocks the command and shows stderr to the agent.
block() { echo "Blocked: $1" >&2; exit 2; }

command -v jq >/dev/null 2>&1 || block "jq is not installed, so the command cannot be checked"
cmd=$(jq -r '.tool_input.command // empty') || block "the command could not be read"
[ -n "$cmd" ] || block "no command to check"

# No chaining, pipes, redirection, substitution, expansion, escapes, tabs or
# line breaks, inside quotes too: refused everywhere, so nothing has to be parsed.
# Parentheses too: in zsh, =(cmd) and glob qualifiers such as *(e:...:) run programs.
case "$cmd" in
  *';'*|*'&'*|*'|'*|*'<'*|*'>'*|*'`'*|*'$'*|*'\'*|*'{'*|*'}'*|*'('*|*')'*|*$'\t'*|*$'\n'*|*$'\r'*) block "chaining, pipes, redirection, substitution, expansion, parentheses, escapes, tabs, line breaks and carriage returns are not allowed, inside quotes too" ;;
esac

# The options are checked word by word on the command without its quotes, so
# that a quoted option ("--output=f") is seen as the option it is.
plain=$(printf '%s' "$cmd" | tr -d '"'"'")
set -f

# Options that write files or run other programs, also abbreviated as git
# accepts (--ext, --textc, --out).
for arg in $plain; do
  case "$arg" in
    --out*|--ext*|--textc*|--open-f*|--exec*) block "this option can write files or run programs" ;;
  esac
done

# git grep runs a program for -O and --open-files-in-pager, also when bundled
# (-lO) or abbreviated (--op).
case "$plain" in
  "git grep "*)
    for arg in $plain; do
      case "$arg" in --op*|-O*|-[!-]*O*) block "git grep -O and --open-files-in-pager can run programs" ;; esac
    done ;;
esac

# gh: --web (-w) opens a browser, --watch waits without end; also bundled (-cw)
# or with a value (-w=true).
case "$plain" in
  "gh "*)
    for arg in $plain; do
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
