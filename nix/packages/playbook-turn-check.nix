{
  pkgs,
  iets,
  integrationPackages,
  playbook,
  playbook-lint,
  script,
  ...
}:
script {
  name = "playbook-turn-check";
  runtimeInputs =
    with pkgs;
    [
      coreutils
      gawk
      git
      gnugrep
      gnused
      jq
      playbook-lint
    ]
    ++ integrationPackages;
  env = {
    PLAYBOOK_ROOTS_NIX = "${../roots.nix}";
    PLAYBOOK_IETS = pkgs.lib.optionalString (iets != null) (pkgs.lib.getExe' iets "iets");
    PLAYBOOK_INTEGRATIONS = playbook.integrations;
  };
  files = [
    ../../scripts/lib/roots.sh
    ../../scripts/lib/integrations.sh
    ../../scripts/turn-check.sh
  ];
}
