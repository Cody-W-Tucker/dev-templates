{
  pkgs,
  iets,
  templates,
  script,
  ...
}:
script {
  name = "project";
  runtimeInputs = [
    pkgs.coreutils
    pkgs.gawk
    pkgs.gh
    pkgs.git
    pkgs.gnugrep
    pkgs.jq
    pkgs.nix
    pkgs.worktrunk
    pkgs.yq-go
  ];
  env = {
    PLAYBOOK_IETS = pkgs.lib.getExe' iets "iets";
    PROJECT_TEMPLATES = pkgs.lib.concatStringsSep ", " (
      builtins.attrNames (builtins.removeAttrs templates [ "default" ])
    );
    PROJECT_PROTECT_DESIRED = "${./project-protect-desired.jq}";
    PROJECT_PROTECT_MERGE = "${./project-protect-merge.jq}";
    PROJECT_PROTECT_EFFECTIVE = "${./project-protect-effective.jq}";
  };
  files = [
    ../../scripts/lib/new-files.sh
    ./project-protect.sh
    ./project-goal.sh
    ./project-pr.sh
    ./project-check.sh
    ./project-guide.sh
    ./project.sh
  ];
}
