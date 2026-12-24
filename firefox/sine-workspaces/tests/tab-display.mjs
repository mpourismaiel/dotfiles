import assert from "node:assert/strict";
import { displayedIcon, paintIcons, paintName } from "../mod/src/tab-display.sys.mjs";

function element() {
  const values = new Map();
  return {
    hasAttribute: key => values.has(key),
    getAttribute: key => values.get(key),
    setAttribute: (key, value) => values.set(key, value),
    removeAttribute: key => values.delete(key),
    toggleAttribute: (key, on) => on ? values.set(key, "") : values.delete(key),
  };
}
function tab(spec, userContextId = 1) {
  return {
    ...element(), userContextId, label: "Page title", textLabel: element(),
    iconImage: element(), linkedBrowser: { currentURI: { spec } },
  };
}

const url = "https://example.invalid/path?secret=private";
const first = tab(url);
paintName(first, "Short");
assert.equal(first.textLabel.textContent, "Short");
assert.equal(first.label, "Page title");
first.label = "Updated title";
paintName(first, "");
assert.equal(first.textLabel.textContent, "Updated title");

const source = tab(url);
const other = tab(url, 2);
const different = tab("https://different.invalid");
const png = "data:image/png;base64,AA==";
source.setAttribute("image", png);
paintIcons([first, other, different, source], URL);
assert.equal(first.iconImage.getAttribute("src"), png);
for (const t of [other, different]) {
  const src = t.iconImage.getAttribute("src");
  assert.match(src, /^data:image\/svg/);
  assert.ok(!src.includes("private"));
}
first.setAttribute("image", "native");
first.iconImage.setAttribute("src", "native"); // inherited in Firefox
other.linkedBrowser.currentURI.spec = "about:blank";
paintIcons([first, other], URL);
assert.equal(first.iconImage.getAttribute("src"), "native");
assert.ok(!other.iconImage.hasAttribute("src"));
source.setAttribute("image", "https://example.invalid/icon.png");
const fresh = tab(url);
paintIcons([fresh, source], URL);
assert.match(fresh.iconImage.getAttribute("src"), /^data:image\/svg/);
fresh.linkedBrowser.currentURI.spec = "";
paintIcons([fresh], URL);
assert.ok(!fresh.iconImage.hasAttribute("src"));
source.setAttribute("image", png);
const blob = tab("blob:https://example.invalid/uuid");
const local = tab("file:///private.txt");
paintIcons([blob, local, source], URL);
assert.ok(!blob.iconImage.hasAttribute("src"));
assert.match(decodeURIComponent(local.iconImage.getAttribute("src")), />D<\/text>/);

// Cards accept exactly what the tab paints, minus anything that could load.
const globe = "chrome://global/skin/icons/defaultFavicon.svg";
const shown = src => {
  const t = tab(url);
  if (src) t.iconImage.setAttribute("src", src);
  return displayedIcon(t);
};
const wrap = (...urls) => "moz-remote-image://?" +
  new URLSearchParams([...urls.map(u => ["url", u]), ["width", "16"], ["contentParentId", "8"]]);
const svg = "data:image/svg+xml;base64,PHN2Zy8+";
for (const src of [png, wrap(svg), "chrome://browser/skin/tabs.svg", local.iconImage.getAttribute("src")]) {
  assert.equal(shown(src), src);
}
for (const src of ["", "https://example.invalid/icon.svg", "blob:https://example.invalid/uuid", "file:///icon.png",
  wrap(), wrap("https://example.invalid/icon.svg"), wrap(svg, "https://example.invalid/icon.svg"),
  wrap("data:text/html,x"), "moz-remote-image://host/?url=" + encodeURIComponent(svg)]) {
  assert.equal(shown(src), globe);
}
