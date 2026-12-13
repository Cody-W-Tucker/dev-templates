{
  pkgs,
  playbook,
  script,
  ...
}:
script {
  name = "playbook-lessons";
  runtimeInputs = with pkgs; [
    coreutils
    jq
    util-linux
  ];
  env = {
    PLAYBOOK_LESSONS = playbook.lessons;
    PLAYBOOK_PROMPTS = "${playbook.prompts}";
  };
  files = [ ../../scripts/lessons.sh ];
}
