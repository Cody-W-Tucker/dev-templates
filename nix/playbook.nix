{ lib, prompter }:
let
  root = ../.;
  source =
    files:
    lib.fileset.toSource {
      inherit root;
      fileset = lib.fileset.unions files;
    };
  prose = lib.fileset.fileFilter (file: file.hasExt "md") root;
  rules = ../checks/rules;
  skillLinks = {
    playbook-bootstrap.rules = rules;
  };
  withPkgs =
    pkgs:
    let
      prompts = prompter.packages.${pkgs.stdenv.hostPlatform.system}.prompts;
      skill =
        name:
        let
          dir = "${prompts}/skills/${name}";
          links = skillLinks.${name} or { };
        in
        if links == { } then
          dir
        else
          "${
            pkgs.linkFarm "playbook-skill-${name}" [
              {
                inherit name;
                path = pkgs.symlinkJoin {
                  name = "playbook-skill-${name}";
                  paths = [
                    dir
                    (pkgs.linkFarm "playbook-skill-${name}-links" links)
                  ];
                };
              }
            ]
          }/${name}";
      skills = lib.genAttrs prompter.lib.skills skill;
    in
    {
      inherit prompts skills;
      skillDirs = lib.concatStringsSep " " (lib.attrValues skills);
    };
  lessonFiles = lib.filterAttrs (name: type: type == "regular" && lib.hasSuffix ".json" name) (
    builtins.readDir ../lessons
  );
  lessonMechanisms = lib.concatMap (
    name:
    let
      record = builtins.fromJSON (builtins.readFile (../lessons + "/${name}"));
      paths = record.mechanism or [ ];
    in
    map (lib.path.append root) (builtins.filter lib.path.subpath.isValid paths)
  ) (builtins.attrNames lessonFiles);
in
{
  inherit
    root
    source
    prose
    rules
    withPkgs
    ;
  modelInvocableSkills = [
    "playbook-report-issue"
    "playbook-request-feature"
    "playbook-workarounds"
  ];
  integrations = source [ ../integrations ] + "/integrations";
  tests = ../checks/tests;
  lessons = "${
    source ([ ../lessons ] ++ builtins.filter builtins.pathExists lessonMechanisms)
  }/lessons";
}
