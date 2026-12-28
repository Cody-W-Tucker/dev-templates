#!/usr/bin/env bash
set -euo pipefail

if [ -f "next.config.js" ] || [ -f "next.config.mjs" ] || [ -f "next.config.ts" ]; then
  echo "Next.js project already exists here."
  exit 1
fi

if [ -n "$(ls -A . 2>/dev/null)" ]; then
  echo "Working around create-next-app's empty directory requirement..."

  WORK_DIR=$(mktemp -d nextjs-init-tmp.XXXXXX)
  trap 'rm -rf "$WORK_DIR"' EXIT
  TEMP_DIR="$WORK_DIR/app"
  mkdir "$TEMP_DIR"

  npm create next-app@latest "$TEMP_DIR" -- \
    --ts \
    --tailwind \
    --eslint \
    --app \
    --src-dir \
    --import-alias "@/*" \
    --disable-git \
    --use-npm \
    --yes

  conflicts=()
  check_conflict() {
    local rel=$1 ancestor
    if [ -e "$rel" ] || [ -L "$rel" ]; then
      conflicts+=("$rel")
      return
    fi
    ancestor="$rel"
    while true; do
      case "$ancestor" in
        */*) ancestor=${ancestor%/*} ;;
        *) break ;;
      esac
      if { [ -e "$ancestor" ] || [ -L "$ancestor" ]; } && [ ! -d "$ancestor" ]; then
        conflicts+=("$rel")
        break
      fi
    done
  }

  if [ -e node_modules ] || [ -L node_modules ]; then
    conflicts+=(node_modules)
  fi

  for mergeable in AGENTS.md .envrc CLAUDE.md; do
    if { [ -e "$mergeable" ] || [ -L "$mergeable" ]; } && [ ! -f "$mergeable" ]; then
      conflicts+=("$mergeable")
    fi
  done
  if { [ -e "$TEMP_DIR/.gitignore" ] || [ -L "$TEMP_DIR/.gitignore" ]; } &&
    { [ -e .gitignore ] || [ -L .gitignore ]; } && [ ! -f .gitignore ]; then
    conflicts+=(".gitignore")
  fi

  while IFS= read -r -d '' generated; do
    rel=${generated#"$TEMP_DIR"/}
    case "$rel" in
      AGENTS.md | .gitignore | .envrc | CLAUDE.md | node_modules | node_modules/*) continue ;;
    esac
    check_conflict "$rel"
  done < <(find "$TEMP_DIR" -path "$TEMP_DIR/node_modules" -prune -o \( -type f -o -type l \) -print0 | sort -z)

  for file in .prettierrc .prettierignore .oxlintrc.json stylelint.config.mjs .husky/pre-commit; do
    check_conflict "$file"
  done

  if [ "${#conflicts[@]}" -gt 0 ]; then
    rm -rf "$WORK_DIR"
    echo "nextjs-init stopped without changing anything: these files already exist and Next.js would replace them:" >&2
    printf '  %s\n' "${conflicts[@]}" >&2
    echo "Move or remove them, then run nextjs-init again." >&2
    exit 1
  fi

  if { [ -e AGENTS.md ] || [ -L AGENTS.md ]; } && { [ -e "$TEMP_DIR/AGENTS.md" ] || [ -L "$TEMP_DIR/AGENTS.md" ]; }; then
    if [ -f "$TEMP_DIR/AGENTS.md" ] && ! grep -q "BEGIN:nextjs-agent-rules" AGENTS.md 2>/dev/null; then
      printf '\n' >>AGENTS.md
      cat "$TEMP_DIR/AGENTS.md" >>AGENTS.md
    fi
    rm "$TEMP_DIR/AGENTS.md"
  fi

  merge_lines() {
    local dest=$1 source=$2 line
    if [ -s "$dest" ] && [ -n "$(tail -c1 "$dest")" ]; then
      printf '\n' >>"$dest"
    fi
    while IFS= read -r line || [ -n "$line" ]; do
      if [ -n "$line" ] && ! grep -qxF -- "$line" "$dest"; then
        printf '%s\n' "$line" >>"$dest"
      fi
    done <"$source"
  }

  if { [ -e .gitignore ] || [ -L .gitignore ]; } && { [ -e "$TEMP_DIR/.gitignore" ] || [ -L "$TEMP_DIR/.gitignore" ]; }; then
    if [ -f "$TEMP_DIR/.gitignore" ]; then
      merge_lines .gitignore "$TEMP_DIR/.gitignore"
    fi
    rm "$TEMP_DIR/.gitignore"
  fi

  if { [ -e .envrc ] || [ -L .envrc ]; } && { [ -e "$TEMP_DIR/.envrc" ] || [ -L "$TEMP_DIR/.envrc" ]; }; then
    if [ -f "$TEMP_DIR/.envrc" ]; then
      merge_lines .envrc "$TEMP_DIR/.envrc"
    fi
    rm "$TEMP_DIR/.envrc"
  fi

  if { [ -e CLAUDE.md ] || [ -L CLAUDE.md ]; } && { [ -e "$TEMP_DIR/CLAUDE.md" ] || [ -L "$TEMP_DIR/CLAUDE.md" ]; }; then
    rm "$TEMP_DIR/CLAUDE.md"
  fi

  while IFS= read -r -d '' generated; do
    rel=${generated#"$TEMP_DIR"/}
    if [ -d "$generated" ] && [ ! -L "$generated" ]; then
      if [ -e "$rel" ] || [ -L "$rel" ]; then
        while IFS= read -r -d '' file; do
          sub=${file#"$TEMP_DIR"/}
          mkdir -p -- "$(dirname "$sub")"
          mv -- "$file" "$sub"
        done < <(find "$generated" \( -type f -o -type l \) -print0)
      else
        mv -- "$generated" "$rel"
      fi
    else
      mv -- "$generated" "$rel"
    fi
  done < <(find "$TEMP_DIR" -mindepth 1 -maxdepth 1 -print0 | sort -z)
  rm -rf "$WORK_DIR"

  PROJECT_NAME=$(basename "$PWD") node -e '
const fs = require("fs");
let name = process.env.PROJECT_NAME.toLowerCase().replace(/[^a-z0-9._~-]+/g, "-").replace(/^[._-]+|-+$/g, "") || "nextjs-app";
name = name.slice(0, 214).replace(/[-._]+$/, "") || "nextjs-app";
if (name === "node_modules" || name === "favicon.ico") name += "-app";
const pkg = JSON.parse(fs.readFileSync("package.json", "utf8"));
pkg.name = name;
fs.writeFileSync("package.json", JSON.stringify(pkg, null, 2) + "\n");
'
else
  npm create next-app@latest . -- \
    --ts \
    --tailwind \
    --eslint \
    --app \
    --src-dir \
    --import-alias "@/*" \
    --disable-git \
    --use-npm \
    --yes
fi

if ! grep -q "BEGIN:nextjs-agent-rules" AGENTS.md 2>/dev/null; then
  if [ -s AGENTS.md ] && [ -n "$(tail -c1 AGENTS.md)" ]; then
    printf '\n' >>AGENTS.md
  fi
  cat >>AGENTS.md <<'EOF'
<!-- BEGIN:nextjs-agent-rules -->

# Next.js: ALWAYS read docs before coding

Before any Next.js work, find and read the relevant doc in `node_modules/next/dist/docs/`. Your training data is outdated; the docs are the source of truth.

<!-- END:nextjs-agent-rules -->
EOF
fi

if [ ! -e CLAUDE.md ] && [ ! -L CLAUDE.md ]; then
  printf '@AGENTS.md\n' >CLAUDE.md
elif ! grep -qxF -- '@AGENTS.md' CLAUDE.md; then
  if [ -s CLAUDE.md ] && [ -n "$(tail -c1 CLAUDE.md)" ]; then
    printf '\n' >>CLAUDE.md
  fi
  printf '@AGENTS.md\n' >>CLAUDE.md
fi

node <<'EOF'
const fs = require("fs");

for (const file of ["eslint.config.mjs", "next.config.ts", "next.config.mjs", "next.config.js"]) {
  if (fs.existsSync(file)) {
    const source = fs.readFileSync(file, "utf8");
    fs.writeFileSync(file, source.replace(/^[ \t]*(\/\/.*|\/\*.*\*\/[ \t]*)\r?\n/gm, ""));
  }
}
EOF

node <<'EOF'
const fs = require("fs");

const file = "eslint.config.mjs";
const nextTsAnchor = "...nextTs,";
const globalIgnoresAnchor = "globalIgnores([";
const fail = (message) => {
  console.error(`nextjs-init stopped: ${message}`);
  process.exit(1);
};
if (!fs.existsSync(file)) {
  fail(`expected ${file} from create-next-app, but it is missing`);
}
const source = fs.readFileSync(file, "utf8");
const nextTsIndex = source.indexOf(nextTsAnchor);
const globalIgnoresIndex =
  nextTsIndex === -1 ? -1 : source.indexOf(globalIgnoresAnchor, nextTsIndex);
if (nextTsIndex === -1 || globalIgnoresIndex === -1) {
  fail(
    `${file} does not contain both expected anchors ("...nextTs," before "globalIgnores(["); refusing to skip the TypeScript ESLint rules`
  );
}
const block = `
  {
    files: ["**/*.{ts,tsx}"],
    languageOptions: {
      parserOptions: { projectService: true, tsconfigRootDir: import.meta.dirname },
    },
    rules: {
      "@typescript-eslint/no-floating-promises": "warn",
      "@typescript-eslint/no-misused-promises": ["warn", { checksVoidReturn: false }],
      "@typescript-eslint/only-throw-error": "error",
    },
  },`;
const vendoredIgnores = `
    ".agents/**",
    ".claude/**",`;
const insertAt = nextTsIndex + nextTsAnchor.length;
const ignoresAt = globalIgnoresIndex + globalIgnoresAnchor.length;
fs.writeFileSync(
  file,
  source.slice(0, insertAt) + block + source.slice(insertAt, ignoresAt) + vendoredIgnores + source.slice(ignoresAt)
);
EOF

cat >.prettierrc <<'EOF'
{
  "semi": true,
  "singleQuote": true,
  "tabWidth": 2,
  "trailingComma": "es5"
}
EOF

cat >.prettierignore <<'EOF'
.next/
node_modules/
out/
*.lock
EOF

node <<'EOF'
const fs = require("fs");

const pkg = JSON.parse(fs.readFileSync("package.json", "utf8"));
pkg.scripts = pkg.scripts || {};
pkg.scripts.lint = `${pkg.scripts.lint || "eslint"} && npm run lint:design`;
pkg.scripts["lint:design"] = "oxlint && stylelint \"src/**/*.css\" --allow-empty-input";
pkg.scripts.typecheck = "tsc --noEmit";
pkg.scripts.format = "prettier --write .";
pkg.scripts["format:check"] = "prettier --check .";
pkg.scripts.vercel = "npx vercel@latest";
pkg.scripts.prepare = "husky";
pkg.overrides = {
  ...(pkg.overrides || {}),
  postcss: "8.5.14"
};
pkg["lint-staged"] = {
  "*.{js,jsx,ts,tsx}": ["eslint --fix", "oxlint --fix", "prettier --write"],
  "*.css": ["stylelint --fix", "prettier --write"],
  "*.{json,md}": ["prettier --write"]
};

fs.writeFileSync("package.json", JSON.stringify(pkg, null, 2) + "\n");
EOF

npm install -D prettier husky lint-staged systomic oxlint stylelint --ignore-scripts

cat >.oxlintrc.json <<'EOF'
{
  "extends": [
    "./node_modules/systomic/configs/recommended.json",
    "./node_modules/systomic/configs/suggestions.json"
  ],
  "ignorePatterns": [".agents/", ".claude/"],
  "plugins": ["eslint", "typescript", "unicorn", "oxc", "import"],
  "rules": {
    "eslint/max-lines": ["error", 500],
    "eslint/no-nested-ternary": "error",
    "eslint/no-param-reassign": "error",
    "eslint/no-throw-literal": "error",
    "import/no-cycle": ["error", { "ignoreTypes": true }]
  },
  "settings": {
    "systomic": {
      "alias": { "@/": "src/" },
      "packages": [],
      "stylesheets": ["src/app/globals.css"]
    }
  }
}
EOF

cat >stylelint.config.mjs <<'EOF'
const config = { extends: ['systomic/configs/stylelint.mjs'] };

export default config;
EOF

mkdir -p .husky
cat >.husky/pre-commit <<'EOF'
if command -v lint-staged >/dev/null 2>&1; then
  exec lint-staged
fi

exec nix develop --command npm exec lint-staged
EOF
chmod +x .husky/pre-commit

if ! grep -q "Auto-install dependencies when entering" .envrc 2>/dev/null; then
  cat >>.envrc <<'EOF'

# Auto-install dependencies when entering the directory
if [ -f package.json ] && [ ! -d node_modules ]; then
  echo "Installing dependencies..."
  npm install
fi

# Show available commands
if [ -f next.config.js ] || [ -f next.config.mjs ] || [ -f next.config.ts ]; then
  echo "Next.js ready: dev | build | start | lint | format"
fi
EOF
fi

npx -y skills add vercel/next.js -y || echo "warning: Next.js skills install failed; retry with: npx -y skills add vercel/next.js -y"
npx -y skills add Nutlope/hallmark --skill hallmark -y || echo "warning: hallmark skill install failed; retry with: npx -y skills add Nutlope/hallmark --skill hallmark -y"

echo "Next.js project ready with TypeScript, Tailwind CSS, ESLint, Prettier, the Next.js skills, and the hallmark design skill"
