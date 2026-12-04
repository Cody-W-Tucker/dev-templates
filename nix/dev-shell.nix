{
  findutils,
  git,
  gnugrep,
  mkShellNoCC,
  nix,
  nixfmt,
  script,
  stdenv,
}:
let
  command =
    name:
    script {
      inherit name;
      runtimeInputs = [
        findutils
        git
        gnugrep
        nix
        nixfmt
      ];
      env.TEMPLATE_SYSTEM = stdenv.hostPlatform.system;
      files = [ ./dev-shell.sh ];
    };
in
mkShellNoCC {
  packages = [
    nixfmt
  ]
  ++ map command [
    "build"
    "check"
    "format"
    "check-formatting"
  ];
}
