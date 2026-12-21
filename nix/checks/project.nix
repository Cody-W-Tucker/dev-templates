{
  pkgs,
  project,
  ...
}:
pkgs.runCommandLocal "project-workflow"
  {
    nativeBuildInputs = [
      pkgs.git
      pkgs.jq
      pkgs.worktrunk
    ];
  }
  ''
    bash ${./project.sh} ${pkgs.lib.getExe project}
    touch "$out"
  ''
