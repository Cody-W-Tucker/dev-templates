{
  lib,
  buildGoModule,
  fetchFromGitHub,
}:

buildGoModule {
  pname = "nixperf";
  version = "0.1.0-unstable-2026-12-24";

  src = fetchFromGitHub {
    owner = "ryantm";
    repo = "nixperf";
    rev = "d797800efa71247423dd4f62edaa36a3a36dcd3c";
    hash = "sha256-g0m89Q6dhCDXSWwtlst2Mh3FerNxP0n8uMeNC/uf3Cg=";
  };

  vendorHash = null;
  subPackages = [ "cmd/nixperf" ];

  checkFlags = [
    "-skip=TestLiveProfile|TestOptimizeCorrelates|TestDeterministicAutoFixesPreserveNixSemantics|TestParseRealWorldCorpus|TestParallelLintSpeedRealCorpus"
  ];

  meta = {
    description = "Nix evaluation profiler, LLM-digestible trace generator, and pathological pattern linter";
    homepage = "https://github.com/ryantm/nixperf";
    license = lib.licenses.cc0;
    mainProgram = "nixperf";
    platforms = lib.platforms.linux;
  };
}
