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
      ../lib/frontmatter.sh
      ./lint.sh
    ];
  }
)
