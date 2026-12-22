{
  nodejs,
  script,
}:
script {
  name = "playbook-agent-ready";
  runtimeInputs = [ nodejs ];
  env.PLAYBOOK_AGENT_READY = ./agent-ready.mjs;
  files = [ ./agent-ready.sh ];
}
