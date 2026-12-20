{
  name: $name,
  target: "branch",
  enforcement: "active",
  bypass_actors: [],
  conditions: {
    ref_name: {
      include: ["~DEFAULT_BRANCH"],
      exclude: []
    }
  },
  rules: [
    { type: "deletion" },
    { type: "non_fast_forward" },
    {
      type: "pull_request",
      parameters: {
        allowed_merge_methods: ["squash"],
        required_approving_review_count: (if $team then 1 else 0 end),
        dismiss_stale_reviews_on_push: $team,
        require_code_owner_review: false,
        require_last_push_approval: $team,
        required_review_thread_resolution: true
      }
    },
    {
      type: "required_status_checks",
      parameters: {
        strict_required_status_checks_policy: true,
        required_status_checks: [
          {
            context: "Playbook PR gate / No Mistakes",
            integration_id: 15368
          },
          {
            context: "Playbook CI / Verify",
            integration_id: 15368
          }
        ]
      }
    }
  ]
}
