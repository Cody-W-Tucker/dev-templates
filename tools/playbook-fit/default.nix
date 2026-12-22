{
  pkgs,
  playbook,
  script,
  ...
}:
script {
  name = "playbook-fit";
  runtimeInputs = with pkgs; [
    coreutils
    findutils
    gawk
    git
    gnugrep
    gnused
  ];
  env = {
    PLAYBOOK_RULES = "${playbook.rules}";
    PLAYBOOK_TESTS = "${playbook.tests}";
  };
  files = [
    ../../tools/lib/rules.sh
    ../../tools/lib/languages.sh
    ./fit.sh
  ];
}
