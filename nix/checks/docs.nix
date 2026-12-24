{
  pkgs,
  playbook-docs,
  playbook,
  ...
}:
pkgs.runCommandLocal "playbook-docs" { } ''
  cd ${playbook.root}
  ${pkgs.lib.getExe playbook-docs} check
  touch $out
''
