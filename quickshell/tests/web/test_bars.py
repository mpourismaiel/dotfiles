#!/usr/bin/env python3
"""Every bar at rest, open and with a page, on one picture. Add "notch" to see them around a camera.

It fails when a button or the words at rest are cut off, or stick out of the bar."""
import sys
from PIL import ImageDraw
from kwin import *
notch = "notch" in sys.argv; only = [a for a in sys.argv[1:] if a != "notch"]
fi = FakeInput(); fi.move(300, 900); other = desk("--full"); p = Pill(args=["notch"] if notch else [])
CUT = """[...document.querySelectorAll('#dock *')].filter(e=>{if(!e.children.length&&e.textContent.trim()&&getComputedStyle(e).visibility!=='hidden'&&getComputedStyle(e).opacity>.1){
  if(e.closest('.petal'))return false;const r=document.createRange();r.selectNodeContents(e);const t=r.getBoundingClientRect(),b=document.querySelector('#dock').getBoundingClientRect();
  return t.width&&(t.left<b.left-1||t.right>b.right+1||e.scrollWidth>e.clientWidth+1&&getComputedStyle(e).overflow!=='visible')}}).map(e=>e.textContent.trim())"""
tiles = []; crop = (460, 0, 1460, 300)
def cam(im):
    if notch: ImageDraw.Draw(im).rounded_rectangle((407, -12, 593, 37), 11, fill=(0, 0, 0))
    return im
for bar in js("Object.keys(bars)"):
    if only and bar not in only: continue
    js(f"send('layout','{bar}');send('closedBar','{bar}');0"); row, cut = [], []
    for page in ("idle", "home", "tray"):
        p.show(page, 1.1); row.append(cam(shot(None, crop))); cut += js(CUT)
    check(f"{bar} shows all its words", not cut, cut or ""); tiles.append((bar, row)); p.show("idle", .6)
sheet = Image.new("RGB", (3000, 330 * len(tiles)), (20, 20, 20)); d = ImageDraw.Draw(sheet)
for i, (n, row) in enumerate(tiles):
    d.text((10, i * 330 + 6), n, fill=(255, 255, 255), font_size=18)
    for j, im in enumerate(row): sheet.paste(im, (j * 1000, i * 330 + 28))
for i in range(0, len(tiles), 5): sheet.crop((0, i * 330, 3000, min(len(tiles), i + 5) * 330)).resize((1800, min(5, len(tiles) - i) * 198)).save(OUT + f"bars-{i // 5}.png")
sheet.save(OUT + "bars.png"); p.stop(); other.terminate(); finish()
