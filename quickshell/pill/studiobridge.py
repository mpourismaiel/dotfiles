"""Local image operations for Sidecar and Slate. One JSON request on stdin.

QImage and QPainter run without a GUI. Only an explicit Trace capture asks
Spectacle for the monitor under the pointer. Board pictures live beside the
board journal and previews stay in the private runtime directory.
"""
import json
import os
from pathlib import Path
import subprocess
import sys
import tempfile
from uuid import uuid4

from PyQt6.QtCore import QPointF, QRectF, Qt
from PyQt6.QtGui import QColor, QImage, QPainter, QPainterPath, QPen


def load(path):
    img = QImage(str(path))
    if img.isNull():
        raise ValueError("Image could not be loaded")
    img.setDevicePixelRatio(1)
    return img


def save(image, path):
    path.parent.mkdir(parents=True, exist_ok=True, mode=0o700)
    if not image.save(str(path), "PNG"):
        raise OSError("Could not write image")
    return path


def crop(img, area):
    x, y, w, h = area
    left, top = max(0, round(x * img.width())), max(0, round(y * img.height()))
    right = min(img.width(), round((x + w) * img.width()))
    bottom = min(img.height(), round((y + h) * img.height()))
    if right <= left or bottom <= top:
        raise ValueError("Draw a larger region")
    return img.copy(left, top, right - left, bottom - top)


def copy_image(path):
    with path.open("rb") as stream:
        subprocess.run(["wl-copy", "--type", "image/png"], check=True, stdin=stream,
                       stdout=subprocess.DEVNULL, stderr=subprocess.DEVNULL, timeout=8)


def paint(job, desktop=None):
    x, y, width, height = job["view"]
    pixels = job["pixels"]
    ratio = min(1, 8192 / max(pixels), (24_000_000 / (pixels[0] * pixels[1])) ** .5)
    w, h = (max(1, round(n * ratio)) for n in pixels)
    image = QImage(w, h, QImage.Format.Format_ARGB32_Premultiplied)
    image.fill(QColor(job["paper"]) if job["kind"] == "slate" else Qt.GlobalColor.transparent)
    painter = QPainter(image)
    try:
        painter.setRenderHint(QPainter.RenderHint.Antialiasing)
        painter.setRenderHint(QPainter.RenderHint.SmoothPixmapTransform)
        if desktop is not None:
            painter.drawImage(QRectF(0, 0, w, h), desktop)
        painter.scale(w / width, h / height)
        painter.translate(-x, -y)
        if job["kind"] != "screen":
            photo = job.get("photo")
            if photo and job["kind"] != "ink":
                painter.setOpacity(job.get("photoAlpha", 1))
                painter.drawImage(QRectF(*photo["rect"]), load(photo["path"]))
                painter.setOpacity(1)
            for stroke in job["marks"]:
                points = stroke["points"]
                if not points:
                    continue
                color = QColor(stroke["color"])
                color.setAlphaF(stroke.get("alpha", 1))
                pen = QPen(color, stroke["size"], Qt.PenStyle.SolidLine,
                           Qt.PenCapStyle.RoundCap, Qt.PenJoinStyle.RoundJoin)
                painter.setPen(pen)
                path = QPainterPath(QPointF(*points[0]))
                for point in points[1:]:
                    path.lineTo(*point)
                if len(points) == 1:
                    painter.drawPoint(QPointF(*points[0]))
                else:
                    painter.drawPath(path)
    finally:
        painter.end()
    return image


def run(job, state, runtime):
    op = job["op"]
    board = state / "board-images"
    if op == "import":
        image = load(job["file"])
        path = save(image, board / (uuid4().hex + ".png"))
        return {"path": str(path), "width": image.width(), "height": image.height()}
    if op == "crop":
        source = Path(job["source"])
        try:
            full = load(source)
            if job["pixels"] != [full.width(), full.height()]:
                full = full.scaled(*job["pixels"], Qt.AspectRatioMode.IgnoreAspectRatio,
                                   Qt.TransformationMode.SmoothTransformation)
            image = crop(full, job["area"])
        finally:
            if source.name == "qs-capture-full.png":
                source.unlink(missing_ok=True)
        if job["board"]:
            return {"board": True, "width": image.width(), "height": image.height(), "path": str(save(image, board / (uuid4().hex + ".png")))}
        # Keep each recent notification linked to its own image. Bound runtime disk use.
        if not job["file"]:
            previous = sorted(runtime.glob("clip-*.png"), key=lambda p: p.stat().st_mtime, reverse=True)
            for expired in previous[15:]:
                expired.unlink(missing_ok=True)
        path = save(image, Path(job["file"]) if job["file"] else runtime / ("clip-" + uuid4().hex + ".png"))
        try:
            copy_image(path)
            copied = True
        except (OSError, subprocess.SubprocessError):
            if not job["file"]:
                raise
            copied = False
        return {"path": str(path), "saved": bool(job["file"]), "copied": copied}
    if op == "grab":
        with tempfile.TemporaryDirectory(dir=runtime) as folder:
            path = Path(folder) / "screen.png"
            subprocess.run(["spectacle", "-b", "-n", "-m", "-o", str(path)],
                           check=True, stdout=subprocess.DEVNULL, timeout=15)
            image = crop(load(path), job["area"])
            save(image, runtime / "trace.png")
        op = "preview"
    if op == "preview":
        background = load(runtime / "trace.png") if job["kind"] in ("both", "screen") else None
        image = paint(job, background)
        result = save(image, runtime / "preview.png")
        return {"path": str(result), "width": image.width(), "height": image.height()}
    if op == "copy":
        copy_image(runtime / "preview.png")
        return {}
    if op in ("save", "page"):
        dest = board / (uuid4().hex + ".png") if op == "page" else Path(job["file"])
        return {"path": str(save(load(runtime / "preview.png"), dest))}
    raise ValueError("Unknown image operation")


if __name__ == "__main__":
    os.umask(0o077)
    try:
        workspace = Path(sys.argv[1])
        tmp = Path(os.getenv("XDG_RUNTIME_DIR") or workspace) / "pill-studio"
        tmp.mkdir(mode=0o700, parents=True, exist_ok=True)
        reply = run(json.loads(sys.stdin.readline()), workspace, tmp)
        print(json.dumps(dict(ok=True, **reply)))
    except (OSError, ValueError, subprocess.SubprocessError) as exc:
        print(json.dumps({"ok": False, "error": str(exc)[:160]}))
