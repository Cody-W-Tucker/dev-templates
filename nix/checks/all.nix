{ pkgs, checks }:
pkgs.linkFarm "playbook-checks" (
  pkgs.lib.mapAttrsToList (name: path: { inherit name path; }) checks
)
