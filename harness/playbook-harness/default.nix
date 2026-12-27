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
  runtimeInputs = with pkgs; [
    ast-grep
    bash
    coreutils
    git
    gnugrep
    jq
    playbook-lsp
    playbook-turn-check
    util-linux
  ];
  inherit (astGrep) env;
  files = [ ./harness.sh ];
}
