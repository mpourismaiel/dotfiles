// ==UserScript==
// @ignorecache
// ==/UserScript==
//
// sine-workspaces — dev self-test. Only runs when the pref
// `sine-workspaces.selftest` is true. Exercises the strip + engine end-to-end
// and logs each step, so behavior can be verified from the terminal without a
// screenshot. Not loaded in normal use.

import Store from "./store.sys.mjs";

const P = "[sine-workspaces:selftest]";

function visibleCount(gBrowser) {
  return [...gBrowser.tabs].filter(
    (t) => !t.hidden && !t.hasAttribute("sine-ws-hidden")
  ).length;
}

function snapshot(controller) {
  const counts = {};
  for (const ws of Store.workspaces) counts[ws.id] = controller.count(ws.id);
  return {
    active: controller.activeId,
    totalTabs: controller.gBrowser.tabs.length,
    visible: visibleCount(controller.gBrowser),
    counts,
  };
}

export function runSelfTest(win, controller, strip) {
  try {
    const doc = win.document;
    const el = doc.getElementById("sine-workspaces-strip");

    // 1. Strip placement.
    if (!el) {
      console.error(`${P} FAIL: strip element not found in DOM`);
    } else {
      const host = el.parentNode;
      const kids = [...host.children].map((c) => c.id || c.tagName);
      console.log(
        `${P} strip OK — host=${host.id}, chips=${el.children.length}, ` +
          `prev=${el.previousElementSibling?.id}, next=${el.nextElementSibling?.id}`
      );
      console.log(`${P} host order: ${kids.join(", ")}`);
      console.log(
        `${P} chip labels: ${[...el.children].map((c) => c.getAttribute("tooltiptext")).join(" | ")}`
      );
    }

    // 2. Initial state.
    console.log(`${P} initial ${JSON.stringify(snapshot(controller))}`);

    const wss = Store.workspaces;
    if (wss.length < 2) {
      console.log(`${P} only one workspace; skipping switch test`);
      return;
    }

    // 3. Switch to the 2nd workspace. An empty one opens for viewing, without a tab.
    const targetId = wss[1].id;
    const before = win.gBrowser.tabs.length;
    controller.switchTo(targetId);
    const afterSwitch = snapshot(controller);
    console.log(`${P} after switchTo(${targetId}) ${JSON.stringify(afterSwitch)}`);
    const ok1 =
      afterSwitch.active === targetId &&
      afterSwitch.visible === afterSwitch.counts[targetId] &&
      win.gBrowser.tabs.length === before &&
      (afterSwitch.visible >= 1 || controller.viewing);
    console.log(`${P} switch+isolation ${ok1 ? "PASS" : "FAIL"}`);

    // 4. Switch back to the first workspace; its tabs should reappear.
    const firstId = wss[0].id;
    controller.switchTo(firstId);
    const afterBack = snapshot(controller);
    console.log(`${P} after switchTo(${firstId}) ${JSON.stringify(afterBack)}`);
    const ok2 =
      afterBack.active === firstId &&
      afterBack.visible === afterBack.counts[firstId];
    console.log(`${P} switch-back ${ok2 ? "PASS" : "FAIL"}`);

    // 5. Pinned-tab isolation: pin a tab in the first workspace, switch away,
    //    and confirm it is hidden (this is the case gBrowser.hideTab can't do).
    let ok3 = true;
    const firstTabs = controller.orderedTabs(firstId);
    const pin = firstTabs.find((t) => !t.pinned);
    if (pin) {
      win.gBrowser.pinTab(pin);
      const p = pin.parentNode;
      console.log(
        `${P} pinned ancestry: parent=#${p?.id || "?"}.${p?.className || ""} ` +
          `grandparent=#${p?.parentNode?.id || "?"}`
      );
      controller.switchTo(targetId);
      const hidden = pin.hasAttribute("sine-ws-hidden");
      ok3 = hidden;
      console.log(`${P} pinned-tab hidden after switch: ${hidden} ${ok3 ? "PASS" : "FAIL"}`);
      controller.switchTo(firstId);
      win.gBrowser.unpinTab(pin);
    } else {
      console.log(`${P} pinned-tab test skipped (no eligible tab)`);
    }

    // 6. Verify that a fully unloaded workspace opens no tab and wakes nothing
    // but a New Tab it already had.
    controller.switchTo(firstId);
    const originals = controller.orderedTabs(targetId);
    for (const tt of originals) {
      if (!tt.selected) {
        try { win.gBrowser.discardBrowser(tt); } catch (_e) { /* ignore */ }
      }
    }
    controller.switchTo(targetId);
    const s6 = snapshot(controller);
    const selected = win.gBrowser.selectedTab;
    const ok4 = s6.active === targetId && s6.counts[targetId] === originals.length &&
      controller.viewing !== originals.includes(selected) &&
      originals.every(t => t === selected || !controller.isLoaded(t));
    console.log(`${P} unloaded-switch ${JSON.stringify(s6)} ${ok4 ? "PASS" : "FAIL"}`);
    controller.switchTo(firstId);

    // 7. Pinned grid (issues #3/#4): pin 3 tabs, verify container display + sizes.
    const container = win.document.getElementById("pinned-tabs-container");
    while (
      controller.orderedTabs(firstId).filter((t) => !t.pinned).length < 3
    ) {
      controller.newTabInWorkspace(firstId, { select: false });
    }
    const toPin = controller.orderedTabs(firstId).filter((t) => !t.pinned).slice(0, 3);
    toPin.forEach((t) => win.gBrowser.pinTab(t));
    const cs = container ? win.getComputedStyle(container) : null;
    const rects = toPin.map((t) => {
      const r = t.getBoundingClientRect();
      return { w: Math.round(r.width), h: Math.round(r.height) };
    });
    const tcs = toPin[0] ? win.getComputedStyle(toPin[0]) : null;
    console.log(
      `${P} pinned grid: container.display=${cs?.display} flexWrap=${cs?.flexWrap} ` +
        `containerWidth=${Math.round(container?.getBoundingClientRect().width || 0)} ` +
        `tabRects=${JSON.stringify(rects)} ` +
        `tabComputed{width=${tcs?.width} minWidth=${tcs?.minWidth} maxWidth=${tcs?.maxWidth} ` +
        `flexBasis=${tcs?.flexBasis} display=${tcs?.display}}`
    );
    // Container-hide check: unpin all, confirm container computes to display:none.
    toPin.forEach((t) => win.gBrowser.unpinTab(t));
    const csEmpty = container ? win.getComputedStyle(container).display : "?";
    console.log(`${P} pinned container when empty: display=${csEmpty} (want none)`);

    // 8. moveTabsToWorkspace (the drag-drop-onto-chip engine action).
    controller.switchTo(firstId);
    const mv = controller.newTabInWorkspace(firstId, { select: false });
    controller.moveTabsToWorkspace([mv], targetId);
    const movedTag = Store.getTabWorkspace(mv);
    const movedHidden = mv.hasAttribute("sine-ws-hidden");
    const ok5 = movedTag === targetId && movedHidden;
    console.log(`${P} move-tabs: tag=${movedTag} hidden=${movedHidden} ${ok5 ? "PASS" : "FAIL"}`);

    // 9. Tab-group hiding: group 2 tabs in firstId, switch away, verify the group
    //    element computes to display:none (confirms the CSS `tab-group` selector).
    try {
      controller.switchTo(firstId);
      while (controller.orderedTabs(firstId).filter((t) => !t.pinned).length < 2) {
        controller.newTabInWorkspace(firstId, { select: false });
      }
      const gtabs = controller.orderedTabs(firstId).filter((t) => !t.pinned).slice(0, 2);
      let group = null;
      try { group = win.gBrowser.addTabGroup(gtabs, { label: "SW Test" }); }
      catch (e) { console.log(`${P} addTabGroup err: ${e}`); }
      const gEl = group || gtabs[0].group;
      console.log(`${P} group el: tag=${gEl?.tagName} class="${gEl?.className}" tabGroupsApi=${!!win.gBrowser.tabGroups}`);
      controller.switchTo(targetId);
      const gDisp = gEl ? win.getComputedStyle(gEl).display : "?";
      console.log(`${P} group after switch-away: display=${gDisp} (want none)`);
      controller.switchTo(firstId);
      try {
        if (gEl?.ungroupTabs) gEl.ungroupTabs();
        else if (win.gBrowser.removeTabGroup) win.gBrowser.removeTabGroup(gEl);
      } catch (_e) { /* cleanup best-effort */ }
    } catch (e) {
      console.error(`${P} group test threw:`, e);
    }

    // 10. Folders are workspace-bound: a tab from targetId moved into a group in
    //     firstId is retagged to firstId; moving it back to targetId ungroups it.
    let ok6 = false;
    try {
      controller.switchTo(firstId);
      const gtabs = [];
      for (let i = 0; i < 2; i++) gtabs.push(controller.newTabInWorkspace(firstId, { select: false }));
      const stray = controller.newTabInWorkspace(targetId, { select: false });
      const group = win.gBrowser.addTabGroup(gtabs, { label: "SW Bound" });
      win.gBrowser.moveTabToExistingGroup(stray, group);
      const joinedTag = Store.getTabWorkspace(stray);
      const joinedVisible = !stray.hasAttribute("sine-ws-hidden");
      controller.moveTabsToWorkspace([stray], targetId);
      const leftGroup = !stray.group && Store.getTabWorkspace(stray) === targetId;
      ok6 = joinedTag === firstId && joinedVisible && leftGroup;
      console.log(
        `${P} group-bound: joinedTag=${joinedTag} visible=${joinedVisible} ` +
          `leftGroup=${leftGroup} ${ok6 ? "PASS" : "FAIL"}`
      );
      for (const t of [...gtabs, stray]) win.gBrowser.removeTab(t);
    } catch (e) {
      console.error(`${P} group-bound test threw:`, e);
    }

    console.log(`${P} DONE ${ok1 && ok2 && ok3 && ok4 && ok5 && ok6 ? "ALL PASS" : "SOME FAIL"}`);
  } catch (e) {
    console.error(`${P} threw:`, e);
  }
}
