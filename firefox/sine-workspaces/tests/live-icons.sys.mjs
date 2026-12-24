// Load real favicons from the local fixture server and compare decoded pixels
// on each tab with its Live Tabs or super-pin card.
export async function runLiveIcons(win, c, strip) {
  const { WorkspaceTabMenu } = ChromeUtils.importESModule("chrome://sine-workspaces/content/src/tabmenu.sys.mjs");
  const b = win.gBrowser;
  const base = Services.env.get("SW_DUPLICATE_URL");
  const wait = ms => new Promise(resolve => win.setTimeout(resolve, ms));
  const pass = label => dump("SW PASS " + label + "\n");
  const canvas = win.document.createElementNS("http://www.w3.org/1999/xhtml", "canvas");
  canvas.width = canvas.height = 16;
  const context = canvas.getContext("2d", { willReadFrequently: true });
  const color = img => {
    if (!img?.complete || !img.naturalWidth) return "";
    context.clearRect(0, 0, 16, 16);
    context.drawImage(img, 0, 0, 16, 16);
    return context.getImageData(3, 3, 1, 1).data.join();
  };
  const orange = "232,89,12,255", green = "43,138,62,255";
  const globe = "chrome://global/skin/icons/defaultFavicon.svg";
  const row = tab => strip.media.rows.get(tab);
  const src = tab => row(tab)?.icon.getAttribute("src");
  const painted = tab => tab.iconImage.getAttribute("src");
  const mirrors = (tab, expected) => !!src(tab) && src(tab) === painted(tab) &&
    color(row(tab).icon) !== "" && color(row(tab).icon) === color(tab.iconImage) &&
    (!expected || color(row(tab).icon) === expected);
  const initial = tab => !tab.hasAttribute("image") && mirrors(tab) && src(tab).startsWith("data:image/svg+xml,");
  const until = async (condition, label) => {
    for (let i = 0; i < 200; i++) {
      if (condition()) return pass(label);
      await wait(25);
    }
    throw new Error(label);
  };
  const play = tab => {
    if (tab.soundPlaying) return;
    tab.toggleAttribute("soundplaying", true);
    b._tabAttrModified(tab, ["soundplaying"]);
  };
  const requests = async () => Number(await (await win.fetch(base + "/icons/requests")).text());
  const open = (path, userContextId = 0) =>
    b.addTrustedTab(base + path, { inBackground: true, skipAnimation: true, userContextId });

  const selected = b.selectedTab;
  const menu = new WorkspaceTabMenu(win, c);
  menu.build();
  const opened = [];
  for (const kind of ["super-pinned", "live"]) {
    const show = tab => kind === "live" ? play(tab) : c.setSuperPinned([tab], true);
    const svg = open("/icons/svg"), png = open("/icons/png");
    opened.push(svg, png);
    // The card exists before the icon. Firefox drops the audio state on load.
    await until(() => {
      show(svg);
      show(png);
      return mirrors(svg, orange) && mirrors(png, green);
    }, kind + " cards show the page's real SVG and PNG favicons when they arrive");
    if (!painted(svg).startsWith("moz-remote-image:")) throw new Error("Firefox no longer wraps SVG favicons");
    const before = await requests();
    const { node } = row(svg);
    const [svgIcon, pngIcon] = [b.getIcon(svg), b.getIcon(png)];
    b.setIcon(svg, pngIcon);
    await until(() => mirrors(svg, green), kind + " cards follow a changed favicon");
    // No icon and no donor in container 3: the tab paints its own initial.
    const plain = open("/icons/none", 3), borrower = open("/icons/none", 2), donor = open("/icons/png", 2);
    opened.push(plain, borrower, donor);
    await until(() => {
      show(plain);
      show(borrower);
      return initial(plain) && color(donor.iconImage) === green &&
        !borrower.hasAttribute("image") && mirrors(borrower, green);
    }, kind + " cards share the tab's initial, or its borrowed PNG only within the container");
    b.setIcon(donor, "");
    await until(() => initial(borrower), kind + " cards drop a borrowed icon when its source is cleared");
    b.setIcon(png, "");
    b.setIcon(svg, "");
    await until(() => initial(svg) && initial(png), kind + " cards replace a cleared favicon with the tab's fallback");
    b.setIcon(svg, svgIcon);
    await until(() => mirrors(svg, orange), kind + " cards restore the favicon");
    // Firefox repaints SVG icons for a new color scheme without an event.
    svg.setAttribute("image", painted(svg).replace(/colorScheme=\w+/, m =>
      "colorScheme=" + (m.endsWith("dark") ? "light" : "dark")));
    await until(() => mirrors(svg, orange) && row(svg).node === node,
      kind + " cards follow color scheme repaints in the same row");
    // The three pages opened above each load one icon of their own.
    if (await requests() > before + 3) throw new Error(kind + " cards requested a site icon");
    pass(kind + " cards never request an icon from the site");
    if (kind === "live") continue;
    c.setSuperPinned([svg], false);
    b.discardBrowser(svg, true);
    c.setSuperPinned([svg], true);
    await until(() => mirrors(svg, orange) && !c.isLoaded(svg), "a new card for a sleeping tab shows its SVG without waking it");
  }
  const [svg, , plain] = opened;
  menu.destroy();
  await until(() => src(plain) === globe && !painted(plain) && mirrors(svg, orange),
    "cards return to Firefox's default icon when fallbacks are removed");
  for (const tab of opened) b.removeTab(tab, { animate: false, skipSessionStore: true });
  if (strip.media.rows.size) throw new Error("Closed tabs left cards behind");
  b.selectedTab = selected;
}
