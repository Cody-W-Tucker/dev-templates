{
  pkgs,
  playbook-tools,
  ...
}:
pkgs.runCommandLocal "playbook-agents-check"
  {
    nativeBuildInputs = [
      pkgs.git
      pkgs.gawk
      playbook-tools
    ];
  }
  ''
    bash ${./agents.sh} ${../../scripts/lib/shared-prose.sh} ${../../starter/agents/AGENTS.md}
    touch $out
  ''
