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
    ../lib/rules.sh
    ../lib/languages.sh
    ./fit.sh
  ];
}
