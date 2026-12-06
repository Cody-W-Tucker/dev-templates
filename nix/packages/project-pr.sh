project_error() {
  printf 'project: %s\n' "$*" >&2
  exit 1
}

project_usage() {
  case "$1" in
    start) echo "Usage: project start <branch> [directory]" ;;
    ship) echo "Usage: project ship [--] '<what the user asked for>' | project ship --intent-file <path>" ;;
    finish) echo "Usage: project finish <PR number> <full reviewed head SHA>" ;;
    pr-workflow) echo "Usage: project pr-workflow <full dev-templates commit SHA>" ;;
    update-workflow) echo "Usage: project update-workflow <full dev-templates commit SHA>" ;;
    docs-workflow) echo "Usage: project docs-workflow <full dev-templates commit SHA>" ;;
    protect) echo "Usage: project protect [--status|--apply]" ;;
  esac
}

project_primary() {
  local entry
  IFS= read -r -d '' entry < <(git worktree list --porcelain -z) ||
    project_error "Run this inside a Git working copy."
  printf '%s\n' "${entry#worktree }"
}

project_start() {
  [ "$#" -ge 1 ] && [ "$#" -le 2 ] || project_error "$(project_usage start)"
  local branch=$1 primary remote_head base target
  if [[ "$branch" == -* ]] || ! git check-ref-format "refs/heads/$branch"; then
    project_error "Use a valid branch name."
  fi
  primary=$(project_primary)
  remote_head=$(git ls-remote --symref origin HEAD)
  if [[ "$remote_head" =~ ^ref:\ (refs/heads/[^[:space:]]+)[[:space:]]+HEAD$'\n' ]]; then
    base=${BASH_REMATCH[1]}
  else
    project_error "origin has no default branch. Push the initial project before starting work."
  fi
  [ "$base" != "refs/heads/$branch" ] || project_error "Use a feature branch, not origin's default branch."
  target=${2:-"${primary}.worktrees/$branch"}
  git fetch origin "$base:refs/remotes/origin/${base#refs/heads/}"
  git worktree add --no-track -b "$branch" -- "$target" "refs/remotes/origin/${base#refs/heads/}"
}

project_ship() {
  local intent root primary changes
  if [ "${1-}" = --intent-file ]; then
    [ "$#" -eq 2 ] || project_error "$(project_usage ship)"
    [ -f "$2" ] && [ -r "$2" ] || project_error "No readable intent file at $2."
    grep -q '[^[:space:]]' < "$2" || project_error "The intent file $2 is empty; write what the user asked for in it."
    intent=(--intent-file "$(realpath -- "$2")")
  else
    if [ "${1-}" = -- ]; then
      shift
    elif [[ "${1-}" == -* ]]; then
      project_error "$(project_usage ship)"
    fi
    [ "$#" -eq 1 ] && [[ "$1" =~ [^[:space:]] ]] || project_error "$(project_usage ship)"
    intent=(--intent "$1")
  fi
  root=$(git rev-parse --show-toplevel)
  primary=$(project_primary)
  [ "$root" != "$primary" ] || project_error "Use project start and work in the separate working copy."
  git symbolic-ref --quiet HEAD >/dev/null || project_error "Use a named feature branch."
  changes=$(git status --porcelain)
  [ -z "$changes" ] || project_error "Commit your work before submitting it."
  command -v no-mistakes >/dev/null || project_error "Install and initialize No Mistakes first."
  cd "$root"
  if [ "${intent[0]}" = --intent-file ]; then
    printf 'Submitting to No Mistakes with the intent in %s\n' "${intent[1]}" >&2
  else
    printf 'Submitting to No Mistakes with intent: %s\n' "${intent[1]}" >&2
  fi
  exec no-mistakes axi run "${intent[@]}"
}

project_repo() {
  local url
  url=$(git remote get-url origin)
  if [[ "$url" =~ ^(https://github\.com/|git@github\.com:|ssh://git@github\.com/)([[:alnum:]_.-]+/[[:alnum:]_.-]+)$ ]]; then
    printf '%s\n' "${BASH_REMATCH[2]%.git}"
  else
    project_error "Use an origin URL pointing to a repository on github.com."
  fi
}

project_finish() {
  [ "$#" -eq 2 ] && [[ "$1" =~ ^[1-9][0-9]*$ && "$2" =~ ^[0-9a-f]{40}$ ]] ||
    project_error "$(project_usage finish)"
  local repo pr base head branch root primary result kept
  repo=$(project_repo)
  pr=$(gh api --hostname github.com "repos/$repo/pulls/$1")
  base=$(jq -er '.base.repo.default_branch' <<<"$pr")
  jq -e --arg base "$base" --arg sha "$2" \
    '.state == "open" and (.draft | not) and .base.ref == $base and .head.sha == $sha' <<<"$pr" >/dev/null ||
    project_error "The PR must be open, ready for review, aimed at the default branch, and still at the reviewed SHA."
  head=$(jq -er --arg repo "$repo" 'select((.head.repo.full_name | ascii_downcase) == ($repo | ascii_downcase)) | .head.ref' <<<"$pr") ||
    head=""
  root=$(git rev-parse --show-toplevel)
  primary=$(project_primary)
  branch=$(git symbolic-ref --short --quiet HEAD || true)
  result=$(gh api --hostname github.com --method PUT "repos/$repo/pulls/$1/merge" -f merge_method=squash -f "sha=$2")
  jq -e '.merged == true' <<<"$result" >/dev/null || project_error "GitHub did not merge the PR."
  printf 'Merged https://github.com/%s/pull/%s\n' "$repo" "$1"
  [ "$root" != "$primary" ] || return 0
  if [ -z "$head" ] || [ "$branch" != "$head" ]; then
    kept="it is on ${branch:-a detached HEAD}, not the PR's branch"
  elif [ -n "$(git status --porcelain)" ]; then
    kept="it has changes that were never committed"
  elif ! git cat-file -e "$2^{commit}" 2>/dev/null &&
    ! git fetch -q origin "refs/pull/$1/head" 2>/dev/null; then
    kept="the merged head $2 could not be fetched to compare it with"
  elif ! git merge-base --is-ancestor HEAD "$2"; then
    kept="it has commits the merged PR does not contain"
  elif git -C "$primary" worktree remove -- "$root"; then
    return 0
  else
    kept="git worktree remove refused it"
  fi
  printf 'Merged, but left the working copy at %s in place: %s. Check it, then remove it with git -C %q worktree remove %q.\n' \
    "$root" "$kept" "$primary" "$root" >&2
}

project_pr_workflow() {
  [ "$#" -eq 1 ] && [[ "$1" =~ ^[0-9a-f]{40}$ ]] ||
    project_error "$(project_usage pr-workflow)"
  cat <<EOF
name: Playbook PR
on:
  pull_request:
    types: [opened, edited, reopened, synchronize, ready_for_review]
permissions:
  contents: read
  pull-requests: read
jobs:
  pr-gate:
    name: Playbook PR gate
    uses: Cody-W-Tucker/dev-templates/.github/workflows/pr-gate.yml@$1
EOF
}

project_update_workflow() {
  [ "$#" -eq 1 ] && [[ "$1" =~ ^[0-9a-f]{40}$ ]] ||
    project_error "$(project_usage update-workflow)"
  cat <<EOF
name: Update flake inputs
on:
  workflow_dispatch:
  schedule:
    - cron: "0 0 * * 0"
permissions:
  contents: write
  pull-requests: write
jobs:
  update:
    name: Update flake inputs
    uses: Cody-W-Tucker/dev-templates/.github/workflows/update-inputs.yml@$1
EOF
}

project_docs_workflow() {
  [ "$#" -eq 1 ] && [[ "$1" =~ ^[0-9a-f]{40}$ ]] ||
    project_error "$(project_usage docs-workflow)"
  cat <<EOF
name: Docs
on:
  push:
    branches: [main]
    paths: ["docs/**", ".github/workflows/docs.yml"]
  pull_request:
    paths: ["docs/**", ".github/workflows/docs.yml"]
  workflow_dispatch:
permissions:
  contents: read
  pages: write
  id-token: write
jobs:
  docs:
    name: Docs
    uses: Cody-W-Tucker/dev-templates/.github/workflows/docs.yml@$1
    with:
      publish: \${{ github.event_name != 'pull_request' }}
EOF
}

project_protect() {
  local mode=${1:---plan} repo desired listed id settings
  local name='Playbook PR protection'
  local context='Playbook PR gate / No Mistakes'
  [ "$#" -le 1 ] || project_error "$(project_usage protect)"
  case "$mode" in
    --plan | --status | --apply) ;;
    *) project_error "$(project_usage protect)" ;;
  esac
  desired=$(jq -n --arg name "$name" --arg context "$context" '{
    name: $name, target: "branch", enforcement: "active", bypass_actors: [],
    conditions: {ref_name: {include: ["~DEFAULT_BRANCH"], exclude: []}},
    rules: [
      {type: "deletion"},
      {type: "non_fast_forward"},
      {type: "pull_request", parameters: {
        allowed_merge_methods: ["squash"], required_approving_review_count: 0,
        dismiss_stale_reviews_on_push: false, require_code_owner_review: false,
        require_last_push_approval: false, required_review_thread_resolution: false
      }},
      {type: "required_status_checks", parameters: {
        strict_required_status_checks_policy: false,
        required_status_checks: [{context: $context, integration_id: 15368}]
      }}
    ]
  }')
  if [ "$mode" = --plan ]; then
    printf '%s\n' "$desired"
    return
  fi

  repo=$(project_repo)
  settings=$(gh api --hostname github.com "repos/$repo")
  jq -e '.allow_squash_merge' <<<"$settings" >/dev/null ||
    project_error "Enable squash merges in GitHub settings first."
  listed=$(gh api --hostname github.com --paginate --slurp "repos/$repo/rulesets?includes_parents=false")
  id=$(jq -er --arg name "$name" '[.[][] | select(.name == $name) | .id] |
    if length > 1 then error("multiple Playbook PR rulesets") else .[0] // "" end' <<<"$listed")
  if [ -z "$id" ]; then
    [ "$mode" = --apply ] || project_error "No Playbook PR ruleset on $repo."
    gh api --hostname github.com --method POST "repos/$repo/rulesets" --input - <<<"$desired" >/dev/null
  else
    gh api --hostname github.com "repos/$repo/rulesets/$id" |
      jq -e --argjson expected "$desired" '
        .target == $expected.target and .enforcement == $expected.enforcement and
        .bypass_actors == [] and .conditions.ref_name == $expected.conditions.ref_name and
        ([.rules[].type] | contains(["deletion", "non_fast_forward"])) and
        any(.rules[]; .type == "pull_request" and .parameters.allowed_merge_methods == ["squash"]) and
        any(.rules[]; .type == "required_status_checks" and
          (.parameters.required_status_checks | contains($expected.rules[3].parameters.required_status_checks)))
      ' >/dev/null || project_error "The existing ruleset differs from the baseline or cannot be fully read. Review it on GitHub; it was not overwritten."
  fi

  if [ "$mode" = --apply ]; then
    gh api --hostname github.com --method PATCH "repos/$repo" -F delete_branch_on_merge=true >/dev/null
  else
    jq -e '.delete_branch_on_merge' <<<"$settings" >/dev/null ||
      project_error "Enable automatic branch deletion in GitHub settings."
  fi
  printf 'Playbook PR ruleset is active on %s.\n' "$repo"
}
