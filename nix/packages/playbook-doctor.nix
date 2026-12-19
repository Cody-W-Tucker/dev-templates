{
  pkgs,
  playbook-rules,
  playbook,
  script,
  ...
}:
script {
  name = "playbook-doctor";
  runtimeInputs = with pkgs; [
    coreutils
    findutils
    gawk
    git
    gnugrep
    gnused
    jq
    nix
    playbook-rules
  ];
  env = {
    PLAYBOOK_AGENTS = "${../../starter/agents/AGENTS.md}";
    PLAYBOOK_RULES = "${playbook.rules}";
    PLAYBOOK_INTEGRATIONS = playbook.integrations;
    PLAYBOOK_URL = playbook.url;
  };
  files = [
    ../../scripts/lib/rules.sh
    ../../scripts/lib/languages.sh
    ../../scripts/lib/integrations.sh
    ../../scripts/lib/shared-prose.sh
    ../../scripts/doctor.sh
  ];
}
