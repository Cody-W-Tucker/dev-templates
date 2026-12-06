{
  pkgs,
  script,
  ...
}:
script {
  name = "playbook-roots";
  runtimeInputs = with pkgs; [
    coreutils
    findutils
    gawk
    git
    gnugrep
    gnused
    jq
  ];
  env.PLAYBOOK_ROOTS_NIX = "${../roots.nix}";
  files = [
    ../../scripts/lib/roots.sh
    ../../scripts/roots.sh
  ];
}
