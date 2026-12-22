{
  lib,
  rustPlatform,
  fetchFromGitHub,
}:

rustPlatform.buildRustPackage {
  pname = "ratchet";
  version = "0.3.0";

  src = fetchFromGitHub {
    owner = "itsthecsguy";
    repo = "ratchet";
    rev = "v0.3.0";
    hash = "sha256-BbrTyKz5vvWnKW5WtaG4qeZf3v+uk2beMN6UXiZqR4g=";
  };

  cargoHash = "sha256-0GTjDHgLP9SoGDYMlYrAB4z5L6jKenACnE7ihpQ5JLw=";

  cargoBuildFlags = [
    "--package"
    "ratchet-cli"
  ];
  doCheck = false;

  meta = {
    description = "Compile agent markdown rules into deterministic PreToolUse hooks and lint agent guidance";
    homepage = "https://github.com/itsthecsguy/ratchet";
    license = lib.licenses.mit;
    mainProgram = "ratchet";
    platforms = lib.platforms.linux;
  };
}
