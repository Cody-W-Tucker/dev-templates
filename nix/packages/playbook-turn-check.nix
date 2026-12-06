{
  pkgs,
  playbook-lint,
  script,
  ...
}:
script {
  name = "playbook-turn-check";
  runtimeInputs = [
    pkgs.coreutils
    pkgs.git
    playbook-lint
  ];
  files = [ ../../scripts/turn-check.sh ];
}
