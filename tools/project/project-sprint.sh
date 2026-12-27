project_sprint_of() {
  local branch=$1 dir=${2-.}
  git -C "$dir" config --local --get "branch.$branch.projectSprint" 2>/dev/null || true
}

project_sprint_refuse_unlabelled_part() {
  local branch=$1 goal
  [[ "$branch" =~ ^part/([^/]+)/([^/]+)$ ]] || return 0
  goal=${BASH_REMATCH[1]}
  [ -n "$(project_sprint_of "$branch")" ] && return 0
  project_error "Branch $branch has no recorded sprint. Record it with: git config --local branch.$branch.projectSprint $goal, then run the command again."
}

project_sprint_check_goal() {
  [[ "$1" =~ ^[a-z0-9]+(-[a-z0-9]+)*$ ]] ||
    project_error "Use a lowercase-hyphenated sprint goal, such as login-flow."
  git check-ref-format "refs/heads/sprint/$1" || project_error "Use a valid sprint goal."
}

project_sprint_remote_commit() {
  local branch=$1 sha
  sha=$(git ls-remote origin "refs/heads/$branch" | awk -v ref="refs/heads/$branch" '$2 == ref { print $1 }') ||
    project_error "Could not read origin's $branch."
  printf '%s\n' "$sha"
}

project_sprint_parts() {
  local goal=$1 dir=${2-.} line key value branch
  {
    while IFS= read -r line; do
      [ -n "$line" ] || continue
      key=${line%% *}
      value=${line#* }
      [ "$value" = "$goal" ] || continue
      branch=${key#branch.}
      branch=${branch%.projectsprint}
      [ -n "$branch" ] && printf '%s\n' "$branch"
    done < <(git -C "$dir" config --local --get-regexp '^branch\..*\.projectsprint$' 2>/dev/null || true)
  } | sort -u
}

project_sprint_print_parts() {
  local goal=$1 dir=${2-.} filter=${3:-all} repo base_uri pulls branch pr line printed=0 unreadable=false
  local -a parts=()
  repo=$( (project_repo) 2>/dev/null) || repo=""
  pulls=""
  if [ -n "$repo" ]; then
    base_uri=$(jq -rn --arg v "sprint/$goal" '$v | @uri')
    if ! pulls=$(gh api --hostname github.com --paginate --slurp "repos/$repo/pulls?state=all&base=$base_uri&per_page=100" 2>/dev/null); then
      pulls=""
      unreadable=true
    elif ! jq -e 'type == "array"' <<<"$pulls" >/dev/null 2>&1; then
      pulls=""
      unreadable=true
    fi
  else
    unreadable=true
  fi
  mapfile -t parts < <({
    project_sprint_parts "$goal" "$dir"
    if [ -n "$pulls" ]; then
      jq -r --arg base "sprint/$goal" --arg repo "$repo" '
        (if type == "array" and length > 0 and (.[0] | type) == "array" then [.[][]] else . end)
        | .[]? | select((.base.ref // "") == $base and ((.head.repo.full_name // "") | ascii_downcase) == ($repo | ascii_downcase)) | .head.ref // empty
      ' <<<"$pulls" 2>/dev/null || true
    fi
  } | sort -u | awk 'NF')
  if [ "$filter" = unmerged ]; then
    printf 'Parts not merged:\n'
  else
    printf 'Parts:\n'
  fi
  if [ "$unreadable" = true ]; then
    printf '  Could not read the part PR list from GitHub; this list may be incomplete.\n'
  fi
  if [ "${#parts[@]}" -eq 0 ]; then
    [ "$unreadable" = true ] || printf '  none\n'
    return 0
  fi
  for branch in "${parts[@]}"; do
    if [ -z "$repo" ]; then
      printf '  %s: PR unknown (GitHub query failed)\n' "$branch"
      printed=1
      continue
    fi
    if ! pr=$(gh api --hostname github.com "repos/$repo/pulls?state=all&head=${repo%%/*}:$branch" --jq '.[0] // empty' 2>/dev/null); then
      printf '  %s: PR unknown (GitHub query failed)\n' "$branch"
      printed=1
      continue
    fi
    if [ -z "$pr" ]; then
      printf '  %s: no PR\n' "$branch"
      printed=1
      continue
    fi
    if ! line=$(jq -r 'if .number == null then error("missing") else "#\(.number) \(if .merged_at != null then "merged" elif .state != "open" then .state elif .draft then "draft" else "open" end)" end' <<<"$pr" 2>/dev/null); then
      printf '  %s: PR unknown (GitHub query failed)\n' "$branch"
      printed=1
      continue
    fi
    if [ "$filter" = unmerged ] && [[ "$line" == *" merged" ]]; then
      continue
    fi
    printf '  %s: %s\n' "$branch" "$line"
    printed=1
  done
  if [ "$filter" = unmerged ] && [ "$printed" -eq 0 ] && [ "$unreadable" = false ]; then
    printf '  none\n'
  fi
}

project_sprint_print_status() {
  local goal=$1 dir=${2-.}
  printf 'Sprint: sprint/%s\n' "$goal"
  project_sprint_print_parts "$goal" "$dir"
}

project_sprint_start() {
  [ "$#" -eq 1 ] || project_error "$(project_usage sprint)"
  local goal=$1 branch default remote
  project_sprint_check_goal "$goal"
  branch="sprint/$goal"
  default=$(project_default_branch)
  if git show-ref --verify --quiet "refs/heads/$branch"; then
    project_error "Local branch $branch already exists."
  fi
  remote=$(project_sprint_remote_commit "$branch")
  [ -z "$remote" ] || project_error "Origin already has $branch."
  git fetch -q origin "refs/heads/$default:refs/remotes/origin/$default" ||
    project_error "Could not fetch origin's $default."
  git push -q origin "refs/remotes/origin/$default:refs/heads/$branch" ||
    project_error "Could not push $branch to origin."
  printf 'Created %s from origin/%s and pushed it.\n' "$branch" "$default"
  printf 'Start a part with: project start --sprint %s <part>\n' "$goal"
}

project_sprint_status() {
  [ "$#" -eq 1 ] || project_error "$(project_usage sprint)"
  project_sprint_check_goal "$1"
  project_sprint_print_status "$1"
}

project_sprint_ship() {
  [ "$#" -eq 1 ] || project_error "$(project_usage sprint)"
  local goal=$1 branch primary worktree remote repo base_uri pulls parts_json intent_file status=0 landed number merge_sha left_out_json included=()
  project_sprint_check_goal "$goal"
  branch="sprint/$goal"
  command -v no-mistakes >/dev/null || project_error "Install and initialize No Mistakes first."
  remote=$(project_sprint_remote_commit "$branch")
  [ -n "$remote" ] ||
    project_error "Sprint branch $branch does not exist on origin. Start it with: project sprint start $goal"
  primary=$(project_primary)
  worktree=$(project_worktree_of "$primary" "$branch")
  if [ -z "$worktree" ]; then
    if git -C "$primary" show-ref --verify --quiet "refs/heads/$branch"; then
      wt -C "$primary" switch --no-cd --no-hooks --yes "$branch" ||
        project_error "Could not create a worktree for $branch."
    else
      git fetch -q origin "refs/heads/$branch:refs/remotes/origin/$branch" ||
        project_error "Could not fetch origin's $branch."
      project_start_worktree "$primary" "$branch" "origin/$branch"
    fi
    worktree=$(project_worktree_of "$primary" "$branch")
  fi
  [ -n "$worktree" ] || project_error "Could not find a worktree for $branch."
  [ "$worktree" != "$primary" ] ||
    project_error "$branch is checked out in the primary checkout; switch it to the default branch and run this again."
  cd "$worktree"
  project_rebase_guard
  [ -z "$(git status --porcelain)" ] ||
    project_error "Commit or clean changes in $branch before shipping the sprint."
  project_catch_up "$branch"
  project_ship_format
  repo=$(project_repo)
  base_uri=$(jq -rn --arg v "$branch" '$v | @uri')
  pulls=$(gh api --hostname github.com --paginate --slurp "repos/$repo/pulls?state=closed&base=$base_uri&per_page=100") ||
    project_error "Could not read merged part pull requests for $branch from GitHub."
  parts_json=$(jq -c --arg base "$branch" --arg repo "$repo" '
    (if type == "array" and length > 0 and (.[0] | type) == "array" then [.[][]] else . end)
    | map(select(.merged_at != null and (.base.ref // "") == $base and ((.head.repo.full_name // "") | ascii_downcase) == ($repo | ascii_downcase)))
    | sort_by(.merged_at)
  ' <<<"$pulls") ||
    project_error "Could not read merged part pull requests for $branch from GitHub."
  landed=$(git log --format=%s HEAD | sed -nE 's/^.*\(#([0-9]+)\)$/\1/p') ||
    project_error "Could not read the commits on $branch."
  while read -r number merge_sha; do
    [ -n "$merge_sha" ] || continue
    if git merge-base --is-ancestor "$merge_sha" HEAD 2>/dev/null || grep -qx -- "$number" <<<"$landed"; then
      included+=("$merge_sha")
    fi
  done < <(jq -r '.[] | select(.merge_commit_sha != null) | "\(.number) \(.merge_commit_sha)"' <<<"$parts_json")
  left_out_json=$(jq -c '
    map(select(.merge_commit_sha != null and (.merge_commit_sha | IN($ARGS.positional[]) | not)))
  ' --args ${included[@]+"${included[@]}"} <<<"$parts_json") ||
    project_error "Could not select the merged part pull requests for $branch."
  parts_json=$(jq -c 'map(select(.merge_commit_sha | IN($ARGS.positional[])))' \
    --args ${included[@]+"${included[@]}"} <<<"$parts_json") ||
    project_error "Could not select the merged part pull requests for $branch."
  if [ "$(jq 'length' <<<"$left_out_json")" -gt 0 ]; then
    printf 'Merged part PRs targeting %s are not in the submitted HEAD, so they were left out: %s. If one landed on this sprint after the branch was synced, run project sprint ship %s again.\n' \
      "$branch" "$(jq -r 'map("#\(.number)") | join(", ")' <<<"$left_out_json")" "$goal" >&2
  fi
  [ "$(jq 'length' <<<"$parts_json")" -gt 0 ] ||
    project_error "No merged part pull requests target $branch yet."
  project_sprint_print_parts "$goal" "$worktree" unmerged >&2
  intent_file=$(mktemp)
  if ! jq -r --arg base "$branch" '
    def part_intent:
      (.body // "") | gsub("\r"; "")
      | (split("## Intent\n") | if length > 1 then .[1:] | join("## Intent\n") else .[0] // "" end)
      | (split("\n## What Changed\n")[0] // "") | sub("^\\s+"; "") | sub("\\s+$"; "");
    "Sprint \($base) delivers these merged part pull requests:\n\n" +
    (map("## Part PR #\(.number): \(.title)\n\(.html_url)\n\n\(part_intent)\n") | join("\n")) +
    "\nDecisions already answered on the part PRs, including roots and needs raised by review, are settled; do not re-raise them in this run.\n"
  ' <<<"$parts_json" >"$intent_file"; then
    rm -f "$intent_file"
    project_error "Could not build the sprint intent."
  fi
  if (project_repo) >/dev/null 2>&1; then
    "$0" protect --status >&2 ||
      printf 'WARNING: GitHub protection is unverified. You can submit a repair PR, but project finish requires protection.\n' >&2
  fi
  printf 'Submitting sprint %s from %s to No Mistakes with the merged part intents.\n' "$goal" "$branch" >&2
  no-mistakes axi run --intent-file "$intent_file" || status=$?
  rm -f "$intent_file"
  no-mistakes axi sync >/dev/null 2>&1 || true
  return "$status"
}

project_sprint() {
  local sub=${1-}
  [ "$#" -eq 0 ] || shift
  case "$sub" in
    start)
      project_sprint_start "$@"
      ;;
    ship)
      project_sprint_ship "$@"
      ;;
    status)
      project_sprint_status "$@"
      ;;
    *)
      project_error "$(project_usage sprint)"
      ;;
  esac
}
