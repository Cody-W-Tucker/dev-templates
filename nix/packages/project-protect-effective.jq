($settings // {}) as $s |
($classic.restrictions // null) as $restrictions |
(if $classic.enforce_admins.enabled == true and
    ([$classic.required_pull_request_reviews.bypass_pull_request_allowances // {} | .[] | .[]?] | length == 0) and
    ($restrictions == null or
     (($restrictions | type) == "object" and
      all($restrictions | .users // [], .teams // [], .apps // []; (type == "array") and length == 0)))
 then $classic else null end) as $c |
($rules // []) as $r |
($managed // null) as $m |
($actions // null) as $act |
($workflow_permissions // null) as $wp |
($workflows // null) as $wf |
($branch // "") as $branch |
($managed_state // "absent") as $ms |
($managed_id // "") as $managed_id_str |
def pr_rule_params: [$r[] | select(.type == "pull_request") | (.parameters // {})];
def classic_pr: (if $c != null then ($c.required_pull_request_reviews // null) else null end);
def has_rule($t): any($r[]; .type == $t);
def effective_checks:
  ([ $r[] | select(.type == "required_status_checks") |
      (.ruleset_id // null) as $ruleset_id |
      (.parameters.strict_required_status_checks_policy // false) as $strict |
      (.parameters.required_status_checks // [])[] |
      {context: .context, integration_id: (.integration_id // null), strict: $strict, source: "ruleset", ruleset_id: $ruleset_id} ]
   +
   (if $c != null and ($c.required_status_checks // null) != null then
      ($c.required_status_checks.strict // false) as $strict |
       [ (($c.required_status_checks.checks // [])[] |
           {context: .context, integration_id: (.app_id // null), strict: $strict, source: "classic"}) ]
    else [] end));
effective_checks as $ec |
($exceptions | has("verify")) as $verify_waived |
def verify_outside_managed:
  any($ec[]; .context == "Playbook CI / Verify" and
    (.source != "ruleset" or .ruleset_id == null or $managed_id_str == "" or ((.ruleset_id | tostring) != $managed_id_str)));
def checks:
  [
    {
      context: "Playbook PR gate / No Mistakes",
       ok: any($ec[]; .context == "Playbook PR gate / No Mistakes" and .strict == true and .integration_id == 15368)
    },
    {
      context: "Playbook CI / Verify",
       ok: any($ec[]; .context == "Playbook CI / Verify" and .strict == true and .integration_id == 15368)
    }
  ] | map(select(($verify_waived and .context == "Playbook CI / Verify") | not));
def approvals:
  ([ (pr_rule_params | map(.required_approving_review_count // 0) | max // 0),
     (if classic_pr != null then (classic_pr.required_approving_review_count // 0) else 0 end),
     0 ] | max);
def dismiss_stale:
  (any(pr_rule_params[]; .dismiss_stale_reviews_on_push == true) or
   (classic_pr != null and (classic_pr.dismiss_stale_reviews // false) == true));
def last_push:
  (any(pr_rule_params[]; .require_last_push_approval == true) or
   (classic_pr != null and (classic_pr.require_last_push_approval // false) == true));
def code_owner:
  (any(pr_rule_params[]; .require_code_owner_review == true) or
   (classic_pr != null and (classic_pr.require_code_owner_reviews // false) == true));
def deletion:
  (has_rule("deletion") or ($c != null and $c.allow_deletions.enabled == false));
def non_fast_forward:
  (has_rule("non_fast_forward") or ($c != null and $c.allow_force_pushes.enabled == false));
def pull_request:
  ((pr_rule_params | length) > 0 or classic_pr != null);
def squash_only:
  (any(pr_rule_params[]; ((.allowed_merge_methods // []) | (length == 1 and .[0] == "squash"))) or
   (($s.allow_squash_merge == true) and ($s.allow_merge_commit == false) and ($s.allow_rebase_merge == false)));
def threads_resolved:
  (any(pr_rule_params[]; .required_review_thread_resolution == true) or
   ($c != null and $c.required_conversation_resolution.enabled == true));
def checks_ok: checks;
def strict_checks: (checks_ok | all(.ok == true));
def team_detected:
  (approvals >= 1 or (dismiss_stale and last_push));
def team: ($team_requested == true or team_detected);
def covers_default:
  (($m.conditions.ref_name.include // []) as $inc |
   ($m.conditions.ref_name.exclude // []) as $exc |
   (any($inc[]; . == "~DEFAULT_BRANCH" or . == "~ALL" or . == ("refs/heads/" + $branch) or . == $branch)) and
   all($exc[]; . != "~DEFAULT_BRANCH" and . != "~ALL" and . != ("refs/heads/" + $branch) and . != $branch));
def sha_supported:
  ($act != null and ($act | has("sha_pinning_required")));
def actions_summary:
  {
    available: ($act != null),
    enabled: (if $act != null then ($act.enabled // false) else null end),
    allowed_actions: (if $act != null then ($act.allowed_actions // null) else null end),
    sha_pinning_required:
      (if $act == null then "inaccessible"
       elif ($act | has("sha_pinning_required")) then $act.sha_pinning_required
       else "unsupported" end),
    sha_pinning_supported: sha_supported
  };
def workflow_summary:
  {
    available: ($wp != null),
    default_workflow_permissions: (if $wp != null then ($wp.default_workflow_permissions // null) else null end),
    can_approve_pull_request_reviews: (if $wp != null and ($wp | has("can_approve_pull_request_reviews")) then $wp.can_approve_pull_request_reviews else null end)
  };
def workflows_summary:
  {
    accessible: ($wf != null),
    files: (if $wf != null then ($wf.files // 0) else null end),
    sha_pinned: (if $wf != null then ($wf.sha_pinned // false) else null end),
    require_sha_pinning:
      ($wf != null and (($wf.files // 0) > 0) and (($wf.sha_pinned // false) == true))
  };
def allow_squash: ($s.allow_squash_merge // false);
def delete_on_merge: ($s.delete_branch_on_merge // false);
def issues:
  [
    (if allow_squash != true then "Enable squash merges in GitHub settings first." else empty end),
    (if delete_on_merge != true then "Enable automatic branch deletion in GitHub settings." else empty end),
    (if ($exceptions | has("rulesets")) and ($rulesets_waived | not) then "Remove the rulesets exception from checks/protection.yml: GitHub offers rulesets on \($repo)." else empty end),
    (if $verify_waived and verify_outside_managed then "Playbook CI / Verify is still required outside the Playbook PR protection ruleset; remove it there or remove the verify exception from checks/protection.yml." else empty end),
    (if $rulesets_waived then empty else
    (if deletion != true then "Protect the default branch from deletion." else empty end),
    (if non_fast_forward != true then "Protect the default branch from force pushes." else empty end),
    (if pull_request != true then "Require pull requests on the default branch." else empty end),
    (if squash_only != true then "Allow only squash merges on the default branch." else empty end),
    (if threads_resolved != true then "Require review threads to be resolved before merge." else empty end),
    (checks_ok[] | select(.ok != true) | "Require the \(.context) check from GitHub Actions with strict matching.")
    end),
    (if team and approvals < 1 then "Require at least 1 approving review for team protection." else empty end),
    (if team and dismiss_stale != true then "Dismiss stale reviews on push for team protection." else empty end),
    (if team and last_push != true then "Require approval of the last push for team protection." else empty end),
    (if $ms == "present" and $m != null then
      (if $m.enforcement != "active" then "The Playbook PR protection ruleset must be active." else empty end),
      (if $m.target != "branch" then "The Playbook PR protection ruleset must target branches." else empty end),
      (if covers_default != true then "The Playbook PR protection ruleset must include the default branch \($branch)." else empty end),
      (if ($m | has("bypass_actors")) then
        (if (($m.bypass_actors // []) | length) > 0 then "The Playbook PR protection ruleset must have no bypass actors." else empty end)
       else "Bypass actors on the Playbook PR protection ruleset are inaccessible." end)
     else empty end),
    (if $act != null then
      (if ($act.enabled // false) != true then "Enable GitHub Actions." else empty end),
      (if sha_supported and (workflows_summary.require_sha_pinning) and ($act.sha_pinning_required != true)
       then "Require GitHub Actions to be pinned to full-length commit SHAs." else empty end)
     else empty end),
    (if $wp != null then
      ($wp.default_workflow_permissions // null) as $dw |
      (if $dw != "read" then "Set default GitHub Actions workflow permissions to read." else empty end),
      (if (($wp | has("can_approve_pull_request_reviews")) and $wp.can_approve_pull_request_reviews == false) then empty
       else "Disable GitHub Actions approval of pull request reviews." end)
     else empty end)
  ] | unique;
def blockers:
  [
    (if $wf != null and $wf.files == 0 then "Install the PR workflows on the default branch first."
     elif $wf != null and $wf.sha_pinned != true then "Pin external workflow actions to full commit SHAs on the default branch first." else empty end),
    (if $act != null and $act.enabled != true then "GitHub Actions is disabled. Review the repository policy before enabling it." else empty end),
    (if $rulesets_waived then empty else
    (if $rulesets_inaccessible then "Repository rulesets are inaccessible or unsupported for \($repo)." else empty end),
    (if $rules_inaccessible then "Effective branch rules for \($branch) are inaccessible or unsupported." else empty end),
    (if $classic_inaccessible then "Classic branch protection for \($branch) is inaccessible or unsupported." else empty end)
    end),
    (if $ms == "inaccessible" then "The Playbook PR protection ruleset is inaccessible or unsupported." else empty end),
    (if $multiple_managed then "Found multiple Playbook PR rulesets." else empty end),
    (if $actions_error != "" then $actions_error else empty end),
    (if $workflow_permissions_error != "" then $workflow_permissions_error else empty end),
    (if $workflows_error != "" then $workflows_error else empty end)
  ];
{
  team: team,
  exceptions: $exceptions,
  summary: {
    managed: $ms,
    ruleset_enforcement: (if $m != null then ($m.enforcement // null) else null end),
    effective: {
      deletion: deletion,
      non_fast_forward: non_fast_forward,
      pull_request: pull_request,
      squash_only: squash_only,
      threads_resolved: threads_resolved,
      strict_checks: strict_checks,
      checks: checks_ok,
      approvals: approvals,
      dismiss_stale: dismiss_stale,
      last_push_approval: last_push,
      code_owner_review: code_owner
    },
    actions: actions_summary,
    workflow_permissions: workflow_summary,
    workflows: workflows_summary,
    allow_squash_merge: allow_squash,
    delete_branch_on_merge: delete_on_merge
  },
  issues: issues,
  blockers: blockers
}
