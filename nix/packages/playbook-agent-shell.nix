{
  pkgs,
  script,
  ...
}:
let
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
          coreutils
          diffutils
          findutils
          gawk
          git
          gnugrep
          gnused
          gnutar
          gzip
          jq
          nodejs
          python3
          ripgrep
        ]
      );
      PLAYBOOK_TOOLS = pkgs.lib.makeBinPath (
        with pkgs;
        [
          coreutils
          direnv
          findutils
          git
          jq
        ]
      );
    };
    files = [ ../../scripts/agent-shell.sh ];
  };
in
pkgs.runCommandLocal "playbook-agent-shell"
  {
    meta.mainProgram = "bash";
  }
  ''
    mkdir -p $out/bin
    ln -s ${shell}/bin/bash $out/bin/bash
  ''
