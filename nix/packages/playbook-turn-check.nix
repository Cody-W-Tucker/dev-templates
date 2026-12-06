{
  pkgs,
  playbook-lint,
  script,
  ...
}:
script {
  name = "playbook-turn-check";
  runtimeInputs = with pkgs; [
    coreutils
    gawk
    git
    gnugrep
    gnused
    jq
    playbook-lint
  ];
  files = [ ../../scripts/turn-check.sh ];
}
