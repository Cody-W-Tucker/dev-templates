{ pkgs }:
{
  name,
  runtimeInputs ? [ ],
  env ? { },
  files,
}:
pkgs.writeShellApplication {
  inherit name runtimeInputs;
  bashOptions = [
    "errexit"
    "pipefail"
  ];
  runtimeEnv = env;
  excludeShellChecks = pkgs.lib.optional (builtins.length files > 1) "SC2329";
  text = pkgs.lib.concatMapStrings builtins.readFile files;
}
