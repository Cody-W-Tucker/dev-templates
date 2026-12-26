# Predicates

Read this when you write `obsolete` for a workaround entry.

A predicate observes what the consumer actually selected, never a generic `pkgs.<name>.version`: a generic package does not prove the consumer uses that derivation.
The one exception is a workaround that replaces a package: there the signal is the package it replaces, the one the consumer would get without the workaround, never the replacement the consumer now runs, which is new enough by construction.
Read the consumer's own inputs or output: the upstream derivation you override, the service's package option, its `nativeBuildInputs`, the generated unit text, or the flake input the host actually uses.
A disabled consumer must not make `obsolete` true, because its dependencies cannot be observed.

Do not read a fetched source during evaluation (`builtins.readFile "${src}/..."`); that is import-from-derivation.
When a patch uses `--replace-fail`, the build already fails once the patched text disappears; say so in `reason`.

## Version threshold

The consumer runs unstable because of this workaround, so the predicate reads the stable package it replaces.

```nix
playbook.workarounds.example-unstable = {
  reason = "Stable ships example ${pkgs.example.version}, but its data was migrated by 2.0, so services.example.package tracks unstable.";
  upstream = "https://github.com/NixOS/nixpkgs/issues/<n>";
  reviewBy = "2027-02-27";
  obsolete = lib.versionAtLeast pkgs.example.version "2.0";
};
```

## The upstream derivation

```nix
playbook.workarounds.example-tool-sqlite = {
  reason = "example-tool's package omits SQLite, so the override adds it to buildInputs.";
  upstream = "https://github.com/<owner>/example-tool/issues/<n>";
  reviewBy = "2027-02-27";
  obsolete = lib.any (dep: lib.getName dep == "sqlite") (upstreamExampleTool.buildInputs or [ ]);
};
```

## An insecure-package exception

```nix
playbook.workarounds.example-pnpm = {
  reason = "example builds with pnpm-9.15.9, so it is in permittedInsecurePackages.";
  upstream = "https://github.com/<owner>/example/issues/<n>";
  reviewBy = "2027-01-15";
  obsolete =
    config.services.example.enable
    && !builtins.any (dep: (dep.name or "") == "pnpm-9.15.9") (
      config.services.example.package.nativeBuildInputs or [ ]
    );
};
```
