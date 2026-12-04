{
  pkgs,
  playbook-lint,
  playbook,
  ...
}:
let
  linted = [
    "flake.nix"
    "nix"
    "checks"
    "scripts"
    "src/astro"
    "src/nixos-vps"
  ];
in
pkgs.runCommandLocal "playbook-lint" { } ''
  cd ${
    playbook.source [
      (pkgs.lib.fileset.difference (pkgs.lib.fileset.unions (
        map (path: playbook.root + "/${path}") linted
      )) playbook.prose)
    ]
  }
  ${pkgs.lib.getExe playbook-lint} ${toString linted}
  touch $out
''
