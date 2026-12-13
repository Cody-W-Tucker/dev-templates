{
  pkgs,
  playbook,
  script,
  templates,
  ...
}:
let
  seeds = pkgs.lib.fileset.toSource {
    root = ../../src;
    fileset = pkgs.lib.fileset.fileFilter (
      file: file.name == "AGENTS.md" || file.name == ".no-mistakes.yaml"
    ) ../../src;
  };
  check-prompts = script {
    name = "check-prompts";
    runtimeInputs = [ pkgs.diffutils ];
    env = {
      PROMPTS = "${playbook.prompts}";
      TEMPLATES = "${seeds}";
      TEMPLATE_NAMES = toString (pkgs.lib.attrNames (removeAttrs templates [ "default" ]));
    };
    files = [ ./prompts.sh ];
  };
in
pkgs.runCommandLocal "playbook-prompts" { } ''
  ${check-prompts}/bin/check-prompts
  touch $out
''
