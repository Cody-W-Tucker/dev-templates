{
  pkgs,
  playbook-doctor,
  ...
}:
let
  placeholder = pkgs.writeText "doctor-test-placeholder" "";
  doctor = playbook-doctor.override {
    project = placeholder;
    nix = placeholder;
  };
in
pkgs.runCommandLocal "playbook-doctor-protection"
  {
    nativeBuildInputs = [
      pkgs.git
      pkgs.gnugrep
    ];
  }
  ''
    bash ${./doctor.sh} ${pkgs.lib.getExe doctor} ${pkgs.stdenv.hostPlatform.system}
    touch "$out"
  ''
