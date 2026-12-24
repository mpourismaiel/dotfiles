// Test entry point for the Sine autoconfig hook, registered only by run-firefox.py.
// Load repository modules directly. Run a second process to check session restore.
if (Services.env.get("SINE_WORKSPACES_TEST") === PathUtils.profileDir &&
    PathUtils.filename(PathUtils.profileDir) === "sine-workspaces-test") {
  Services.prefs.setBoolPref("browser.dom.window.dump.enabled", true);
  Services.prefs.setBoolPref("sidebar.verticalTabs", true);
  Services.prefs.setBoolPref("privacy.userContext.enabled", true);
  Services.prefs.setBoolPref("browser.tabs.warnOnClose", false);
  Services.prefs.setBoolPref("browser.tabs.insertAfterCurrent", false);
  Services.prefs.setBoolPref("browser.aboutwelcome.enabled", false);
  Services.prefs.setBoolPref("browser.shell.checkDefaultBrowser", false);
  // Layout checks measure rows straight after a switch. switching.sys.mjs
  // turns motion back on for its own checks.
  Services.prefs.setIntPref("ui.prefersReducedMotion", 1);
  const restart = Services.env.get("SINE_WORKSPACES_RESTART") === "1";
  const resetAppearance = () => {
    for (const key of ["appearance", "rounded-websites", "container-indicator", "font.follow-theme", "font.size", "font.family",
      "pins.style", "pins.columns", "pins.size", "live-tabs"]) {
      Services.prefs.clearUserPref("sine-workspaces." + key);
    }
    for (const pref of Services.prefs.getChildList("sine-workspaces.palette.")) Services.prefs.clearUserPref(pref);
  };
  Services.prefs.setIntPref("browser.startup.page", restart ? 3 : 0);
  Services.prefs.setBoolPref("browser.sessionstore.resume_from_crash", false);
  Services.prefs.setBoolPref("network.captive-portal-service.enabled", false);
  // The .invalid fixtures don't need DNS-error search suggestions. A pending
  // suggestion query can outlive its NetError actor when a test window closes.
  Services.prefs.setBoolPref("browser.netError.searchCTA.enabled", false);
  Services.obs.addObserver(function start(win, topic) {
    Services.obs.removeObserver(start, topic);
    win.setTimeout(async () => {
      try {
        const load = name => ChromeUtils.importESModule(
          "chrome://sine-workspaces/content/src/" + name + ".sys.mjs"
        );
        const Store = load("store").default;
        const { WorkspacesController } = load("engine");
        const { WorkspacesStrip } = load("strip");
        const { WorkspacesShortcuts } = load("shortcuts");
        const { run } = ChromeUtils.importESModule("chrome://userscripts/content/workspaces.sys.mjs");
        const b = win.gBrowser;
        if (!b.tabContainer.verticalMode) throw new Error("Vertical tabs are disabled");
        const sheet = Cc["@mozilla.org/content/style-sheet-service;1"].getService(Ci.nsIStyleSheetService);
        sheet.loadAndRegisterSheet(Services.io.newURI(
          "chrome://sine-workspaces/content/styles/workspaces.css"
        ), sheet.USER_SHEET);
        Store._config = Store._normalize({
          workspaces: Array.from({ length: 8 }, (_, i) => ({ id: "ws" + i })),
        });
        if (restart) {
          Services.prefs.setIntPref("browser.startup.page", 0);
          const c = new WorkspacesController(win);
          c.init();
          const restoredStrip = new WorkspacesStrip(win, c);
          restoredStrip.build();
          const chrome = win.document.documentElement;
          if (chrome.dataset.sineLook !== "porcelain-dark" || !chrome.hasAttribute("sine-rounded") ||
              chrome.dataset.sinePalette !== "iris" || chrome.dataset.sineFont !== "plex" ||
              chrome.style.getPropertyValue("--sw-font-size") !== "15px" ||
              chrome.dataset.sinePins !== "filled" || chrome.style.getPropertyValue("--sw-pin-columns") !== "4" ||
              chrome.style.getPropertyValue("--sw-pin-min") !== "48px" ||
              chrome.getAttribute("sine-container-indicator") !== "circle" || !win.document.querySelector(".sw-heading") ||
              load("store").Appearance.liveTabs !== "capture") {
            throw new Error("Missing appearance after restart");
          }
          dump("SW PASS Firefox restart restores the profile appearance\n");
          const [root, child, anchor] = c.orderedTabs("ws7");
          if (c.activeId !== "ws7" || c.viewing || c.count("ws3")) throw new Error("A view survived the restart");
          dump("SW PASS quitting while viewing restores the selected page with its workspace\n");
          if (!c.superPins.has(child) || !restoredStrip.media.section.querySelector("[data-super-pinned]")) {
            throw new Error("Missing super-pin after Firefox restart");
          }
          dump("SW PASS Firefox restores a super-pin on a sleeping nested tab\n");
          if (!anchor?.selected || !c.tree.folded(root) || c.tree.parent(child) !== root ||
              !child.hidden || c.isLoaded(child) || root.hidden) {
            throw new Error("Missing parked branch after Firefox restart " + JSON.stringify(b.tabs.map(t =>
              [Store.getTabWorkspace(t), Store.treeData(t), t.selected, t.hidden, c.isLoaded(t), c.tools.url(t)])));
          }
          c.tree.toggle(root);
          if (child.hidden || c.isLoaded(child)) throw new Error("Restarted branch did not unfold lazily");
          c.tree.toggle(root);
          restoredStrip.media.section.querySelector("[data-super-pinned] .sine-live-jump").click();
          if (!child.selected || child.hidden || c.tree.folded(root)) throw new Error("Restored super-pin did not reveal its tab");
          dump("SW PASS a restored super-pin opens the original tab inside a parked branch\n");
          if (Store.nickname(root) !== "Saved parent") throw new Error("Missing nickname after restart");
          dump("SW PASS Firefox restart restores the parked tab's nickname\n");
          restoredStrip.destroy();
          c.destroy();
          resetAppearance();
          dump("SW PASS Firefox restart restores parked trees, workspace and selection\nSW DONE\n");
          Services.startup.quit(Ci.nsIAppStartup.eForceQuit);
          return;
        }
        // Firefox restores pinned fixtures even when session restore is off.
        const start = b.addTrustedTab("about:blank", { skipAnimation: true });
        b.selectedTab = start;
        for (const tab of [...b.tabs]) {
          if (tab !== start) b.removeTab(tab, { animate: false, skipSessionStore: true });
        }
        Store.setLastActiveId("ws0");
        resetAppearance();
        const controller = new WorkspacesController(win);
        const strip = new WorkspacesStrip(win, controller);
        const shortcuts = new WorkspacesShortcuts(win, controller);
        const { addTab, removeTab } = b;
        controller.init();
        strip.build();
        shortcuts.attach();
        dump("SW START Firefox " + Services.appinfo.version + " with vertical tabs\n");
        const { runViewing } = ChromeUtils.importESModule("chrome://userscripts/content/viewing.sys.mjs");
        await runViewing(win, controller, strip, Store);
        await run(win, controller, strip, Store);
        const { runFeatures } = ChromeUtils.importESModule("chrome://userscripts/content/features.sys.mjs");
        await runFeatures(win, controller, strip, Store);
        const { runTabDisplay } = ChromeUtils.importESModule("chrome://userscripts/content/tab-display.sys.mjs");
        await runTabDisplay(win, controller, Store);
        const { runLiveIcons } = ChromeUtils.importESModule("chrome://userscripts/content/live-icons.sys.mjs");
        await runLiveIcons(win, controller, strip);
        const { runAppearance } = ChromeUtils.importESModule("chrome://userscripts/content/appearance.sys.mjs");
        await runAppearance(win, controller, strip);
        const { runSwitching } = ChromeUtils.importESModule("chrome://userscripts/content/switching.sys.mjs");
        await runSwitching(win, controller, strip);
        const { runMedia } = ChromeUtils.importESModule("chrome://userscripts/content/media.sys.mjs");
        await runMedia(win, controller, strip);
        const { runTreeDrag } = ChromeUtils.importESModule("chrome://userscripts/content/tree-drag.sys.mjs");
        await runTreeDrag(win, controller, strip);
        // Firefox prunes empty new-tab pages from a saved session.
        const base = Services.env.get("SW_DUPLICATE_URL");
        const [root, anchor] = controller.openTabs([
          { url: base + "/session/parent" }, { url: "about:robots" },
        ], { wsId: "ws7" });
        controller.select(root);
        Store.setNickname(root, "Saved parent");
        for (const t of [...b.tabs]) {
          if (t !== root && t !== anchor) b.removeTab(t, { animate: false, skipSessionStore: true });
        }
        const child = b.addTrustedTab(base + "/session/child", {
          relatedToCurrent: true, inBackground: true, skipAnimation: true,
        });
        controller.select(anchor);
        // SessionStore drops a tab whose page it hasn't heard of yet, so wait
        // for all three pages and collect their history before parking.
        const { TabStateFlusher } = ChromeUtils.importESModule(
          "moz-src:///browser/components/sessionstore/TabStateFlusher.sys.mjs"
        );
        for (const [tab, url] of [[root, base + "/session/parent"], [child, base + "/session/child"],
          [anchor, "about:robots"]]) {
          const browser = tab.linkedBrowser;
          const loaded = () => browser.currentURI.spec === url && !browser.webProgress.isLoadingDocument;
          for (let i = 0; i < 1500 && !loaded(); i++) await new Promise(resolve => win.setTimeout(resolve, 20));
          if (!loaded()) throw new Error("Session fixture page did not load: " + url);
          await TabStateFlusher.flush(browser);
        }
        controller.tree.unload(root, true);
        controller.setSuperPinned([controller.tree.branch(root)[1]], true);
        Services.prefs.setStringPref("sine-workspaces.appearance", "porcelain-dark");
        Services.prefs.setStringPref("sine-workspaces.palette.porcelain-dark", "iris");
        Services.prefs.setBoolPref("sine-workspaces.font.follow-theme", false);
        Services.prefs.setStringPref("sine-workspaces.font.family", "plex");
        Services.prefs.setIntPref("sine-workspaces.font.size", 15);
        Services.prefs.setStringPref("sine-workspaces.pins.style", "filled");
        Services.prefs.setIntPref("sine-workspaces.pins.columns", 4);
        Services.prefs.setIntPref("sine-workspaces.pins.size", 48);
        Services.prefs.setBoolPref("sine-workspaces.rounded-websites", true);
        Services.prefs.setStringPref("sine-workspaces.container-indicator", "circle");
        Services.prefs.setStringPref("sine-workspaces.live-tabs", "capture");
        Services.prefs.setIntPref("browser.startup.page", 3);
        // Quit from a view. The restart below must bring back the page itself.
        controller.switchTo("ws3");
        if (!controller.viewing || !anchor.selected || controller.count("ws3")) throw new Error("Missing view before quitting");
        shortcuts.detach();
        strip.destroy();
        controller.destroy();
        if (win.document.querySelector(".sine-live-tabs")) throw new Error("Live Tabs survived strip teardown");
        if (b.addTab !== addTab || b.removeTab !== removeTab) {
          throw new Error("Browser methods were not restored");
        }
        dump("SW DONE\n");
      } catch (e) {
        resetAppearance();
        dump("SW FAIL " + e + "\n" + e.stack + "\n");
      }
      Services.startup.quit(Ci.nsIAppStartup.eForceQuit);
    }, 750);
  }, "browser-delayed-startup-finished");
}
