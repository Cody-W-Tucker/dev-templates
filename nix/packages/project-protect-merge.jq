($existing // {}) as $e |
($desired // {}) as $d |
($e.rules // []) as $er |
($d.rules // []) as $dr |
($dr | map(select(.type == "pull_request")) | .[0].parameters) as $dpr |
($dr | map(select(.type == "required_status_checks")) | .[0].parameters) as $dsc |
($er | map(select(.type == "pull_request")) | map(.parameters // {}) | add // {}) as $basepr |
($er | map(select(.type == "required_status_checks")) | map(.parameters // {}) | add // {}) as $basesc |
($basepr + {
  allowed_merge_methods: ["squash"],
  required_approving_review_count: ([($basepr.required_approving_review_count // 0), ($dpr.required_approving_review_count // 0)] | max),
  dismiss_stale_reviews_on_push: (($basepr.dismiss_stale_reviews_on_push // false) or ($dpr.dismiss_stale_reviews_on_push // false)),
  require_code_owner_review: (($basepr.require_code_owner_review // false) or ($dpr.require_code_owner_review // false)),
  require_last_push_approval: (($basepr.require_last_push_approval // false) or ($dpr.require_last_push_approval // false)),
  required_review_thread_resolution: true
}) as $prparams |
(
  reduce ($dsc.required_status_checks // [])[] as $want (
    ($er | map(select(.type == "required_status_checks")) | map(.parameters.required_status_checks // []) | add // []);
    if any(.[]; .context == $want.context and (.integration_id // 0) == $want.integration_id) then
      .
    else
      (map(select(.context != $want.context or .integration_id != null)) + [$want])
    end
  )
) as $checks |
($basesc + {
  strict_required_status_checks_policy: true,
  required_status_checks: $checks
}) as $scparams |
($er | map(select(.type != "deletion" and .type != "non_fast_forward" and .type != "pull_request" and .type != "required_status_checks"))) as $other |
{
  name: $d.name,
  target: "branch",
  enforcement: "active",
  bypass_actors: [],
  conditions: $d.conditions,
  rules: (
    $other +
    [
      { type: "deletion" },
      { type: "non_fast_forward" },
      { type: "pull_request", parameters: $prparams },
      { type: "required_status_checks", parameters: $scparams }
    ]
  )
}
