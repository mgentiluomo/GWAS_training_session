"""Check that the handout builder covers every step and opens every collapsed box."""
import importlib.util
import json
import shutil
import sys
import tempfile
import unittest
from pathlib import Path

ROOT = Path(__file__).resolve().parents[2]
HAS_TOOLS = shutil.which("pandoc") is not None and importlib.util.find_spec("qrcode") is not None


@unittest.skipUnless(HAS_TOOLS, "pandoc and the Python package qrcode are needed")
class HandoutTest(unittest.TestCase):
    @classmethod
    def setUpClass(cls):
        sys.path.insert(0, str(ROOT / "scripts/handout"))
        import build_handout
        cls.tmp = Path(tempfile.mkdtemp())
        cls.files = build_handout.build(cls.tmp)

    @classmethod
    def tearDownClass(cls):
        shutil.rmtree(cls.tmp)

    def test_one_file_per_module_and_a_volume(self):
        self.assertEqual(len(self.files), 11)
        self.assertTrue(any("main_path_modules_0_to_7" in f.name for f in self.files))

    def test_every_step_is_present(self):
        text = "".join(f.read_text(encoding="utf-8") for f in self.files)
        for path in (ROOT / "site_content/steps").glob("step-*.json"):
            anchor = json.loads(path.read_text(encoding="utf-8"))["anchor"]
            self.assertIn(f'id="{anchor}"', text)

    def test_nothing_stays_collapsed_and_no_em_dash(self):
        for path in self.files:
            text = path.read_text(encoding="utf-8")
            self.assertNotIn("<details", text, path.name)
            self.assertNotIn("—", text, path.name)
            self.assertNotIn("](docs/", text, path.name)


@unittest.skipUnless(importlib.util.find_spec("pikepdf") is not None, "pikepdf is needed")
class StampTest(unittest.TestCase):
    def test_stamp_adds_metadata_and_invisible_line(self):
        import pikepdf
        sys.path.insert(0, str(ROOT / "scripts/handout"))
        import stamp_handout
        with tempfile.TemporaryDirectory() as tmp:
            path = Path(tmp) / "example.pdf"
            pdf = pikepdf.new()
            pdf.add_blank_page()
            pdf.save(path)
            record = stamp_handout.stamp(path, "test-label")
            with pikepdf.open(path) as stamped:
                self.assertEqual(str(stamped.docinfo["/Author"]), "Manuel Gentiluomo")
                self.assertIn(record["id"], str(stamped.open_metadata()["dc:rights"]))
                content = b"".join(c.read_bytes() for c in [stamped.pages[0].obj.Contents]
                                   if isinstance(c, pikepdf.Stream)) if isinstance(stamped.pages[0].obj.Contents, pikepdf.Stream) \
                    else b"".join(c.read_bytes() for c in stamped.pages[0].obj.Contents)
                self.assertIn(b"3 Tr", content)
                self.assertIn(record["id"].encode(), content)


if __name__ == "__main__":
    unittest.main()
