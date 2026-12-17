{
  pkgs,
  playbook-tools,
  ...
}:
pkgs.runCommandLocal "playbook-agents-check"
  {
    nativeBuildInputs = [
      pkgs.git
      playbook-tools
    ];
  }
  ''
    bash ${./agents.sh}
    touch $out
  ''
