{ astGrep, script }:
script (
  astGrep
  // {
    name = "playbook-lsp";
    files = astGrep.files ++ [ ./lsp.sh ];
  }
)
