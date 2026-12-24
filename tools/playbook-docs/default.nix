{
  pkgs,
  script,
  ...
}:
script {
  name = "playbook-docs";
  runtimeInputs = with pkgs; [
    bash
    coreutils
    git
    gnugrep
    jq
    mdbook
    python3
  ];
  env = {
    PLAYBOOK_DOCS = "${../../starter/docs}";
    PLAYBOOK_DOCS_WRITING = "${../../starter/docs-writing.md}";
    PLAYBOOK_DOCS_PIPELINE = "${../../starter/no-mistakes-docs.yaml}";
    PLAYBOOK_DOCS_LINT = "${./lint.py}";
  };
  files = [ ./docs.sh ];
}
