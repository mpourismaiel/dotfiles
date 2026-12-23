// Dispatch Firefox's own drag events in the dedicated profile. Check the
// native flat order and the saved parent links after queued TabMove work.
export async function runTreeDrag(win, c, strip) {
  const b = win.gBrowser;
  const tree = c.tree;
  const host = b.tabContainer;
  const selected = b.selectedTab;
  const sidebar = win.SidebarController._state;
  const expanded = sidebar.launcherExpanded;
  const wait = ms => new Promise(resolve => win.setTimeout(resolve, ms));
  const check = (ok, text) => {
    if (!ok) throw new Error(text);
    dump("SW PASS " + text + "\n");
  };
  sidebar.launcherExpanded = true;
  const tabs = Array.from({ length: 5 }, () => b.addTrustedTab("about:blank",
    { inBackground: true, skipAnimation: true, tabIndex: Infinity, tabGroup: false }));
  const [a, x, y, z, other] = tabs;
  const order = (...expected) => expected.every((t, i) => !i || t.index === expected[i - 1].index + 1);
  const drag = async (source, target, yFraction = .5, gutter = false, cancel = false) => {
    c.select(source);
    const dt = new win.DataTransfer();
    const send = (type, row) => {
      const r = row.getBoundingClientRect();
      const event = new win.DragEvent(type, {
        bubbles: true, cancelable: true, dataTransfer: dt,
        clientX: r.left + (gutter ? 1 : r.width / 2), clientY: r.top + r.height * yFraction,
      });
      // Outside a native folder's left edge the event lands on the outer
      // scrollbox even though it lines up with a tab inside the folder.
      const outer = gutter && row.group && type !== "dragstart" && type !== "dragend";
      (outer ? host.arrowScrollbox : row).dispatchEvent(event);
      return event;
    };
    send("dragstart", source);
    if (!source._dragData) throw new Error("Firefox did not initialize a native drag");
    const over = send("dragover", target);
    const marker = host.querySelector("[sine-drop]")?.getAttribute("sine-drop");
    if (!over.defaultPrevented) throw new Error("Tab drag was not handled");
    if (!cancel) send("drop", target);
    dt.dropEffect = "move";
    send("dragend", source);
    await wait(0);
    if (host.querySelector("[sine-drop]") || host.hasAttribute("movingtab") || source._dragData) {
      throw new Error("Drag cleanup did not finish");
    }
    return marker;
  };
  try {
    await wait(140);
    check(await drag(z, a, .5, false, true) === "nest" && !tree.parent(z) && order(a, x, y, z, other),
      "canceling a drag clears the indicator without changing order");
    const mark = await drag(z, a);
    check(mark === "nest" && tree.parent(z) === a && order(a, z, x, y, other) && !a.group && !z.group,
      "dropping on a row nests a tab without creating a folder");
    await drag(y, z);
    check(tree.parent(y) === z && order(a, z, y, x), "center drops support deeper levels");
    check(await drag(x, z, .1) === "before" && tree.parent(x) === a && order(a, x, z, y),
      "an upper edge inserts a sibling at that position");
    check(await drag(x, z, .9) === "child" && tree.parent(x) === z && order(z, x, y),
      "the first gap in an expanded branch inserts before its existing children");
    check(await drag(x, y, .9) === "after" && tree.parent(x) === z && order(z, y, x),
      "a lower edge reorders siblings in place");
    tree.toggle(z);
    await drag(z, other);
    check(tree.parent(z) === other && tree.parent(y) === z && order(other, z, y, x) &&
      tree.folded(z) && x.hidden && y.hidden, "moving a folded branch carries all its hidden descendants");
    tree.toggle(z);
    check(!await drag(other, x) && !tree.parent(other) && order(other, z, y, x),
      "a parent cannot be dropped into its own descendants");
    check(await drag(z, x, .5, true) === "root-after" && !tree.parent(z) && order(other, z, y, x),
      "the outer gutter promotes a nested branch without splitting it");
    c.select(a);
    tree.toggle(z);
    await drag(a, z, .9);
    check(!tree.parent(a) && tree.folded(z) && x.hidden && order(z, y, x, a),
      "the edge of a folded branch inserts beyond hidden children");
    await drag(a, z);
    check(tree.parent(a) === z && !tree.folded(z) && order(z, a, y, x),
      "nesting opens a folded target and keeps its dragged child visible");
    const group = b.addTabGroup([other], { label: "Existing folder", insertBefore: other });
    await wait(50);
    await drag(z, other);
    check(tabs.every(t => t.group === group) && tree.parent(z) === other && tree.parent(y) === z,
      "a branch can join an existing native folder without losing its tree");
    await drag(z, a, .5, true);
    check(other.group === group && !z.group && !a.group && !tree.parent(z) && tree.parent(a) === z,
      "gutter drops move just the branch outside its folder");
    await drag(y, win.document.getElementById("tabbrowser-arrowscrollbox-periphery"));
    tree.restore();
    check(!tree.parent(y) && y.index > x.index && tree.parent(x) === z,
      "dropping below the list returns a tab to the top level and survives tree restore");

    // Give Firefox a trigger node so that both its context and telemetry
    // handlers see the same tab as the workspace menu.
    const { WorkspaceTabMenu } = ChromeUtils.importESModule("chrome://sine-workspaces/content/src/tabmenu.sys.mjs");
    const actions = new WorkspaceTabMenu(win, c);
    const ctx = win.document.getElementById("tabContextMenu");
    actions.build();
    try {
      b.addToMultiSelectedTabs(y);
      b.addToMultiSelectedTabs(x);
      const trigger = new win.MouseEvent("synthetictrigger", { button: 2 });
      y.dispatchEvent(trigger);
      ctx.openPopup(y, "after_start", 0, 0, true, false, trigger);
      for (let i = 0; i < 50 && ctx.state !== "open"; i++) await wait(20);
      const groupItems = ["context_moveTabToNewGroup", "context_moveTabToGroup", "context_addTabToGroup"];
      check(ctx.state === "open" && groupItems.some(id => win.document.getElementById(id)?.getBoundingClientRect().width) &&
        actions.superPin.getAttribute("label") === "Super-pin 2 tabs", "multi-selection keeps Firefox’s group command beside super-pinning");
      ctx.activateItem(actions.superPin);
      await wait(100);
      check(c.superPins.has(y) && c.superPins.has(x) && strip.media.section.querySelectorAll("[data-super-pinned]").length === 2,
        "the native tab context menu super-pins a multi-selection");
    } finally {
      ctx.hidePopup();
      b.clearMultiSelectedTabs();
      actions.destroy();
    }
  } finally {
    c.select(selected);
    for (const t of tabs) b.removeTab(t, { animate: false, skipSessionStore: true });
    sidebar.launcherExpanded = expanded;
  }
}
