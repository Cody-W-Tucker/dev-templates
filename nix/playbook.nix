{ lib }:
let
  root = ../.;
  source =
    files:
    lib.fileset.toSource {
      inherit root;
      fileset = lib.fileset.unions files;
    };
  prose = lib.fileset.fileFilter (file: file.hasExt "md") root;
  skillNames = lib.attrNames (
    lib.filterAttrs (_: type: type == "directory") (builtins.readDir ../skills)
  );
  skills = lib.genAttrs skillNames (
    name:
    let
      dir = ../skills + "/${name}";
    in
    "${
      source (
        [ dir ]
        ++ lib.optional (builtins.pathExists (dir + "/rules")) ../checks/rules
        ++ lib.optional (builtins.pathExists (dir + "/submission.md")) ../skills/submission.md
        ++ lib.optional (builtins.pathExists (dir + "/issue-template.md")) ../.github/ISSUE_TEMPLATE
      )
    }/skills/${name}"
  );
  lessonFiles = lib.filterAttrs (name: type: type == "regular" && lib.hasSuffix ".json" name) (
    builtins.readDir ../checks/lessons
  );
  lessonMechanisms = lib.concatMap (
    name:
    let
      record = builtins.fromJSON (builtins.readFile (../checks/lessons + "/${name}"));
      paths = record.mechanism or [ ];
    in
    map (lib.path.append root) (builtins.filter lib.path.subpath.isValid paths)
  ) (builtins.attrNames lessonFiles);
  integrationNames = lib.attrNames (
    lib.filterAttrs (
      name: type:
      type == "directory" && builtins.pathExists (../integrations + "/${name}/integration.json")
    ) (builtins.readDir ../integrations)
  );
in
{
  inherit
    root
    source
    prose
    skills
    ;
  skillDirs = lib.concatStringsSep " " (lib.attrValues skills);
  modelInvocableSkills = [
    "playbook-report-issue"
    "playbook-request-feature"
    "playbook-ship"
    "playbook-workarounds"
  ];
  integrations = source [ ../integrations ] + "/integrations";

  integrationSkills = lib.pipe integrationNames [
    (map (name: lib.importJSON (../integrations + "/${name}/integration.json")))
    (builtins.filter (record: record.status != "retired" && record ? skill))
    (lib.concatMapStringsSep " " (record: "${record.skill}:${record.program}"))
  ];
  url = "github:Cody-W-Tucker/dev-templates";
  rules = ../checks/rules;
  tests = ../checks/tests;
  lessons = "${
    source ([ ../checks/lessons ] ++ builtins.filter builtins.pathExists lessonMechanisms)
  }/checks/lessons";
}
