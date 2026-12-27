{
  pkgs,
  script,
  ...
}:
let
  check-rules = script {
    name = "check-rules";
    runtimeInputs = with pkgs; [
      ast-grep
      coreutils
      findutils
      gawk
      gnugrep
    ];
    env.PLAYBOOK_CHECKS = "${../../checks}";
    files = [
      ../../tools/lib/rules.sh
      ./rules.sh
    ];
  };
in
pkgs.runCommandLocal "playbook-rules" { } ''
  ${check-rules}/bin/check-rules
  touch $out
''
