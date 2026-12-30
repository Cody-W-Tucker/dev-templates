{
  pkgs,
  astGrep,
  nib,
  playbook-lsp,
  playbook-turn-check,
  script,
  ...
}:
script {
  name = "playbook-harness";
  runtimeInputs =
    astGrep.runtimeInputs
    ++ (with pkgs; [
      bash
      jq
      nib
      playbook-lsp
      playbook-turn-check
      util-linux
    ]);
  inherit (astGrep) env;
  files = astGrep.files ++ [ ./harness.sh ];
}
