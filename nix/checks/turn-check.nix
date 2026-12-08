{
  pkgs,
  playbook-turn-check,
  ...
}:
let
  withSteps = import ../turn-check.nix {
    packages.${pkgs.stdenv.hostPlatform.system} = { inherit playbook-turn-check; };
  };
  note = pkgs.writeShellApplication {
    name = "note-step";
    text = ''echo "routing changed"'';
  };
  failing = pkgs.writeShellApplication {
    name = "failing-step";
    text = ''
      echo "step found a problem"
      exit 1
    '';
  };
  iets = pkgs.writeShellScriptBin "iets" ''
    exec "$TURN_TEST_IETS" "$@"
  '';
  combined = args: pkgs.lib.getExe (withSteps ({ inherit pkgs; } // args));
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
    bash ${./turn-check.sh} ${pkgs.lib.getExe playbook-turn-check} \
      ${combined { steps = [ note ]; }} \
      ${
        combined {
          steps = [
            note
            failing
          ];
        }
      } \
      ${combined { inherit iets; }}
    touch "$out"
  ''
