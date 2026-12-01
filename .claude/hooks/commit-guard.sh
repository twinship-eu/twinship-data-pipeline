#!/usr/bin/env bash
# PreToolUse hook for Bash: lets a plain `git commit` through without a prompt
# only when it is safe. Otherwise it stays silent (the normal permission flow
# asks) or, on develop and main, denies. Needs jq; without it, it stays silent.
command -v jq >/dev/null 2>&1 || exit 0
input=$(cat)
cmd=$(printf '%s' "$input" | jq -r '.tool_input.command // empty')
cwd=$(printf '%s' "$input" | jq -r '.cwd // empty')
[ -n "$cwd" ] || exit 0

decide() {
  jq -n --arg d "$1" --arg r "$2" \
    '{hookSpecificOutput: {hookEventName: "PreToolUse", permissionDecision: $d, permissionDecisionReason: $r}}'
  exit 0
}

# A `git commit` anywhere in the command (also chained, or with git options before
# it), but not `git commit-tree` or `git commit-graph`.
commit_re='(^|[;&|(]|[[:space:]])git([[:space:]]+-[^[:space:]]+([[:space:]]+[^-[:space:]][^[:space:]]*)?)*[[:space:]]+commit([[:space:];&|)]|$)'
[[ "$cmd" =~ $commit_re ]] || exit 0

branch=$(git -C "$cwd" branch --show-current 2>/dev/null)
case "$branch" in
  develop|main) decide deny "No commits on $branch: work on a feature/, fix/, docs/, refactor/ or chore/ branch." ;;
  feature/*|fix/*|docs/*|refactor/*|chore/*) ;;
  *) exit 0 ;;
esac

# Only a command that is a plain `git commit` can be let through below.
case "$cmd" in "git commit"|"git commit "*) ;; *) exit 0 ;; esac

# Only these shapes are let through: -m "text" (no $, backtick or backslash),
# -F <file> (a relative path in the repository: no leading dot or slash, no ..),
# -q. Everything else (-a, --amend, --no-verify, --author, chaining, heredocs,
# substitution) goes to the normal permission flow.
re='^git commit( (-m "[^"$`\\]*"|-F [A-Za-z0-9_][A-Za-z0-9_./-]*|-q|--quiet))+$'
[[ "$cmd" =~ $re ]] || exit 0
case "$cmd" in *" -F "*..*|*" -F "*/.*) exit 0 ;; esac

# Everything changed in the tree is staged: no unstaged edits that are not ours.
[ -z "$(git -C "$cwd" diff --name-only)" ] || exit 0

[ -n "$(git -C "$cwd" diff --cached --no-renames --name-only)" ] || exit 0
# Deletions, and renames (shown as a deletion plus an addition), need a person.
[ -z "$(git -C "$cwd" diff --cached --no-renames --diff-filter=D --name-only)" ] || exit 0

# Protected paths need a person: built-in list plus the repository's own file.
top=$(git -C "$cwd" rev-parse --show-toplevel)
patterns=(
  '.claude/*' '.github/*' '.gitlab/*' '.gitlab-ci.yml' 'CODEOWNERS'
  '.env*' '*/.env*' 'Dockerfile*' '*/Dockerfile*'
  'package-lock.json' '*/package-lock.json' 'uv.lock' '*/uv.lock' 'poetry.lock' 'yarn.lock' 'pnpm-lock.yaml'
)
if [ -f "$top/.claude/commit-guard-protected.txt" ]; then
  while IFS= read -r line; do
    case "$line" in ''|'#'*) ;; *) patterns+=("$line") ;; esac
  done < "$top/.claude/commit-guard-protected.txt"
fi
set -f
# A message file (-F) must not be a protected path: its text would go into the commit.
read -ra words <<< "$cmd"
for ((i = 0; i < ${#words[@]}; i++)); do
  if [ "${words[i]}" = "-F" ]; then
    for p in "${patterns[@]}"; do
      # shellcheck disable=SC2254
      case "${words[i+1]:-}" in $p) exit 0 ;; esac
    done
  fi
done
# Names separated by NUL bytes, so that git doesn't quote unusual characters
# and every name is matched as it is.
while IFS= read -r -d '' f; do
  for p in "${patterns[@]}"; do
    # shellcheck disable=SC2254
    case "$f" in $p) exit 0 ;; esac
  done
done < <(git -C "$cwd" diff --cached --no-renames --name-only -z)

decide allow "Small commit on a work branch: everything staged, no protected paths, no deletions."
