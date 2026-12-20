"""Offline studio image tests. No access to the user's screen, board or clipboard."""
from pathlib import Path
import sys
import tempfile
import unittest
from unittest.mock import patch

from PyQt6.QtGui import QColor, QImage

sys.dont_write_bytecode = True
sys.path.insert(0, str(Path(__file__).resolve().parents[1] / "pill"))
import studiobridge as studio


def solid(color, w=160, h=100):
    img = QImage(w, h, QImage.Format.Format_ARGB32)
    img.fill(QColor(color))
    return img


class StudioTest(unittest.TestCase):
    def setUp(self):
        tmp = tempfile.TemporaryDirectory()
        self.addCleanup(tmp.cleanup)
        self.folder = Path(tmp.name)

    def request(self, **params):
        return studio.run(params, self.folder / "state", self.folder)

    def test_crop_uses_native_bounds_and_keeps_independent_pages(self):
        source = self.folder / "qs-capture-full.png"
        options = dict(op="crop", source=source, pixels=[160, 100], board=True,
                       area=[.25, .1, .5, .75], file="")
        with patch.object(studio, "copy_image") as clipboard:
            studio.save(solid("blue", 320, 200), source)
            a = self.request(**options)
            self.assertFalse(source.exists())
            studio.save(solid("red"), source)
            b = self.request(**options)
            clipboard.assert_not_called()
        self.assertNotEqual(a["path"], b["path"])
        self.assertEqual((a["width"], a["height"]), (80, 75))
        self.assertEqual(studio.load(a["path"]).pixelColor(0, 0), QColor("blue"))
        self.assertEqual(studio.load(b["path"]).pixelColor(0, 0), QColor("red"))

    def test_trace_layers_and_transparent_ink(self):
        studio.save(solid("green"), self.folder / "trace.png")
        photo = studio.save(solid("red"), self.folder / "picture.png")
        options = dict(op="preview", view=[-20, 10, 80, 50], pixels=[160, 100],
                       photo={"path": str(photo), "rect": [-20, 10, 20, 20]},
                       marks=[dict(points=[[5, 35], [30, 35]], color="blue", size=3, alpha=1)])

        def render(kind):
            return studio.load(self.request(kind=kind, **options)["path"])

        both = render("both")
        screen = render("screen")
        ink = render("ink")
        self.assertEqual(both.pixelColor(4, 4), QColor("red"))
        self.assertEqual(both.pixelColor(75, 50), QColor("blue"))
        self.assertEqual(both.pixelColor(130, 80), QColor("green"))
        self.assertEqual(screen.pixelColor(4, 4), QColor("green"))
        self.assertEqual(screen.pixelColor(75, 50), QColor("green"))
        self.assertEqual(ink.pixelColor(4, 4).alpha(), 0)
        self.assertEqual(ink.pixelColor(75, 50), QColor("blue"))

    def test_save_survives_clipboard_failure(self):
        source = studio.save(solid("black"), self.folder / "qs-capture-full.png")
        filename = self.folder / "Pictures" / "saved.png"
        with patch.object(studio, "copy_image", side_effect=OSError):
            reply = self.request(op="crop", board=False, source=source, file=str(filename),
                                 pixels=[160, 100], area=[0, 0, 1, 1])
        self.assertTrue(reply["saved"])
        self.assertFalse(reply["copied"])
        self.assertEqual(studio.load(filename).width(), 160)


if __name__ == "__main__":
    unittest.main()
