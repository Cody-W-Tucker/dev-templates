{ packages }:
{
  pkgs,
  steps ? [ ],
  iets ? null,
}:
let
  playbook = packages.${pkgs.stdenv.hostPlatform.system};
in
pkgs.writeShellApplication {
  name = "turn-check";
  bashOptions = [
    "errexit"
    "pipefail"
  ];
  runtimeEnv = {
    PLAYBOOK_TURN_CHECK = pkgs.lib.getExe playbook.playbook-turn-check;
    TURN_CHECK_STEPS = toString (map pkgs.lib.getExe steps);
    PLAYBOOK_IETS = pkgs.lib.optionalString (iets != null) (pkgs.lib.getExe' iets "iets");
  };
  text = builtins.readFile ../scripts/turn-steps.sh;
}
