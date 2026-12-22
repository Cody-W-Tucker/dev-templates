{
  pkgs,
  playbook-rules,
  playbook,
  project,
  nix ? pkgs.nix,
  script,
  ...
}:
script {
  name = "playbook-doctor";
  runtimeInputs = [
    pkgs.coreutils
    pkgs.findutils
    pkgs.gawk
    pkgs.git
    pkgs.gnugrep
    pkgs.gnused
    pkgs.jq
    nix
    playbook-rules
    project
  ];
  env = {
    PLAYBOOK_AGENTS = "${../../starter/agents/AGENTS.md}";
    PLAYBOOK_RULES = "${playbook.rules}";
    PLAYBOOK_INTEGRATIONS = playbook.integrations;
    PLAYBOOK_URL = playbook.url;
  };
  files = [
    ../../tools/lib/rules.sh
    ../../tools/lib/languages.sh
    ../../tools/lib/integrations.sh
    ../../tools/lib/shared-prose.sh
    ./doctor.sh
  ];
}
