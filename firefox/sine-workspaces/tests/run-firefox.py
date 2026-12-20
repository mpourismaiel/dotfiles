#!/usr/bin/env python3
"""Exercise the repository modules in headless Firefox with the Sine autoconfig hook."""

import configparser
from http.server import BaseHTTPRequestHandler, ThreadingHTTPServer
import os
from pathlib import Path
import subprocess
import sys
from threading import Thread

TESTS = Path(__file__).resolve().parent
NAME = "sine-workspaces-test"
ROOT = Path.home() / ".mozilla/firefox"
PROFILE = ROOT / NAME


def check_profile():
    # Never infer the profile from a running Firefox or accept an arbitrary path.
    registry = configparser.RawConfigParser()
    registry.read(ROOT / "profiles.ini")
    matches = [registry[s] for s in registry.sections() if registry[s].get("Name") == NAME]
    if (len(matches) != 1 or matches[0].get("Path") != NAME or
            matches[0].get("IsRelative") != "1" or not PROFILE.is_dir() or
            PROFILE.resolve() != PROFILE):
        sys.exit(f"Expected a dedicated {NAME} profile at {PROFILE}")
    if matches[0].get("Default") == "1" or any(
        NAME in registry[s].get("Default", "") for s in registry.sections()
    ):
        sys.exit("Refusing to use a default profile")
    lock = PROFILE / "lock"
    if lock.is_symlink():
        # Firefox can leave a stale lock symlink on exit. Firefox itself
        # also enforces its native lock when opening the profile.
        pid = os.readlink(lock).split("+")[-1]
        if not pid.isdecimal() or Path("/proc", pid).exists():
            sys.exit("Close the test instance before running this check")
    chrome = PROFILE / "chrome"
    if chrome.is_symlink() or os.path.lexists(chrome / "utils"):
        sys.exit("Test profile already has a chrome loader or a redirected chrome directory")
    config_dir = chrome / "sine-mods/sine-workspaces/config"
    for path in (config_dir / "workspaces.json", config_dir / "workspaces.json.tmp",
                 PROFILE / "sine-workspaces-snapshots"):
        if path.resolve() != path:
            sys.exit("Refusing to use a redirected test workspace path")
    config = Path("/usr/lib/firefox/config.js")
    if not config.exists() or "chrome://userscripts/content/sine.sys.mjs" not in config.read_text():
        sys.exit("This check requires Firefox with the Sine autoconfig hook")


class DuplicateFixture(BaseHTTPRequestHandler):
    """Local page and a redirect to it for Firefox's real navigation events."""

    def do_GET(self):
        if self.path == "/redirect":
            self.send_response(302)
            self.send_header("Location", "/article")
        else:
            self.send_response(200)
            self.send_header("Content-Type", "text/html")
        self.end_headers()
        self.wfile.write(b"<title>Duplicate test</title>")

    def log_message(self, *args):
        pass


def run_firefox(restart, base_url=""):
    command = ["/usr/bin/firefox", "-headless", "-no-remote", "-profile", str(PROFILE),
               "-purgecaches"]
    if not restart:
        command.append("about:blank")
    result = subprocess.run(
        command,
        env={**os.environ, "SINE_WORKSPACES_TEST": str(PROFILE), "SW_DUPLICATE_URL": base_url,
             "SINE_WORKSPACES_RESTART": "1" if restart else "0"},
        stdout=subprocess.PIPE, stderr=subprocess.STDOUT, text=True, timeout=60,
    )
    log = result.stdout
    print("\n".join(line for line in log.splitlines() if line.startswith("SW ")))
    if (result.returncode or "SW DONE" not in log or "SW FAIL" in log or
            "JavaScript error:" in log.split("SW DONE")[0]):
        sys.exit(log)


def main():
    check_profile()
    # Map the test entry point and the real source directly. No Sine payload,
    # user settings or personal tabs need to be copied into the test profile.
    utils = PROFILE / "chrome/utils"
    utils.mkdir(parents=True)
    manifest = utils / "chrome.manifest"
    payload = utils / "sine-workspaces"
    try:
        # Mirror Sine's chrome://sine/content/sine-workspaces/ path for Manage.
        payload.symlink_to(TESTS.parent / "mod", target_is_directory=True)
        manifest.write_text(
            f"content userscripts {TESTS.as_uri()}/\n"
            f"content sine-workspaces {(TESTS.parent / 'mod').as_uri()}/\n"
            f"content sine {utils.as_uri()}/\n"
        )
        with ThreadingHTTPServer(("127.0.0.1", 0), DuplicateFixture) as server:
            Thread(target=server.serve_forever, daemon=True).start()
            try:
                run_firefox(restart=False, base_url=f"http://127.0.0.1:{server.server_port}")
            finally:
                server.shutdown()
        run_firefox(restart=True)
    finally:
        manifest.unlink(missing_ok=True)
        payload.unlink(missing_ok=True)
        utils.rmdir()


if __name__ == "__main__":
    main()
