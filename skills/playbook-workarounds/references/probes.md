# Probes

Read this when the breakage a workaround guards against can be reproduced in a build sandbox.

A workaround is the one place a test belongs: it answers whether the workaround is still needed.
A probe is the program that reproduces `breaks` without the workaround: it exits 0 while it still breaks and 1 once it no longer does.

```nix
probe = <package or script that exits 0 while it still breaks, 1 once it no longer does>;
```

The playbook builds the probe check from the entry.
Any other exit status means the probe itself failed and says so, rather than reporting the fix.
`checks = forEachSupportedSystem ({ ... }: { ... } // inputs.playbook.lib.workaroundProbes self.nixosConfigurations);` merges every host's and user's probes into each system's checks, so `nix flake check` fails the day upstream fixes it.
Add a probe when the breakage can be reproduced in a build sandbox without the running system; otherwise `obsolete` and `reviewBy` carry it.
