{
  pkgs,
  astGrep,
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
      playbook-lsp
      playbook-turn-check
      util-linux
    ]);
  inherit (astGrep) env;
  files = astGrep.files ++ [ ./harness.sh ];
}
