{
  astGrep,
  jq,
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
      ratchet
      yq-go
    ];
    files = astGrep.files ++ [
      ../../scripts/lib/frontmatter.sh
      ../../scripts/lint.sh
    ];
  }
)
