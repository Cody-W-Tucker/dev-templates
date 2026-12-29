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
      find $dir -name '*.md' -exec sed -i -E \
        -e 's#\[(python3 )?tests/verify_report\.py\]\(tests/verify_report\.py\)#[${python}/bin/python3 tests/verify_report.py](tests/verify_report.py)#g' \
        -e 's#(^|[^[:alnum:]_/(])(python3 )?tests/verify_report\.py( |`|\),|;|$)#\1${python}/bin/python3 tests/verify_report.py\3#g' \
        -e 's#(python3 )?<ci-secure>/scripts/([a-z0-9_]+\.py)#${python}/bin/python3 <ci-secure>/scripts/\2#g' \
        -e 's#(python3 )?<(repo-root)>/ci-secure/scripts/([a-z0-9_]+\.py)#${python}/bin/python3 <repo-root>/ci-secure/scripts/\3#g' \
        -e 's#(^|[^[:alnum:]_/(])(python3 )?scripts/([a-z0-9_]+\.py)( |`|\),|;|$)#\1${python}/bin/python3 scripts/\3\4#g' \
        -e 's#python3 -c #${python}/bin/python3 -c #g' {} +
    done
    for entry in ci-speedup:run; do
      printf '#!%s\nexec %s %s "$@"\n' ${stdenvNoCC.shell} ${python}/bin/python3 \
        "$out/share/skills/''${entry%%:*}/scripts/''${entry#*:}.py" >$out/bin/''${entry%%:*}
      chmod +x $out/bin/''${entry%%:*}
    done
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
