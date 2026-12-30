PROTECT_HTTP_STATUS=000
PROTECT_HTTP_BODY=''
PROTECT_GATE='Playbook PR gate / No Mistakes'
PROTECT_VERIFY='Playbook CI / Verify'
PROTECT_REQUIRED='[]'
PROTECT_RULESETS_WAIVED=false

project_protect_parse_exceptions() {
  local parsed
  parsed=$(printf '%s\n' "$1" | yq eval -o=json '.' - 2>/dev/null) || return 1
  jq -ce '
    select(type == "object" and keys == ["exceptions"]) | .exceptions |
    select(type == "object" and length > 0 and (keys - ["rulesets", "verify"]) == []) |
    select(all(.[]; type == "string" and test("[^[:space:]]")))
  ' <<<"$parsed" 2>/dev/null
}

project_protect_remote_exceptions() {
  local repo=$1 branch=$2 encoded decoded
  encoded=$(jq -rn --arg v "$branch" '$v | @uri')
  if ! project_protect_http_get "repos/$repo/contents/checks/protection.yml?ref=$encoded"; then
    [ "$PROTECT_HTTP_STATUS" = 404 ] || return 1
    printf '{}\n'
    return 0
  fi
  decoded=$(jq -er '.content' <<<"$PROTECT_HTTP_BODY" 2>/dev/null | tr -d '\r\n' | base64 -d 2>/dev/null) || return 1
  project_protect_parse_exceptions "$decoded"
}

project_protect_required() {
  jq -cn --arg gate "$PROTECT_GATE" --arg verify "$PROTECT_VERIFY" --argjson exceptions "$1" \
    '[$gate] + (if $exceptions | has("verify") then [] else [$verify] end)'
}

project_protect_head_passed() {
  local repo=$1 sha=$2 required=${3:-$PROTECT_REQUIRED} runs='[]' page=1 page_runs count
  while :; do
    page_runs=$(gh api --hostname github.com "repos/$repo/commits/$sha/check-runs?per_page=100&page=$page" 2>/dev/null) ||
      project_error "Could not read the checks on $sha, so nothing was merged."
    count=$(jq -er '.check_runs | length' <<<"$page_runs") ||
      project_error "Could not read the checks on $sha, so nothing was merged."
    runs=$(jq -c --argjson acc "$runs" '$acc + .check_runs' <<<"$page_runs")
    [ "$count" -eq 100 ] || break
    page=$((page + 1))
  done
  jq -e --argjson required "$required" '
    . as $runs |
    all($required[]; . as $context |
      [$runs[] | select(.name == $context and .app.id == 15368)] | sort_by(.id) | last |
      . != null and .status == "completed" and .conclusion == "success")
  ' <<<"$runs" >/dev/null ||
    project_error "The latest run of each required check must have passed on $sha first: $(jq -r 'join(", ")' <<<"$required")."
}

project_protect_passed() {
  local gate_only=false repo required sha
  if [ "${1-}" = --gate ]; then
    gate_only=true
    shift
  fi
  [ "$#" -gt 0 ] || project_error "$(project_usage protect)"
  for sha in "$@"; do
    [[ "$sha" =~ ^[0-9a-f]{40}$ ]] || project_error "$(project_usage protect)"
  done
  repo=$(project_repo)
  project_protect --status
  required=$PROTECT_REQUIRED
  if [ "$gate_only" = true ]; then
    required=$(jq -cn --arg gate "$PROTECT_GATE" '[$gate]')
  fi
  for sha in "$@"; do
    project_protect_head_passed "$repo" "$sha" "$required"
    printf 'Passed on %s: %s\n' "$sha" "$(jq -r 'join(", ")' <<<"$required")"
  done
}

project_protect_http_get() {
  local endpoint=$1 raw=''
  PROTECT_HTTP_STATUS=000
  PROTECT_HTTP_BODY=''
  if raw=$(gh api --hostname github.com --include "$endpoint" 2>/dev/null); then
    :
  fi
  if [[ "$raw" == HTTP/* ]]; then
    PROTECT_HTTP_STATUS=$(awk 'NR == 1 { print $2 }' <<<"$raw")
    PROTECT_HTTP_BODY=$(awk 'body { print } !body && /^\r?$/ { body = 1 }' <<<"$raw")
  elif [ -n "$raw" ]; then
    PROTECT_HTTP_STATUS=200
    PROTECT_HTTP_BODY=$raw
  fi
  [[ "$PROTECT_HTTP_STATUS" == 2* ]]
}

project_protect_workflow_pinned() {
  local text=$1 value uses
  if ! uses=$(printf '%s\n' "$text" | yq eval '.. | select(tag == "!!map" and has("uses")) | .uses' - 2>/dev/null); then
    return 1
  fi
  while IFS= read -r value; do
    [ -n "$value" ] || continue
    case "$value" in
      ./*) continue ;;
      docker://*)
        [[ "$value" =~ @sha256:[0-9a-fA-F]{64}$ ]] || return 1
        continue ;;
    esac
    if [[ ! "$value" =~ @[0-9a-fA-F]{40}$ ]]; then
      return 1
    fi
  done <<<"$uses"
  return 0
}

project_protect_remote_workflows() {
  local repo=$1 listing path content encoded decoded files=0 pinned=true team=false paths
  if ! project_protect_http_get "repos/$repo/contents/.github/workflows"; then
    if [ "$PROTECT_HTTP_STATUS" = 404 ]; then
      printf '{"files":0,"sha_pinned":true,"team":false}\n'
      return 0
    fi
    return 1
  fi
  listing=$PROTECT_HTTP_BODY
  jq -e 'type == "array"' <<<"$listing" >/dev/null 2>&1 || return 1
  paths=$(jq -r '.[] | select((.type // "file") == "file") | (.path // .name // empty) | select(test("\\.ya?ml$"))' <<<"$listing") || return 1
  while IFS= read -r path; do
    [ -n "$path" ] || continue
    files=$((files + 1))
    if ! project_protect_http_get "repos/$repo/contents/$path"; then
      return 1
    fi
    content=$PROTECT_HTTP_BODY
    if jq -e 'type == "object" and has("content")' <<<"$content" >/dev/null 2>&1; then
      encoded=$(jq -r '.content // empty' <<<"$content")
      encoded=$(printf '%s' "$encoded" | tr -d '\r\n')
      decoded=$(printf '%s' "$encoded" | base64 -d 2>/dev/null) || return 1
    else
      decoded=$content
    fi
    if ! project_protect_workflow_pinned "$decoded"; then
      pinned=false
    fi
    if printf '%s\n' "$decoded" | grep -q 'dev-templates/\.github/workflows/protection\.yml@' &&
      printf '%s\n' "$decoded" | grep -qE '^[[:space:]]*team:[[:space:]]*true[[:space:]]*$'; then
      team=true
    fi
  done <<<"$paths"
  jq -cn --argjson files "$files" --argjson pinned "$pinned" --argjson team "$team" '{files: $files, sha_pinned: $pinned, team: $team}'
}

project_protect_print_audit() {
  local evaluation=$1 repo=$2 branch=$3
  jq -r --arg repo "$repo" --arg branch "$branch" '
    .summary as $s |
    "Protection audit for \($repo) (branch \($branch), \(if .team then "team" else "solo" end)):",
    "  Managed ruleset: \($s.managed)",
    "  Effective: deletion=\($s.effective.deletion) non_fast_forward=\($s.effective.non_fast_forward) pull_request=\($s.effective.pull_request) squash_only=\($s.effective.squash_only) threads_resolved=\($s.effective.threads_resolved) strict_checks=\($s.effective.strict_checks) approvals=\($s.effective.approvals) dismiss_stale=\($s.effective.dismiss_stale) last_push_approval=\($s.effective.last_push_approval)",
    "  Actions: enabled=\($s.actions.enabled) allowed_actions=\($s.actions.allowed_actions) sha_pinning_required=\($s.actions.sha_pinning_required) sha_pinning_supported=\($s.actions.sha_pinning_supported) workflows_sha_pinned=\($s.workflows.sha_pinned) workflow_files=\($s.workflows.files)",
    "  Workflow permissions: default_workflow_permissions=\($s.workflow_permissions.default_workflow_permissions) can_approve_pull_request_reviews=\($s.workflow_permissions.can_approve_pull_request_reviews)",
    "  Repository settings: allow_squash_merge=\($s.allow_squash_merge) delete_branch_on_merge=\($s.delete_branch_on_merge)",
    (.exceptions | to_entries[] | "  Exception: \(.key): \(.value)")
  ' <<<"$evaluation"
}

project_protect_print_findings() {
  local evaluation=$1
  jq -r '.blockers[] | "Protection blocker: \(.)"' <<<"$evaluation" >&2
  jq -r '.issues[] | "Protection issue: \(.)"' <<<"$evaluation" >&2
}

project_protect_checks_ready() {
  local repo=$1 branch=$2 pulls page_runs shas sha runs seen=' ' cutoff encoded page=1 rpage rcount count
  cutoff=$(date -u -d '7 days ago' '+%Y-%m-%dT%H:%M:%SZ')
  encoded=$(jq -rn --arg v "$branch" '$v | @uri')
  while :; do
    if ! pulls=$(gh api --hostname github.com "repos/$repo/pulls?state=all&base=$encoded&sort=updated&direction=desc&per_page=100&page=$page" 2>/dev/null); then
      project_error "Could not read recent pull requests for $repo to verify the required checks."
    fi
    jq -e 'type == "array"' <<<"$pulls" >/dev/null 2>&1 ||
      project_error "Could not read recent pull requests for $repo to verify the required checks."
    count=$(jq 'length' <<<"$pulls")
    shas=$(jq -r --arg base "$branch" '.[] | select((.base.ref // "") == $base) | .head.sha // empty' <<<"$pulls")
    while IFS= read -r sha; do
      [ -n "$sha" ] || continue
      [[ "$seen" == *" $sha "* ]] && continue
      seen+="$sha "
      runs='[]'
      rpage=1
      while :; do
        if ! page_runs=$(gh api --hostname github.com "repos/$repo/commits/$sha/check-runs?per_page=100&page=$rpage" 2>/dev/null); then
          break
        fi
        jq -e 'type == "object"' <<<"$page_runs" >/dev/null 2>&1 || break
        rcount=$(jq '(.check_runs // []) | length' <<<"$page_runs")
        runs=$(jq -c --argjson acc "$runs" --argjson pg "$page_runs" '$acc + ($pg.check_runs // [])' <<<"$runs") || break
        if jq -e --arg cutoff "$cutoff" --argjson required "$PROTECT_REQUIRED" '
          def ok($ctx):
            any(.[];
              .name == $ctx and
              .status == "completed" and
              .conclusion == "success" and
              .app.id == 15368 and
              .completed_at != null and
              .completed_at >= $cutoff);
          . as $runs | all($required[]; . as $context | $runs | ok($context))
        ' <<<"$runs" >/dev/null 2>&1; then
          return 0
        fi
        [ "$rcount" -lt 100 ] && break
        rpage=$((rpage + 1))
      done
    done <<<"$shas"
    [ "$count" -lt 100 ] && break
    page=$((page + 1))
  done
  project_error "Before applying protection, $(jq -r 'if length > 1 then "both " + join(" and ") else .[0] end' <<<"$PROTECT_REQUIRED") must succeed on the same recent default-branch pull request head within 7 days."
}
