// ==UserScript==
// @ignorecache
// ==/UserScript==
//
// Display-only changes. Leave Firefox's own title and image attributes intact.
export function fallbackIcon(url) {
  const local = url.protocol === "file:";
  if (!local && !["https:", "http:"].includes(url.protocol)) return null;
  const host = url.hostname.replace(/^www\./, "");
  const letter = local ? "D" : host[0]?.toUpperCase().replace(/[^A-Z0-9]/, "•") || "•";
  const hue = [...url.host].reduce((n, c) => (n * 31 + c.charCodeAt(0)) % 360, 0);
  const svg = `<svg xmlns="http://www.w3.org/2000/svg" width="32" height="32">
    <rect width="32" height="32" rx="8" fill="hsl(${hue},55%,39%)"/>
    <text x="16" y="24" font-family="sans-serif" font-weight="bold" font-size="22"
      text-anchor="middle" fill="white">${letter}</text></svg>`;
  return "data:image/svg+xml," + encodeURIComponent(svg);
}

export function paintName(tab, name) {
  const label = tab.textLabel;
  if (!label || (!name && !label.hasAttribute("data-sine-name"))) return;
  label.toggleAttribute("data-sine-name", !!name);
  const text = name || tab.label;
  if (label.textContent !== text) label.textContent = text;
}

function clearFallback(tab) {
  const img = tab.iconImage;
  if (!img?.hasAttribute("data-sine-icon")) return;
  img.removeAttribute("data-sine-icon");
  // Firefox inherits src from the tab's image attribute. Never reload its icon.
  if (!tab.getAttribute("image")) img.removeAttribute("src");
}

// Only reuse local image data within one window, container and web origin.
// Never request a favicon from the network or wake a sleeping page.
export function paintIcons(tabs, URLClass) {
  const icons = new Map();
  const missing = [];
  for (const tab of tabs) {
    if (tab.closing) continue;
    const native = tab.getAttribute("image");
    if (native) {
      clearFallback(tab);
      if (!/^data:image\/png;base64,/i.test(native)) continue;
    }
    let url;
    try {
      url = new URLClass(tab.linkedBrowser.currentURI.spec);
    } catch {
      clearFallback(tab);
      continue;
    }
    const web = url.protocol === "https:" || url.protocol === "http:";
    const key = web ? tab.userContextId + "/" + url.origin : null;
    if (!native) missing.push({ tab, url, key });
    else if (web) icons.set(key, native);
  }
  for (const { tab, url, key } of missing) {
    const img = tab.iconImage;
    if (!img) continue;
    const src = icons.get(key) || fallbackIcon(url);
    if (src) {
      if (!img.hasAttribute("data-sine-icon")) img.setAttribute("data-sine-icon", "");
      if (img.getAttribute("src") !== src) img.setAttribute("src", src);
    } else clearFallback(tab);
  }
}

// What the tab shows right now, for mirrors elsewhere in the same window. Reading
// the painted image includes the local fallback above. Only sources that never
// reach the network from browser UI pass. Firefox decodes SVG favicons in a
// content process through moz-remote-image:, so accept that wrapper only around
// the inline SVG it was given, never around another address.
export function displayedIcon(tab) {
  const src = tab.iconImage?.getAttribute("src") || "";
  if (/^(data:image\/|moz-anno:favicon:|page-icon:|chrome:|resource:)/i.test(src)) return src;
  const remote = "moz-remote-image://?";
  if (src.startsWith(remote)) {
    const urls = new URLSearchParams(src.slice(remote.length)).getAll("url");
    if (urls.length === 1 && urls[0].startsWith("data:image/svg+xml;base64,")) return src;
  }
  return "chrome://global/skin/icons/defaultFavicon.svg";
}

export function watchTabs(win, store) {
  const { gBrowser } = win;
  const { tabContainer } = gBrowser;
  const names = new Set(gBrowser.tabs);
  let iconsDirty = true;
  let timer;
  function refresh() {
    timer = null;
    for (const tab of names) {
      if (tab.isOpen) paintName(tab, store.nickname(tab));
    }
    names.clear();
    if (iconsDirty) paintIcons(gBrowser.tabs, win.URL);
    iconsDirty = false;
  }
  function schedule(tab, icons) {
    if (tab) names.add(tab);
    if (icons) iconsDirty = true;
    if (!timer) timer = win.setTimeout(refresh, 50);
  }
  const onTab = event => schedule(event.target, true);
  const events = ["TabOpen", "TabClose", "SSTabRestored", "SSTabRestoring"];
  for (const event of events) tabContainer.addEventListener(event, onTab);
  // A changing page title only invalidates that tab's nickname.
  const observer = new win.MutationObserver(records => {
    for (const { target, attributeName } of records) {
      if (!target.classList.contains("tabbrowser-tab")) continue;
      if (attributeName === "label") schedule(target, false);
      else schedule(null, true);
    }
  });
  observer.observe(tabContainer, {
    subtree: true, attributeFilter: ["label", "image", "pending", "usercontextid"],
  });
  // Two pages can have identical labels and neither may have a favicon.
  const progress = {
    onLocationChange(_browser, webProgress, _request, _location, flags) {
      if (webProgress?.isTopLevel && !(flags & Ci.nsIWebProgressListener.LOCATION_CHANGE_SAME_DOCUMENT)) {
        schedule(null, true);
      }
    },
  };
  gBrowser.addTabsProgressListener(progress);
  schedule(null, true);
  return () => {
    observer.disconnect();
    win.clearTimeout(timer);
    gBrowser.removeTabsProgressListener(progress);
    for (const event of events) tabContainer.removeEventListener(event, onTab);
    for (const tab of gBrowser.tabs) {
      paintName(tab, "");
      clearFallback(tab);
    }
  };
}
