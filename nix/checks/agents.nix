{
  pkgs,
  playbook,
  script,
  ...
}:
let
  inherit (pkgs) lib;
  check-agents = script {
    name = "check-agents";
    runtimeInputs = with pkgs; [
      coreutils
      findutils
      gawk
    ];
    env = {
      PLAYBOOK_AGENTS = "${../../starter/agents/AGENTS.md}";
      PLAYBOOK_SKILLS = playbook.skillDirs;
    };
    files = [
      ../../tools/lib/shared-prose.sh
      ../../tools/lib/delivery-lines.sh
      ./agents.sh
    ];
  };
  instructions = lib.fileset.difference (lib.fileset.fileFilter (
    file: file.name == "AGENTS.md"
  ) playbook.root) (playbook.root + "/starter/agents");
in
pkgs.runCommandLocal "playbook-agents" { } ''
  cd ${playbook.source [ instructions ]}
  ${lib.getExe check-agents}
  touch $out
''
