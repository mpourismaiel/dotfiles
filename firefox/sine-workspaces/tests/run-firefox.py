#!/usr/bin/env python3
"""Exercise the repository modules in headless Firefox with the Sine autoconfig hook."""

import base64
import configparser
from http.server import BaseHTTPRequestHandler, ThreadingHTTPServer
import os
from pathlib import Path
import subprocess
import sys
from threading import Thread, Timer

TESTS = Path(__file__).resolve().parent
NAME = "sine-workspaces-test"
ROOT = Path.home() / ".mozilla/firefox"
PROFILE = ROOT / NAME
# Seconds without a new check. A busy machine slows the whole run down, so a
# limit on the total time would stop runs that are still making progress.
STALL = 60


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
                 PROFILE / "sine-workspaces-snapshots", PROFILE / "sessionstore-backups"):
        if path.resolve() != path:
            sys.exit("Refusing to use a redirected test workspace path")
    config = Path("/usr/lib/firefox/config.js")
    if not config.exists() or "chrome://userscripts/content/sine.sys.mjs" not in config.read_text():
        sys.exit("This check requires Firefox with the Sine autoconfig hook")


def clear_session():
    # A failed run leaves its pinned fixtures behind. Firefox restores pins at
    # the next start, and their half-loaded error pages can fail that run too.
    for path in (PROFILE / "sessionstore.jsonlz4",
                 *(PROFILE / "sessionstore-backups").glob("*.jsonlz4*"),
                 *(PROFILE / "sessionstore-backups").glob("*.baklz4*")):
        path.unlink(missing_ok=True)


# Solid green PNG and orange SVG favicons, so a check can tell them apart.
PNG = base64.b64decode(
    "iVBORw0KGgoAAAANSUhEUgAAACAAAAAgCAIAAAD8GO2jAAAAKklEQVR42mPQ7rKjKWIYtWDUglEL"
    "Ri0YtWDUglELRi0YtWDUglELhooFANlrzC7L3KTOAAAAAElFTkSuQmCC"
)
SVG = b"""<svg xmlns="http://www.w3.org/2000/svg" viewBox="0 0 32 32">
<rect width="32" height="32" fill="#e8590c"/></svg>"""


class Fixture(BaseHTTPRequestHandler):
    """Local pages, a redirect and favicons for Firefox's real navigation events."""

    icons = {"/icons/a.svg": ("image/svg+xml", SVG), "/icons/a.png": ("image/png", PNG)}
    icon_requests = 0

    def do_GET(self):
        kind, body = "text/html", b"<title>Duplicate test</title>"
        if self.path == "/favicon.ico":
            Fixture.icon_requests += 1
            self.send_error(404)
            return
        if self.path == "/redirect":
            self.send_response(302)
            self.send_header("Location", "/article")
        else:
            self.send_response(200)
        if self.path in self.icons:
            Fixture.icon_requests += 1
            kind, body = self.icons[self.path]
        elif self.path == "/icons/requests":
            kind, body = "text/plain", str(Fixture.icon_requests).encode()
        elif self.path in ("/icons/svg", "/icons/png"):
            name = self.path.removeprefix("/icons/")
            body = f'<title>{name}</title><link rel="icon" href="/icons/a.{name}">'.encode()
        self.send_header("Content-Type", kind)
        self.end_headers()
        self.wfile.write(body)

    def log_message(self, *args):
        pass


def run_firefox(restart, base_url=""):
    command = ["/usr/bin/firefox", "-headless", "-no-remote", "-profile", str(PROFILE),
               "-purgecaches"]
    if not restart:
        command.append("about:blank")
    process = subprocess.Popen(
        command,
        env={**os.environ, "SINE_WORKSPACES_TEST": str(PROFILE), "SW_DUPLICATE_URL": base_url,
             "SINE_WORKSPACES_RESTART": "1" if restart else "0"},
        stdout=subprocess.PIPE, stderr=subprocess.STDOUT, text=True, errors="replace",
    )
    log, stalled = "", False

    def stop():
        nonlocal stalled
        stalled = True
        process.kill()

    def watch():
        timer = Timer(STALL, stop)
        timer.daemon = True
        timer.start()
        return timer

    timer = watch()
    try:
        for line in process.stdout:
            log += line
            if line.startswith("SW "):
                print(line, end="", flush=True)
                timer.cancel()
                timer = watch()
        process.wait()
    finally:
        timer.cancel()
        if process.poll() is None:
            process.kill()
            process.wait()
    if stalled:
        sys.exit(f"{log}\nFirefox reported nothing new for {STALL} seconds")
    if (process.returncode or "SW DONE" not in log or "SW FAIL" in log or
            "JavaScript error:" in log.split("SW DONE")[0]):
        sys.exit(log)


def main():
    check_profile()
    clear_session()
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
        with ThreadingHTTPServer(("127.0.0.1", 0), Fixture) as server:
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
