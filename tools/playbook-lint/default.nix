{
  astGrep,
  jq,
  nixperf,
  ratchet,
  script,
  yq-go,
}:
script (
  astGrep
  // {
    name = "playbook-lint";
    runtimeInputs = astGrep.runtimeInputs ++ [
      jq
      nixperf
      ratchet
      yq-go
    ];
    files = astGrep.files ++ [
      ../lib/frontmatter.sh
      ../lib/workflows.sh
      ./lint.sh
    ];
  }
)
