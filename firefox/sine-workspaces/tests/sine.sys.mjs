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
  const restart = Services.env.get("SINE_WORKSPACES_RESTART") === "1";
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
        Store._config = Store._normalize({
          workspaces: Array.from({ length: 8 }, (_, i) => ({ id: "ws" + i })),
        });
        if (restart) {
          Services.prefs.setIntPref("browser.startup.page", 0);
          const c = new WorkspacesController(win);
          c.init();
          const [root, child, anchor] = c.orderedTabs("ws7");
          if (!anchor?.selected || !c.tree.folded(root) || c.tree.parent(child) !== root ||
              !child.hidden || c.isLoaded(child) || root.hidden) {
            throw new Error("Missing parked branch after Firefox restart " + JSON.stringify(b.tabs.map(t =>
              [Store.getTabWorkspace(t), Store.treeData(t), t.selected, t.hidden, c.isLoaded(t), c.tools.url(t)])));
          }
          c.tree.toggle(root);
          if (child.hidden || c.isLoaded(child)) throw new Error("Restarted branch did not unfold lazily");
          c.destroy();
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
        const sheet = Cc["@mozilla.org/content/style-sheet-service;1"].getService(Ci.nsIStyleSheetService);
        sheet.loadAndRegisterSheet(Services.io.newURI(
          "chrome://sine-workspaces/content/styles/workspaces.css"
        ), sheet.USER_SHEET);
        const controller = new WorkspacesController(win);
        const strip = new WorkspacesStrip(win, controller);
        const shortcuts = new WorkspacesShortcuts(win, controller);
        const { addTab, removeTab } = b;
        controller.init();
        strip.build();
        shortcuts.attach();
        dump("SW START Firefox " + Services.appinfo.version + " with vertical tabs\n");
        await run(win, controller, strip, Store);
        const { runFeatures } = ChromeUtils.importESModule("chrome://userscripts/content/features.sys.mjs");
        await runFeatures(win, controller, strip, Store);
        // Firefox prunes empty new-tab pages from a saved session.
        const base = Services.env.get("SW_DUPLICATE_URL");
        const [root, anchor] = controller.openTabs([
          { url: base + "/session/parent" }, { url: "about:robots" },
        ], { wsId: "ws7" });
        controller.select(root);
        for (const t of [...b.tabs]) {
          if (t !== root && t !== anchor) b.removeTab(t, { animate: false, skipSessionStore: true });
        }
        b.addTrustedTab(base + "/session/child", {
          relatedToCurrent: true, inBackground: true, skipAnimation: true,
        });
        controller.select(anchor);
        await new Promise(resolve => win.setTimeout(resolve, 200));
        controller.tree.unload(root, true);
        Services.prefs.setIntPref("browser.startup.page", 3);
        shortcuts.detach();
        strip.destroy();
        controller.destroy();
        if (b.addTab !== addTab || b.removeTab !== removeTab) {
          throw new Error("Browser methods were not restored");
        }
        dump("SW DONE\n");
      } catch (e) {
        dump("SW FAIL " + e + "\n" + e.stack + "\n");
      }
      Services.startup.quit(Ci.nsIAppStartup.eForceQuit);
    }, 750);
  }, "browser-delayed-startup-finished");
}
