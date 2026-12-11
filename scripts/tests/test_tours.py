"""Checks the guided browser tours in tours/*.json against docs/site_content_schema.md.

A tour describes real screenshots of an official tool page, captured by scripts/author/capture_tours.py.
Run: python -B scripts/tests/test_tours.py
"""
import json
import re
from pathlib import Path
import struct
import sys
import unittest

ROOT = Path(__file__).resolve().parents[2]
sys.path.insert(0, str(ROOT / "scripts"))
from course_exports import export_additional_steps, step_tours  # noqa: E402
TOURS = sorted((ROOT / "tours").glob("*.json"))
GLOSSARY = (ROOT / "docs" / "glossary.md").read_text(encoding="utf-8")
GLOSSARY_ANCHORS = set(re.findall(r"\{#([a-z0-9-]+)\}", GLOSSARY))

TOP_KEYS = {
    "schema_version", "tool", "name", "url", "steps", "question", "genome_build", "access", "licence",
    "terms_url", "citation", "example", "r_table", "status", "capture", "parts",
}
PART_KEYS = {"id", "title", "text", "r_columns", "image", "alt_text", "frame", "short"}
STATUSES = {"ready", "awaiting_capture", "card_only"}
STEPS = {"P.4", "P.5", "P.6", "P.7"}
# The only variants a tour may show: public, well-known examples, never the course variants.
ALLOWED_RSIDS = {"rs429358", "rs7903146"}
LINK = re.compile(r"\[[^\]]+\]\(([^)]+)\)")
VIEWPORT = (1280, 800)


def png_size(path: Path) -> tuple[int, int]:
    with path.open("rb") as handle:
        header = handle.read(24)
    if header[:8] != b"\x89PNG\r\n\x1a\n":
        raise AssertionError(f"{path} is not a PNG file")
    return struct.unpack(">II", header[16:24])


def texts(tour: dict) -> list[str]:
    out = [tour["name"], tour["question"], tour["genome_build"], tour["access"], tour["licence"], tour["example"]]
    for part in tour["parts"]:
        out += [part["title"], part["text"], part["alt_text"]]
    return out


class TourSchemaTests(unittest.TestCase):
    def test_there_are_tours(self):
        self.assertGreaterEqual(len(TOURS), 1)

    def test_top_level_fields(self):
        for path in TOURS:
            tour = json.loads(path.read_text(encoding="utf-8"))
            with self.subTest(tour=path.name):
                self.assertEqual(set(tour), TOP_KEYS)
                self.assertEqual(tour["schema_version"], "1.0")
                self.assertEqual(tour["tool"], path.stem)
                self.assertRegex(tour["tool"], r"^[a-z][a-z0-9_]*$")
                self.assertIn(tour["status"], STATUSES)
                self.assertTrue(set(tour["steps"]) <= STEPS, tour["steps"])
                for key in ("url", "terms_url"):
                    self.assertTrue(tour[key].startswith("https://"), tour[key])
                self.assertEqual(set(tour["citation"]), {"text", "url"})
                self.assertTrue(tour["citation"]["url"].startswith("https://"))
                self.assertTrue(tour["r_table"] is None or re.fullmatch(r"sP-\d_[a-z0-9_]+\.tsv", tour["r_table"]))
                self.assertGreaterEqual(len(tour["parts"]), 1)
                ids = [part["id"] for part in tour["parts"]]
                self.assertEqual(len(ids), len(set(ids)), "part ids must be unique")

    def test_parts(self):
        for path in TOURS:
            tour = json.loads(path.read_text(encoding="utf-8"))
            ready = tour["status"] == "ready"
            for part in tour["parts"]:
                with self.subTest(tour=path.name, part=part["id"]):
                    self.assertEqual(set(part), PART_KEYS)
                    self.assertRegex(part["id"], r"^[a-z][a-z0-9_]*$")
                    self.assertIsInstance(part["short"], bool)
                    self.assertIsInstance(part["r_columns"], list)
                    if tour["r_table"] is None:
                        self.assertEqual(part["r_columns"], [], "no R table, so no R columns")
                    self.assertTrue(part["alt_text"].strip())
                    if tour["status"] == "card_only":
                        # A card without screenshots: the parts are text only, and none is short.
                        self.assertIsNone(part["image"])
                        self.assertFalse(part["short"])
                    if ready:
                        self.assertIsNotNone(part["image"])
                        self.assertIsNotNone(part["frame"])
                    if part["image"] is None:
                        self.assertIsNone(part["frame"])
                        continue
                    self.assertTrue(part["image"].startswith(f"Figures/tours/{tour['tool']}/"), part["image"])
                    image = ROOT / part["image"]
                    self.assertTrue(image.is_file(), part["image"])
                    self.assertEqual(png_size(image), VIEWPORT)
                    frame = part["frame"]
                    self.assertEqual(set(frame), {"x", "y", "w", "h"})
                    self.assertTrue(all(0 <= frame[k] <= 100 for k in frame), frame)
                    self.assertGreater(frame["w"], 0)
                    self.assertGreater(frame["h"], 0)
                    self.assertLessEqual(frame["x"] + frame["w"], 100.05)
                    self.assertLessEqual(frame["y"] + frame["h"], 100.05)

    def test_tours_used_in_steps_have_short_parts(self):
        for path in TOURS:
            tour = json.loads(path.read_text(encoding="utf-8"))
            if tour["steps"] and tour["status"] != "card_only":
                with self.subTest(tour=path.name):
                    short = [part for part in tour["parts"] if part["short"]]
                    self.assertTrue(1 <= len(short) <= 4, len(short))

    def test_capture_record(self):
        for path in TOURS:
            tour = json.loads(path.read_text(encoding="utf-8"))
            with self.subTest(tour=path.name):
                if tour["status"] in ("awaiting_capture", "card_only"):
                    self.assertIsNone(tour["capture"])
                    continue
                capture = tour["capture"]
                self.assertIn(set(capture), ({"date", "browser", "pages"}, {"date", "browser", "pages", "source"}))
                self.assertRegex(capture["date"], r"^\d{4}-\d{2}-\d{2}$")
                local = "source" in capture
                if local:
                    # Screenshots of a local installation: the version and licence of the software, no host.
                    source = capture["source"]
                    self.assertEqual(set(source), {"kind", "software_version", "software_licence"})
                    self.assertEqual(source["kind"], "local_installation")
                    self.assertRegex(source["software_version"], r"^\d+(\.\d+)+$")
                    self.assertTrue(source["software_licence"].strip())
                pages = {page["image"] for page in capture["pages"]}
                for page in capture["pages"]:
                    if local:
                        # Only the path of the local page: never a host, a query string or a folder of the computer.
                        self.assertRegex(page["url"], r"^/[A-Za-z0-9_./-]*$")
                    else:
                        self.assertTrue(page["url"].startswith("https://"), page["url"])
                used = {part["image"] for part in tour["parts"]}
                self.assertEqual(pages, used, "every image needs its page URL, and no extra pages")

    def test_images_on_disk_belong_to_a_tour(self):
        used = set()
        for path in TOURS:
            tour = json.loads(path.read_text(encoding="utf-8"))
            used |= {part["image"] for part in tour["parts"] if part["image"]}
        on_disk = {p.relative_to(ROOT).as_posix() for p in (ROOT / "Figures" / "tours").rglob("*") if p.is_file()}
        self.assertEqual(on_disk - used, set(), "orphan screenshots")

    def test_text_rules(self):
        for path in TOURS:
            tour = json.loads(path.read_text(encoding="utf-8"))
            for text in texts(tour):
                with self.subTest(tour=path.name, text=text[:40]):
                    self.assertNotIn("—", text, "no em dash")
                    for rsid in re.findall(r"\brs\d+\b", text):
                        self.assertIn(rsid, ALLOWED_RSIDS)
                    for target in LINK.findall(text):
                        if target.startswith("../docs/glossary.md#"):
                            self.assertIn(target.split("#", 1)[1], GLOSSARY_ANCHORS)
                        else:
                            self.assertTrue(target.startswith("https://"), target)
                    self.assertNotIn("haplotype-reference-consortium.org", text)


class TourMarkerTests(unittest.TestCase):
    def test_steps_and_tours_agree(self):
        tours = {path.stem: json.loads(path.read_text(encoding="utf-8")) for path in TOURS}
        exported = {}
        for record in export_additional_steps(ROOT):
            for tour in record.get("tours", []):
                exported.setdefault(tour["tool"], []).append(record["id"])
        for tool, tour in tours.items():
            with self.subTest(tool=tool):
                if tour["status"] == "card_only":
                    # A card lists the steps that explain the tool; no step shows it as a tour.
                    self.assertEqual(exported.get(tool, []), [])
                    continue
                self.assertEqual(sorted(exported.get(tool, [])), sorted(tour["steps"]))

    def test_bad_markers_stop_the_export(self):
        block = "Text.\n\n<!-- tour: vep short -->"
        self.assertEqual(step_tours({"browser_tour": block}, block, "P.4", ROOT), [{"tool": "vep", "mode": "short"}])
        cases = [
            ({"browser_tour": "Text."}, "Text.", "P.4"),
            ({"browser_tour": "<!-- tour: nothing short -->"}, "<!-- tour: nothing short -->", "P.4"),
            ({"browser_tour": block}, block, "P.5"),
            ({"files_created": block}, block, "P.4"),
            ({"browser_tour": block + "\n" + block}, block + "\n" + block, "P.4"),
        ]
        for blocks, body, step in cases:
            with self.subTest(blocks=blocks, step=step), self.assertRaises(ValueError):
                step_tours(blocks, body, step, ROOT)


if __name__ == "__main__":
    unittest.main()
