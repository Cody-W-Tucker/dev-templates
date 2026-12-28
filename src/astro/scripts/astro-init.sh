#!/usr/bin/env bash
set -euo pipefail

if [ -f "astro.config.mjs" ] || [ -f "astro.config.ts" ]; then
  echo "Astro project already exists here."
  exit 1
fi

create_astro=(npm create --yes astro@latest . -- --template minimal --install --typescript strict --skip-houston --no-git --yes)

if [ -n "$(ls -A . 2>/dev/null)" ]; then
  echo "Working around Astro's empty directory requirement..."

  WORK_DIR=$(mktemp -d .astro-init-tmp.XXXXXX)
  trap 'rm -rf "$WORK_DIR"' EXIT
  TEMP_DIR="$WORK_DIR/app"
  mkdir "$TEMP_DIR"

  (cd "$TEMP_DIR" && "${create_astro[@]}")

  conflicts=()
  check_conflict() {
    local rel=$1 ancestor=$1
    if [ -e "$rel" ] || [ -L "$rel" ]; then
      conflicts+=("$rel")
      return
    fi
    while [[ $ancestor == */* ]]; do
      ancestor=${ancestor%/*}
      if { [ -e "$ancestor" ] || [ -L "$ancestor" ]; } && [ ! -d "$ancestor" ]; then
        conflicts+=("$rel")
        return
      fi
    done
  }

  while IFS= read -r -d '' generated; do
    rel=${generated#"$TEMP_DIR"/}
    case "$rel" in
      AGENTS.md | .gitignore)
        if { [ -e "$rel" ] || [ -L "$rel" ]; } && [ ! -f "$rel" ] && { [ ! -L "$rel" ] || [ -e "$rel" ]; }; then
          conflicts+=("$rel")
        fi
        continue
        ;;
    esac
    check_conflict "$rel"
  done < <(find "$TEMP_DIR" \( -type f -o -type l \) -print0 | sort -z)

  for written in src/styles/global.css src/components/JsonLd.astro src/pages/robots.txt.ts stylelint.config.mjs eslint.config.mjs .prettierrc .prettierignore .husky/pre-commit; do
    check_conflict "$written"
  done

  if [ "${#conflicts[@]}" -gt 0 ]; then
    rm -rf "$WORK_DIR"
    echo "astro-init stopped without changing anything: these files already exist and Astro would replace them:" >&2
    printf '  %s\n' "${conflicts[@]}" >&2
    echo "Move or remove them, then run astro-init again." >&2
    exit 1
  fi

  if { [ -e AGENTS.md ] || [ -L AGENTS.md ]; } && [ -e "$TEMP_DIR/AGENTS.md" ]; then
    printf '\n' >>AGENTS.md
    cat "$TEMP_DIR/AGENTS.md" >>AGENTS.md
    rm "$TEMP_DIR/AGENTS.md"
  fi

  if { [ -e .gitignore ] || [ -L .gitignore ]; } && [ -e "$TEMP_DIR/.gitignore" ]; then
    if [ -s .gitignore ] && [ -n "$(tail -c1 .gitignore)" ]; then
      printf '\n' >>.gitignore
    fi
    while IFS= read -r line || [ -n "$line" ]; do
      if [ -n "$line" ] && ! grep -qxF -- "$line" .gitignore; then
        printf '%s\n' "$line" >>.gitignore
      fi
    done <"$TEMP_DIR/.gitignore"
    rm "$TEMP_DIR/.gitignore"
  fi

  while IFS= read -r -d '' generated; do
    rel=${generated#"$TEMP_DIR"/}
    mkdir -p "$(dirname "$rel")"
    mv "$generated" "$rel"
  done < <(find "$TEMP_DIR" \( -type f -o -type l \) -print0)
  rm -rf "$WORK_DIR"

  PROJECT_NAME=$(basename "$PWD") node -e '
const fs = require("fs");
let name = process.env.PROJECT_NAME.toLowerCase().replace(/[^a-z0-9._~-]+/g, "-").replace(/^[._-]+|-+$/g, "") || "astro-site";
name = name.slice(0, 214).replace(/[-._]+$/, "") || "astro-site";
if (name === "node_modules" || name === "favicon.ico") name += "-site";
const pkg = JSON.parse(fs.readFileSync("package.json", "utf8"));
pkg.name = name;
fs.writeFileSync("package.json", JSON.stringify(pkg, null, 2) + "\n");
'
else
  "${create_astro[@]}"
fi

npm exec -- astro add tailwind --yes

npm install -D @tailwindcss/typography

npm exec -- astro add sitemap astro-agent-markdown --yes

node <<'EOF'
const fs = require("fs");
const configPath = fs.existsSync("astro.config.mjs") ? "astro.config.mjs" : "astro.config.ts";
const config = fs.readFileSync(configPath, "utf8");
fs.writeFileSync(
  configPath,
  config
    .replace(/^[ \t]*\/\/ https:\/\/astro\.build\/config\/?[ \t]*\r?\n/gm, "")
    .replace("defineConfig({", "defineConfig({\n  site: 'https://example.com',")
    .replace(
      "agentMarkdown()",
      "agentMarkdown({ llmsTxt: { full: true }, contentSignal: { search: true, aiInput: true, aiTrain: false } })"
    )
);

const indexPath = "src/pages/index.astro";

if (fs.existsSync(indexPath)) {
  const index = fs.readFileSync(indexPath, "utf8");
  if (!index.includes("JsonLd")) {
    fs.writeFileSync(
      indexPath,
      index
        .replace(/^---\r?\n/, "---\nimport JsonLd from '../components/JsonLd.astro';\n")
        .replace(
          "</head>",
          "\t<meta name=\"description\" content=\"Describe this site in one sentence.\" />\n\t\t<link rel=\"canonical\" href={new URL(Astro.url.pathname, Astro.site)} />\n\t\t<JsonLd data={{ '@context': 'https://schema.org', '@type': 'WebSite', name: 'Astro', url: Astro.site?.href }} />\n\t</head>"
        )
    );
  }
}

const globalCssPath = "src/styles/global.css";

if (fs.existsSync(globalCssPath)) {
  const pluginLine = "@plugin '@tailwindcss/typography';";
  const css = fs.readFileSync(globalCssPath, "utf8");

  if (!css.includes(pluginLine)) {
    fs.writeFileSync(globalCssPath, `${css.trimEnd()}\n${pluginLine}\n`);
  }
}
EOF

mkdir -p src/components

cat >src/components/JsonLd.astro <<'EOF'
---
interface Props {
  data: Record<string, unknown>;
}

const json = JSON.stringify(Astro.props.data).replace(/</g, '\\u003c');
---

<script type="application/ld+json" is:inline set:html={json} />
EOF

cat >src/pages/robots.txt.ts <<'EOF'
import type { APIRoute } from 'astro';

export const GET: APIRoute = ({ site }) => {
  const lines = ['User-agent: *', 'Content-Signal: search=yes, ai-input=yes, ai-train=no', 'Allow: /'];
  if (site) lines.push('', `Sitemap: ${new URL('sitemap-index.xml', site).href}`);
  return new Response(`${lines.join('\n')}\n`, { headers: { 'Content-Type': 'text/plain; charset=utf-8' } });
};
EOF

npm install -D @astrojs/check typescript eslint @eslint/js typescript-eslint eslint-plugin-astro prettier prettier-plugin-astro husky lint-staged systomic stylelint postcss-html

cat >stylelint.config.mjs <<'EOF'
const config = {
  extends: ['systomic/configs/stylelint.mjs'],
  overrides: [{ files: ['**/*.astro'], customSyntax: 'postcss-html' }],
};

export default config;
EOF

cat >eslint.config.mjs <<'EOF'
import js from '@eslint/js';
import tseslint from 'typescript-eslint';
import astro from 'eslint-plugin-astro';
import systomic from 'systomic';
import recommended from 'systomic/configs/recommended.json' with { type: 'json' };
import suggestions from 'systomic/configs/suggestions.json' with { type: 'json' };

const classAttributes = ['className', 'class', 'class:list'];

const systomicRules = Object.fromEntries(
  Object.entries({ ...recommended.rules, ...suggestions.rules }).map(([name, severity]) => {
    const schema = systomic.rules[name.replace('systomic/', '')].meta.schema;
    const options = Array.isArray(schema) ? schema[0] : schema;
    return [name, options?.properties?.attributes ? [severity, { attributes: classAttributes }] : severity];
  })
);

export default [
  js.configs.recommended,
  ...tseslint.configs.recommended,
  ...astro.configs.recommended,
  {
    languageOptions: {
      parserOptions: { project: true, tsconfigRootDir: import.meta.dirname },
    },
    rules: {
      '@typescript-eslint/no-unused-vars': ['error', { argsIgnorePattern: '^_' }],
      '@typescript-eslint/no-explicit-any': 'error',
      '@typescript-eslint/no-floating-promises': 'warn',
      '@typescript-eslint/no-misused-promises': ['warn', { checksVoidReturn: false }],
      '@typescript-eslint/only-throw-error': 'error',
      '@typescript-eslint/switch-exhaustiveness-check': 'error',
      'max-lines': ['error', 500],
      'no-nested-ternary': 'error',
      'no-param-reassign': 'error',
    },
  },
  {
    files: ['src/**/*.{astro,js,jsx,ts,tsx}'],
    plugins: { systomic },
    settings: {
      systomic: {
        alias: { '@/': 'src/' },
        packages: [],
        stylesheets: ['src/styles/*.css'],
      },
    },
    rules: systomicRules,
  },
  { ignores: ['dist/', 'node_modules/', '.astro/', '.agents/', '.claude/', '**/.*.{js,cjs,mjs,ts}'] },
];
EOF

cat >.prettierrc <<'EOF'
{
  "semi": true,
  "singleQuote": true,
  "tabWidth": 2,
  "trailingComma": "es5",
  "overrides": [{ "files": "*.astro", "options": { "parser": "astro" }}]
}
EOF

cat >.prettierignore <<'EOF'
dist/
node_modules/
.astro/
.agents/
.claude/
*.lock
EOF

node -e '
const fs = require("fs");
const pkg = JSON.parse(fs.readFileSync("package.json", "utf8"));
pkg.scripts = pkg.scripts || {};
pkg.scripts.lint = "eslint . && stylelint \"src/**/*.{css,astro}\" --allow-empty-input";
pkg.scripts.typecheck = "astro check";
pkg.scripts["check:agents"] = "astro build && playbook-agent-ready dist";
pkg.scripts["lint:fix"] = "eslint . --fix && stylelint \"src/**/*.{css,astro}\" --allow-empty-input --fix";
pkg.scripts.format = "prettier --plugin=prettier-plugin-astro --write .";
pkg.scripts["format:check"] = "prettier --plugin=prettier-plugin-astro --check .";
pkg.scripts.prepare = "husky";
pkg["lint-staged"] = {
  "*.{js,jsx,ts,tsx}": ["eslint --fix", "prettier --write"],
  "*.astro": ["eslint --fix", "stylelint --fix", "prettier --plugin=prettier-plugin-astro --write"],
  "*.css": ["stylelint --fix", "prettier --write"],
  "*.{json,md}": ["prettier --write"]
};
fs.writeFileSync("package.json", JSON.stringify(pkg, null, 2) + "\n");
'

npm exec husky init
cat >.husky/pre-commit <<'EOF'
if command -v lint-staged >/dev/null 2>&1; then
  exec lint-staged
fi

exec nix develop --command npm exec lint-staged
EOF
chmod +x .husky/pre-commit

if ! grep -q "Astro ready:" .envrc 2>/dev/null; then
  cat >>.envrc <<'EOF'

if [ -f package.json ] && [ ! -d node_modules ]; then
  echo "Installing dependencies..."
  npm install
fi

if [ -f astro.config.mjs ] || [ -f astro.config.ts ]; then
  echo "Astro ready: dev | build | preview | lint | typecheck | check:agents | format"
fi
EOF
fi

npx -y skills add Nutlope/hallmark --skill hallmark -y || echo "warning: hallmark skill install failed; retry with: npx -y skills add Nutlope/hallmark --skill hallmark -y"

echo "Astro project ready with Tailwind CSS, agent-readable output, the playbook checks, and the hallmark design skill"
echo "Set site in astro.config.mjs to the real URL and replace the placeholder description and site name in src/pages/index.astro."
