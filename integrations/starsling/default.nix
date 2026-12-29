{
  lib,
  stdenvNoCC,
  fetchFromGitHub,
  python3,
}:
let
  python = python3.withPackages (packages: [ packages.pyyaml ]);
in
stdenvNoCC.mkDerivation {
  pname = "starsling";
  version = "0-unstable-2026-12-22";

  src = fetchFromGitHub {
    owner = "starslingdev";
    repo = "skills";
    rev = "a151ac891cae8bd30887c9ab8dc129dbaab4c74c";
    hash = "sha256-Oqrs+ajL6tZqJ4bYfBVuxCYY0IPJYmOv7IuPTCDOksQ=";
  };

  dontBuild = true;
  dontPatchShebangs = true;

  installPhase = ''
    runHook preInstall
    mkdir -p $out/bin $out/share/skills
    for skill in ci-speedup ci-score ci-secure; do
      dir=$out/share/skills/$skill
      cp -r skills/$skill $dir
      find $dir/tests -type f ! -path $dir/tests/verify_report.py -delete
      find $dir/tests -type d -empty -delete
      awk -v py="${python}/bin/python3" '
        NR == 1 && $0 == "---" { fm = 1; print; next }
        fm && $0 == "---" { fm = 0; print; next }
        !fm && !done && /^# / {
          print
          print ""
          print "Run every Python script and `python3` command in this skill, including its references, with `" py "`. It already has PyYAML, so never run `pip install`."
          done = 1
          next
        }
        { print }
        END { if (!done) exit 1 }
      ' $dir/SKILL.md >$dir/SKILL.md.tmp || exit 1
      mv $dir/SKILL.md.tmp $dir/SKILL.md
    done
    printf '#!%s\nexec %s %s "$@"\n' ${stdenvNoCC.shell} ${python}/bin/python3 \
      "$out/share/skills/ci-speedup/scripts/run.py" >$out/bin/ci-speedup
    chmod +x $out/bin/ci-speedup
    runHook postInstall
  '';

  meta = {
    description = "Agent skills that measure slow GitHub Actions, grade their configuration and find exploitable workflows";
    homepage = "https://github.com/starslingdev/skills";
    license = lib.licenses.mit;
    mainProgram = "ci-speedup";
    platforms = lib.platforms.linux;
  };
}
