// Native Firefox checks for layout, container markers, reading mode, filters and split panes.
export async function runAppearance(win, c, strip) {
  const b = win.gBrowser;
  const doc = win.document;
  const host = b.tabContainer;
  const root = doc.documentElement;
  const check = (value, label) => {
    if (!value) throw new Error(label);
    dump("SW PASS " + label + "\n");
  };
  const wait = ms => new Promise(resolve => win.setTimeout(resolve, ms));
  const rect = node => node.getBoundingClientRect();
  const ui = selector => host.querySelector(selector);
  const theme = name => doc.querySelector('#sine-ws-appearance [value="' + name + '"]').doCommand();
  const corners = doc.querySelector('#sine-ws-appearance > [type="checkbox"]');
  const css = (element, pseudo) => win.getComputedStyle(element, pseudo);
  const { Appearance } = ChromeUtils.importESModule("chrome://sine-workspaces/content/src/store.sys.mjs");
  const surface = tab => tab.linkedBrowser.closest(".browserContainer");
  const isRounded = el => css(el).borderRadius === "16px" && css(el).overflow === "clip";
  const expanded = host.hasAttribute("expanded");
  const [parent, child] = c.openTabs(["Parent", "Child"].map(title => ({
    url: Services.env.get("SW_DUPLICATE_URL") + "/appearance/" + title, title,
  })), { wsId: c.activeId });
  c.tree.attach(child, parent);
  c.tree.toggle(parent);
  const selected = b.selectedTab;
  const before = [...b.tabs];
  const unchanged = () => selected.selected && c.tree.folded(parent) && child.hidden &&
    !c.isLoaded(parent) && !c.isLoaded(child) && b.tabs.length === before.length &&
    before.every((t, i) => t === b.tabs[i]);
  host.setAttribute("expanded", "true");
  theme("copper");
  check(rect(strip.strip).width > 0 && rect(ui(".sw-heading")).bottom <= rect(strip.strip).top &&
    rect(strip.strip).bottom <= rect(ui(".sw-searchbar")).top && unchanged(),
    "Copper places the strip above search without touching order, lazy tabs or folds");
  ui(".sw-search").click();
  check(c.tools.panel?.open, "sidebar search opens the existing global finder");
  c.tools.panel.close();

  theme("graphite");
  const rail = rect(strip.strip);
  const search = rect(ui(".sw-searchbar"));
  check(rail.height > rail.width && (rail.right <= search.left || rail.left >= search.right) &&
    rect(ui(".sw-filters")).height > 0 && unchanged(),
    "Graphite places a workspace rail beside the tab filters");
  theme("ocean");
  const ocean = css(host).backgroundColor;
  const count = () => c.orderedTabs(c.activeId).filter(t => !c.isLoaded(t)).length;
  ui('[data-view="sleeping"]').click();
  const results = ui(".sw-view");
  check(rect(results).height && results.children.length === count() &&
    [...results.children].some(r => r.textContent === "Child") && unchanged(),
    "the sleeping index includes folded children and does not change native visibility");
  theme("graphite-light");
  check(css(host).colorScheme === "light" && !root.dataset.sinePalette &&
    rect(results).height && host.getAttribute("sine-filter") === "sleeping" && unchanged(),
    "Graphite Light keeps the open index and starts with its own palette");
  theme("rose");
  theme("graphite");
  check(root.dataset.sinePalette === "ocean" && css(host).backgroundColor === ocean &&
    Appearance.paletteFor("graphite-light") === "rose" && unchanged(),
    "each mode remembers its color choice without disturbing tab state");
  theme("original");
  ui('[data-view="loaded"]').click();
  check(results.children.length === c.count(c.activeId) - count() && unchanged(),
    "the loaded index excludes sleeping pages");
  ui('[data-view="all"]').click();
  check(!host.hasAttribute("sine-filter") && rect(results).height === 0 && unchanged(),
    "All returns to the native strip without selecting a result");

  theme("porcelain");
  const read = ui(".sw-sidebar");
  check(rect(strip.strip).top >= rect(ui(".sw-searchbar")).bottom &&
    win.getComputedStyle(ui(".sw-heading")).backgroundImage.includes("porcelain.svg") && unchanged(),
    "Porcelain moves the strip below the tabs and loads the landscape");
  read.click();
  check(root.hasAttribute("sine-reading") && rect(read).width > 0 &&
    !rect(strip.strip).height && unchanged(), "reading mode keeps its exit button available");
  const nativeRadius = css(surface(selected)).borderRadius;
  check(!root.hasAttribute("sine-rounded") && !corners.hasAttribute("checked"), "custom corners default to off");
  corners.doCommand();
  theme("gradient");
  check(isRounded(surface(selected)) && root.hasAttribute("sine-reading") &&
    corners.getAttribute("checked") === "true" && unchanged(),
    "changing independent options rounds single pages without closing reading mode");
  theme("porcelain-dark");
  check(root.hasAttribute("sine-reading") && unchanged(), "Porcelain keeps reading mode across a light to dark switch");
  read.click();
  check(css(ui(".sw-heading")).backgroundImage.includes("porcelain-dark.svg") &&
    css(host).colorScheme === "dark" && rect(strip.strip).top > rect(ui(".sw-searchbar")).top && unchanged(),
    "Porcelain Dark has a night landscape and the same bottom dock");
  ui(".sw-sidebar").click();
  check(root.hasAttribute("sine-reading") && !rect(strip.strip).height, "Porcelain Dark supports reading mode");
  ui(".sw-sidebar").click();
  theme("line");
  corners.doCommand();
  check(css(surface(selected)).borderRadius === nativeRadius, "turning off corners restores Firefox's own radii");
  ui(".sw-archive").click();
  const parked = [...results.children].find(r => r.title.endsWith("Parent"));
  check(parked && unchanged(), "the parked drawer lists the sleeping branch");
  parked.click();
  check(!c.tree.folded(parent) && !child.hidden && !c.isLoaded(child) && !c.isLoaded(parent) &&
    selected.selected, "expanding a parked result keeps its tabs unloaded");
  c.tree.toggle(parent);
  theme("graphite");
  ui('[data-view="sleeping"]').click();
  [...results.children].find(r => r.textContent === "Child").click();
  await wait(100);
  check(child.selected && !child.hidden && !c.tree.folded(parent) && !host.hasAttribute("sine-filter") &&
    !c.isLoaded(parent), "explicit result selection opens only the child and reveals its ancestors");

  host.removeAttribute("expanded");
  await wait(0);
  check(!rect(ui(".sw-searchbar")).height && rect(strip.strip).width,
    "a collapsed sidebar retains workspace access without the expanded controls");
  if (expanded) host.setAttribute("expanded", "true");
  Services.prefs.setStringPref("sine-workspaces.appearance", "unknown");
  check(!root.hasAttribute("data-sine-look") && !ui(".sine-frame") && child.selected,
    "unknown appearance falls back to native Firefox with the same selection");
  theme("native");

  host.setAttribute("expanded", "true");
  const add = () => b.addTrustedTab("about:blank", { inBackground: true, userContextId: 2, skipAnimation: true });
  const first = add(), second = add(), third = add(), pin = add();
  b.pinTab(pin);
  const folder = b.addTabGroup([first, second, third], { label: "Guides", color: "purple", insertBefore: first });
  await wait(100);
  c.tree.attach(second, first);
  c.tree.attach(third, second);
  c.select(first);
  await wait(120);
  const box = (t, selector) => rect(t.querySelector(selector));
  const line = ".tab-context-line";
  const circle = tab => css(tab.querySelector(".tab-icon-stack"), "::before");
  const centeredCircle = tab => {
    const disk = circle(tab);
    const icon = box(tab, ".tab-icon-image");
    const stack = box(tab, ".tab-icon-stack");
    const offset = new win.DOMMatrixReadOnly(disk.transform);
    return !box(tab, line).width && disk.pointerEvents === "none" &&
      disk.borderRadius === "50%" && disk.backgroundColor !== "rgba(0, 0, 0, 0)" &&
      parseFloat(disk.width) === icon.width + 6 && parseFloat(disk.height) === icon.height + 6 &&
      Math.abs(stack.left + parseFloat(disk.left) + offset.e - icon.left + 3) < .1 &&
      Math.abs(stack.top + parseFloat(disk.top) + offset.f - icon.top + 3) < .1;
  };
  const iconGap = tab => box(tab, ".tab-icon-stack").left - box(tab, line).right;
  const opacity = (tab, selector) => Number(css(tab.querySelector(selector)).opacity);
  Services.prefs.setStringPref("sine-workspaces.palette.copper", "unknown");
  Services.prefs.setStringPref("sine-workspaces.font.family", "unknown");
  Services.prefs.setIntPref("sine-workspaces.font.size", 500);
  check(Appearance.paletteFor("copper") === "original" && Appearance.family === "system" && Appearance.size === 14,
    "invalid color, font and size preferences fall back to usable defaults");
  for (const id of ["native", "porcelain", "copper", "graphite", "porcelain-dark", "copper-light", "graphite-light"]) {
    theme(id);
    if (id !== "native") {
      const colors = new Set();
      const mode = id.endsWith("-light") || id === "porcelain" ? "light" : "dark";
      for (const [scheme] of Appearance.palettes) {
        theme(scheme);
        colors.add(css(host).backgroundColor);
      }
      theme("original");
      check(colors.size === 5 && css(host).colorScheme === mode && !root.dataset.sinePalette,
        id + " renders five distinct palettes and restores its own colors");
    }
    const title = first.querySelector(".tab-label");
    const original = css(title).font;
    Appearance.followTheme = false;
    const type = [["system", "system-ui"], ["inter", "Inter"], ["plex", "IBM Plex Sans"],
      ["serif", "Noto Serif"], ["mono", "JetBrains Mono"]];
    for (const [family, name] of type) {
      theme(family);
      if (!css(title).fontFamily.includes(name)) throw new Error(id + " did not apply " + family);
    }
    for (const [px] of Appearance.sizes) {
      theme(String(px));
      if (css(title).fontSize !== px + "px" || css(folder.querySelector(".tab-group-label")).fontSize !== px + "px" ||
          rect(title).height > rect(first).height || (id !== "native" && css(ui(".sw-view")).fontSize !== px + "px")) {
        throw new Error(id + " failed tab, folder or results sizing at " + px);
      }
    }
    Appearance.followTheme = true;
    check(css(title).font === original && !root.dataset.sineFont && first.selected && c.tree.parent(third) === second,
      id + " applies all families and sizes and restores the theme without changing the branch");
    const guide = box(first, ".tab-group-line");
    const label = folder.querySelector(".tab-group-label");
    const center = rect(label).left + parseFloat(css(label).paddingLeft) + (id === "native" ? 0 : 8);
    check(Math.abs(guide.left + guide.width / 2 - center) < 1 &&
      guide.left === box(third, ".tab-group-line").left &&
      box(third, line).left - box(first, line).left === 26 &&
      box(first, line).left > guide.right && box(third, line).right <= box(third, ".tab-icon-stack").left,
      id + " aligns the folder guide and indents container lines with nested rows");
    check(iconGap(third) === 8 && iconGap(second) > iconGap(third) &&
      box(second, ".sine-tree-toggle").right <= box(second, ".tab-icon-stack").left,
      id + " tightens rows without chevrons");
    const marker = box(pin, line), icon = box(pin, ".tab-icon-stack");
    check(marker.width > marker.height && marker.height > 0 && marker.top >= icon.bottom &&
      marker.bottom <= rect(pin).bottom && Math.abs(marker.x + marker.width / 2 - icon.x - icon.width / 2) < 1,
      id + " centers a short container underline below the pin");
    check(!c.isLoaded(parent) && [".tab-icon-image", ".tab-label-container"].every(sel =>
      opacity(parent, sel) < opacity(second, sel) && opacity(second, sel) < opacity(first, sel)),
      id + " fades unloaded icons and titles more than loaded background tabs");
    theme("gradient");
    const tint = tab => css(tab.querySelector(".tab-background")).backgroundImage;
    check([first, second, pin].every(tab => !box(tab, line).width) &&
      [first, second].every(tab => tint(tab).includes("linear-gradient") && tint(tab).includes("100px")) &&
      tint(pin).includes("radial-gradient"),
      id + " limits the tint on ordinary rows and centers the pinned tint");
    const titleLeft = rect(title).left;
    const pinColor = css(pin.querySelector(line)).backgroundColor;
    theme("circle");
    check([first, second, third, pin].every(centeredCircle) &&
      circle(pin).backgroundColor === pinColor && circle(parent).content === "none" &&
      !tint(pin).includes("radial-gradient") && rect(title).left === titleLeft,
      id + " centers the container circle on pinned and nested favicons without shifting titles or tinting ordinary tabs");
    theme("line");
  }
  const left = add(), right = add();
  c.select(left);
  corners.doCommand();
  const split = b.addTabSplitView([left, right]);
  b.moveSplitViewToExistingGroup(split, folder);
  await wait(150);
  check(split.group === folder && box(first, ".tab-group-line").left === box(left, ".tab-group-line").left &&
    [left, right].every(t => iconGap(t) === 8),
    "grouped split tabs keep the folder guide aligned and the same compact icon spacing");
  theme("circle");
  check([left, right].every(centeredCircle), "container circles stay centered on each grouped split favicon");
  theme("line");
  check(circle(left).content === "none" && box(left, line).width, "switching back to line removes the circle");
  const divider = b.tabpanels.querySelector(".split-view-splitter");
  const panel = tab => surface(tab).closest(".split-view-panel");
  check([left, right].every(t => isRounded(surface(t)) && css(panel(t)).borderRadius === "16px") &&
    rect(divider).width && rect(surface(left)).right < rect(surface(right)).left &&
    css(panel(left), "::after").borderRadius === "16px",
    "both split panes and the focused pane outline match, with a separate native divider");
  c.select(right);
  await wait(100);
  check(right.selected && css(panel(right), "::after").borderRadius === "16px" &&
    [left, right].every(t => isRounded(surface(t))), "switching split focus preserves both clips");
  c.select(first);
  await wait(100);
  check(isRounded(surface(first)), "a regular tab stays rounded while the split is suspended");
  win.fullScreen = true;
  await wait(300);
  check(win.fullScreen && !isRounded(surface(first)), "browser fullscreen removes custom corners");
  win.fullScreen = false;
  await wait(300);
  check(isRounded(surface(first)), "leaving fullscreen restores rounded corners");
  c.select(left);
  await wait(120);
  corners.doCommand();
  check([left, right].every(t => !isRounded(surface(t))) && rect(divider).width,
    "turning off custom corners leaves the native split intact");
  split.unsplitTabs();
  c.select(child);
  for (const t of [first, second, third, pin, left, right]) b.removeTab(t, { animate: false, skipSessionStore: true });
  if (!expanded) host.removeAttribute("expanded");
  theme("native");
  await checkPins(win, c, Appearance, wait, check);
}

async function checkPins(win, c, appearance, wait, check) {
  const b = win.gBrowser, previous = b.selectedTab;
  const sidebar = win.SidebarController;
  const main = sidebar.sidebarMain;
  const width = main.style.width, expanded = sidebar._state.launcherExpanded;
  const custom = main.getAttribute("customWidth");
  const rect = node => node.getBoundingClientRect();
  const pins = Array.from({ length: 7 }, () => b.addTrustedTab("about:blank",
    { inBackground: true, userContextId: 2, skipAnimation: true }));
  const [sleeping] = c.openTabs([{ url: "https://pin.invalid/sleeping", title: "Sleeping pin" }], { wsId: c.activeId });
  pins.push(sleeping);
  const background = tab => tab.querySelector(".tab-background");
  const paint = tab => win.getComputedStyle(background(tab)).backgroundColor;
  const grid = columns => {
    // A previous snapshot fixture also has a pin in this workspace.
    const container = win.document.getElementById("pinned-tabs-container");
    const visible = [...container.querySelectorAll(".tabbrowser-tab")].filter(t => rect(t).width);
    const area = rect(b.tabContainer.querySelector(".sw-searchbar") ||
      win.document.getElementById("vertical-pinned-tabs-splitter"));
    const size = (area.width - 6 * (columns - 1)) / columns;
    const near = (a, b) => Math.abs(a - b) < .1;
    return visible.length > 0 && visible.every((t, index) => {
      const tile = rect(background(t));
      return near(tile.left, area.left + (index % columns) * (size + 6)) &&
        near(tile.top, rect(visible[0]).top + Math.floor(index / columns) * (size + 6)) &&
        near(tile.width, size) && near(tile.height, size) &&
        near(rect(t).width, size) && near(rect(t).height, size);
    });
  };
  try {
    sidebar._state.launcherExpanded = true;
    await wait(200);
    main.style.width = "348px";
    main.setAttribute("customWidth", "true");
    for (const tab of pins) b.pinTab(tab);
    c.select(pins[2]);
    appearance.value = "porcelain-dark";
    await wait(300);
    check(grid(6), "six square pins fill the tab area and align with the search bar");
    main.style.width = "398px";
    await wait(200);
    check(grid(6) && rect(pins[0]).width === 57, "resizing Porcelain grows six pins to 57 px with 13 px side insets");
    const idle = paint(pins[0]);
    win.InspectorUtils.addPseudoClassLock(pins[0], ":hover");
    await wait(200);
    check(new Set([idle, paint(pins[0]), paint(pins[2]), paint(sleeping)]).size === 4 && !c.isLoaded(sleeping),
      "framed pin idle, hover, selected and sleeping states have distinct fills");
    win.InspectorUtils.removePseudoClassLock(pins[0], ":hover");
    appearance.columns = 4;
    appearance.pinSize = 48;
    appearance.pinStyle = "filled";
    appearance.indicator = "gradient";
    for (const [id] of appearance.choices) {
      appearance.value = id;
      await wait(60);
      check(grid(4) && win.getComputedStyle(background(pins[1])).backgroundImage.includes("radial-gradient"),
        id + " fits four square pins to its inner width and retains the container gradient");
    }
    appearance.value = "graphite";
    appearance.pinStyle = "minimal";
    appearance.columns = 6;
    appearance.pinSize = 36;
    main.style.width = "229px";
    await wait(250);
    check(grid(4) && !c.isLoaded(sleeping), "narrow Graphite rail wraps square pins without waking them");
    appearance.pinSize = 48;
    check(grid(3), "raising the minimum wraps pins to three equal squares");
    for (const pin of pins.slice(2)) b.unpinTab(pin);
    appearance.pinSize = 32;
    main.style.width = "348px";
    await wait(250);
    check(grid(6), "a partial first row keeps the same column width and starts at the tab edge");
    main.style.removeProperty("width");
    main.removeAttribute("customWidth");
    sidebar._state.launcherExpanded = false;
    await wait(350);
    check(!b.tabContainer.hasAttribute("expanded") && rect(pins[0]).top < rect(pins[1]).top,
      "collapsing the sidebar returns to one column at " + rect(main).width + "px");
  } finally {
    win.InspectorUtils.removePseudoClassLock(pins[0], ":hover");
    c.select(previous);
    for (const pin of pins) b.removeTab(pin, { animate: false, skipSessionStore: true });
    sidebar._state.launcherExpanded = expanded;
    main.style.width = width;
    if (custom === null) main.removeAttribute("customWidth");
    else main.setAttribute("customWidth", custom);
    appearance.value = "native";
    appearance.indicator = "line";
    appearance.pinStyle = "framed";
    appearance.columns = 6;
    appearance.pinSize = 32;
  }
}
