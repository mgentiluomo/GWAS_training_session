"""Capture the screenshots of the visual tours (module P) and update the frames in tours/<tool>.json.

Each tour shows the official web page of an annotation tool, for the public example variants rs429358 and
rs7903146 only. The course variants are never shown. The text of each part is written by hand in
tours/<tool>.json. This script writes only what comes from the page: the image path, the frame of each part
(as percentages of the image), the page address and the capture date.

    python -I scripts/author/capture_tours.py                 # every automatic tool
    python -I scripts/author/capture_tours.py gnomad gtex     # some tools
    python -I scripts/author/capture_tours.py clinvar --headed
    python -I scripts/author/capture_tours.py --debug-dir D:/tmp/tours   # also writes images with the frames drawn
    python -I scripts/author/capture_tours.py opencravat --local-url http://127.0.0.1:8080 --job-id <id>

Some sites protect themselves from automated browsers with a check (NCBI for ClinVar and dbSNP, UCSC). The
script never tries to get round such a check. For those tools, run it with --headed: a normal browser window
opens, you pass the check yourself, and the script continues when the page is ready.

Some tools are captured from a local installation of free software instead of their public website (OpenCRAVAT:
its website states "All rights reserved", its code is under the MIT licence). Start the software yourself, at a
local address only, run the job of the two example variants from its interface, then pass --local-url and the
job identifier. The tour records only the path of each local page, never the host, a query string or a folder of
the computer, and the software version that the local server reports.

Settings: Chromium, viewport 1280 x 800, device scale 1, light theme, English. No log-in, no personal data.
PNG files are saved with lossless compression under Figures/tours/<tool>/.
"""
from __future__ import annotations

import argparse
import datetime as dt
import json
import sys
from pathlib import Path

ROOT = Path(__file__).resolve().parents[2]
TOURS = ROOT / "tours"
FIGURES = ROOT / "Figures" / "tours"
VIEWPORT = {"width": 1280, "height": 800}
# Buttons of cookie and notice banners, tried in this order on every page.
DISMISS = ["I agree, dismiss this banner", "I agree", "Accept all cookies", "Accept", "Got it"]
EXAMPLE_VCF = ("##fileformat=VCFv4.2\n#CHROM\tPOS\tID\tREF\tALT\tQUAL\tFILTER\tINFO\n"
               "19\t44908684\trs429358\tT\tC\t.\t.\t.\n10\t112998590\trs7903146\tC\tT\t.\t.\t.")


def dismiss_banners(page) -> None:
    for text in DISMISS:
        button = page.get_by_text(text, exact=True)
        if button.count() and button.first.is_visible():
            try:
                button.first.click(timeout=3000)
                page.wait_for_timeout(500)
            except Exception:
                pass


def ensembl_ready(page) -> None:
    """The new Ensembl site opens a message panel on the first visit: close it."""
    close = page.locator("button[class*=panelCloseButton]")
    if close.count() and close.first.is_visible():
        close.first.click()
        page.wait_for_timeout(800)


def vep_form(page) -> None:
    ensembl_ready(page)
    page.locator("button[class*=plusButton]").first.click()
    page.wait_for_timeout(2500)
    page.get_by_text("GRCh38.p14").first.click()
    page.wait_for_timeout(2500)
    page.locator("button[class*=plusButton]").last.click()
    page.wait_for_timeout(1500)
    page.locator("textarea").first.fill(EXAMPLE_VCF)
    page.wait_for_timeout(1000)


def regulome_query(page) -> None:
    page.locator("textarea").first.fill("rs429358")
    page.wait_for_timeout(500)


def scroll_to(text: str):
    def action(page) -> None:
        target = page.get_by_text(text, exact=True).first
        target.scroll_into_view_if_needed()
        page.evaluate("window.scrollBy(0, -90)")
        page.wait_for_timeout(1500)
    return action


def scroll_text_top(text: str, offset: int = 60):
    """Scroll until the element with this exact text is near the top of the window."""
    def action(page) -> None:
        page.get_by_text(text, exact=True).first.evaluate("e => e.scrollIntoView(true)")
        page.evaluate(f"window.scrollBy(0, -{offset})")
        page.wait_for_timeout(1500)
    return action


def scroll_css(selector: str, offset: int = 20):
    def action(page) -> None:
        page.locator(selector).first.scroll_into_view_if_needed()
        page.evaluate(f"document.querySelector('{selector}').scrollIntoView(true); window.scrollBy(0, -{offset})")
        page.wait_for_timeout(1500)
    return action


def ldproxy(page) -> None:
    page.locator("input[placeholder*='RSID'], input[placeholder*='rsid' i]").first.fill("rs7903146")
    page.wait_for_timeout(500)


# OpenCRAVAT, local installation. Its pages are drawn for wide screens, so each page is zoomed (CSS zoom) to keep
# the text readable when the 1280 x 800 image is shown at the width of the site. The zoom changes nothing else.
OPENCRAVAT_ANNOTATORS = ["AlphaMissense", "ClinVar", "dbSNP Common", "GTEx eQTLs", "GWAS Catalog", "RegulomeDB"]


def zoom(page, factor: float) -> None:
    page.evaluate(f"document.documentElement.style.zoom = '{factor}'")
    page.wait_for_timeout(1500)


def oc_form(page) -> None:
    """Fill the job form as the author did for the job: hg38, the two VCF lines and six annotators. No submit."""
    page.wait_for_selector("#assembly-select option[value=hg38]", state="attached", timeout=60000)
    page.select_option("#assembly-select", "hg38")
    page.fill("#input-text", EXAMPLE_VCF)
    page.get_by_text("All", exact=True).first.click()
    page.wait_for_timeout(800)
    for name in OPENCRAVAT_ANNOTATORS:
        page.get_by_text(name, exact=True).first.click()
    page.wait_for_timeout(800)


def oc_submit(page) -> None:
    oc_form(page)
    zoom(page, 1.12)
    page.evaluate("window.scrollTo(0, 0)")


def oc_annotators(page) -> None:
    oc_form(page)
    zoom(page, 1.12)
    page.locator("#modchoose-header").scroll_into_view_if_needed()
    page.evaluate("document.querySelector('#modchoose-header').scrollIntoView(true)")
    page.wait_for_timeout(800)


def oc_summary(page) -> None:
    # Fold "Analysis Information": it shows the folder of the job on this computer.
    page.locator("legend.section_header img").first.click()
    page.wait_for_timeout(800)
    zoom(page, 1.25)


def oc_variant_tab(page, header: str) -> None:
    """Open the Variant tab and scroll the table to the right until the column `header` is the first one."""
    page.click("#tabhead_variant")
    page.wait_for_timeout(5000)
    zoom(page, 1.4)
    page.mouse.move(600, 330)
    # The table draws only the columns in view, so scroll until the header exists and sits at the left edge.
    for _ in range(80):
        target = page.locator(f"#tablediv_variant :text-is('{header}')")
        box = target.first.bounding_box() if target.count() else None
        if box is not None and box["x"] < 60:
            break
        page.mouse.wheel(100 if box is None else min(100, box["x"] - 20), 0)
        page.wait_for_timeout(200)
    page.wait_for_timeout(1000)


def oc_genes(page) -> None:
    oc_variant_tab(page, "Gene")


def oc_detail(page) -> None:
    oc_variant_tab(page, "Gene")
    page.locator("#tablediv_variant").get_by_text("TCF7L2", exact=True).first.click()
    page.wait_for_timeout(2000)
    # Show the GWAS category only: tick GWAS, untick the default Annotation category.
    page.locator("#widgetCategorySelector_variant_gwas").click()
    page.wait_for_timeout(1000)
    page.locator("#widgetCategorySelector_variant_home").click()
    page.wait_for_timeout(2000)
    page.evaluate("document.querySelector('#detaildiv_variant').scrollIntoView(true)")
    page.wait_for_timeout(1000)


# Pages to capture: one image per page state. `parts` maps the part id of tours/<tool>.json to the elements that
# its frame must cover (Playwright selectors; the frame is the box around all of them, with a margin).
PLANS: dict[str, dict] = {
    "vep": {"pages": [
        {"image": "vep_form.png", "url": "https://www.ensembl.org/tools/vep", "action": vep_form, "parts": {
            "genome": ['text="Genome"', 'text="Change"'],
            "variants": ["textarea"],
            "transcripts": ['text="Transcript set"', 'text="GENCODE 50"'],
            "run": ["button:has-text('Run')", "button:has-text('Jobs list')"]}},
        {"image": "vep_variant.png", "url": "https://www.ensembl.org/Homo_sapiens/Variation/Explore?v=rs429358",
         "action": ensembl_ready, "parts": {
             "consequence": ["text=Most severe consequence", "text=missense_variant >> nth=0"],
             "cadd": ['text="Change tolerance"', 'text="16.6"']}},
    ]},
    "gnomad": {"pages": [
        {"image": "gnomad_variant.png", "url": "https://gnomad.broadinstitute.org/variant/19-44908684-T-C?dataset=gnomad_r4",
         "parts": {
             "variant": ["h1", "text=Dataset"],
             "frequency": ["text=Allele Frequency >> nth=0", "text=Number of homozygotes", "text=Exomes >> nth=0", "text=Total >> nth=0"],
             "ancestry": ["text=Genetic Ancestry Group Frequencies", "text=Ashkenazi Jewish"],
             "links": ["text=External Resources", "text=All of Us"]}},
    ]},
    "regulomedb": {"pages": [
        {"image": "regulomedb_query.png", "url": "https://regulomedb.org/query", "action": regulome_query, "parts": {
            "query": ["text=GRCh38 >> nth=0", "textarea", "text=Submit"]}},
        {"image": "regulomedb_result.png",
         "url": "https://regulomedb.org/search?regions=rs429358&genome=GRCh38", "parts": {
             "score": ["text=Global Rank", "text=Global Score", "text=0.55436 >> nth=1"],
             "evidence": ["text=ChIP Data", "text=Genome Browser"],
             "tissues": ["text=Filter by body diagram", "text=Tissue Specific Scores", "text=SPDI"]}},
    ]},
    "gtex": {"pages": [
        {"image": "gtex_variant.png", "url": "https://gtexportal.org/home/snp/rs7903146", "parts": {
            "variant": ["text=Variant ID >> nth=0", "text=b37 Variant ID", "text=Showing 1 to 1 of 1 entries"],
            "release": ["text=Data Source: GTEx Analysis Release V10 >> nth=0"],
            "eqtls": ["text=Gencode Id >> nth=0", "text=eQTL violin plot >> nth=1", "text=Showing 1 to 2 of 2 entries >> nth=0"]}},
    ]},
    "gwas_catalog": {"pages": [
        {"image": "gwas_catalog_variant.png", "url": "https://www.ebi.ac.uk/gwas/variants/rs7903146", "parts": {
            "information": ["text=Variant information", "text=Mapped gene(s)"],
            "counts": ["text=Available data:", "text=Linkage disequilibrium (LD)"]}},
        {"image": "gwas_catalog_associations.png", "url": "https://www.ebi.ac.uk/gwas/variants/rs7903146",
         "action": scroll_css("#association_panel"), "parts": {
             "associations": ["#association-table-v2_wrapper"]}},
    ]},
    "open_targets": {"pages": [
        {"image": "open_targets_variant.png", "url": "https://platform.opentargets.org/variant/10_112998590_C_T",
         "parts": {
             "variant": ["text=10_112998590_C_T >> nth=0", "text=gnomAD: >> nth=0"],
             "effect": ["text=Ensembl Variant Effect Predictor (Ensembl VEP)", "text=Most severe consequence:"],
             "frequency": ["h6:text-is('Population Allele Frequencies')", "p:has-text('Source:'):has-text('gnomAD') >> nth=0", "p:text-is('South Asian') >> nth=0", "p:text-is('Other') >> nth=0"]}},
        {"image": "open_targets_credible_sets.png", "url": "https://platform.opentargets.org/variant/10_112998590_C_T",
         "action": scroll_css("#gwas_credible_sets", offset=70), "parts": {
             "credible_sets": ["#gwas_credible_sets"]}},
    ]},
    "ldlink": {"pages": [
        {"image": "ldlink_ldproxy.png", "url": "https://ldlink.nih.gov/ldproxy", "action": ldproxy, "parts": {
            "build": ["label:text-is('Genome Build (1000G)') >> xpath=.."],
            "inputs": ["div.col-xl-2:has(label:text-is('Variant'))", "label:text-is('Base pair window')", "button:has-text('Calculate')"]}},
    ]},
    "screen": {"pages": [
        {"image": "screen_variant.png", "url": "https://screen.wenglab.org/GRCh38/variant/rs7903146", "wait": 10000,
         "parts": {"variant": ["text=Variant Details", "text=Reference Allele:"]}},
        {"image": "screen_ccres.png", "url": "https://screen.wenglab.org/GRCh38/variant/rs7903146/ccres", "wait": 10000,
         "parts": {"element": ["text=Nearby cCREs", ".MuiDataGrid-row:has-text('EH38E2925613')"]}},
        {"image": "screen_genes.png", "url": "https://screen.wenglab.org/GRCh38/ccre/EH38E2925613/genes", "wait": 10000,
         "parts": {
             "closest": ["text=Closest Genes", ".MuiDataGrid-row:has-text('TCF7L2') >> nth=0"],
             "hic": ["text=Intact Hi-C Loops", ".MuiDataGrid-row:has-text('ENCSR173QPK') >> nth=-1"]}},
        {"image": "screen_predictions.png", "url": "https://screen.wenglab.org/GRCh38/ccre/EH38E2925613/genes",
         "wait": 10000, "action": scroll_text_top("No ChIA-PET interactions overlap this cCRE and the promoter of a gene", 32),
         "parts": {
             "other_evidence": ["text=This cCRE was not targeted in a CRISPRi-FlowFISH experiment",
                                ".MuiDataGrid-row:has-text('Artery Aorta')"],
             "re2g": ["text=Computational Predictions by rE2G (DNase only)", ".MuiDataGrid-row:has-text('HABP2')"]}},
    ]},
    "snpnexus": {"pages": [
        {"image": "snpnexus_query.png", "url": "https://www.snpnexus.org/", "action": scroll_to("Input Query"),
         "parts": {
             "assembly": ["text=Select the Human Genome Assembly Reference for your query (Default GRCh38):", "text=GRCh37 / hg19"],
             "input": ["text=Variant Input", "text=Sample Upload", "text=Validate query"]}},
        {"image": "snpnexus_annotations.png", "url": "https://www.snpnexus.org/", "action": scroll_to("Gene/Protein Consequences"),
         "parts": {
             "annotations": ["text=Gene/Protein Consequences", "text=Known Phenotype/Trait Association"]}},
    ]},
    # A local installation: pages are paths under --local-url; {job_id} comes from --job-id. Only the path, without
    # the query string, is recorded in the tour.
    "opencravat": {"local": {"licence": "MIT", "version_path": "/submit/packageversions"}, "pages": [
        {"image": "opencravat_submit.png", "path": "/submit/nocache/index.html", "wait": 15000, "action": oc_submit,
         "parts": {
             "input": ["text=Genome: >> nth=0", "#assembly-select", "#input-text"],
             "jobs": ["#jobs-table"]}},
        {"image": "opencravat_annotators.png", "path": "/submit/nocache/index.html", "wait": 15000,
         "action": oc_annotators, "parts": {
             "annotators": ["#annotator-select-div"]}},
        {"image": "opencravat_summary.png", "path": "/result/index.html?job_id={job_id}", "wait": 12000,
         "action": oc_summary, "parts": {
             "summary": ["#detailwidget_info_sosummary"]}},
        {"image": "opencravat_variant.png", "path": "/result/index.html?job_id={job_id}", "wait": 12000,
         "action": oc_genes, "parts": {
             "variant_table": ["#tablediv_variant :text-is('Gene') >> visible=true",
                               "#tablediv_variant :text-is('Sequence Ontology') >> visible=true",
                               "#tablediv_variant .pq-grid-row td:has-text('intron_variant')"],
             "scores": ["#tablediv_variant :text-is('Score') >> visible=true",
                        "#tablediv_variant :text-is('Clinical Significance') >> visible=true",
                        "#tablediv_variant .pq-grid-row[pq-row-indx='1'] td:has-text('risk factor')"]}},
        {"image": "opencravat_detail.png", "path": "/result/index.html?job_id={job_id}", "wait": 12000,
         "action": oc_detail, "parts": {
             "detail": ["#widgetCategorySelector_variant_gwas", "#detailwidget_variant_gwas_catalog"]}},
    ]},
    # Sites with a check against automated browsers: run with --headed and pass the check yourself.
    "clinvar": {"headed": True, "pages": [
        {"image": "clinvar_variation.png", "url": "https://www.ncbi.nlm.nih.gov/clinvar/variation/17864/", "parts": {
            "classification": ["text=Germline classification >> nth=0"],
            "conditions": ["text=Conditions >> nth=0"]}},
    ]},
    "dbsnp": {"headed": True, "pages": [
        {"image": "dbsnp_variant.png", "url": "https://www.ncbi.nlm.nih.gov/snp/rs429358", "parts": {
            "summary": ["text=Organism", "text=Clinical Significance"],
            "frequency": ["text=Allele frequency >> nth=0"]}},
    ]},
    "ucsc": {"headed": True, "pages": [
        {"image": "ucsc_region.png",
         "url": "https://genome.ucsc.edu/cgi-bin/hgTracks?db=hg38&position=chr19%3A44905000-44912000&highlight=hg38.chr19%3A44908684-44908684",
         "parts": {
             "position": ["input#positionInput"],
             "tracks": ["#td_data_ruler", "img#img_data_ruler"]}},
    ]},
}


def frame_of(page, selectors: list[str], margin: int = 8) -> dict | None:
    boxes = []
    for selector in selectors:
        locator = page.locator(selector)
        if not locator.count():
            print(f"  not found: {selector}")
            continue
        box = locator.first.bounding_box()
        if box and box["width"] > 0 and box["height"] > 0:
            boxes.append(box)
    if not boxes:
        return None
    left = max(0, min(b["x"] for b in boxes) - margin)
    top = max(0, min(b["y"] for b in boxes) - margin)
    right = min(VIEWPORT["width"], max(b["x"] + b["width"] for b in boxes) + margin)
    bottom = min(VIEWPORT["height"], max(b["y"] + b["height"] for b in boxes) + margin)
    if right <= left or bottom <= top:
        return None
    pct = lambda value, total: round(100 * value / total, 1)
    return {"x": pct(left, VIEWPORT["width"]), "y": pct(top, VIEWPORT["height"]),
            "w": pct(right - left, VIEWPORT["width"]), "h": pct(bottom - top, VIEWPORT["height"])}


def save_png(raw: bytes, path: Path) -> None:
    """Re-encode losslessly with the highest zlib compression."""
    from io import BytesIO
    from PIL import Image
    path.parent.mkdir(parents=True, exist_ok=True)
    Image.open(BytesIO(raw)).save(path, format="PNG", optimize=True)


def draw_frames(image: Path, frames: dict[str, dict], out: Path) -> None:
    from PIL import Image, ImageDraw
    picture = Image.open(image).convert("RGB")
    pen = ImageDraw.Draw(picture)
    for name, f in frames.items():
        box = [f["x"] * 12.8, f["y"] * 8, (f["x"] + f["w"]) * 12.8, (f["y"] + f["h"]) * 8]
        pen.rectangle(box, outline=(220, 0, 0), width=3)
        pen.text((box[0] + 4, box[1] + 4), name, fill=(220, 0, 0))
    out.parent.mkdir(parents=True, exist_ok=True)
    picture.save(out)


def local_version(base: str, path: str) -> str:
    """The software version that the local server reports, for the caption."""
    import urllib.request
    with urllib.request.urlopen(base + path, timeout=30) as answer:
        version = json.loads(answer.read().decode("utf-8"))["current"]
    if not str(version).replace(".", "").isdigit():
        raise SystemExit(f"Unexpected version from the local server: {version!r}")
    return str(version)


def capture(tool: str, plan: dict, headed: bool, debug_dir: Path | None, local_url: str | None = None,
            job_id: str | None = None) -> None:
    from playwright.sync_api import sync_playwright
    if plan.get("headed") and not headed:
        print(f"{tool}: this site checks for automated browsers. Run again with --headed and pass the check yourself.")
        return
    local = plan.get("local")
    if local:
        if not local_url or not local_url.startswith(("http://127.0.0.1:", "http://localhost:")):
            raise SystemExit(f"{tool}: start the local server and pass --local-url http://127.0.0.1:<port>.")
        local_url = local_url.rstrip("/")
        if any("{job_id}" in spec["path"] for spec in plan["pages"]) and not job_id:
            raise SystemExit(f"{tool}: run the example job in the local interface and pass its --job-id.")
    tour_path = TOURS / f"{tool}.json"
    tour = json.loads(tour_path.read_text(encoding="utf-8"))
    parts = {part["id"]: part for part in tour["parts"]}
    pages_done = []
    with sync_playwright() as p:
        browser = p.chromium.launch(headless=not headed)
        context = browser.new_context(viewport=VIEWPORT, device_scale_factor=1, locale="en-GB",
                                      color_scheme="light", extra_http_headers={"Accept-Language": "en-GB,en"})
        for spec in plan["pages"]:
            page = context.new_page()
            if local:
                path = spec["path"].format(job_id=job_id)
                url, recorded = local_url + path, path.split("?", 1)[0]
            else:
                url = recorded = spec["url"]
            page.goto(url, wait_until="domcontentloaded", timeout=90000)
            if headed:
                input(f"{tool}: pass any check in the browser window, wait for the page, then press Enter here. ")
            page.wait_for_timeout(spec.get("wait", 7000))
            dismiss_banners(page)
            if spec.get("action"):
                spec["action"](page)
            dismiss_banners(page)
            page.wait_for_timeout(1500)
            image = FIGURES / tool / spec["image"]
            save_png(page.screenshot(), image)
            frames = {}
            for part_id, selectors in spec["parts"].items():
                if part_id not in parts:
                    raise SystemExit(f"{tool}: part {part_id} is not in {tour_path.name}")
                frame = frame_of(page, selectors)
                if frame is None:
                    raise SystemExit(f"{tool}: no element found for part {part_id} on {recorded}")
                frames[part_id] = frame
                parts[part_id]["image"] = image.relative_to(ROOT).as_posix()
                parts[part_id]["frame"] = frame
            pages_done.append({"image": image.relative_to(ROOT).as_posix(), "url": recorded})
            if debug_dir:
                draw_frames(image, frames, debug_dir / tool / spec["image"])
            print(f"{tool}: {spec['image']} ({image.stat().st_size:,} bytes), parts {', '.join(frames)}")
            page.close()
        browser.close()
    missing = [part["id"] for part in tour["parts"] if not part.get("image")]
    if missing:
        raise SystemExit(f"{tool}: parts without an image: {', '.join(missing)}")
    tour["capture"] = {"date": dt.date.today().isoformat(), "browser": "Chromium (Playwright), 1280 x 800, light theme",
                       "pages": pages_done}
    if local:
        tour["capture"]["source"] = {"kind": "local_installation",
                                     "software_version": local_version(local_url, local["version_path"]),
                                     "software_licence": local["licence"]}
    tour["status"] = "ready"
    tour_path.write_text(json.dumps(tour, ensure_ascii=False, indent=2) + "\n", encoding="utf-8", newline="\n")


def main() -> None:
    parser = argparse.ArgumentParser(description=__doc__, formatter_class=argparse.RawDescriptionHelpFormatter)
    parser.add_argument("tools", nargs="*", help="Tools to capture (default: every tool without a bot check).")
    parser.add_argument("--headed", action="store_true", help="Open a visible browser, for sites with a bot check.")
    parser.add_argument("--debug-dir", type=Path, help="Also write copies of the images with the frames drawn.")
    parser.add_argument("--local-url", help="Address of a local installation, for example http://127.0.0.1:8080.")
    parser.add_argument("--job-id", help="Identifier of the example job run in the local installation.")
    args = parser.parse_args()
    tools = args.tools or [name for name, plan in PLANS.items() if not plan.get("headed") and not plan.get("local")]
    unknown = [name for name in tools if name not in PLANS]
    if unknown:
        sys.exit(f"Unknown tool(s): {', '.join(unknown)}. Known: {', '.join(PLANS)}")
    for tool in tools:
        capture(tool, PLANS[tool], args.headed, args.debug_dir, args.local_url, args.job_id)


if __name__ == "__main__":
    main()
