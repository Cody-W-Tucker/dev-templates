{
  pkgs,
  ghost,
  playbook-integrations,
  playbook-skills,
  playbook-turn-check,
  ...
}:
pkgs.runCommandLocal "playbook-integrations"
  {
    nativeBuildInputs = [
      pkgs.coreutils
      pkgs.git
      pkgs.gnugrep
    ];
  }
  ''
    ${pkgs.lib.getExe playbook-integrations} check
    bash ${./integrations.sh} ${pkgs.lib.getExe playbook-skills} ${pkgs.lib.getExe playbook-turn-check} ${ghost}
    touch "$out"
  ''
