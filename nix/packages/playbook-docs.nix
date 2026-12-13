{
  pkgs,
  playbook,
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
  ];
  env = {
    PLAYBOOK_DOCS = "${../../starter/docs}";
    PLAYBOOK_DOCS_WRITING = "${playbook.prompts}/instructions/docs-writing/docs-writing.md";
    PLAYBOOK_DOCS_PIPELINE = "${playbook.prompts}/instructions/docs-pipeline/no-mistakes-docs.yaml";
  };
  files = [ ../../scripts/docs.sh ];
}
