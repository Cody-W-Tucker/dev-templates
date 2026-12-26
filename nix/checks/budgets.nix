{
  pkgs,
  playbook,
  script,
  ...
}:
let
  inherit (pkgs) lib;
  check-budgets = script {
    name = "check-budgets";
    runtimeInputs = with pkgs; [
      coreutils
      findutils
    ];
    files = [ ./budgets.sh ];
  };
  instructions = lib.fileset.difference (lib.fileset.unions [
    (lib.fileset.fileFilter (file: file.name == "AGENTS.md") playbook.root)
    (lib.fileset.fileFilter (file: file.hasExt "md") (playbook.root + "/starter/agents"))
  ]) (playbook.root + "/src");
  skills = lib.fileset.fileFilter (file: file.name == "SKILL.md") (playbook.root + "/skills");
in
pkgs.runCommandLocal "playbook-budgets" { } ''
  cd ${
    playbook.source [
      instructions
      skills
    ]
  }
  ${lib.getExe check-budgets}
  touch $out
''
