// Render the SVG schematics of draw_schematics.py to PNG with Chromium and the course font.
// Run from the repository root: node scripts/author/schematics/render_schematics.mjs
// Set PLAYWRIGHT_MODULE to Playwright's index.mjs if a bare import fails.
import { readFileSync, readdirSync, unlinkSync } from "node:fs";
import { join } from "node:path";
import { pathToFileURL } from "node:url";

const { chromium } = await import(process.env.PLAYWRIGHT_MODULE ? pathToFileURL(process.env.PLAYWRIGHT_MODULE).href : "playwright");
const dir = "Figures/schematics";
const font = readFileSync("scripts/handout/fonts/dm-sans-latin-wght-normal.woff2").toString("base64");
const browser = await chromium.launch();
const page = await browser.newPage({ viewport: { width: 1600, height: 900 } });
for (const name of readdirSync(dir).filter((f) => f.endsWith(".svg"))) {
  const svg = readFileSync(join(dir, name), "utf8");
  await page.setContent(`<html><head><style>@font-face{font-family:"DM Sans";src:url(data:font/woff2;base64,${font}) format("woff2");font-weight:100 1000}body{margin:0}</style></head><body>${svg}</body></html>`);
  await page.waitForTimeout(200);
  await page.screenshot({ path: join(dir, name.replace(/\.svg$/, ".png")) });
  unlinkSync(join(dir, name));
  console.log(name.replace(/\.svg$/, ".png"));
}
await browser.close();
