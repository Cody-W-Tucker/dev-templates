{
  pkgs,
  playbook-turn-check,
  playbook-roots,
  ...
}:
let
  plain = playbook-turn-check.override { iets = null; };
  withIets = playbook-turn-check.override {
    iets = pkgs.writeShellScriptBin "iets" ''
      exec "$TURN_TEST_IETS" "$@"
    '';
  };
in
pkgs.runCommandLocal "playbook-turn-check"
  {
    nativeBuildInputs = [
      pkgs.coreutils
      pkgs.git
      pkgs.gnugrep
    ];
  }
  ''
    bash ${./turn-check.sh} ${pkgs.lib.getExe plain} \
      ${pkgs.lib.getExe withIets} \
      ${pkgs.lib.getExe playbook-roots}
    touch "$out"
  ''
