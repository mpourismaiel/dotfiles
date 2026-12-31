#!/usr/bin/env python3
"""Every theme with its own bar at rest, open and with Appearance, on pictures. Checks how long pages take and that names fit."""
import sys
from kwin import *
from PIL import ImageDraw
fi = FakeInput(); fi.move(300, 900); other = desk("--full"); p = Pill()
js("""(()=>{window.__gap=0;let t=performance.now();(function f(n){__gap=Math.max(__gap,n-t);t=n;requestAnimationFrame(f)})(t)})();0""")
time.sleep(.4); js("__gap=0"); p.show("appearance", 5); gap = js("__gap"); check("the first Appearance never stops for long", gap < 800, f"longest wait {gap:.0f} ms"); shot("appearance", (460, 0, 1460, 700))
js("__gap=0;const b=document.querySelector('.shelfList');b.scrollTop=b.scrollHeight;0"); time.sleep(4); gap = js("__gap"); check("nor does scrolling to the end", gap < 400, f"{gap:.0f} ms"); shot("appearance-end", (460, 0, 1460, 700))
js("send('open','idle');0"); names = js("Object.keys(looks)"); only = sys.argv[1:]; tiles = []
for name in names:
    if only and name not in only: continue
    js(f"send('look','{name}');0"); row = []
    for page in ("idle", "home", "clock"): p.show(page, 1.0); row.append(shot(None, (460, 0, 1460, 420)))
    tiles.append((name, row)); p.show("idle", .6)
for k in range(0, len(tiles), 6):
    part = tiles[k:k + 6]; sheet = Image.new("RGB", (3000, 440 * len(part)), (20, 20, 20)); d = ImageDraw.Draw(sheet)
    for i, (n, row) in enumerate(part):
        d.text((10, i * 440 + 2), n, fill=(255, 255, 255), font_size=16)
        for j, im in enumerate(row): sheet.paste(im, (j * 1000, i * 440 + 20))
    sheet.resize((1950, 286 * len(part))).save(OUT + f"looks-{k // 6}.png")
check("no script error", "Error" not in open(OUT + "host.err").read()); p.stop(); other.terminate(); finish()
