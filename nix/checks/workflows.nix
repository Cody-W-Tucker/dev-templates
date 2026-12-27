{
  pkgs,
  script,
  ...
}:
let
  inherit (pkgs) lib;
  check-workflows = script {
    name = "check-workflows";
    runtimeInputs = with pkgs; [
      bash
      coreutils
      gawk
      jq
      yq-go
    ];
    files = [
      ../../tools/lib/workflows.sh
      ./workflows.sh
    ];
  };
in
pkgs.runCommandLocal "playbook-workflows" { } ''
  ${lib.getExe check-workflows}
  touch $out
''
