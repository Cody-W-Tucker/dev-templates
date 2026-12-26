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
    pkgs.yq-go
    nix
    playbook-rules
    project
  ];
  env = {
    PLAYBOOK_AGENTS = "${../../starter/agents/AGENTS.md}";
    PLAYBOOK_RULES = "${playbook.rules}";
    PLAYBOOK_INTEGRATIONS = playbook.integrations;
    PLAYBOOK_URL = playbook.url;
    PLAYBOOK_SKILLS = playbook.skillDirs;
  };
  files = [
    ../lib/rules.sh
    ../lib/languages.sh
    ../lib/integrations.sh
    ../lib/shared-prose.sh
    ../lib/delivery-lines.sh
    ./doctor.sh
  ];
}
