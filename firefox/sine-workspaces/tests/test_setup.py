"""Offline tests for profile setup. Only temporary directories and in-memory ZIPs."""

import hashlib
import io
from pathlib import Path
import runpy
import tempfile
import unittest
from unittest.mock import patch
import zipfile


loader = runpy.run_path(str(Path(__file__).resolve().parents[1] / "bin/setup-sine"))


def archive(name):
    data = io.BytesIO()
    with zipfile.ZipFile(data, "w") as package:
        package.writestr(name, "fixture")
    return data.getvalue()


class SetupTests(unittest.TestCase):
    def setUp(self):
        tmp = tempfile.TemporaryDirectory()
        self.addCleanup(tmp.cleanup)
        self.profile = Path(tmp.name)
        self.chrome = self.profile / "chrome"
        self.responses = [archive("utils/chrome.manifest"), archive("JS/sine.sys.mjs")]
        releases = [(repo, tag, asset, hashlib.sha256(data).hexdigest())
                    for (repo, tag, asset, _), data in zip(loader["RELEASES"], self.responses)]
        mock = patch.dict(loader["download"].__globals__, RELEASES=releases)
        mock.start()
        self.addCleanup(mock.stop)
        request = patch("urllib.request.urlopen", side_effect=[io.BytesIO(d) for d in self.responses])
        self.fetch = request.start()
        self.addCleanup(request.stop)

    def test_setup_preserves_existing_files_and_repeated_setup_is_offline(self):
        self.chrome.mkdir()
        custom = self.chrome / "userChrome.css"
        custom.write_text("custom")
        loader["setup"](self.profile)
        loader["setup"](self.profile)
        self.assertEqual(self.fetch.call_count, 2)
        self.assertTrue((self.chrome / "utils/chrome.manifest").is_file())
        self.assertTrue((self.chrome / "JS/sine.sys.mjs").is_file())
        self.assertEqual(custom.read_text(), "custom")

    def test_rejects_bad_second_download_before_installing_first(self):
        self.fetch.side_effect = [io.BytesIO(self.responses[0]), io.BytesIO(b"wrong")]
        with self.assertRaisesRegex(SystemExit, "SHA-256"):
            loader["setup"](self.profile)
        self.assertFalse(self.chrome.exists())

    def test_refuses_partial_install(self):
        (self.chrome / "utils").mkdir(parents=True)
        with self.assertRaisesRegex(SystemExit, "overwrite"):
            loader["setup"](self.profile)
        self.fetch.assert_not_called()

    def test_checks_the_profiles_own_browser_hook(self):
        (self.profile / "compatibility.ini").write_text(
            f"[Compatibility]\nLastPlatformDir={self.profile}\n")
        with self.assertRaisesRegex(SystemExit, "startup hook"):
            loader["check_hook"](self.profile)
        (self.profile / "config.js").write_text("chrome://userscripts/content/sine.sys.mjs")
        loader["check_hook"](self.profile)


if __name__ == "__main__":
    unittest.main()
