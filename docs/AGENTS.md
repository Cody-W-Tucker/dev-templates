# Dev templates and the playbook

Our readers choose a template, adopt checks in an existing project or ask an agent to ship a change.
Show them what appears in their project, when the agent asks for a decision and what a passing check means.
For example, a review can pause for their answer. A green pull request still needs their approval to merge.
Leave adoption and verification procedures to `skills/playbook-bootstrap` and `skills/playbook-verify`.
Keep the root README as an entry point to these experiences.
Run `nix run .#playbook-docs -- check` here. The `Playbook manual` workflow publishes from `main`.
