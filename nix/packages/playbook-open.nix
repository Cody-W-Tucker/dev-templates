{
  playbook-agents,
  playbook-rules,
  playbook-skills,
  script,
  ...
}:
script {
  name = "playbook-open";
  runtimeInputs = [
    playbook-agents
    playbook-rules
    playbook-skills
  ];
  files = [ ../../scripts/open.sh ];
}
