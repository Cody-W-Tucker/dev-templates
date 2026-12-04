{
  pkgs,
  templates,
  script,
  ...
}:
script {
  name = "project";
  runtimeInputs = [ pkgs.nix ];
  env.PROJECT_TEMPLATES = pkgs.lib.concatStringsSep ", " (
    builtins.attrNames (builtins.removeAttrs templates [ "default" ])
  );
  files = [ ./project.sh ];
}
