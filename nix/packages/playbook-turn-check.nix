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
  env.PLAYBOOK_ROOTS_NIX = "${../roots.nix}";
  files = [
    ../../scripts/lib/roots.sh
    ../../scripts/turn-check.sh
  ];
}
