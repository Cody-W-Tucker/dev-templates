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

const placeholderHosts = ["example.com", "example.net", "example.org", "example.edu"];
const parseUrl = (value) => (URL.canParse(value) ? new URL(value) : null);
const isPlaceholderUrl = (url) =>
  url !== null &&
  (url.protocol === "http:" || url.protocol === "https:") &&
  placeholderHosts.some((host) => url.hostname === host || url.hostname.endsWith(`.${host}`));
const placeholderProblem = (where) =>
  `${where} uses a reserved example host. Set \`site\` in the Astro config to the site's real URL, then rebuild.`;

const robots = join(root, "robots.txt");
if (!existsSync(robots)) {
  problems.push("robots.txt is missing. Crawlers, including AI crawlers, read it for the site's access policy and sitemap.");
} else {
  const text = readFileSync(robots, "utf8");
  const sitemaps = [...text.matchAll(/^Sitemap:\s*(\S+)\s*$/gim)].map((match) => match[1]);
  if (sitemaps.length === 0) {
    problems.push("robots.txt has no `Sitemap:` line. Crawlers find every page through it.");
  }
  for (const sitemap of sitemaps) {
    const url = parseUrl(sitemap);
    if (!url || (url.protocol !== "http:" && url.protocol !== "https:") || !url.pathname.endsWith("/sitemap-index.xml")) {
      problems.push(`robots.txt Sitemap: ${sitemap} is not an absolute URL ending in /sitemap-index.xml. Point it at the sitemap @astrojs/sitemap generates.`);
    } else if (isPlaceholderUrl(url)) {
      problems.push(placeholderProblem(`robots.txt Sitemap: ${sitemap}`));
    }
  }
  const signals = [...text.matchAll(/^Content-Signal:\s*(.+?)\s*$/gim)].map((match) => match[1]);
  if (signals.length === 0) {
    problems.push("robots.txt has no `Content-Signal:` line. It states separately whether content may be used for search, AI input and AI training.");
  }
  const approvedSignal = { search: "yes", "ai-input": "yes", "ai-train": "no" };
  for (const signal of signals) {
    const tokens = signal.split(",").map((token) => token.trim().toLowerCase());
    const parsed = new Map();
    let malformed = false;
    for (const token of tokens) {
      const separator = token.indexOf("=");
      const key = separator > 0 ? token.slice(0, separator).trim() : "";
      const value = separator > 0 ? token.slice(separator + 1).trim() : "";
      if (!key || !value || parsed.has(key)) malformed = true;
      else parsed.set(key, value);
    }
    const matches = !malformed && parsed.size === Object.keys(approvedSignal).length && Object.entries(approvedSignal).every(([key, value]) => parsed.get(key) === value);
    if (!matches) {
      problems.push(`robots.txt Content-Signal: ${signal} does not state the approved policy search=yes, ai-input=yes, ai-train=no.`);
    }
  }
}

if (!has("sitemap-index.xml") && !has("sitemap.xml")) {
  problems.push("No sitemap-index.xml or sitemap.xml. Add @astrojs/sitemap and set `site` in the Astro config.");
}
for (const sitemapFile of ["sitemap-index.xml", "sitemap.xml"]) {
  if (!has(sitemapFile)) continue;
  const text = readFileSync(join(root, sitemapFile), "utf8");
  const locations = [...text.matchAll(/<loc>\s*([^<]+?)\s*<\/loc>/gi)].map((match) => match[1]);
  if (locations.some((location) => isPlaceholderUrl(parseUrl(location)))) {
    problems.push(placeholderProblem(`${sitemapFile} locations`));
  }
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
    problems.push(`${page} has no Markdown copy (${candidates.join(" or ")}). Agents read the Markdown copy instead of parsing layout; mark pages agents should not read with data-markdown-ignore on <body>.`);
  }
  for (const [tag] of source.matchAll(/<link\b[^>]*>/gi)) {
    if (!/\brel=["']?[^"'\s>]*\bcanonical\b/i.test(tag)) continue;
    const href = tag.match(/\bhref=["']([^"']+)["']/i)?.[1] ?? tag.match(/\bhref=([^\s>]+)/i)?.[1];
    if (href && isPlaceholderUrl(parseUrl(href))) {
      problems.push(placeholderProblem(`${page} canonical link ${href}`));
    }
  }
  const visitJsonLd = (value, visit) => {
    visit(value);
    if (Array.isArray(value)) value.forEach((item) => visitJsonLd(item, visit));
    else if (value !== null && typeof value === "object") Object.values(value).forEach((item) => visitJsonLd(item, visit));
  };
  for (const [, body] of source.matchAll(ldJson)) {
    let parsed;
    try {
      parsed = JSON.parse(body);
    } catch (error) {
      problems.push(`${page} has JSON-LD that is not valid JSON (${error.message}). Agents and search engines drop structured data they cannot parse.`);
      continue;
    }
    visitJsonLd(parsed, (value) => {
      if (typeof value === "string" && isPlaceholderUrl(parseUrl(value))) {
        problems.push(placeholderProblem(`${page} JSON-LD URL ${value}`));
      }
    });
  }
}

if (problems.length > 0) {
  console.error(`playbook-agent-ready: ${root}/ is not ready for agents:`);
  for (const problem of problems) console.error(`- ${problem}`);
  process.exit(1);
}

console.log(`playbook-agent-ready: ${root}/ serves llms.txt, Markdown copies, robots.txt with Content-Signal, a sitemap and valid JSON-LD.`);
