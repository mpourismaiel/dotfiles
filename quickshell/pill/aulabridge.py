#!/usr/bin/env python3
"""aulabridge.py — the pill's seam to the AULA F75 Max driver (`aulactl`, from
github.com/DonAsako/AulaF75Driver). Settings → Keyboard drives everything
through here; KeyboardState.qml runs it and reads one JSON object per line.

  status                       → {found, bin, connection, path, access, battery, ffmpeg}
  apply KIND JSON              → {ok, error}      KIND: lighting keys remap macros settings clock
  resync JSON                  → {ok, error, done:[KIND…]}  every applied section + the clock
  read-keys                    → {ok, colors:{name: "#rrggbb"}}
  probe PATH                   → {ok, kind, frames, fps, width, height}
  screen PATH SLOT MAXF FPS    → JSON lines {phase, sent, total} … then {ok, error}
  rainbow                      → execs `aulactl rainbow` (the caller kills it to stop)

The keyboard cannot report its keymaps, macros or settings, so the pill keeps
what the user configured (settings.aula) and every write sends a whole section.
`AULA_DRY=1` leaves `--send` off: aulactl then only prints the reports it would
send, so the harness and tests never touch a real keyboard.
"""

import json
import os
import re
import shutil
import subprocess
import sys
import tempfile

USB_ID = "0c45:800a"  # wired
DONGLE_ID = "05ac:024f"  # 2.4 GHz receiver
DRY = os.environ.get("AULA_DRY") == "1"

EFFECTS = [
    "Static",
    "SingleOn",
    "SingleOff",
    "Glittering",
    "Falling",
    "Colourful",
    "Breath",
    "Spectrum",
    "Outward",
    "Scrolling",
    "Rolling",
    "Rotating",
    "Explode",
    "Launch",
    "Ripples",
    "Flowing",
    "Pulsating",
    "Tilt",
    "Shuttle",
]
SLEEPS = ("never", "1m", "5m", "30m")
HEX = re.compile(r"^#?[0-9a-fA-F]{6}$")


def _find_aulactl():
    """The pill autostarts with a stock PATH (no ~/.local/bin), so probe."""
    env = os.environ.get("AULACTL_BIN")
    if env:
        return os.path.expanduser(env)
    found = shutil.which("aulactl")
    if found:
        return found
    home = os.path.expanduser("~")
    for cand in (
        os.path.join(home, ".local", "bin", "aulactl"),
        os.path.join(home, ".cargo", "bin", "aulactl"),
        os.path.join(home, "src", "AulaF75Driver", "target", "release", "aulactl"),
        "/usr/local/bin/aulactl",
        "/usr/bin/aulactl",
    ):
        if os.access(cand, os.X_OK):
            return cand
    return None


AULACTL = _find_aulactl()


def out(obj):
    sys.stdout.write(json.dumps(obj) + "\n")
    sys.stdout.flush()


def _hex(value, fallback="ffffff"):
    value = str(value or "")
    return value.lstrip("#").lower() if HEX.match(value) else fallback


def _level(value, default, lo=0, hi=5):
    try:
        return max(lo, min(hi, int(value)))
    except (TypeError, ValueError):
        return default


# ---- argument builders (pure: unit-tested, and checked against aulactl's
# print mode) -----------------------------------------------------------------


def args_lighting(d):
    effect = d.get("effect") or "Static"
    if effect != "off" and effect not in EFFECTS:
        raise ValueError("unknown effect %r" % effect)
    a = [
        "lighting",
        effect,
        "--color",
        _hex(d.get("color")),
        "--brightness",
        str(_level(d.get("brightness"), 5)),
        "--speed",
        str(_level(d.get("speed"), 3)),
    ]
    if d.get("colorful"):
        a.append("--colorful")
    return a


def args_keys(d):
    a = ["keys", "--brightness", str(_level(d.get("brightness"), 5))]
    if d.get("all"):
        a += ["--all", _hex(d["all"])]
    for name, color in sorted((d.get("colors") or {}).items()):
        if HEX.match(str(color)):
            a += ["--key", "%s=%s" % (name, _hex(color))]
    return a


def args_remap(d):
    a = ["remap"]
    if d.get("layer") == "fn":
        a.append("--fn")
    for name, action in sorted((d.get("keys") or {}).items()):
        action = str(action).strip()
        if action:
            a.append("%s=%s" % (name, action))
    return a


def args_macros(d):
    return ["macros"] + [
        str(m).strip() for m in (d.get("macros") or []) if str(m).strip()
    ]


def args_settings(d):
    a = ["settings"]
    for key, flag in (
        ("disableAltTab", "--disable-alt-tab"),
        ("disableAltF4", "--disable-alt-f4"),
        ("disableWin", "--disable-win"),
        ("fnToggle", "--fn-toggle"),
    ):
        if d.get(key):
            a.append(flag)
    sleep = d.get("sleep") if d.get("sleep") in SLEEPS else "never"
    a += ["--sleep", sleep, "--debounce", str(_level(d.get("debounce"), 2, 1, 5))]
    return a


def args_clock(d):
    return ["clock", "--slot", str(_level(d.get("slot"), 1, 1, 255))]


BUILDERS = {
    "lighting": args_lighting,
    "keys": args_keys,
    "remap": args_remap,
    "macros": args_macros,
    "settings": args_settings,
    "clock": args_clock,
}
# resync order: firmware first, then macros before the keymaps that play them
RESYNC_ORDER = ("settings", "macros", "base", "fn", "light")


def _error_text(stderr, stdout=""):
    text = (stderr or stdout or "").strip()
    for line in text.splitlines():
        line = line.strip()
        if line.lower().startswith("error"):
            return re.sub(r"^error:\s*", "", line, flags=re.I)
    return text.splitlines()[-1] if text else "aulactl failed"


def run_aulactl(args, timeout=60):
    """(ok, error, stdout) of one aulactl write."""
    if not AULACTL:
        return False, "aulactl not found — install the AulaF75Driver CLI", ""
    cmd = [AULACTL] + args + ([] if DRY else ["--send"])
    try:
        r = subprocess.run(cmd, capture_output=True, text=True, timeout=timeout)
    except subprocess.TimeoutExpired:
        return False, "the keyboard did not answer in %ds" % timeout, ""
    except OSError as e:
        return False, str(e), ""
    if r.returncode != 0:
        return False, _error_text(r.stderr, r.stdout), r.stdout
    return True, "", r.stdout


# ---- commands ------------------------------------------------------------------


def cmd_status():
    res = {
        "found": bool(AULACTL),
        "bin": AULACTL or "",
        "connection": "",
        "path": "",
        "access": False,
        "battery": -1,
        "ffmpeg": bool(shutil.which("ffmpeg")),
        "dry": DRY,
    }
    if not AULACTL:
        return out(res)
    try:
        r = subprocess.run(
            [AULACTL, "list"], capture_output=True, text=True, timeout=10
        )
        listing = r.stdout
    except (OSError, subprocess.TimeoutExpired):
        listing = ""
    for line in listing.splitlines():
        parts = line.split()
        if len(parts) < 2:
            continue
        if parts[1] in (USB_ID, DONGLE_ID):
            res["connection"] = "usb" if parts[1] == USB_ID else "dongle"
            if not res["path"]:
                res["path"] = parts[0]
            # the udev rule grants the user rw on every hidraw node of the board
            if os.access(parts[0], os.R_OK | os.W_OK):
                res["access"] = True
    if res["connection"] == "dongle" and res["access"] and not DRY:
        try:
            r = subprocess.run(
                [AULACTL, "battery"], capture_output=True, text=True, timeout=10
            )
            m = re.search(r"(\d+)\s*%", r.stdout)
            if m:
                res["battery"] = int(m.group(1))
        except (OSError, subprocess.TimeoutExpired):
            pass
    out(res)


def section_args(kind, data):
    if kind in ("base", "fn"):
        return args_remap({"layer": kind, "keys": data})
    if kind == "light":
        return args_lighting(data) if data.get("kind") == "effect" else args_keys(data)
    return BUILDERS[kind](data)


def cmd_apply(kind, payload):
    if kind not in BUILDERS:
        return out({"ok": False, "error": "unknown section %r" % kind})
    try:
        args = BUILDERS[kind](json.loads(payload or "{}"))
    except (ValueError, TypeError, AttributeError) as e:
        return out({"ok": False, "error": str(e)})
    ok, err, stdout = run_aulactl(args)
    out(
        {
            "ok": ok,
            "error": err,
            "kind": kind,
            "args": args,
            "dry": DRY,
            "report": stdout.strip()[:2000] if DRY else "",
        }
    )


def cmd_resync(payload):
    """Send again everything the keyboard last accepted, then set the clock."""
    try:
        snap = json.loads(payload or "{}")
    except ValueError as e:
        return out({"ok": False, "error": str(e)})
    done = []
    for kind in RESYNC_ORDER:
        data = snap.get(kind)
        if data is None:
            continue
        ok, err, _ = run_aulactl(section_args(kind, data))
        if not ok:
            return out({"ok": False, "error": "%s: %s" % (kind, err), "done": done})
        done.append(kind)
    ok, err, _ = run_aulactl(args_clock({"slot": snap.get("clockSlot", 1)}))
    if ok:
        done.append("clock")
    out({"ok": ok, "error": err, "done": done})


def cmd_read_keys():
    if not AULACTL:
        return out({"ok": False, "error": "aulactl not found"})
    try:
        r = subprocess.run(
            [AULACTL, "read-keys"], capture_output=True, text=True, timeout=15
        )
    except (OSError, subprocess.TimeoutExpired) as e:
        return out({"ok": False, "error": str(e)})
    if r.returncode != 0:
        return out({"ok": False, "error": _error_text(r.stderr, r.stdout)})
    colors = {}
    for line in r.stdout.splitlines():
        parts = line.split()
        if len(parts) == 2 and HEX.match(parts[1]):
            colors[parts[0]] = "#" + parts[1].lower()
    out({"ok": True, "colors": colors})


def _ffprobe(path):
    """(frames, fps, width, height) — frames counted by decoding, so GIFs are exact."""
    try:
        r = subprocess.run(
            [
                "ffprobe",
                "-v",
                "error",
                "-select_streams",
                "v:0",
                "-count_frames",
                "-show_entries",
                "stream=nb_read_frames,r_frame_rate,avg_frame_rate,width,height",
                "-of",
                "json",
                path,
            ],
            capture_output=True,
            text=True,
            timeout=60,
        )
        s = json.loads(r.stdout or "{}").get("streams", [{}])[0]
    except (OSError, subprocess.TimeoutExpired, ValueError, IndexError):
        return 0, 0.0, 0, 0
    fps = 0.0
    for key in ("avg_frame_rate", "r_frame_rate"):
        num, _, den = str(s.get(key, "0/0")).partition("/")
        try:
            if float(den or 1) > 0 and float(num) > 0:
                fps = float(num) / float(den or 1)
                break
        except ValueError:
            pass
    try:
        frames = int(s.get("nb_read_frames") or 0)
    except ValueError:
        frames = 0
    return frames, fps, int(s.get("width") or 0), int(s.get("height") or 0)


def media_kind(path):
    ext = os.path.splitext(path)[1].lower()
    if ext == ".gif":
        return "gif"
    if ext in (
        ".png",
        ".jpg",
        ".jpeg",
        ".webp",
        ".bmp",
        ".tif",
        ".tiff",
        ".avif",
        ".heic",
    ):
        return "image"
    return "video"


def cmd_probe(path):
    path = os.path.expanduser(path)
    if not os.path.isfile(path):
        return out({"ok": False, "error": "no such file"})
    frames, fps, w, h = _ffprobe(path) if shutil.which("ffprobe") else (0, 0.0, 0, 0)
    kind = media_kind(path)
    if kind == "image":
        frames = 1
    out(
        {
            "ok": True,
            "kind": kind,
            "frames": frames,
            "fps": round(fps, 2),
            "width": w,
            "height": h,
            "size": os.path.getsize(path),
        }
    )


def plan_filter(kind, frames, src_fps, max_frames, fps):
    """The ffmpeg -vf chain + output frame cap for a 128×128 screen GIF.
    Stills → one frame. GIFs keep their timing unless they're over the cap, in
    which case they're resampled to fit. Video always samples at `fps`."""
    max_frames = max(1, min(255, int(max_frames)))
    rate = None
    if kind == "video":
        rate = max(1.0, float(fps))
    elif kind == "gif" and frames > max_frames and src_fps > 0:
        rate = max(0.5, src_fps * max_frames / float(frames))
    chain = []
    if rate:
        chain.append("fps=%g" % round(rate, 3))
    chain += [
        "crop='min(iw,ih)':'min(iw,ih)'",
        "scale=128:128:flags=lanczos",
        "split[a][b];[a]palettegen=max_colors=256:stats_mode=diff[p];"
        "[b][p]paletteuse=dither=bayer:bayer_scale=3",
    ]
    return ",".join(chain), (1 if kind == "image" else max_frames)


def convert(path, max_frames, fps):
    """Path to a ready 128×128 GIF in a temp dir (caller removes it)."""
    kind = media_kind(path)
    frames, src_fps, _, _ = _ffprobe(path)
    vf, cap = plan_filter(kind, frames, src_fps, max_frames, fps)
    tmp = tempfile.mkdtemp(prefix="pill-aula-")
    dest = os.path.join(tmp, "screen.gif")
    cmd = [
        "ffmpeg",
        "-nostdin",
        "-v",
        "error",
        "-y",
        "-i",
        path,
        "-vf",
        vf,
        "-frames:v",
        str(cap),
        "-loop",
        "0",
        dest,
    ]
    r = subprocess.run(cmd, capture_output=True, text=True, timeout=300, stdin=subprocess.DEVNULL)
    if r.returncode != 0 or not os.path.isfile(dest):
        shutil.rmtree(tmp, ignore_errors=True)
        raise RuntimeError(_error_text(r.stderr) or "ffmpeg failed")
    return dest, tmp


PROGRESS = re.compile(r"(\d+)/(\d+) packets")


def cmd_screen(path, slot, max_frames, fps):
    path = os.path.expanduser(path)
    if not AULACTL:
        return out({"ok": False, "error": "aulactl not found"})
    if not os.path.isfile(path):
        return out({"ok": False, "error": "no such file: %s" % path})
    tmp = None
    src = path
    if shutil.which("ffmpeg"):
        out({"phase": "convert"})
        try:
            src, tmp = convert(path, max_frames, fps)
        except (RuntimeError, OSError, subprocess.TimeoutExpired) as e:
            return out({"ok": False, "error": "convert: %s" % e})
    elif media_kind(path) != "gif":
        return out({"ok": False, "error": "only GIFs can be sent without ffmpeg"})
    try:
        frames = _ffprobe(src)[0] if shutil.which("ffprobe") else 0
        out({"phase": "send", "sent": 0, "total": 0, "frames": frames})
        cmd = [AULACTL, "screen", src, "--slot", str(_level(slot, 1, 1, 255))]
        if not DRY:
            cmd.append("--send")
        p = subprocess.Popen(cmd, stdout=subprocess.PIPE, stderr=subprocess.PIPE)
        # progress is "\r12/96 packets" on stderr with no newline: read raw bytes
        buf, err_tail = b"", b""
        while True:
            chunk = (
                p.stderr.read1(256) if hasattr(p.stderr, "read1") else p.stderr.read(64)
            )
            if not chunk:
                break
            buf += chunk
            err_tail = (err_tail + chunk)[-2000:]
            *parts, buf = re.split(rb"[\r\n]", buf)
            for part in parts:
                m = PROGRESS.search(part.decode("utf-8", "replace"))
                if m:
                    out(
                        {
                            "phase": "send",
                            "sent": int(m.group(1)),
                            "total": int(m.group(2)),
                        }
                    )
        p.stdout.read()
        rc = p.wait()
        if rc != 0:
            return out(
                {"ok": False, "error": _error_text(err_tail.decode("utf-8", "replace"))}
            )
        out({"ok": True, "error": "", "frames": frames, "dry": DRY})
    finally:
        if tmp:
            shutil.rmtree(tmp, ignore_errors=True)


def main(argv):
    if not argv:
        return out({"ok": False, "error": "usage: aulabridge.py COMMAND …"})
    cmd, rest = argv[0], argv[1:]
    if cmd == "status":
        return cmd_status()
    if cmd == "apply" and rest:
        return cmd_apply(rest[0], rest[1] if len(rest) > 1 else "{}")
    if cmd == "resync":
        return cmd_resync(rest[0] if rest else "{}")
    if cmd == "read-keys":
        return cmd_read_keys()
    if cmd == "probe" and rest:
        return cmd_probe(rest[0])
    if cmd == "screen" and rest:
        r = rest + ["1", "60", "10"][len(rest) - 1 :]
        return cmd_screen(r[0], r[1], r[2], r[3])
    if cmd == "rainbow":
        if not AULACTL:
            return out({"ok": False, "error": "aulactl not found"})
        os.execv(AULACTL, [AULACTL, "rainbow"])
    out({"ok": False, "error": "unknown command %r" % cmd})


if __name__ == "__main__":
    main(sys.argv[1:])
