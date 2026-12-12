{ astGrep, script }:
script (
  astGrep
  // {
    name = "playbook-lint";
    files = astGrep.files ++ [
      ../../scripts/lib/context.sh
      ../../scripts/lint.sh
    ];
  }
)
