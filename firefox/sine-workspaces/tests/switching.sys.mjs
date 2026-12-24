// Native Firefox checks for the ••• popover and the workspace switch motion.
export async function runSwitching(win, c, strip) {
  const b = win.gBrowser, doc = win.document, host = b.tabContainer, root = doc.documentElement;
  const check = (value, label) => {
    if (!value) throw new Error(label);
    dump("SW PASS " + label + "\n");
  };
  const wait = ms => new Promise(resolve => win.setTimeout(resolve, ms));
  const frame = () => new Promise(resolve => win.requestAnimationFrame(() => resolve()));
  const { Appearance } = ChromeUtils.importESModule("chrome://sine-workspaces/content/src/store.sys.mjs");
  const main = win.SidebarController.sidebarMain;
  const saved = { width: main.style.width, custom: main.getAttribute("customWidth"),
    expanded: host.hasAttribute("expanded"), active: c.activeId, selected: b.selectedTab, tabs: new Set(b.tabs) };
  const reduced = on => {
    Services.prefs.setIntPref("ui.prefersReducedMotion", on ? 1 : 0);
    return wait(60);
  };
  await reduced(false);
  host.setAttribute("expanded", "true");
  main.style.width = "348px";
  main.setAttribute("customWidth", "true");
  try {
    await checkPopover();
    await checkMotion();
  } finally {
    strip.frame.menu.close(false);
    await reduced(true);
    c.switchTo(saved.active);
    c.select(saved.selected);
    for (const tab of [...b.tabs]) {
      if (!saved.tabs.has(tab)) b.removeTab(tab, { animate: false, skipSessionStore: true });
    }
    main.style.width = saved.width;
    if (saved.custom === null) main.removeAttribute("customWidth");
    if (!saved.expanded) host.removeAttribute("expanded");
    for (const pref of Services.prefs.getChildList("sine-workspaces.palette.")) Services.prefs.clearUserPref(pref);
    Appearance.value = "native";
  }

  async function checkPopover() {
    const stored = key => Services.prefs.getStringPref("sine-workspaces." + key, "");
    const box = () => doc.getElementById("sine-ws-popover");
    const button = () => host.querySelector(".sw-menu");
    const circle = id => box().querySelector(`.sw-circles [value="${id}"]`);
    const item = label => [...box().querySelectorAll(".sw-item")].find(i => i.firstChild.textContent === label);
    const press = (key, options) => doc.activeElement.dispatchEvent(
      new win.KeyboardEvent("keydown", { key, bubbles: true, cancelable: true, ...options }));
    const checked = () => [...box().querySelectorAll('[aria-checked="true"]')].map(n => n.value).join();

    for (const [light, dark, label] of [["porcelain", "porcelain-dark", "Porcelain"],
      ["copper-light", "copper", "Copper"], ["graphite-light", "graphite", "Graphite"]]) {
      Appearance.value = light;
      await wait(60);
      button().click();
      const css = win.getComputedStyle(box());
      check(box().matches(":popover-open") && css.colorScheme === "light" && checked() === "original" &&
        button().getAttribute("aria-expanded") === "true" && doc.activeElement === circle("original"),
        label + " opens the popover on the selected color");
      circle("iris").click();
      check(box() && stored("palette." + light) === "iris" && checked() === "iris" &&
        root.dataset.sinePalette === "iris" && win.getComputedStyle(circle("iris")).outlineStyle === "solid",
        label + " stores a picked color and keeps the popover open");
      item(label + " Dark").click();
      check(!box() && stored("appearance") === dark && root.dataset.sineLook === dark &&
        !root.dataset.sinePalette && doc.activeElement === button(),
        label + " switches to its dark counterpart and keeps each mode's own color");
      button().click();
      item(label + " Light").click();
      check(stored("appearance") === light && root.dataset.sinePalette === "iris",
        label + " switches back to the light mode and its saved color");
    }

    Appearance.value = "porcelain-dark";
    await wait(60);
    check(win.getComputedStyle(host.querySelector(".sw-heading strong")).fontFamily.includes("Noto Serif"),
      "Porcelain sets its title in the serif face");
    button().click();
    const chip = doc.getElementById("sine-workspaces-menu");
    const labels = [...chip.children].map(i => i.getAttribute("label"));
    check(labels.length === 7 && labels.every(l => item(l === "Appearance" ? "All appearance options" : l)),
      "the popover offers every command of the right-click menu");
    press("ArrowRight");
    check(checked() === "ocean" && circle("ocean").matches(":focus-visible") && doc.activeElement === circle("ocean") && stored("palette.porcelain-dark") === "ocean",
      "the right arrow picks the next color");
    press("ArrowLeft");
    press("ArrowLeft");
    check(checked() === "sand", "the left arrow wraps to the last color");
    press("ArrowDown");
    check(doc.activeElement === item("Porcelain Light"), "the down arrow leaves the colors for the first row");
    press("End");
    check(doc.activeElement === item("Manage workspaces…"), "End reaches the last command");
    press("Tab");
    check(doc.activeElement === circle("sand"), "Tab wraps inside the popover");
    Appearance.palette = "rose";
    check(checked() === "rose", "a change made in Settings moves the ring");
    press("Escape");
    check(!box() && doc.activeElement === button() && button().getAttribute("aria-expanded") === "false",
      "Escape closes the popover and returns the focus");
    button().click();
    button().click();
    check(!box(), "the button closes its own popover");
    // Real pointer input, routed by Firefox to the button and then to the page.
    const mouse = async (node, x, y) => {
      const area = node.getBoundingClientRect();
      for (const type of ["mousemove", "mousedown", "mouseup"]) {
        win.synthesizeMouseEvent(type, area.left + x, area.top + y, { button: 0, clickCount: 1 }, {});
      }
      await wait(60);
    };
    await mouse(button(), 15, 14);
    check(box() && doc.activeElement === circle("rose") && !circle("rose").matches(":focus-visible"),
      "a mouse click opens the popover without a keyboard focus halo");
    await mouse(button(), 15, 14);
    check(!box(), "a second mouse click on the button closes it");
    await mouse(button(), 15, 14);
    await mouse(b.selectedBrowser, 500, 400);
    check(!box(), "a mouse press on the page closes the popover");
    await checkResize(button, box);
    button().click();
    c.tools.search();
    check(!box() && c.tools.panel.open, "global search replaces the popover");
    c.tools.panel.close();
    button().click();
    item("Find a tab…").click();
    check(!box() && c.tools.panel.open, "Find a tab runs from the popover");
    c.tools.panel.close();

    button().click();
    const popup = doc.getElementById("sine-ws-appearance");
    const shown = new Promise(resolve => popup.addEventListener("popupshown", resolve, { once: true }));
    item("All appearance options").click();
    await Promise.race([shown, wait(2000)]);
    check(popup.state === "open" && popup.querySelector('[value="porcelain-dark"]').getAttribute("checked") === "true",
      "all appearance options open the full native menu");
    const hidden = new Promise(resolve => popup.addEventListener("popuphidden", resolve, { once: true }));
    popup.hidePopup();
    await Promise.race([hidden, wait(2000)]);
    check(popup.parentNode.localName === "menu" && chip.contains(popup),
      "the native menu goes back to the right-click menu");

    main.style.width = "229px";
    await wait(200);
    for (const size of [null, 18]) {
      if (size) {
        Appearance.followTheme = false;
        Appearance.size = size;
      }
      button().click();
      await wait(250);
      const area = box().getBoundingClientRect(), anchor = button().getBoundingClientRect();
      check(area.left >= 0 && area.right <= win.innerWidth && area.bottom <= win.innerHeight &&
        area.top >= anchor.bottom && area.left < anchor.left && box().scrollWidth <= box().clientWidth,
        "the popover fits beside a narrow sidebar at " + (size || 13) + " px");
      button().click();
    }
    Appearance.followTheme = true;
    main.style.width = "348px";
    button().click();
    c.switchTo("ws6");
    check(!box(), "switching workspaces closes the popover");
    c.switchTo("ws0");
    button().click();
    Appearance.value = "native";
    check(!box() && !host.querySelector(".sw-menu"), "Follow Firefox removes the popover with its button");
  }

  // Manage runs in the browser's process, so its resize events reach the window.
  async function checkResize(button, box) {
    const selected = b.selectedTab;
    const tab = b.addTrustedTab("chrome://sine-workspaces/content/manage/manage.html", { skipAnimation: true });
    c.select(tab);
    const browser = tab.linkedBrowser;
    const page = () => browser.contentWindow;
    for (let i = 0; i < 500 && !(page()?.location.href === browser.currentURI.spec &&
        browser.contentDocument.readyState === "complete" && browser.currentURI.schemeIs("chrome")); i++) await wait(20);
    button().click();
    // Added after the popover's own listener, so that one has run by now.
    const bubbled = new Promise(resolve => {
      const seen = event => {
        if (event.target !== page()) return;
        win.removeEventListener("resize", seen);
        resolve(true);
      };
      win.addEventListener("resize", seen);
    });
    const height = page().innerHeight;
    browser.style.marginBottom = "40px";
    check(await Promise.race([bubbled, wait(10000)]) && page().innerHeight < height && box(),
      "a resize inside a page leaves the popover open");
    win.dispatchEvent(new win.Event("resize", { bubbles: true }));
    check(!box(), "resizing the window closes the popover");
    browser.style.marginBottom = "";
    c.select(selected);
    b.removeTab(tab, { animate: false, skipSessionStore: true });
  }

  async function checkMotion() {
    const motion = strip.motion;
    const add = (wsId, n) => c.openTabs(Array.from({ length: n }, (_, i) => (
      { url: "https://motion.invalid/" + wsId + "/" + i, title: "Row " + i })), { wsId });
    const pinned = add("ws4", 1)[0];
    b.pinTab(pinned);
    const [parent, child, folded, grouped, left] = add("ws4", 5);
    c.tree.attach(child, parent);
    c.tree.attach(folded, child);
    c.tree.toggle(child);
    const folder = b.addTabGroup([grouped], { label: "Trips", color: "blue", insertBefore: grouped });
    const label = folder.querySelector(".tab-group-label-container");
    c.switchTo("ws4");
    const pair = [0, 1].map(() => b.addTrustedTab("about:blank", { inBackground: true, skipAnimation: true }));
    const split = b.addTabSplitView(pair);
    const many = add("ws6", 90);
    c.switchTo("ws6");
    if (c.viewing) c.newTabInWorkspace("ws6");
    c.switchTo("ws0");
    await wait(700);
    const lazy = [pinned, parent, child, folded, grouped, left, ...many];
    const nodes = () => motion.running.map(a => a.effect.target);
    const shift = a => a.effect.getKeyframes()[0].transform;
    const settled = () => motion.running.length === 0 && [...host.querySelectorAll(".tabbrowser-tab, .sine-ws-chip, .sw-heading *")]
      .every(n => !n.getAnimations().some(a => a.effect.getTiming().duration === 300 || a.effect.getTiming().duration === 350));

    for (const look of ["porcelain", "copper", "graphite-light", "native"]) {
      Appearance.value = look;
      await wait(60);
      c.switchTo("ws4");
      check(c.activeId === "ws4" && b.selectedTab.selected && !parent.hidden && !motion.running.length,
        look + " selects the workspace before any motion starts");
      await frame();
      const rows = motion.running.filter(a => a.effect.getTiming().duration === 300);
      const targets = rows.map(a => a.effect.target);
      const wanted = [pinned, parent, child, label, grouped, left, split];
      const order = wanted.map(n => targets.indexOf(n));
      check(order.every((at, i) => at >= 0 && (!i || at > order[i - 1])) && ![folded, ...pair].some(n => targets.includes(n)),
        look + " slides pins, folders, tabs and a split in strip order and skips folded rows");
      check(rows.every(a => shift(a) === "translateX(26px)") &&
        rows.every((a, i) => a.effect.getTiming().delay === i * 16),
        look + " slides a later workspace in from the right with a 16 ms stagger");
      const persistent = [...strip.strip.children, ...host.querySelectorAll(".sine-frame button"), host.querySelector(".sw-heading"),
        doc.getElementById("vertical-tabs-newtab-button"), b.tabpanels, b.selectedBrowser].filter(Boolean);
      check(persistent.every(n => !nodes().includes(n)) &&
        motion.running.length - rows.length === (look === "native" ? 0 : 2),
        look + " leaves the page, dock and buttons still" + (look === "native" ? "" : " and raises the title and count"));
      await wait(750);
      check(settled(), look + " leaves no animation behind");
      c.switchTo("ws0");
      await frame();
      check(motion.running.length && shift(motion.running[0]) === "translateX(-26px)",
        look + " slides an earlier workspace in from the left");
      await wait(400);
    }

    Appearance.value = "porcelain";
    await wait(500);
    c.switchTo("ws6");
    await frame();
    const shown = motion.running.filter(a => a.effect.getTiming().duration === 300);
    check(shown.length > 5 && shown.length < 60 && shown.at(-1).effect.getTiming().delay <= 240,
      "a 90-tab workspace animates only the " + shown.length + " rows on screen within the stagger limit");
    const old = motion.running;
    c.switchTo("ws4");
    check(!motion.running.length && old.every(a => a.playState === "idle"), "another switch cancels the running motion at once");
    await frame();
    check(nodes().includes(parent) && !nodes().some(n => many.includes(n)), "only the latest workspace animates");
    await wait(700);
    c.switchTo("ws6");
    c.switchTo("ws4");
    await frame();
    check(!motion.running.length, "going back within one frame leaves the list still");
    for (const id of ["ws6", "ws0", "ws4", "ws6", "ws4", "ws0"]) c.switchTo(id);
    await frame();
    check(c.activeId === "ws0" && shift(motion.running[0]) === "translateX(-26px)",
      "a burst of switches animates once, from the first workspace to the last");
    await wait(800);
    check(settled() && lazy.every(t => !c.isLoaded(t) && (t.hidden || t.pinned)) && pinned.hasAttribute("sine-ws-hidden") &&
      folded.hidden && c.tree.folded(child), "motion wakes no tab and keeps folds and hidden tabs");

    c.setSuperPinned([left], true);
    c.switchTo("ws4");
    await frame();
    check(!nodes().includes(strip.media.section) && ![...strip.media.section.children].some(n => nodes().includes(n)),
      "super-pins stay still during a switch");
    win.dispatchEvent(new win.DragEvent("dragstart", { bubbles: true }));
    check(settled(), "starting a drag puts every row at rest");
    c.setSuperPinned([left], false);
    c.switchTo("ws0");
    await wait(700);
    c.select(b.tabs.find(t => c.orderedTabs("ws4").includes(t) && c.isLoaded(t)));
    await frame();
    check(c.activeId === "ws4" && motion.running.length, "jumping to a tab in another workspace uses the same motion");
    await reduced(true);
    check(settled(), "turning on reduced motion stops a running switch");
    c.switchTo("ws0");
    await frame();
    check(c.activeId === "ws0" && settled(), "reduced motion switches without animation");
    c.switchTo("ws4");
    host.querySelector(".sw-menu").click();
    check(win.getComputedStyle(doc.getElementById("sine-ws-popover")).animationName === "none",
      "reduced motion opens the popover without animation");
    strip.frame.menu.close(false);
  }
}
