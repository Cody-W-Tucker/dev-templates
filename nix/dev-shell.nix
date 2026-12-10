{
  findutils,
  git,
  gnugrep,
  langfuse,
  mkShellNoCC,
  nix,
  nixfmt,
  project,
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
    langfuse
    nixfmt
    project
  ]
  ++ map command [
    "build"
    "check"
    "format"
    "check-formatting"
  ];
}
