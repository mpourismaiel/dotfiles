// Native integration coverage for trees, search, duplicate offers and snapshots.
export async function runFeatures(win, c, strip, store) {
  const b = win.gBrowser;
  const tree = c.tree;
  const check = (condition, label) => {
    if (!condition) throw new Error(label);
    dump("SW PASS " + label + "\n");
  };
  const wait = (ms = 0) => new Promise(resolve => win.setTimeout(resolve, ms));
  const child = name => b.addTrustedTab("https://tree.invalid/" + name, {
    relatedToCurrent: true, inBackground: true, skipAnimation: true,
  });
  const close = t => b.removeTab(t, { animate: false });
  c.switchTo("ws6");
  const root = b.selectedTab;
  const end = c.newTabInWorkspace("ws6", { select: false });
  const one = child("one");
  b.selectedTab = one;
  const two = child("two");
  win.BrowserCommands.openTab();
  await wait();
  const sibling = b.selectedTab;
  check(tree.parent(one) === root && tree.parent(two) === one &&
    tree.parent(sibling) === root && sibling.index === two.index + 1,
    "links nest and Ctrl+T inserts a sibling after the subtree");
  check(two.style.getPropertyValue("--sine-tree-indent") === "26px", "nested rows get a second indent");
  b.selectedTab = end;
  const toggle = root.querySelector(".sine-tree-toggle");
  const expanded = b.tabContainer.hasAttribute("expanded");
  b.tabContainer.setAttribute("expanded", "true");
  check(toggle.getBoundingClientRect().width > 0 &&
    win.getComputedStyle(two.querySelector(".tab-content")).marginInlineStart === "26px",
    "expanded vertical tabs show a working disclosure and visible indentation");
  if (!expanded) b.tabContainer.removeAttribute("expanded");
  toggle.click();
  check(tree.folded(root) && one.hidden && two.hidden && sibling.hidden && end.selected,
    "branch arrow folds without selecting the parent");
  c.switchTo("ws0");
  c.switchTo("ws6");
  check(two.hidden && !root.hidden && end.selected, "folded branches stay hidden across workspace switches");
  tree.restore();
  check(tree.folded(root) && tree.parent(two) === one && two.hidden, "SessionStore reconstructs the hierarchy and folds");
  c.select(two);
  check(two.selected && !tree.folded(root) && !two.hidden, "explicit selection reveals the ancestor path");
  b.moveTabAfter(root, end);
  await wait();
  check(root.index === end.index + 1 && one.index === root.index + 1 &&
    two.index === one.index + 1 && sibling.index === two.index + 1,
    "native parent reordering moves its descendants in order");
  close(one);
  check(tree.parent(two) === root && tree.parent(sibling) === root, "closing a parent promotes its children");
  const { WorkspaceTabMenu } = ChromeUtils.importESModule("chrome://sine-workspaces/content/src/tabmenu.sys.mjs");
  const actions = new WorkspaceTabMenu(win, c);
  actions.build();
  c.select(root);
  actions._onShowing({ target: win.document.getElementById("tabContextMenu") });
  check(!actions.branchMenu.hidden && actions.branchPopup.querySelector('[label="Move branch to workspace"]') &&
    actions.branchPopup.querySelector('[label="Bookmark branch…"]') && win.PlacesCommandHook.bookmarkTabs &&
    actions.branchPopup.querySelector('[label="Close branch…"]'), "native tab menu exposes actions on the full branch");
  // Detach before the synthetic command. Firefox telemetry expects a real
  // popup trigger node when the event reaches the browser window.
  actions.branchMenu.remove();
  actions.branchPopup.querySelector('[label="Park branch"]').dispatchEvent(new win.Event("command"));
  actions.destroy();
  check(end.selected && tree.folded(root) && !c.isLoaded(root) && !c.isLoaded(two) &&
    !c.isLoaded(sibling) && two.hidden && !root.hidden, "parking leaves one folded row and unloads the full branch");
  tree.toggle(root);
  check(!two.hidden && !c.isLoaded(two) && end.selected, "expansion alone never wakes a parked page");
  c.moveTabsToWorkspace(tree.branch(root), "ws7");
  check(tree.parent(two) === root && two.hidden && store.getTabWorkspace(sibling) === "ws7",
    "whole-branch moves keep internal relationships");
  c.moveTabsToWorkspace([sibling], "ws6");
  check(!tree.parent(sibling) && !sibling.hidden, "moving a single child severs its workspace boundary");

  tree.toggle(root);
  win.dispatchEvent(new win.KeyboardEvent("keydown", {
    code: "KeyF", ctrlKey: true, shiftKey: true, cancelable: true,
  }));
  const search = c.tools.panel;
  const box = search?.querySelector("input");
  check(search?.open && box && search.getBoundingClientRect().width > 250,
    "Ctrl+Shift+F opens the search dialog in browser chrome");
  const query = value => {
    box.value = value;
    box.dispatchEvent(new win.Event("input"));
  };
  query("ws7 treinv/two");
  check(search.querySelectorAll('[role="option"]').length === 1 && tree.hidden(two) &&
    !c.isLoaded(two), "fuzzy search finds a folded unloaded tab without waking it");
  box.dispatchEvent(new win.KeyboardEvent("keydown", { key: "Enter" }));
  check(two.selected && c.activeId === "ws7" && !tree.hidden(two) && !search.open,
    "search Enter switches workspace and reveals just the result");

  const base = Services.env.get("SW_DUPLICATE_URL");
  const url = base + "/research?q=a#one";
  const [original] = c.openTabs([{ url, title: "Original" }], { wsId: "ws7", userContextId: 1 });
  const open = (address, userContextId) => {
    const t = b.addTrustedTab(address, { userContextId, inBackground: false, skipAnimation: true });
    b.selectedTab = t;
    return t;
  };
  const otherContainer = open(url, 2);
  await wait(25);
  check(!c.tools.toast && !c.tools.match(otherContainer, url), "same URL in a different container has no offer");
  const different = open(url + "2", 1);
  await wait(25);
  check(!c.tools.toast && !c.tools.match(different, url + "2"), "different URL fragments stay independent");
  c.switchTo("ws6");
  const otherWorkspace = open(url, 1);
  await wait(25);
  check(!c.tools.toast && !c.tools.match(otherWorkspace, url), "same URL and container in a different workspace has no offer");
  c.switchTo("ws7");
  const duplicate = open(url, 1);
  await wait(25);
  check(c.tools.offerTab === duplicate && c.tools.toast?.getBoundingClientRect().width > 0 &&
    !c.isLoaded(original), "same URL, workspace and container offers to use a sleeping duplicate");
  c.tools.toast.querySelector("button").click();
  check(original.selected && (!duplicate.isOpen || duplicate.closing) && otherContainer.isOpen &&
    otherWorkspace.isOpen, "accepting the offer closes only the new copy");
  const kept = open(url, 1);
  await wait(25);
  c.tools.toast.lastElementChild.click();
  check(kept.selected && original.isOpen && !c.tools.toast, "Keep both dismisses the notice without closing tabs");
  const background = b.addTrustedTab(url, { userContextId: 1, inBackground: true, skipAnimation: true });
  await wait(25);
  check(kept.selected && !c.tools.toast, "a duplicate in the background does not interrupt the current tab");
  c.select(background);
  await wait(25);
  check(c.tools.offerTab === background, "the background offer waits until the copy is selected");
  const offer = c.tools.toast.querySelector("button");
  const older = c.tools.match(background, url).other;
  c.moveTabsToWorkspace([older], "ws4");
  offer.click();
  check(background.selected && older.isOpen, "a stale duplicate offer cannot close a tab after a move");
  await checkDuplicateLinks(win, c, check, wait, base);

  const snapshots = c.snapshots;
  const ws = store.getWorkspace("ws6");
  ws.icon = "📚";
  ws.containerId = 1;
  ws.rules = [{ type: "glob", pattern: "https://library.invalid/*" }];
  const folder = b.addTabGroup([end, sibling], { label: "Research", color: "blue", insertBefore: end });
  c.select(end);
  const nested = child("in-folder");
  await wait();
  check(nested.group === folder && tree.parent(nested) === end, "links nest inside native folders");
  c.select(nested);
  const routed = b.addTrustedTab("https://example.invalid/work-nested", {
    relatedToCurrent: true, inBackground: true, skipAnimation: true,
  });
  check(!routed.group && !tree.parent(routed) && store.getTabWorkspace(routed) === "ws2" &&
    routed.userContextId === 2 && nested.selected && nested.group === folder &&
    tree.parent(nested) === end, "rules route only the new child out of a nested folder");
  c.select(end);
  tree.toggle(end);
  c.select(otherWorkspace);
  folder.collapsed = true;
  const [pin] = c.openTabs([{ url: "https://pin.invalid/", title: "Pin" }], { wsId: ws.id });
  b.pinTab(pin);
  const source = c.orderedTabs(ws.id);
  const before = await snapshots.list();
  const menu = win.document.getElementById("sine-workspaces-menu");
  strip.menuTargetWs = ws.id;
  menu.querySelector('[label="Save workspace snapshot…"]').doCommand();
  const panel = c.tools.panel;
  const name = "Test snapshot " + Date.now();
  panel.querySelector("input").value = name;
  panel.querySelector(".sine-ws-actions button").click();
  for (let n = 0; panel.inert && n < 100; n++) await wait(10);
  const saved = (await snapshots.list()).find(item => item.name === name);
  check(!panel.open && saved?.count === source.length, "workspace menu saves every tab to a named snapshot");
  // Keep the synthetic workspaces out of the test profile's real config.
  const path = PathUtils.join(PathUtils.profileDir, "chrome", "sine-mods",
    "sine-workspaces", "config", "workspaces.json");
  const previous = await IOUtils.exists(path) ? await IOUtils.read(path) : null;
  try {
    await IOUtils.makeDirectory(PathUtils.parent(path), { createAncestors: true });
    const data = await IOUtils.readJSON(snapshots.path(saved.file));
    check(data.tabs.some(t => t.url === "https://pin.invalid/") && !c.isLoaded(pin),
      "saving a lazy pinned tab retains its URL without loading it");
    const invalid = t => {
      try { snapshots.validate({ ...data, tabs: [{ ...data.tabs[0], ...t }] }); }
      catch { return true; }
      return false;
    };
    check(invalid({ url: "javascript:void(0)" }) && invalid({ userContextId: 999999 }) &&
      invalid({ pinned: false, parent: 0 }), "restore rejects unsafe URLs, missing containers and cycles");
    const add = store.addWorkspace;
    store.addWorkspace = async () => { throw new Error("read-only"); };
    const count = b.tabs.length;
    let failed = false;
    try { await snapshots.restore(saved.file); }
    catch (e) { failed = e.message === "read-only"; }
    finally { store.addWorkspace = add; }
    check(failed && b.tabs.length === count && otherWorkspace.selected,
      "failed workspace writes roll back staged tabs and preserve selection");
    await store.save();
    c.switchTo("ws0");
    strip.openManage();
    const editor = b.selectedBrowser;
    for (let i = 0; i < 100 && !editor.contentDocument?.querySelector("header .primary"); i++) await wait(20);
    const doc = editor.contentDocument;
    check(doc?.querySelector("header .primary"), "Manage opens the existing workspace configuration");
    c.select(otherWorkspace);
    await snapshots.library();
    const library = c.tools.panel;
    const row = [...library.querySelectorAll(".sine-ws-actions")].find(r => r.firstChild.title === name);
    row.querySelector("button").click();
    for (let n = 0; library.inert && n < 100; n++) await wait(10);
    if (library.open) throw new Error(library.querySelector("footer").textContent);
    const copy = store.getWorkspace(c.activeId);
    const restored = c.orderedTabs(copy.id);
    const savedConfig = await IOUtils.readJSON(path);
    check(copy.id !== ws.id && savedConfig.workspaces.at(-1).id === copy.id &&
      copy.icon === ws.icon && copy.containerId === 1 && !copy.rules.length &&
      source.every((tab, i) => c.orderedTabs(ws.id)[i] === tab) && restored.length === source.length,
      "Restore copy persists a new workspace without changing the source or duplicating rules");
    const twin = tab => restored[source.indexOf(tab)];
    check(twin(otherWorkspace).selected && twin(otherWorkspace).userContextId === 1 &&
      twin(pin).pinned && twin(pin).index < twin(end).index, "restored selection, containers and pins match");
    check(twin(end).group?.label === "Research" && twin(end).group.color === "blue" &&
      twin(end).group.collapsed && twin(end).group !== folder && twin(sibling).group === twin(end).group &&
      tree.parent(twin(nested)) === twin(end) && tree.folded(twin(end)) && tree.hidden(twin(nested)) &&
      !c.isLoaded(twin(nested)), "restored folder, tree, folds and sleeping descendants are independent");
    doc.querySelector("header .primary").click();
    for (let i = 0; i < 100 && !doc.getElementById("status").textContent; i++) await wait(20);
    check(doc.getElementById("status").textContent.includes("Saved") &&
      (await IOUtils.readJSON(path)).workspaces.at(-1).id === copy.id,
      "saving a previously open Manage page preserves the restored workspace");
  } finally {
    await snapshots.remove(saved.file);
    if (previous) await IOUtils.write(path, previous);
    else await IOUtils.remove(path, { ignoreAbsent: true });
  }
  check((await snapshots.list()).length === before.length, "deleting a snapshot leaves the others untouched");
  c.moveTabsToWorkspace(tree.branch(end), "ws5");
  await wait();
  check(folder.tabs.length === 1 && sibling.group === folder && !end.group && !nested.group &&
    nested.index === end.index + 1 && tree.parent(nested) === end && tree.folded(end),
    "moving a branch out of a folder preserves the branch order and leaves the folder behind");

  const { WorkspacesController } = ChromeUtils.importESModule("chrome://sine-workspaces/content/src/engine.sys.mjs");
  const openWindow = async isPrivate => {
    const other = win.OpenBrowserWindow({ private: isPrivate });
    for (let n = 0; !other.gBrowserInit?.delayedStartupFinished && n < 200; n++) await wait(25);
    const controller = new WorkspacesController(other);
    controller.init();
    other.__sineWorkspacesAPI = { controller };
    return controller;
  };
  const remote = await openWindow(false);
  const priv = await openWindow(true);
  try {
    const address = base + "/remote-window/unique";
    const [normalTab] = remote.openTabs([{ url: address }], { wsId: "ws7" });
    const [privateTab] = priv.openTabs([{ url: address }], { wsId: "ws7" });
    const results = c.tools.entries().filter(item => item.url === address);
    check(results.length === 1 && results[0].tab === normalTab && !priv.snapshots.available &&
      !(await priv.snapshots.list()).length && !priv.tools.match(privateTab, address),
      "private windows stay out of normal search, duplicate offers and snapshots");
    c.tools.search();
    const field = c.tools.panel.querySelector("input");
    field.value = "/remote-window/";
    field.dispatchEvent(new win.Event("input"));
    field.dispatchEvent(new win.KeyboardEvent("keydown", { key: "Enter" }));
    check(normalTab.selected && remote.activeId === "ws7" && !priv.isLoaded(privateTab),
      "global search opens the result in its owning window");
  } finally {
    for (const controller of [priv, remote]) {
      controller.destroy();
      controller.win.close();
    }
  }
}

// Use a fully loaded page and Firefox's actual new-tab and external-link paths.
async function checkDuplicateLinks(win, c, check, wait, base) {
  const b = win.gBrowser;
  const target = base + "/article";
  const prior = b.selectedTab;
  const open = url => win.openTrustedLinkIn(url, "tab", { relatedToCurrent: true, inBackground: false });
  const external = url => win.browserDOMWindow.openURI(
    Services.io.newURI(url), null, Ci.nsIBrowserDOMWindow.OPEN_DEFAULTWINDOW,
    Ci.nsIBrowserDOMWindow.OPEN_EXTERNAL, Services.scriptSecurityManager.getSystemPrincipal()
  );
  const typed = async url => {
    win.BrowserCommands.openTab();
    await wait();
    win.gURLBar.value = url;
    win.gURLBar.handleCommand();
  };
  const loaded = async (url, previous = null) => {
    for (let i = 0; i < 200; i++) {
      if (b.selectedTab !== previous && b.selectedBrowser.currentURI.spec === url &&
          !b.selectedBrowser.webProgress.isLoadingDocument) {
        await wait(25);
        return b.selectedTab;
      }
      await wait(20);
    }
    throw new Error("Duplicate test page did not load");
  };
  win.openTrustedLinkIn(target, "tab", { userContextId: 1, inBackground: false });
  const inContainer = await loaded(target);
  external(target);
  const source = await loaded(target, inContainer);
  check(inContainer.userContextId === 1 && source.userContextId === 0 && !c.tools.toast,
    "external link in the workspace default ignores an open tab in another container");
  for (const [label, send, path] of [
    ["new tab", open, "/article"], ["Ctrl+T and address bar", typed, "/article"],
    ["external link", external, "/article"],
    ["redirected new tab", open, "/redirect"], ["redirected external link", external, "/redirect"],
  ]) {
    await send(base + path);
    const copy = await loaded(target, source);
    const button = c.tools.toast?.querySelector("button");
    const r = button?.getBoundingClientRect();
    check(copy !== source && c.tools.offerTab === copy && r?.width > 0 &&
      win.document.elementFromPoint(r.x + r.width / 2, r.y + r.height / 2) === button,
      label + " shows a clickable duplicate offer for the active page");
    c.tools.toast.lastElementChild.click();
    win.openTrustedLinkIn(base + "/another", "current");
    await loaded(base + "/another");
    win.openTrustedLinkIn(target, "current");
    await loaded(target);
    check(!c.tools.toast, label + " does not repeat the offer on later navigation");
    c.select(source);
    b.removeTab(copy, { animate: false, skipSessionStore: true });
  }
  c.select(prior);
  b.removeTab(source, { animate: false, skipSessionStore: true });
  b.removeTab(inContainer, { animate: false, skipSessionStore: true });
}
