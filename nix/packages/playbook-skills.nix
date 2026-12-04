{
  pkgs,
  playbook,
  script,
  ...
}:
script {
  name = "playbook-skills";
  runtimeInputs = with pkgs; [
    coreutils
    findutils
    git
    gnugrep
  ];
  env.PLAYBOOK_SKILLS = playbook.skillDirs;
  files = [ ../../scripts/skills.sh ];
}
