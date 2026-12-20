{
  pkgs,
  script,
  ...
}:
let
  inventory = script {
    name = "playbook-inventory";
    files = [ ../../scripts/inventory.sh ];
  };
  shell = script {
    name = "bash";
    env = {
      PLAYBOOK_BASH = pkgs.lib.getExe pkgs.bash;
      PLAYBOOK_DIRENV = pkgs.lib.getExe pkgs.direnv;
      PLAYBOOK_STORE_DIR = builtins.storeDir;
      PLAYBOOK_RUNTIME = pkgs.lib.makeBinPath (
        with pkgs;
        [
          bashInteractive
          binutils
          coreutils
          diffutils
          findutils
          gawk
          git
          gnugrep
          gnused
          gnutar
          gzip
          inventory
          jq
          nodejs
          (python3.withPackages (ps: [ ps.pyyaml ]))
          ripgrep
          xxd
          yq-go
        ]
      );
      PLAYBOOK_TOOLS = pkgs.lib.makeBinPath (
        with pkgs;
        [
          coreutils
          findutils
          git
        ]
      );
    };
    files = [ ../../scripts/agent-shell.sh ];
  };
in
pkgs.runCommandLocal "playbook-agent-shell"
  {
    meta.mainProgram = "bash";
    meta.license = pkgs.lib.licenses.mpl20;
  }
  ''
    mkdir -p $out/bin
    ln -s ${shell}/bin/bash $out/bin/bash
  ''
