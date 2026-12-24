{
  pkgs,
  nixperf,
  playbook-agent-ready,
  playbook-agents,
  playbook-lint,
  playbook-lsp,
  playbook-open,
  playbook-roots,
  playbook-rules,
  playbook-skills,
  prettier,
  project,
  ...
}:
pkgs.symlinkJoin {
  name = "playbook-tools";
  paths = [
    nixperf
    playbook-agent-ready
    playbook-agents
    playbook-lint
    playbook-lsp
    playbook-open
    playbook-roots
    playbook-rules
    playbook-skills
    prettier
    project
  ];
  meta = {
    description = "Every playbook tool a project's dev shell carries, so the lock alone decides which there are";
    license = pkgs.lib.licenses.mpl20;
  };
}
