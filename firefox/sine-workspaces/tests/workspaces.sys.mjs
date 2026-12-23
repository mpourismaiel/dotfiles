// Native Firefox regression cases. Run only with the isolated test runner.
export async function run(win, c, strip, store) {
  const b = win.gBrowser;
  const wait = (ms = 0) => new Promise(resolve => win.setTimeout(resolve, ms));
  const check = (condition, label) => {
    if (!condition) throw new Error(label);
    dump("SW PASS " + label + "\n");
  };
  const asleep = t => t.hasAttribute("pending") && !t.linkedPanel;
  const fresh = (id = c.activeId) => c.newTabInWorkspace(id, { select: false });
  // An ordinary page. Unloaded, it must not pass for a reusable New Tab.
  const page = (id = c.activeId) => c.openTabs([{ url: "https://page.invalid/" }], { wsId: id, lazy: false })[0];
  const close = t => b.removeTab(t, { animate: false });
  const discard = t => b.discardBrowser(t, { forceDiscard: true });

  const home = b.selectedTab;
  const chips = [...strip.strip.children];
  c.switchTo("ws1");
  check(home.selected && c.viewing && !c.count("ws1"), "empty workspace opens without a tab");
  const first = page();
  const second = page();
  b.selectedTab = first;
  check(!c.viewing && home.hidden, "selecting a tab there hides the previous page");
  c.switchTo("ws0");
  check(discard(first) && asleep(first), "fixture has a discarded remembered tab");
  c.switchTo("ws1");
  check(b.selectedTab === second && asleep(first), "loaded neighbor beats unloaded memory");
  c.switchTo("ws0");
  check(discard(second), "fixture has no loaded tabs in the destination");
  c.switchTo("ws1");
  check(asleep(first) && asleep(second) && home.selected && c.viewing && c.count("ws1") === 2,
    "all-unloaded switch opens nothing and wakes nothing");
  const fallback = c.newTabInWorkspace("ws1");
  check(fallback.selected && !fallback.group && c.count("ws1") === 3 &&
    store.getTabWorkspace(fallback) === "ws1", "an explicit new tab stands alone");
  c.switchTo("ws0");
  c.switchTo("ws1");
  check(b.selectedTab === fallback && c.count("ws1") === 3, "return visit reuses the open tab");

  const middle = fresh();
  const after = fresh();
  const far = fresh();
  b.selectedTab = middle;
  close(middle);
  check(b.selectedTab === after, "close chooses next before previous");
  const last = fresh();
  check(discard(far), "next tab discarded after selection");
  close(after);
  check(b.selectedTab === last && asleep(far), "close skips discarded next tab");
  close(last);
  check(b.selectedTab === fallback && asleep(far), "close scans backward when no next tab qualifies");
  close(fallback);
  check([first, second, far].every(asleep) && c.activeId === "ws1" &&
    c.count("ws1") === 4, "close with only unloaded peers creates a new tab");
  const current = b.selectedTab;
  close(first);
  check(b.selectedTab === current && asleep(second), "background close keeps selection");
  c.switchTo("ws0");
  close(home);
  check(c.activeId === "ws0" && b.selectedTab !== home && c.count("ws0") === 1 &&
    current.hidden, "closing the only workspace tab preserves other workspaces");
  await wait();

  const ctrlT = async () => {
    win.BrowserCommands.openTab();
    await wait();
    return b.selectedTab;
  };
  const src = b.selectedTab;
  const right = fresh();
  const blank = await ctrlT();
  check(blank !== src && blank.index === src.index + 1 && right.index === blank.index + 1,
    "native Ctrl+T inserts after the current tab without an opener");
  close(blank);

  const pin = fresh();
  b.pinTab(pin);
  const group = b.addTabGroup([src, right], { label: "Keep me" });
  b.selectedTab = pin;
  const front = await ctrlT();
  check(c.orderedTabs("ws0")[1] === front && !front.group,
    "pinned source inserts before the first folder");
  close(front);
  b.selectedTab = src;
  const local = await ctrlT();
  check(local.group === group && local.index === src.index + 1, "local Ctrl+T stays beside its grouped source");
  close(local);
  b.selectedTab = src;

  const intact = () => group.isConnected && group.tabs.length === 2 &&
    group.tabs[0] === src && group.tabs[1] === right &&
    [src, right].every(t => store.getTabWorkspace(t) === "ws0");
  const target = store.getWorkspace("ws2");
  target.containerId = 2;
  target.rules = [
    { pattern: "https://example.invalid/work*" },
    { pattern: "about:robots" },
  ];
  store.getWorkspace("ws3").rules = [
    { pattern: "https://example.invalid/other*" },
    { pattern: "about:license" },
  ];
  const link = (path, background = true) => {
    const t = b.addTrustedTab("https://example.invalid/" + path, {
      relatedToCurrent: true, inBackground: background, skipAnimation: true,
    });
    if (!background) b.selectedTab = t;
    return t;
  };
  const bg = link("work");
  await wait();
  check(intact() && !bg.group && bg.hidden && bg.userContextId === 2 &&
    store.getTabWorkspace(bg) === "ws2" && b.selectedTab === src,
    "background link opens in its destination container without moving the folder");
  const fg = link("other", false);
  await wait();
  check(intact() && !fg.group && c.activeId === "ws3" &&
    b.selectedTab === fg && !fg.hidden, "workspace-only foreground route follows just the link");
  c.switchTo("ws0");
  check(src.selected && !group.hidden, "return to the original folder restores its source");

  const navigate = async (tab, url, wsId) => {
    tab.linkedBrowser.loadURI(Services.io.newURI(url), {
      triggeringPrincipal: Services.scriptSecurityManager.getSystemPrincipal(),
    });
    for (let i = 0; i < 120 && c.activeId !== wsId; i++) await wait(25);
  };
  store.getWorkspace("ws0").containerId = 1;
  const typed = await ctrlT();
  check(typed.userContextId === 1 && typed.group === group, "new blank uses workspace default container");
  await navigate(typed, "about:robots", "ws2");
  check(c.activeId === "ws2" && b.selectedTab.userContextId === 2 && !b.selectedTab.group &&
    intact(), "first typed URL can override a default container without moving the folder");
  c.switchTo("ws0");
  check(src.selected, "first navigation remembers the source when a container changes");
  const moved = await ctrlT();
  await navigate(moved, "about:license", "ws3");
  check(c.activeId === "ws3" && moved.selected && !moved.group && intact(),
    "late workspace-only rule detaches only the new tab");

  Services.prefs.setBoolPref("browser.tabs.insertAfterCurrent", true);
  c.switchTo("ws0");
  check(src.selected, "first navigation remembers the source when only the workspace changes");
  const same = link("local");
  check(same.group === group && same.index === src.index + 1,
    "local link follows the source inside its folder");
  c.switchTo("ws3");
  check(group.hidden && same.hidden && pin.hasAttribute("sine-ws-hidden"),
    "switching hides the folder and pins together");
  close(same);
  check(c.activeId === "ws3" && intact(), "closing a hidden folder member preserves focus and siblings");
  c.switchTo("ws0");
  const routed = link("work-foreground", false);
  check(intact() && routed.selected && routed.userContextId === 2 &&
    !routed.group && c.activeId === "ws2", "foreground container rule bypasses implicit grouping");
  c.switchTo("ws0");

  const explicit = b.addTrustedTab("https://example.invalid/work-explicit", {
    relatedToCurrent: true, userContextId: 3, inBackground: true,
  });
  check(explicit.userContextId === 3 && !explicit.group && explicit.hidden && intact(),
    "explicit link container wins over the workspace default");
  const ext = b.addTrustedTab("https://example.invalid/work-external", {
    fromExternal: true, userContextId: 3, inBackground: true,
  });
  await wait();
  check(ext.selected && ext.userContextId === 2 && !ext.group && intact(),
    "external link follows its rule despite Firefox's guessed container");

  c.switchTo("ws0");
  const sticky = await ctrlT();
  c.moveTabsToWorkspace([sticky], "ws4");
  check(sticky.hidden && right.selected && intact(),
    "moving the current tab selects its next neighbor and leaves the folder in place");
  c.switchTo("ws4");
  await navigate(sticky, "about:robots", "ws4");
  for (let i = 0; i < 100 && sticky.linkedBrowser?.currentURI.spec !== "about:robots"; i++) {
    await wait(20);
  }
  await wait();
  check(sticky.linkedBrowser?.currentURI.spec === "about:robots" &&
    store.getTabWorkspace(sticky) === "ws4" && c.activeId === "ws4",
    "manual workspace moves survive the first matching navigation");
  c.switchTo("ws0");
  b.selectedTab = src;
  const [lazy] = c.openTabs([{ url: "https://example.invalid/work-scripted" }], { wsId: "ws5" });
  c.emit();
  check(!lazy.group && asleep(lazy) && lazy.hidden && src.selected && intact(),
    "scripted lazy open stays out of the selected folder and keeps focus");
  c.switchTo("ws5");
  check(asleep(lazy) && src.selected && c.viewing && c.count("ws5") === 1,
    "a workspace with one sleeping page opens for viewing");
  const anchor = await ctrlT();
  check(!anchor.group && intact() && store.getTabWorkspace(anchor) === "ws5" && c.count("ws5") === 2,
    "Ctrl+T there is ungrouped even with insertAfterCurrent enabled");
  const following = page();
  const reordered = page();
  b.moveTabAfter(reordered, anchor);
  close(anchor);
  check(reordered.selected && !following.selected, "close respects a last-moment reorder");
  c.switchTo("ws0");
  c.unloadWorkspace("ws5");
  check(asleep(reordered) && asleep(following), "workspace unload discards background peers");
  for (let i = 0; i < 10; i++) c.switchTo(i % 2 ? "ws0" : "ws5");
  check([lazy, reordered, following].every(asleep) && c.count("ws5") === 3 &&
    src.selected && intact(), "rapid switching never wakes lazy tabs or opens new ones");
  check(chips.every((chip, i) => chip === strip.strip.children[i] &&
    chip.hasAttribute("active") === (i === 0) &&
    Number(chip.lastElementChild.getAttribute("value")) === c.count("ws" + i)),
    "chip identity, active state and all counts survive switches and edits");

  win.dispatchEvent(new win.KeyboardEvent("keydown", {
    code: "Digit6", ctrlKey: true, shiftKey: true, cancelable: true,
  }));
  check(c.activeId === "ws5" && asleep(lazy), "workspace shortcut keeps discarded tabs asleep");
  win.dispatchEvent(new win.KeyboardEvent("keydown", {
    code: "Digit1", ctrlKey: true, cancelable: true,
  }));
  check(lazy.selected && lazy.linkedPanel, "explicit tab shortcut can wake an unloaded tab");
}
