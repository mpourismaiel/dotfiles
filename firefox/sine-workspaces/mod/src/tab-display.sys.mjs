// Display-only changes. Leave Firefox's own title, image and session data intact.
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

// Only reuse local image data within one window, container and origin.
// Never request a favicon from the network or wake a sleeping page.
export function paintIcons(tabs, URLClass) {
  const icons = new Map();
  const missing = [];
  for (const tab of tabs) {
    const img = tab.iconImage;
    if (!img || tab.closing) continue;
    const native = tab.getAttribute("image");
    if (img.hasAttribute("data-sine-icon") && native) {
      img.removeAttribute("data-sine-icon");
      img.setAttribute("src", native);
    }
    let url;
    try { url = new URLClass(tab.linkedBrowser.currentURI.spec); } catch { continue; }
    const key = tab.userContextId + "/" + url.origin;
    if (!native) missing.push({ img, url, key });
    else if (url.origin !== "null" && /^data:image\/png;base64,/i.test(native)) {
      icons.set(key, native);
    }
  }
  for (const { img, url, key } of missing) {
    const src = icons.get(key) || fallbackIcon(url);
    if (src) {
      img.setAttribute("data-sine-icon", "");
      if (img.getAttribute("src") !== src) img.setAttribute("src", src);
    } else if (img.hasAttribute("data-sine-icon")) {
      img.removeAttribute("data-sine-icon");
      img.removeAttribute("src");
    }
  }
}

export function watchTabs(win, store) {
  const { tabContainer } = win.gBrowser;
  let timer;
  function refresh() {
    timer = null;
    for (const tab of win.gBrowser.tabs) paintName(tab, store.nickname(tab));
    paintIcons(win.gBrowser.tabs, win.URL);
  }
  function schedule() {
    if (!timer) timer = win.setTimeout(refresh, 50);
  }
  const events = ["TabOpen", "TabClose", "SSTabRestored", "SSTabRestoring"];
  for (const event of events) tabContainer.addEventListener(event, schedule);
  const observer = new win.MutationObserver(schedule);
  observer.observe(tabContainer, { subtree: true, attributeFilter: ["label", "image", "pending"] });
  schedule();
  return () => {
    observer.disconnect();
    win.clearTimeout(timer);
    for (const event of events) tabContainer.removeEventListener(event, schedule);
  };
}
