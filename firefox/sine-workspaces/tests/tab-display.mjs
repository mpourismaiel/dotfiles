import assert from "node:assert/strict";
import { paintIcons, paintName } from "../mod/src/tab-display.sys.mjs";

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
