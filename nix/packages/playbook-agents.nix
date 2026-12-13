{
  pkgs,
  playbook,
  script,
  ...
}:
script {
  name = "playbook-agents";
  runtimeInputs = [
    pkgs.coreutils
    pkgs.gawk
    pkgs.gnugrep
    pkgs.git
  ];
  env.PLAYBOOK_AGENTS = "${playbook.prompts}/instructions/agents-starter/AGENTS.md";
  files = [ ../../scripts/agents.sh ];
}
