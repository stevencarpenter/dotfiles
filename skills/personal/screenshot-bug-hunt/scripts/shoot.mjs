#!/usr/bin/env node
import { mkdirSync } from "node:fs";
import { resolve } from "node:path";
import { readFile } from "node:fs/promises";
import { createRequire } from "node:module";
import { parseArgs } from "node:util";

function printHelp() {
  console.log(`Usage: node shoot.mjs [options]

Options:
  --base URL         Base URL of the running preview/dev server (default http://127.0.0.1:4321)
  --out DIR          Output directory for PNGs (default /tmp/screenshot-bug-hunt-out)
  --workdir DIR      Where playwright is installed (default ~/Library/Caches/screenshot-bug-hunt-pw)
  --targets FILE     JSON array overriding sitemap auto-discovery
  --only TAG         Only capture one viewport (desktop|tablet|narrow|mobile|detail)
  --sitemap PATH     Sitemap path (default /sitemap-index.xml)

Targets file format:
  [
    { "slug": "00-home", "path": "/" },
    { "slug": "01-mid",  "path": "/docs/foo", "scroll": 700 }
  ]
`);
}

const PLAIN_LOC_TAG = /<loc>\s*([^<\s]+)\s*<\/loc>/g;
const MAX_NESTED_SITEMAP_DEPTH = 1;

async function sitemapPageUrls(xml, baseUrl, depth) {
  const urls = [];
  for (const m of xml.matchAll(PLAIN_LOC_TAG)) {
    // Astro sitemaps use the production `site` URL. Fetch from the preview origin.
    const localized = rewriteHost(m[1], baseUrl);
    if (!localized.endsWith(".xml")) {
      urls.push(localized);
    } else if (depth < MAX_NESTED_SITEMAP_DEPTH) {
      const sub = await fetch(localized).then((r) => (r.ok ? r.text() : ""));
      urls.push(...(await sitemapPageUrls(sub, baseUrl, depth + 1)));
    }
  }
  return urls;
}

async function discoverFromSitemap(base, sitemapPath) {
  const indexUrl = base + sitemapPath;
  const baseUrl = new URL(base);
  const res = await fetch(indexUrl);
  if (!res.ok) {
    throw new Error(
      `sitemap fetch failed at ${indexUrl} (status ${res.status}). ` +
        `Pass a --targets file or check the dev server is running.`,
    );
  }
  const urls = await sitemapPageUrls(await res.text(), baseUrl, 0);
  const paths = [
    ...new Set(
      urls
        .map((u) => {
          try {
            const url = new URL(u);
            if (url.origin !== baseUrl.origin) return null;
            return url.pathname.replace(/\/+$/, "") || "/";
          } catch {
            return null;
          }
        })
        .filter((p) => p !== null),
    ),
  ].sort();
  return paths.map((p, i) => ({
    slug: `${String(i).padStart(2, "0")}-${pathToSlug(p)}`,
    path: p,
  }));
}

function rewriteHost(absUrl, baseUrl) {
  try {
    const u = new URL(absUrl);
    if (u.origin === baseUrl.origin) return absUrl;
    return baseUrl.origin + u.pathname + u.search + u.hash;
  } catch {
    return absUrl;
  }
}

function pathToSlug(p) {
  if (p === "/") return "home";
  return p.replace(/^\/|\/$/g, "").replace(/\//g, "-").replace(/[^a-z0-9-]/gi, "_");
}

let args;
try {
  ({ values: args } = parseArgs({
    options: {
      base: { type: "string", default: "http://127.0.0.1:4321" },
      out: { type: "string", default: "/tmp/screenshot-bug-hunt-out" },
      workdir: {
        type: "string",
        default: process.env.HIPPO_PW_WORKDIR ||
          `${process.env.XDG_CACHE_HOME || `${process.env.HOME}/Library/Caches`}/screenshot-bug-hunt-pw`,
      },
      targets: { type: "string" },
      only: { type: "string" },
      sitemap: { type: "string", default: "/sitemap-index.xml" },
      help: { type: "boolean", short: "h" },
    },
  }));
} catch (err) {
  console.error(err.message);
  printHelp();
  process.exit(2);
}
if (args.help) {
  printHelp();
  process.exit(0);
}

mkdirSync(args.out, { recursive: true });
mkdirSync(resolve(args.out, "detail"), { recursive: true });

const require = createRequire(`${args.workdir}/`);
let chromium;
try {
  ({ chromium } = require("playwright"));
} catch (err) {
  console.error(
    `Could not load playwright from ${args.workdir}.\n` +
      `Run scripts/setup.sh first (or pass --workdir pointing at an install).`,
  );
  process.exit(1);
}

let targets;
if (args.targets) {
  const json = await readFile(args.targets, "utf8");
  targets = JSON.parse(json);
} else {
  console.log(`Auto-discovering pages from ${args.base}${args.sitemap} …`);
  targets = await discoverFromSitemap(args.base, args.sitemap);
}

if (!targets.length) {
  console.error("no targets: did the sitemap return anything?");
  process.exit(1);
}

console.log(`Capturing ${targets.length} pages.`);

const VIEWPORTS = [
  { tag: "desktop", width: 1440, height: 900, fullPage: true },
  { tag: "tablet", width: 1024, height: 900, fullPage: true },
  { tag: "narrow", width: 768, height: 900, fullPage: true },
  { tag: "mobile", width: 480, height: 900, fullPage: true },
  { tag: "detail", width: 1440, height: 900, fullPage: false },
].filter((v) => !args.only || args.only === v.tag);

const browser = await chromium.launch();
const ctx = await browser.newContext({ deviceScaleFactor: 1 });

let count = 0;
for (const vp of VIEWPORTS) {
  const page = await ctx.newPage();
  await page.setViewportSize({ width: vp.width, height: vp.height });

  for (const target of targets) {
    const dir = vp.tag === "detail" ? resolve(args.out, "detail") : args.out;
    const file = resolve(dir, `${vp.tag === "detail" ? "" : vp.tag + "-"}${target.slug}.png`);
    try {
      await page.goto(args.base + target.path, {
        waitUntil: "networkidle",
        timeout: 15000,
      });
      await page.evaluate(() => document.fonts.ready);
      if (target.scroll) {
        await page.evaluate((y) => window.scrollTo(0, y), target.scroll);
        await page.waitForTimeout(150);
      }
      await page.screenshot({ path: file, fullPage: vp.fullPage });
      count++;
      console.log(`OK  ${vp.tag.padEnd(7)} ${target.path} -> ${file}`);
    } catch (err) {
      console.log(`ERR ${vp.tag.padEnd(7)} ${target.path}: ${err.message}`);
    }
  }
  await page.close();
}

await ctx.close();
await browser.close();
console.log(`\n${count} screenshots written to ${args.out}`);
