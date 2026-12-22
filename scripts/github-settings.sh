#!/bin/bash
# The repository's GitHub security settings, kept as code.
#   scripts/github-settings.sh            show what would be sent; changes nothing
#   scripts/github-settings.sh --apply    apply it (needs admin and a signed-in gh)
# Push main first: the rules need the branch to exist. Safe to run again.
set -euo pipefail
cd "$(dirname "$0")/.."

repo=repos/Slash-ui/finder-quick-actions
apply=no
case "${1:-}" in
  "") ;;
  --apply) apply=yes ;;
  *) echo "usage: $0 [--apply]" >&2; exit 2 ;;
esac

# send <method> <path> [json]
send() {
  echo "$1 $2 ${3:-}"
  if [ "$apply" = no ]; then return; fi
  if [ -n "${3:-}" ]; then
    gh api --silent -X "$1" "$2" --input - <<< "$3"
  else
    gh api --silent -X "$1" "$2"
  fi
}

# ruleset <name> <json>: create it, or update the one with the same name
ruleset() {
  local id
  id=$(gh api "$repo/rulesets" --jq ".[] | select(.name == \"$1\") | .id")
  if [ -n "$id" ]; then send PUT "$repo/rulesets/$id" "$2"; else send POST "$repo/rulesets" "$2"; fi
}

# Squash merges only. The commit is just the pull request title, so credit
# lines in a description or a branch never reach main.
send PATCH "$repo" '{
  "allow_squash_merge": true, "allow_merge_commit": false, "allow_rebase_merge": false,
  "squash_merge_commit_title": "PR_TITLE", "squash_merge_commit_message": "BLANK",
  "delete_branch_on_merge": true, "has_wiki": false,
  "security_and_analysis": {
    "secret_scanning": {"status": "enabled"},
    "secret_scanning_push_protection": {"status": "enabled"}
  }
}'

# Private reports from the public, and alerts for vulnerable dependencies.
# Dependabot's automatic pull requests stay off: it would author the commits.
send PUT "$repo/private-vulnerability-reporting"
send PUT "$repo/vulnerability-alerts"

# Workflows: read-only by default, GitHub's own actions only, pinned by commit,
# and a person approves runs from anyone outside the organisation.
send PUT "$repo/actions/permissions" '{"enabled": true, "allowed_actions": "selected", "sha_pinning_required": true}'
send PUT "$repo/actions/permissions/selected-actions" '{"github_owned_allowed": true, "verified_allowed": false, "patterns_allowed": []}'
send PUT "$repo/actions/permissions/workflow" '{"default_workflow_permissions": "read", "can_approve_pull_request_reviews": false}'
send PUT "$repo/actions/permissions/fork-pr-contributor-approval" '{"approval_policy": "all_external_contributors"}'

# The website. Only the release workflow, on a version tag, may publish it.
if gh api --silent "$repo/pages" 2>/dev/null; then method=PUT; else method=POST; fi
send "$method" "$repo/pages" '{"build_type": "workflow"}'
send PUT "$repo/environments/github-pages" '{"deployment_branch_policy": {"protected_branches": false, "custom_branch_policies": true}}'
policies=$(gh api "$repo/environments/github-pages/deployment-branch-policies" \
  --jq '.branch_policies[] | "\(.id) \(.type) \(.name)"' 2>/dev/null || true)
if ! grep -q ' tag v\*$' <<< "$policies"; then
  send POST "$repo/environments/github-pages/deployment-branch-policies" '{"name": "v*", "type": "tag"}'
fi
# GitHub lets main publish too when Pages is first turned on; remove that and any other.
while read -r id rule; do
  if [ -n "$id" ] && [ "$rule" != 'tag v*' ]; then
    send DELETE "$repo/environments/github-pages/deployment-branch-policies/$id"
  fi
done <<< "$policies"

# No bypass, admins included. No approval count: GitHub doesn't let a sole
# maintainer approve their own pull request.
ruleset main '{
  "name": "main", "target": "branch", "enforcement": "active", "bypass_actors": [],
  "conditions": {"ref_name": {"include": ["~DEFAULT_BRANCH"], "exclude": []}},
  "rules": [
    {"type": "deletion"},
    {"type": "non_fast_forward"},
    {"type": "required_linear_history"},
    {"type": "required_signatures"},
    {"type": "pull_request", "parameters": {
      "allowed_merge_methods": ["squash"], "required_approving_review_count": 0,
      "dismiss_stale_reviews_on_push": true, "require_code_owner_review": false,
      "require_last_push_approval": false, "required_review_thread_resolution": true}},
    {"type": "required_status_checks", "parameters": {
      "strict_required_status_checks_policy": true,
      "required_status_checks": [{"context": "Lint and scan"}, {"context": "Tests on macOS"}]}}
  ]
}'
ruleset release-tags '{
  "name": "release-tags", "target": "tag", "enforcement": "active", "bypass_actors": [],
  "conditions": {"ref_name": {"include": ["refs/tags/v*"], "exclude": []}},
  "rules": [{"type": "deletion"}, {"type": "update"}]
}'

# CodeQL code scanning for the Python scripts and the workflows.
send PATCH "$repo/code-scanning/default-setup" '{"state": "configured", "languages": ["actions", "python"]}'

if [ "$apply" = yes ]; then echo "Applied."; else echo "Nothing was changed. Add --apply to send this."; fi
