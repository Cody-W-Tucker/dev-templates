import { existsSync, readdirSync, readFileSync, statSync } from "node:fs";
import { join, relative, sep } from "node:path";

const root = process.argv[2] ?? "dist";

if (!existsSync(root) || !statSync(root).isDirectory()) {
  console.error(`playbook-agent-ready: ${root}/ does not exist. Build the site first, then run playbook-agent-ready on its output directory.`);
  process.exit(2);
}

const problems = [];

const walk = (dir) =>
  readdirSync(dir, { withFileTypes: true }).flatMap((entry) => {
    const path = join(dir, entry.name);
    return entry.isDirectory() ? walk(path) : [path];
  });

const files = walk(root);
const has = (path) => existsSync(join(root, path));

const llms = join(root, "llms.txt");
if (!existsSync(llms)) {
  problems.push("llms.txt is missing. Agents look for /llms.txt to find a site's readable pages; enable llmsTxt in astro-agent-markdown.");
} else if (!readFileSync(llms, "utf8").startsWith("# ")) {
  problems.push("llms.txt does not start with a `# ` title. The llms.txt format opens with the site name as an H1 so agents can identify the site.");
}

if (!has("llms-full.txt")) {
  problems.push("llms-full.txt is missing. It lets an agent read the whole site in one request; set llmsTxt.full in astro-agent-markdown.");
}

const robots = join(root, "robots.txt");
if (!existsSync(robots)) {
  problems.push("robots.txt is missing. Crawlers, including AI crawlers, read it for the site's access policy and sitemap.");
} else {
  const text = readFileSync(robots, "utf8");
  if (!/^Sitemap:\s*\S+/im.test(text)) {
    problems.push("robots.txt has no `Sitemap:` line. Crawlers find every page through it.");
  }
  if (!/^Content-Signal:\s*\S+/im.test(text)) {
    problems.push("robots.txt has no `Content-Signal:` line. It states separately whether content may be used for search, AI input and AI training.");
  }
}

if (!has("sitemap-index.xml") && !has("sitemap.xml")) {
  problems.push("No sitemap-index.xml or sitemap.xml. Add @astrojs/sitemap and set `site` in the Astro config.");
}

const markdownFor = (html) => {
  const path = relative(root, html).split(sep).join("/");
  if (path === "index.html") return ["index.md"];
  if (path.endsWith("/index.html")) {
    const dir = path.slice(0, -"/index.html".length);
    return [`${dir}.md`, `${dir}/index.md`];
  }
  return [path.replace(/\.html$/, ".md")];
};

const ldJson = /<script\b[^>]*type=["']?application\/ld\+json["']?[^>]*>([\s\S]*?)<\/script>/gi;

for (const html of files.filter((file) => file.endsWith(".html"))) {
  const page = relative(root, html);
  if (/(^|\/)(404|500)(\.html|\/index\.html)$/.test(page)) continue;
  const source = readFileSync(html, "utf8");
  const skipped = /<(html|body)\b[^>]*\sdata-markdown-ignore\b/i.test(source) || /<meta\b[^>]*http-equiv=["']?refresh/i.test(source);
  const candidates = markdownFor(html);
  if (!skipped && !candidates.some(has)) {
    problems.push(`${page} has no Markdown copy (${candidates.join(" or ")}). Agents read the Markdown copy instead of parsing layout; check astro-agent-markdown's include and exclude options.`);
  }
  for (const [, body] of source.matchAll(ldJson)) {
    try {
      JSON.parse(body);
    } catch (error) {
      problems.push(`${page} has JSON-LD that is not valid JSON (${error.message}). Agents and search engines drop structured data they cannot parse.`);
    }
  }
}

if (problems.length > 0) {
  console.error(`playbook-agent-ready: ${root}/ is not ready for agents:`);
  for (const problem of problems) console.error(`- ${problem}`);
  process.exit(1);
}

console.log(`playbook-agent-ready: ${root}/ serves llms.txt, Markdown copies, robots.txt with Content-Signal, a sitemap and valid JSON-LD.`);
