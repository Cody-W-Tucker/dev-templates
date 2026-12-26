# Workarounds outside the module system

Read this when the project does not import the playbook's NixOS or Home Manager workarounds module.

Any flake, in any language, declares workarounds in a root `workarounds.nix` and merges the checks:

```nix
{ pkgs, ... }:
{
  <name> = {
    reason = "...";
    upstream = "...";
    reviewBy = "YYYY-MM-DD";
    breaks = "...";
    undo = "Delete the patch step in scripts/build.py and restore the upstream call.";
    files = [ "scripts/build.py" ];
  };
}
```

```nix
checks = forEachSupportedSystem (
  { pkgs, ... }:
  { }
  // inputs.playbook.lib.workaroundChecks {
    inherit pkgs;
    today = self.lastModifiedDate;
    workarounds = import ./workarounds.nix { inherit pkgs; };
  }
);
```

`files` points at the code that carries the workaround, in whatever language it is written.
The result holds `workarounds`, which carries the warnings, and one `workaround-<name>` check per entry with a `probe`.

For a single value, `inputs.playbook.lib.workaround { name; reason; upstream; reviewBy; today; breaks ? null; undo ? null; files ? [ ]; obsolete ? false; } value` returns it with the same warnings.
