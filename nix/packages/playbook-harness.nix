{
  pkgs,
  astGrep,
  playbook-lsp,
  script,
  ...
}:
script {
  name = "playbook-harness";
  runtimeInputs = with pkgs; [
    ast-grep
    coreutils
    git
    gnugrep
    jq
    playbook-lsp
  ];
  inherit (astGrep) env;
  files = [ ../../scripts/harness.sh ];
}
