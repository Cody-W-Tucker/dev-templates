{
  pkgs,
  playbook-lint,
  script,
  ...
}:
script {
  name = "playbook-turn-check";
  runtimeInputs = [
    pkgs.jq
    playbook-lint
  ];
  files = [ ../../scripts/turn-check.sh ];
}
