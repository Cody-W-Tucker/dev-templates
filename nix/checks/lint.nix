{
  pkgs,
  nib,
  playbook-lint,
  playbook,
  ...
}:
let
  linted = [
    ".github"
    "flake.nix"
    "nix"
    "checks"
    "tools"
    "harness"
    "vendor"
    "integrations"
    "skills"
    "src/api"
    "src/astro"
    "src/bun"
    "src/elixir"
    "src/empty"
    "src/go"
    "src/nextjs"
    "src/nix"
    "src/node"
    "src/python"
    "src/shell"
    "src/nixos-vps"
    "starter/github"
  ];
in
pkgs.runCommandLocal "playbook-lint" { } ''
  cd ${
    playbook.source [
      (pkgs.lib.fileset.difference (pkgs.lib.fileset.unions (
        map (path: playbook.root + "/${path}") linted
      )) playbook.prose)
      (pkgs.lib.fileset.fileFilter (file: file.name == "SKILL.md") playbook.root)
      (playbook.root + "/.nib.toml")
    ]
  }
  ${pkgs.lib.getExe nib} check --ignore flake-invisible-path .
  ${pkgs.lib.getExe playbook-lint} ${toString linted}
  touch $out
''
