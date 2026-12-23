// Native Firefox checks for visiting a workspace without a tab to focus:
// New Tab reuse, viewing an empty or sleeping workspace and leaving the view.
export async function runViewing(win, c, strip, store) {
  const b = win.gBrowser, host = b.tabContainer, tree = c.tree;
  const check = (value, label) => {
    if (!value) throw new Error(label);
    dump("SW PASS " + label + "\n");
  };
  const wait = (ms = 0) => new Promise(resolve => win.setTimeout(resolve, ms));
  const until = async (done, label) => {
    for (let i = 0; i < 200 && !done(); i++) await wait(20);
    if (!done()) throw new Error("Timed out: " + label);
  };
  const asleep = t => t.hasAttribute("pending") && !t.linkedPanel;
  const close = t => b.removeTab(t, { animate: false, skipSessionStore: true });
  const shown = t => t.getBoundingClientRect().height > 0;
  const rows = () => b.tabs.filter(shown);
  const pages = (wsId, ...names) => c.openTabs(names.map(name => (
    { url: "https://view.invalid/" + name, title: name })), { wsId });
  const same = (a, z) => a.length === z.length && a.every((x, i) => x === z[i]);
  const spec = t => t.linkedBrowser.currentURI.spec;
  const state = t => JSON.parse(win.SessionStore.getTabState(t));
  const press = (code, init = {}) => win.dispatchEvent(new win.KeyboardEvent("keydown",
    { code, ctrlKey: true, cancelable: true, ...init }));
  const down = (tab, init) => tab.dispatchEvent(new win.MouseEvent("mousedown",
    { bubbles: true, cancelable: true, button: 0, ...init }));
  // The view as a whole: native selection, tags, rows, chips and styling.
  const viewing = (wsId, source, tabs = c.orderedTabs(wsId)) => {
    const chips = store.workspaces.map((ws, i) => ({ ws, chip: strip.strip.children[i] }));
    return c.activeId === wsId && c.viewing && b.selectedTab === source &&
      store.getTabWorkspace(source) !== wsId && !shown(source) && !source.hidden &&
      rows().every(t => tabs.includes(t)) && !tabs.some(t => t.selected) &&
      !host.querySelector(".tabbrowser-tab:is([selected], [multiselected]):not([sine-ws-hidden])") &&
      chips.every(({ ws, chip }) => chip.hasAttribute("active") === (ws.id === wsId) &&
        Number(chip.querySelector(".sine-ws-chip-count").getAttribute("value")) === c.count(ws.id));
  };
  const front = (wsId, tab) => c.activeId === wsId && !c.viewing && b.selectedTab === tab &&
    shown(tab) && store.getTabWorkspace(tab) === wsId;

  const home = b.selectedTab;
  const [neighbor] = c.openTabs([{ url: "about:license" }], { wsId: "ws0" });
  const own = new Set([home]);
  const insert = Services.prefs.getBoolPref("browser.tabs.insertAfterCurrent");
  c.emit();
  try {
    await empty();
    const { newTab } = await sleeping();
    await leaving(newTab);
    await opening();
    await closing();
    await commands();
    await moving();
  } finally {
    Services.prefs.setBoolPref("browser.tabs.insertAfterCurrent", insert);
    store.getWorkspace("ws1").containerId = null;
    c.select([...own][0]);
    for (const t of [...b.tabs]) if (!own.has(t)) close(t);
    c.lastActiveByWs.clear();
    c.emit();
  }
  check(front("ws0", b.selectedTab) && b.tabs.length === 1, "the view leaves nothing behind");

  async function empty() {
    const before = [...b.tabs];
    const focus = win.document.commandDispatcher.focusedElement;
    c.switchTo("ws1");
    check(viewing("ws1", home) && same(b.tabs, before) && !rows().length,
      "an empty workspace opens for viewing without a tab");
    check(store.getLastActiveId() === "ws1" && win.document.commandDispatcher.focusedElement === focus,
      "viewing keeps the keyboard focus and is remembered as the last workspace");
    c.switchTo("ws1");
    for (let i = 0; i < 12; i++) c.switchTo("ws" + (i % 4));
    check(viewing("ws3", home) && same(b.tabs, before), "a burst of visits to empty workspaces opens nothing");
    c.switchTo("ws1");
    c.switchTo("ws2");
    c.switchTo("ws0");
    check(front("ws0", home) && shown(neighbor) && same(b.tabs, before),
      "A to B to C and back shows the page that stayed selected");
    press("Digit3", { shiftKey: true });
    press("Digit1");
    press("Digit9");
    check(viewing("ws2", home), "tab shortcuts do nothing in an empty workspace");
    press("Digit1", { shiftKey: true });
    check(front("ws0", home), "a workspace shortcut returns to the page");
  }

  async function sleeping() {
    // Fold, pin, group and mislabel rows. None of them may wake or open.
    const list = pages("ws2", "pin", "parent", "child", "grandchild", "one", "two", "New Tab");
    const [pin, parent, child, grandchild, one, two] = list;
    b.pinTab(pin);
    tree.attach(child, parent);
    tree.attach(grandchild, child);
    tree.toggle(parent);
    const folder = b.addTabGroup([one, two], { label: "Trips", insertBefore: one });
    folder.collapsed = true;
    const blank = b.addTrustedTab("https://view.invalid/blank", { createLazyBrowser: true, inBackground: true });
    win.SessionStore.setTabState(blank, { entries: [{ url: "about:blank", title: "New Tab",
      triggeringPrincipal_base64: null }] });
    await wait(50);
    c.moveTabsToWorkspace([blank], "ws2");
    const [other] = c.openTabs([{ url: "about:newtab" }], { wsId: "ws4" });
    await until(() => spec(other) === "about:newtab" && !other.hasAttribute("busy"), "New Tab loads");
    // Firefox writes the page to the session just after unloading it.
    const unload = async t => {
      b.discardBrowser(t, { forceDiscard: true });
      await until(() => state(t).entries.length, "unloaded state");
    };
    const count = b.tabs.length;
    for (let i = 0; i < 6; i++) c.switchTo(i % 2 ? "ws0" : "ws2");
    c.switchTo("ws2");
    check(viewing("ws2", home) && b.tabs.length === count && [...list, blank].every(asleep),
      "a sleeping workspace opens for viewing and every page stays asleep");
    check(shown(pin) && shown(parent) && !shown(child) && !shown(grandchild) && tree.folded(parent) &&
      folder.collapsed && !folder.hidden && !shown(one),
      "viewing keeps pins, folded branches and collapsed folders as they were");
    check(store.getTabWorkspace(other) === "ws4", "a New Tab in another workspace stays there");

    // The same workspace with a real New Tab, first folded and then not.
    await unload(other);
    check(asleep(other) && spec(other) === "about:newtab", "fixture has a sleeping New Tab");
    c.switchTo("ws0");
    c.moveTabsToWorkspace([other], "ws2");
    b.moveTabAfter(other, grandchild);
    tree.attach(other, grandchild);
    await wait();
    c.switchTo("ws2");
    check(viewing("ws2", home) && asleep(other) && tree.folded(parent),
      "a New Tab inside a folded branch is left there");
    c.switchTo("ws0");
    tree.separate([other]);
    other.label = "Something else";
    c.switchTo("ws2");
    check(front("ws2", other) && !asleep(other) && b.tabs.length === count &&
      [...list, blank].every(asleep) && tree.folded(parent) && folder.collapsed && home.hidden,
      "a sleeping New Tab is reused, whatever its title, and nothing else wakes");
    for (let i = 0; i < 6; i++) c.switchTo(i % 2 ? "ws2" : "ws0");
    c.switchTo("ws2");
    check(front("ws2", other) && b.tabs.length === count, "repeated visits return to the same New Tab");
    await until(() => spec(other) === "about:newtab" && !other.hasAttribute("busy"), "New Tab restores");

    // An address typed before the tab was unloaded would load on waking.
    c.switchTo("ws0");
    await unload(other);
    const typed = state(other);
    typed.userTypedValue = "https://view.invalid/typed";
    typed.userTypedClear = 1;
    win.SessionStore.setTabState(other, typed);
    await wait(50);
    c.switchTo("ws2");
    check(viewing("ws2", home) && asleep(other), "a New Tab with an unfinished address isn't woken");
    c.switchTo("ws0");
    typed.userTypedValue = "a draft";
    typed.userTypedClear = 0;
    win.SessionStore.setTabState(other, typed);
    await wait(50);
    b.pinTab(other);
    c.switchTo("ws2");
    check(front("ws2", other) && other.pinned, "a pinned New Tab with an unsent draft is reused too");
    c.switchTo("ws0");
    await unload(other);
    const [loaded] = c.openTabs([{ url: "about:robots" }], { wsId: "ws2" });
    c.switchTo("ws2");
    check(front("ws2", loaded) && asleep(other), "a loaded tab still wins over a sleeping New Tab");
    close(loaded);
    c.switchTo("ws0");
    for (const t of c.orderedTabs("ws2")) if (t !== parent) close(t);
    return { newTab: parent };
  }

  // Every explicit choice ends the view, including the page already in front.
  async function leaving(row) {
    c.switchTo("ws2");
    check(viewing("ws2", home) && asleep(row), "fixture views one sleeping row");
    down(row);
    check(front("ws2", row) && !asleep(row) && home.hidden && !shown(home),
      "clicking a row wakes it, selects it and ends the view");
    c.switchTo("ws0");
    check(front("ws0", home) && !home.hidden, "the previous page keeps its place");
    b.discardBrowser(row, { forceDiscard: true });
    c.switchTo("ws2");
    press("Digit1");
    check(front("ws2", row), "Ctrl+1 selects the first row on view");
    c.switchTo("ws0");
    b.discardBrowser(row, { forceDiscard: true });
    c.switchTo("ws2");
    b.moveTabToEnd(row);
    host.advanceSelectedTab(1, true);
    check(b.selectedTab !== home && !c.viewing && home.hidden, "Ctrl+Tab leaves the view");
    c.select(home);
    if (!asleep(row)) b.discardBrowser(row, { forceDiscard: true });
    c.switchTo("ws2");
    c.select(home);
    check(front("ws0", home), "choosing the page already in front returns to its workspace");
    c.switchTo("ws2");
    press("KeyF", { shiftKey: true });
    const input = c.tools.panel.querySelector("input");
    check(viewing("ws2", home), "opening search keeps the view");
    input.value = "ws0 about:blank";
    input.dispatchEvent(new win.Event("input"));
    input.dispatchEvent(new win.KeyboardEvent("keydown", { key: "Enter" }));
    check(front("ws0", home), "search returns to the page already in front");
    c.switchTo("ws2");
    c.setSuperPinned([home], true);
    strip.media.section.querySelector("[data-super-pinned] .sine-live-jump").click();
    check(front("ws0", home), "a super-pin returns to the page already in front");
    c.setSuperPinned([home], false);
    close(row);
  }

  async function opening() {
    // Give the hidden page everything a new tab could wrongly inherit.
    const folder = b.addTabGroup([home, neighbor], { label: "Source", insertBefore: home });
    const def = store.getWorkspace("ws1");
    def.containerId = 2;
    Services.prefs.setBoolPref("browser.tabs.insertAfterCurrent", true);
    const open = [
      ["Ctrl+T", () => win.BrowserCommands.openTab()],
      ["the plus button", () => win.document.getElementById("cmd_newNavigatorTab").doCommand()],
      ["a middle click on plus", () => win.BrowserCommands.openTab({ event: new win.MouseEvent("click", { button: 1 }) })],
    ];
    for (const [label, run] of open) {
      c.switchTo("ws0");
      c.switchTo("ws1");
      if (!viewing("ws1", home) || !folder.hidden) throw new Error("fixture view for " + label);
      run();
      await until(() => c.count("ws1") === 1, label);
      const [tab] = c.orderedTabs("ws1");
      if (label.startsWith("a middle")) c.select(tab);
      await until(() => tab.selected, label + " selects");
      check(front("ws1", tab) && tab.userContextId === 2 && !tab.group && !tree.parent(tab) &&
        !tab.owner && folder.tabs.length === 2 && home.hidden,
        label + " opens in the workspace on view with its container and no stale folder or opener");
      c.switchTo("ws0");
      close(tab);
    }
    c.switchTo("ws1");
    const settings = b.addTrustedTab("about:robots", { inBackground: true });
    check(viewing("ws1", home) && store.getTabWorkspace(settings) === "ws1" && !settings.group && shown(settings),
      "an internal page opens in the workspace on view too");
    close(settings);
    check(viewing("ws1", home) && !win.closed, "closing the last row on view keeps the view and the window");
    const link = b.addTrustedTab("https://view.invalid/link", {
      relatedToCurrent: true, inBackground: true, skipAnimation: true });
    check(viewing("ws1", home) && store.getTabWorkspace(link) === "ws0" && link.group === folder &&
      tree.parent(link) === home, "a background link stays with the page that opened it");
    b.selectedTab = link;
    check(front("ws0", link) && !c.count("ws1"), "following that link returns to its workspace");
    c.select(home);
    close(link);
    c.switchTo("ws1");
    const external = b.addTrustedTab("https://view.invalid/external", { fromExternal: true, inBackground: true });
    await until(() => external.selected, "external link");
    check(front("ws1", external) && external.userContextId === 2 && !external.group,
      "an external link opens in the workspace on view");
    c.switchTo("ws0");
    close(external);
    folder.ungroupTabs();
    Services.prefs.setBoolPref("browser.tabs.insertAfterCurrent", false);
    def.containerId = null;
  }

  async function closing() {
    const [spare, idle] = c.openTabs([{ url: "about:robots" }, { url: "https://view.invalid/idle" }], { wsId: "ws0" });
    const page = b.addTrustedTab("about:profiles", { skipAnimation: true });
    c.select(page);
    b.moveTabBefore(page, spare);
    await until(() => !page.linkedBrowser.isRemoteBrowser && !page.hasAttribute("busy"), "parent-process page");
    c.switchTo("ws1");
    // Firefox asks parent-process pages for permission through this method.
    page.linkedBrowser.permitUnload = () => ({ permitUnload: false });
    close(page);
    check(viewing("ws1", page) && page.isOpen && !page.closing, "a cancelled close keeps the page and the view");
    delete page.linkedBrowser.permitUnload;
    close(page);
    check(viewing("ws1", spare) && !c.count("ws1"),
      "closing the page behind the view hands over to its loaded neighbor and stays on view");
    c.switchTo("ws2");
    c.switchTo("ws0");
    check(front("ws0", spare), "that neighbor is selected on return");
    c.switchTo("ws1");
    const [row] = pages("ws1", "row");
    b.selectedTab = home;
    close(spare);
    close(neighbor);
    c.switchTo("ws1");
    const count = b.tabs.length;
    own.delete(home);
    // Only sleeping pages are left on both sides, so the usual close rule applies.
    close(home);
    const [fresh] = c.orderedTabs("ws1").filter(t => t !== row);
    check(front("ws1", fresh) && b.tabs.length === count && [row, idle].every(asleep),
      "closing the last loaded page opens one New Tab in the workspace on view, in plain sight");
    close(row);
    c.moveTabsToWorkspace([fresh], "ws0");
    c.select(fresh);
    own.add(fresh);
    close(idle);
  }

  // Firefox still counts the hidden page as selected and visible.
  async function commands() {
    const page = b.selectedTab;
    b.moveTabToStart(page);
    const reset = () => {
      c.select(page);
      for (const t of c.orderedTabs("ws1")) close(t);
      const list = pages("ws1", "a", "b", "c");
      c.switchTo("ws1");
      if (!viewing("ws1", page)) throw new Error("fixture view for commands");
      return list;
    };
    let [one, two, three] = reset();
    check(!b._getTabsToTheStartFrom(two).includes(page) && b._getTabsToTheStartFrom(two).includes(one),
      "Close Tabs Above skips the page behind the view");
    b.removeAllTabsBut(two, { skipWarnAboutClosingTabs: true, animate: false });
    check(page.isOpen && front("ws1", two) && c.count("ws1") === 1,
      "Close Other Tabs keeps the page behind the view");
    [one, two, three] = reset();
    down(two, { ctrlKey: true });
    await wait(20);
    check(front("ws1", two) && b.selectedTabs.length === 1 && !page.multiselected,
      "Ctrl+click in a view selects the row alone");
    [one, two, three] = reset();
    b.selectAllTabs();
    await wait(20);
    check(!c.viewing && !page.multiselected && !b.selectedTabs.includes(page) &&
      [one, two, three].every(t => b.selectedTabs.includes(t)), "Select All Tabs leaves the hidden page out");
    b.clearMultiSelectedTabs();
    [one, two, three] = reset();
    down(two, { altKey: true });
    two.dispatchEvent(new win.MouseEvent("click", { bubbles: true, button: 0, altKey: true }));
    check(front("ws1", two) && !two.splitview && !page.splitview, "Alt+click can't split a row with the hidden page");
    reset();

    c.select(page);
    const pane = c.newTabInWorkspace("ws0", { select: false });
    const split = b.addTabSplitView([page, pane]);
    c.switchTo("ws1");
    check(viewing("ws1", page) && !shown(split), "a split page hides as one unit");
    b.selectedTab = pane;
    check(viewing("ws1", pane) && !shown(split), "focusing the other pane keeps the view");
    c.switchTo("ws0");
    check(front("ws0", pane) && shown(page) && shown(split), "both panes return with their workspace");
    split.unsplitTabs();
    c.select(page);
    close(pane);
    reset();
  }

  async function moving() {
    const page = b.selectedTab;
    c.moveTabsToWorkspace([page], "ws3");
    check(viewing("ws1", page) && store.getTabWorkspace(page) === "ws3", "moving the hidden page elsewhere keeps the view");
    c.switchTo("ws3");
    check(front("ws3", page), "it is in front in its new workspace");
    c.switchTo("ws1");
    c.moveTabsToWorkspace([page], "ws1");
    check(front("ws1", page), "moving it into the workspace on view ends the view");
    c.moveTabsToWorkspace([page], "ws0");
    c.select(page);
    for (const t of c.orderedTabs("ws1")) close(t);

    const config = store._config;
    c.switchTo("ws5");
    store._config = { ...config, workspaces: config.workspaces.filter(ws => ws.id !== "ws5") };
    c.onConfigReloaded();
    check(front("ws0", page), "deleting the workspace on view returns to the page");
    store._config = config;
    c.onConfigReloaded();

    // Motion only involves the rows of the workspace on view.
    Services.prefs.setIntPref("ui.prefersReducedMotion", 0);
    await wait(60);
    const [row] = pages("ws1", "motion");
    c.switchTo("ws1");
    await new Promise(resolve => win.requestAnimationFrame(resolve));
    const moved = strip.motion.running.map(a => a.effect.target);
    check(viewing("ws1", page) && moved.includes(row) && !moved.includes(page), "the rows on view slide in");
    c.switchTo("ws2");
    await new Promise(resolve => win.requestAnimationFrame(resolve));
    check(viewing("ws2", page) && !strip.motion.running.some(a => a.effect.target === row),
      "an empty workspace has nothing to animate");
    Services.prefs.setIntPref("ui.prefersReducedMotion", 1);
    await wait(60);
    c.switchTo("ws0");
  }
}
