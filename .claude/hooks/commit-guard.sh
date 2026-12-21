#!/usr/bin/env bash
# PreToolUse hook for Bash: lets a plain `git commit` through without a prompt
# only when it is safe, and asks a person in a confirmation prompt about any other
# commit, with the reason. On develop and main it denies a plain commit and asks
# about any other command that contains one (it may switch branch first, or commit
# elsewhere). Commands that neither commit nor mention `git commit` pass untouched;
# a mention (echo "git commit", a grep for it) counts as a command that contains
# a commit and is asked about, on every branch. Needs jq; without it, any
# call whose hook input contains "commit" asks, also in its description or working
# directory.
# Read with the builtin, so that this works without a PATH too.
IFS= read -r -d '' input || true
if ! command -v jq >/dev/null 2>&1; then
  case "$input" in *commit*) printf '%s\n' '{"hookSpecificOutput":{"hookEventName":"PreToolUse","permissionDecision":"ask","permissionDecisionReason":"The commit guard needs jq to check this command: a person decides."}}' ;; esac
  exit 0
fi
cmd=$(printf '%s' "$input" | jq -r '.tool_input.command // empty')
cwd=$(printf '%s' "$input" | jq -r '.cwd // empty')
decide() {
  jq -n --arg d "$1" --arg r "$2" \
    '{hookSpecificOutput: {hookEventName: "PreToolUse", permissionDecision: $d, permissionDecisionReason: $r}}'
  exit 0
}
ask() { decide ask "$1"; }

# A `git commit` anywhere in the command (also chained, quoted, or with git
# options before it), but not `git commit-tree` or `git commit-graph`.
q="'\""
commit_re="(^|[;&|(${q}]|[[:space:]])git([[:space:]]+-[^[:space:]]+([[:space:]]+[^-[:space:]][^[:space:]]*)?)*[[:space:]]+commit([[:space:];&|)${q}]|\$)"
[[ "$cmd" =~ $commit_re ]] || exit 0
[ -n "$cwd" ] || ask "No working directory: a person decides."

branch=$(git -C "$cwd" branch --show-current 2>/dev/null)
case "$branch" in
  develop|main)
    case "$cmd" in
      "git commit"|"git commit "*) decide deny "No commits on $branch: work on a feature/, fix/, docs/, refactor/ or chore/ branch." ;;
      *) decide ask "This command contains a git commit and runs on $branch: check which branch and repository the commit lands on." ;;
    esac ;;
  feature/*|fix/*|docs/*|refactor/*|chore/*) ;;
  *) ask "Not on a work branch (feature/, fix/, docs/, refactor/ or chore/): a person decides." ;;
esac

# Only a command that is a plain `git commit` can be let through below.
case "$cmd" in "git commit"|"git commit "*) ;; *) ask "Not a plain git commit (chained, quoted or with git options): a person decides." ;; esac

# Only these shapes are let through: -m "text" (no $, backtick or backslash)
# and -q. Everything else (-F, -a, --amend, --no-verify, --author, chaining,
# heredocs, substitution) asks a person.
re='^git commit( (-m "[^"$`\\]*"|-q|--quiet))+$'
[[ "$cmd" =~ $re ]] || ask "Only git commit with -m \"text\" or -q goes through without a prompt; -F, -a, --amend, --no-verify and other options need a person."

# Everything changed in the tree is staged: no unstaged edits that are not ours.
[ -z "$(git -C "$cwd" diff --name-only)" ] || ask "Unstaged changes in the working tree: a person decides."

[ -n "$(git -C "$cwd" diff --cached --no-renames --name-only)" ] || ask "Nothing is staged."
# Deletions, and renames (shown as a deletion plus an addition), need a person.
[ -z "$(git -C "$cwd" diff --cached --no-renames --diff-filter=D --name-only)" ] || ask "The commit deletes or renames files: a person decides."

top=$(git -C "$cwd" rev-parse --show-toplevel)
# A staged file that .gitignore excludes was force-added: it needs a person.
# check-ignore exits 0 when a path is ignored, 1 when none is, and higher on an
# error: anything but 1 needs a person.
git -C "$top" diff --cached --no-renames --name-only -z | git -C "$top" check-ignore --no-index -q -z --stdin
[ "$?" -eq 1 ] || ask "A staged file is ignored by .gitignore (force-added), or the check failed: a person decides."

# Protected paths need a person: built-in list plus the repository's own file.
patterns=(
  '.claude/*' '.github/*' '.gitlab/*' '.gitlab-ci.yml' 'CODEOWNERS'
  '.gitignore' '*/.gitignore' '.pre-commit-config.yaml'
  '.env*' '*/.env*' 'Dockerfile*' '*/Dockerfile*'
  'package-lock.json' '*/package-lock.json' 'uv.lock' '*/uv.lock' 'poetry.lock' 'yarn.lock' 'pnpm-lock.yaml'
)
if [ -f "$top/.claude/commit-guard-protected.txt" ]; then
  while IFS= read -r line; do
    case "$line" in ''|'#'*) ;; *) patterns+=("$line") ;; esac
  done < "$top/.claude/commit-guard-protected.txt"
fi
set -f
# Names separated by NUL bytes, so that git doesn't quote unusual characters
# and every name is matched as it is.
while IFS= read -r -d '' f; do
  for p in "${patterns[@]}"; do
    # shellcheck disable=SC2254
    case "$f" in $p) ask "The commit touches a protected path ($f): a person decides." ;; esac
  done
done < <(git -C "$cwd" diff --cached --no-renames --name-only -z)

decide allow "Commit on a work branch passes the mechanical checks: everything staged, nothing ignored, no protected paths, no deletions. Its size and scope are the agent's duty."
