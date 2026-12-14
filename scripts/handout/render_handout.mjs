// Print every handout HTML file in a folder to an A4 PDF with Chromium.
// Usage: node scripts/handout/render_handout.mjs handouts
// Needs Playwright with Chromium. Set PLAYWRIGHT_MODULE to its index.mjs if a bare import fails.
import { readdirSync } from "node:fs";
import { join, resolve } from "node:path";
import { pathToFileURL } from "node:url";

const { chromium } = await import(process.env.PLAYWRIGHT_MODULE ? pathToFileURL(process.env.PLAYWRIGHT_MODULE).href : "playwright");
const folder = resolve(process.argv[2] ?? "handouts");
const browser = await chromium.launch();
const page = await browser.newPage();
for (const name of readdirSync(folder).filter((f) => f.endsWith(".html")).sort()) {
  await page.goto(pathToFileURL(join(folder, name)).href);
  const title = (await page.title()).replace(/&/g, "&amp;").replace(/</g, "&lt;");
  await page.pdf({
    path: join(folder, name.replace(/\.html$/, ".pdf")),
    format: "A4",
    printBackground: true,
    displayHeaderFooter: true,
    margin: { top: "18mm", bottom: "20mm", left: "17mm", right: "17mm" },
    headerTemplate: "<span></span>",
    footerTemplate: `<div style="width:100%;font-family:sans-serif;font-size:7pt;color:#666;padding:0 17mm;display:flex;justify-content:space-between"><span>${title}</span><span><span class="pageNumber"></span> / <span class="totalPages"></span></span></div>`,
  });
  console.log(name.replace(/\.html$/, ".pdf"));
}
await browser.close();
