#!/usr/bin/env bash
# Usage: bash tests/test_commit_guard.sh  (from any directory)
set -u
ROOT="$(cd "$(dirname "$0")/.." && pwd)"
HOOK="$ROOT/.claude/hooks/commit-guard.sh"
# The hook needs jq for every case below (without it, it asks about anything that may commit): skip, except in CI.
if ! command -v jq >/dev/null 2>&1; then
  if [ -n "${CI:-}" ]; then echo "FAIL jq is needed in CI"; exit 1; fi
  echo "skip the commit guard's test: jq is not installed"; exit 0
fi
# Every git command below runs with -C "$T": an empty or wrong $T would run them on this
# repository (reset --hard, clean, commit). Stop unless $T is a fresh folder outside it.
T=$(mktemp -d) || { echo "FAIL mktemp -d failed"; exit 1; }
if [ -z "$T" ] || [ ! -d "$T" ]; then echo "FAIL no temporary folder"; exit 1; fi
case "$(cd "$T" && pwd -P)/" in "$(cd "$ROOT" && pwd -P)/"*) echo "FAIL temporary folder inside the repository"; exit 1 ;; esac
trap 'rm -rf "$T"' EXIT
fail=0
git -C "$T" init -q -b develop; git -C "$T" config user.email t@example.com; git -C "$T" config user.name t
echo a > "$T/a.txt"; mkdir "$T/docs"; echo d > "$T/docs/d.md"; echo v > "$T/rules.yaml"
git -C "$T" add -A; git -C "$T" commit -qm init
mkdir -p "$T/.claude"; printf '# repository\nrules.yaml\nrules/*\ndocs/records/*\n' > "$T/.claude/commit-guard-protected.txt"
git -C "$T" add -A; git -C "$T" commit -qm guard

run() { # command -> decision (allow, deny, ask or none)
  printf '{"cwd":"%s","tool_input":{"command":%s}}' "$T" "$(printf '%s' "$1" | jq -Rs .)" | bash "$HOOK" | jq -r '.hookSpecificOutput.permissionDecision // empty'
}
expect() { # name expected command
  got=$(run "$3"); [ -z "$got" ] && got=none
  if [ "$got" = "$2" ]; then echo "ok   $1"; else echo "FAIL $1: expected $2, got $got"; fail=1; fi
}
reset() { git -C "$T" reset -q --hard; git -C "$T" clean -qfd -e .claude; }

git -C "$T" checkout -q -b docs/x
echo 1 >> "$T/docs/d.md"; git -C "$T" add docs/d.md
expect "plain commit on a work branch"       allow 'git commit -m "docs: update d"'
expect "-F file"                              ask   'git commit -F msg.txt'
printf 'secret/*\n' > "$T/.gitignore"; mkdir -p "$T/secret"; echo s > "$T/secret/s.txt"
git -C "$T" add .gitignore; git -C "$T" commit -qm ignore; echo 2 >> "$T/docs/d.md"; git -C "$T" add docs/d.md; git -C "$T" add -f secret/s.txt
expect "force-added ignored file"             ask   'git commit -m "docs: d"'
git -C "$T" reset -q secret/s.txt; rm -rf "$T/secret"
echo x >> "$T/.gitignore"; git -C "$T" add .gitignore
expect ".gitignore is protected"              ask   'git commit -m "chore: ignore"'
git -C "$T" reset -q .gitignore; git -C "$T" checkout -q -- .gitignore
expect "amend"                                ask   'git commit --amend -m "x"'
expect "-a"                                   ask   'git commit -a -m "x"'
expect "--no-verify"                          ask   'git commit --no-verify -m "x"'
expect "--author"                             ask   'git commit --author="C <c@c>" -m "x"'
expect "chained"                              ask   'git commit -m "x" && git push'
expect "chained with ;"                       ask   'git commit -m "x"; rm -rf /'
expect "substitution in message"              ask   'git commit -m "$(cat f)"'
expect "backtick in message"                  ask   'git commit -m "`id`"'
expect "heredoc"                              ask   'git commit -F - <<EOF
x
EOF'
expect "not a commit"                         none  'git status'
expect "commit-tree is not commit"            none  'git commit-tree HEAD^{tree}'
expect "a mention of a commit asks"           ask   'echo "git commit"'
got=$(printf '{"tool_input":{"command":"git commit -m \\"x\\""}}' | bash "$HOOK" | jq -r '.hookSpecificOutput | "\(.permissionDecision) \(.permissionDecisionReason)"')
case "$got" in "ask No working directory"*) echo "ok   commit without a working directory";; *) echo "FAIL commit without a working directory: expected ask for that reason, got $got"; fail=1;; esac
got=$(printf '{"tool_input":{"command":"git status"}}' | bash "$HOOK" | jq -r '.hookSpecificOutput.permissionDecision // empty'); [ -z "$got" ] && got=none
if [ "$got" = none ]; then echo "ok   not a commit, without a working directory"; else echo "FAIL not a commit, without a working directory: expected none, got $got"; fail=1; fi
echo 2 >> "$T/a.txt"
expect "unstaged edit in the tree"            ask   'git commit -m "x"'
git -C "$T" checkout -q -- a.txt
echo 3 > "$T/.env"; git -C "$T" add -f .env
expect "protected path (built in)"            ask   'git commit -m "x"'
git -C "$T" reset -q .env; rm "$T/.env"
expect "-F a protected file"                   ask   'git commit -F rules/x.md'
echo 4 >> "$T/rules.yaml"; git -C "$T" add rules.yaml
expect "protected path (repository file)"     ask   'git commit -m "x"'
got=$(printf '{"cwd":"%s","tool_input":{"command":"git commit -m \\"x\\""}}' "$T" | bash "$HOOK" | jq -r '.hookSpecificOutput.permissionDecisionReason // empty')
case "$got" in *"protected path (rules.yaml)"*) echo "ok   protected-path reason names the file";; *) echo "FAIL protected-path reason: expected the file, got $got"; fail=1;; esac
git -C "$T" reset -q rules.yaml; git -C "$T" checkout -q -- rules.yaml
git -C "$T" rm -q a.txt
expect "deletion"                             ask   'git commit -m "x"'
git -C "$T" reset -q --hard
git -C "$T" mv docs/d.md docs/e.md
expect "rename"                               ask   'git commit -m "x"'
git -C "$T" reset -q --hard
expect "nothing staged"                       ask   'git commit -m "x"'
git -C "$T" checkout -q develop; echo 5 >> "$T/docs/d.md"; git -C "$T" add docs/d.md
expect "commit on develop"                    deny  'git commit -m "x"'
expect "chained commit on develop"            ask   'git add docs/d.md && git commit -m "x"'
expect "git -C before commit on develop"      ask   'git -C . commit -m "x"'
expect "commit after ; on develop"            ask   'true; git commit -m "x"'
expect "switch, then commit, on develop"      ask   'git switch -c docs/y && git commit -m "x"'
expect "text mentioning git commit on develop" ask  'gh pr create --body "then git commit it"'
expect "commit in sh -c on develop"            ask  "sh -c 'git commit -m x'"
expect "git commit in double quotes on develop" ask 'echo "git commit"'
expect "git log mentioning commit on develop" none  'git log --grep commit'
expect "commit-graph is not a commit"        none  'git commit-graph write'
git -C "$T" reset -q --hard; git -C "$T" checkout -q -b main
echo 7 >> "$T/docs/d.md"; git -C "$T" add docs/d.md
expect "commit on main"                       deny  'git commit -m "x"'
git -C "$T" reset -q --hard; git -C "$T" checkout -q -b scratch
echo 6 >> "$T/docs/d.md"; git -C "$T" add docs/d.md
expect "branch without a work prefix"         ask   'git commit -m "x"'
git -C "$T" reset -q --hard; git -C "$T" checkout -q docs/x
echo 8 >> "$T/docs/d.md"; git -C "$T" add docs/d.md
# Every -F goes to a person (line 36); these stay in case -F is let through again.
expect "-F outside the repository"            ask   'git commit -F ../msg.txt'
expect "-F absolute"                          ask   'git commit -F /etc/passwd'
expect "-F hidden file"                       ask   'git commit -F .env'
expect "-F file in a hidden folder"           ask   'git commit -F config/.env'
git -C "$T" reset -q --hard
mkdir -p "$T/rules/extra"; echo x > "$T/rules/extra/x.yaml"; git -C "$T" add rules
expect "protected nested path"                ask   'git commit -m "x"'
reset
mkdir -p "$T/docs/records"; echo x > "$T/docs/records/0099-é.md"; git -C "$T" add docs/records
expect "protected path with a non-ASCII name" ask   'git commit -m "x"'
reset
# The repository's own list: a file matching each pattern asks.
# The list is committed in the test repository first, so that nothing is left unstaged.
cp "$ROOT/.claude/commit-guard-protected.txt" "$T/.claude/commit-guard-protected.txt"
git -C "$T" add -f .claude; git -C "$T" commit -qm "the repository's list"
echo control > "$T/unprotected.txt"; git -C "$T" add unprotected.txt
expect "control: an unprotected file with the repository's list" allow 'git commit -m "x"'
git -C "$T" reset -q; rm -f "$T/unprotected.txt"
while IFS= read -r p; do
  case "$p" in ''|'#'*) continue ;; esac
  f=$(printf '%s' "$p" | sed 's/\*/sample/g')
  mkdir -p "$T/$(dirname "$f")"; echo x > "$T/$f"; git -C "$T" add -f "$f"
  expect "protected in this repository: $p" ask  'git commit -m "x"'
  git -C "$T" reset -q; rm -rf "$T/$f"
done < "$ROOT/.claude/commit-guard-protected.txt"
reset; git -C "$T" checkout -q -b fix/x
echo 9 >> "$T/docs/d.md"; git -C "$T" add docs/d.md
expect "plain commit on a fix branch"         allow 'git commit -m "fix: d"'
reset
got=$(printf 'not json' | bash "$HOOK" 2>/dev/null | jq -r '.hookSpecificOutput.permissionDecision // empty' 2>/dev/null); [ -z "$got" ] && got=none
if [ "$got" = none ]; then echo "ok   malformed input"; else echo "FAIL malformed input: expected none, got $got"; fail=1; fi
mkdir -p "$T/nojq"
got=$(printf '{"cwd":"%s","tool_input":{"command":"git commit -m x"}}' "$T" | PATH="$T/nojq" /bin/bash "$HOOK" 2>/dev/null)
case "$got" in *'"permissionDecision":"ask"'*) echo "ok   without jq: asks";; *) echo "FAIL without jq: expected ask, got $got"; fail=1;; esac
got=$(printf '{"cwd":"%s","tool_input":{"command":"git status"}}' "$T" | PATH="$T/nojq" /bin/bash "$HOOK" 2>/dev/null)
if [ -z "$got" ]; then echo "ok   without jq: a command that does not commit passes"; else echo "FAIL without jq, not a commit: expected no decision, got $got"; fail=1; fi
exit $fail
