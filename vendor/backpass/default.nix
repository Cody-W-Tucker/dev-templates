{
  lib,
  buildNpmPackage,
  fetchzip,
  nodejs_24,
  acpx,
  lavish-axi,
}:

buildNpmPackage rec {
  pname = "backpass";
  version = "0.1.47";

  nodejs = nodejs_24;

  src = fetchzip {
    url = "https://registry.npmjs.org/backpass/-/backpass-${version}.tgz";
    hash = "sha256-QKNPyqHl53rpFK31WGCf4AbBXiO0vJMQPjFgVx8IH1Q=";
  };

  npmDepsHash = "sha256-jN7u4K+AdfoVbCgxiYTbok5UBkZWCKmxLooD8TKIAIg=";

  postPatch = ''
    cp ${./package-lock.json} package-lock.json
  '';

  dontNpmBuild = true;

  makeWrapperArgs = [
    "--prefix"
    "PATH"
    ":"
    (lib.makeBinPath [
      acpx
      lavish-axi
      nodejs_24
    ])
  ];

  meta = {
    description = "Gradient descent for agent memory - analyzes past agent session transcripts and proposes evidence-backed edits to AGENTS.md / CLAUDE.md";
    homepage = "https://github.com/kunchenguid/backpass";
    downloadPage = "https://www.npmjs.com/package/backpass";
    license = lib.licenses.mit;
    mainProgram = "backpass";
    platforms = lib.platforms.linux;
  };
}
