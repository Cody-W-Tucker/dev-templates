{
  pkgs,
  playbook,
  script,
  ...
}:
script {
  name = "playbook-agents";
  runtimeInputs = with pkgs; [
    coreutils
    git
    gnugrep
    gnused
    jq
  ];
  env = {
    PLAYBOOK_AGENTS = "${../../starter/agents/AGENTS.md}";
    PLAYBOOK_AGENTS_POINTER = "${../../starter/agents/pointer.md}";
    PLAYBOOK_AGENTS_RULES = "${../../starter/agents/rules.md}";
    PLAYBOOK_LESSONS = "${../../checks/lessons}";
    PLAYBOOK_URL = playbook.url;
  };
  files = [ ./agents.sh ];
}
