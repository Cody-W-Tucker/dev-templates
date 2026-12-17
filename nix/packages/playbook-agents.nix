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
    PLAYBOOK_URL = playbook.url;
  };
  files = [ ../../scripts/agents.sh ];
}
