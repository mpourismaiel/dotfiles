// ==UserScript==
// @ignorecache
// ==/UserScript==
//
// sine-workspaces — vertical-tabs workspace strip with a nav-bar fallback.
//
// Adds workspace chips above the pinned tabs (icon + live tab count,
// workspace name as tooltip, active chip highlighted). Right-click for search,
// snapshots, unloading and workspace management. The ••• popover of the
// built-in looks (appearance-menu.sys.mjs) offers the same commands.

import Store, { Appearance } from "./store.sys.mjs";
import { WorkspaceFrame } from "./frame.sys.mjs";
import { TabMedia } from "./media.sys.mjs";
import { WorkspaceMotion } from "./motion.sys.mjs";
import { attachPreferences } from "./preferences.sys.mjs";

const STRIP_ID = "sine-workspaces-strip";
const MENU_ID = "sine-workspaces-menu";
const MANAGE_URL = "chrome://sine-workspaces/content/manage/manage.html";

export class WorkspacesStrip {
  constructor(win, controller) {
    this.win = win;
    this.doc = win.document;
    this.controller = controller;
    this.strip = null;
    this._chips = new Map();
    this._config = null;
    this.menuTargetWs = null;
    this._unsub = null;
    this._observer = null;
    this._reattachQueued = false;
  }

  build() {
    const existing = this.doc.getElementById(STRIP_ID);
    if (existing?.isConnected) {
      this.strip = existing;
      return;
    }

    // The strip element is created once and reused; placement happens separately
    // so we can re-attach it if the sidebar/toolbar is rebuilt.
    this.strip = this.doc.createXULElement("hbox");
    this.strip.id = STRIP_ID;
    this.strip.setAttribute("align", "center");

    this.#buildMenu();
    // Firefox matches ::part(items-wrapper) on the pinned scrollbox only
    // from the browser document, not from Sine's user stylesheet.
    this.pinSheet = this.doc.createElementNS("http://www.w3.org/1999/xhtml", "link");
    this.pinSheet.rel = "stylesheet";
    this.pinSheet.href = "chrome://sine-workspaces/content/styles/pin-grid.css";
    this.doc.documentElement.append(this.pinSheet);
    this.frame = new WorkspaceFrame(this);
    this.media = new TabMedia(this);
    this.motion = new WorkspaceMotion(this);
    this._stopAppearance = Appearance.observe(id => this.#applyLook(id));
    this.#applyLook(Appearance.value);
    this._unsub = this.controller.onChange((_, snapshot) => this.render(snapshot));

    // Attach into the DOM, then keep watching so it survives update hiccups:
    // on a real session the sidebar/pinned-tabs container can be built AFTER this
    // runs, or torn down and recreated (Natsumi/Firefox do this across updates),
    // which is how the strip kept "disappearing". The observer re-attaches it
    // whenever it ends up detached.
    this.#place();
    this.#watch();
    this._stopPreferences = attachPreferences(this.win, () => this.openManage());
  }

  // Insert the strip into its preferred home: inside the vertical-tabs list,
  // directly above the pinned-tabs section, so the chips always sit atop the
  // sidebar's own tab area — deliberately NOT the nav-bar, which Natsumi
  // rearranges/breaks on Firefox updates. Returns true once attached.
  #place() {
    if (!this.strip) return false;
    const tabsHost = this.doc.getElementById("tabbrowser-tabs");
    const pinned = this.doc.getElementById("pinned-tabs-container");
    if (tabsHost && pinned && pinned.parentNode === tabsHost) {
      const { section } = this.media;
      if (section.nextElementSibling !== pinned) tabsHost.insertBefore(section, pinned);
      if (this.strip.nextElementSibling !== section) tabsHost.insertBefore(this.strip, section);
      this.frame.mount();
      return true;
    }
    if (this.strip.isConnected) return true;

    // Fallback (no vertical tabs / anchor not ready): the old nav-bar placement,
    // right-aligned before the right-hand toolbar cluster.
    const host =
      this.doc.getElementById("nav-bar-customization-target") ||
      this.doc.getElementById("nav-bar");
    if (!host) return false;
    const kids = [...host.children];
    const anchor =
      kids.find((c) => c.id === "downloads-button") ||
      kids.find((c) => c.id === "fxa-toolbar-menu-button") ||
      kids.find((c) => c.id === "unified-extensions-button") ||
      kids.find((c) => c.id === "urlbar-container");
    if (anchor) host.insertBefore(this.strip, anchor);
    else host.appendChild(this.strip);
    return true;
  }

  // Watch the chrome document so the strip re-attaches itself if it is ever
  // detached (sidebar/toolbar rebuild) or if its preferred anchor appears late.
  // Also hops out of the nav-bar fallback into the sidebar once that's available.
  #watch() {
    if (this._observer) return;
    const reattach = () => {
      if (this._reattachQueued || !this.strip) return;
      if (this.strip.isConnected && this.strip.parentNode.id === "tabbrowser-tabs" &&
          this.media.section.isConnected && this.frame.attached) return;
      this._reattachQueued = true;
      this.win.requestAnimationFrame(() => {
        this._reattachQueued = false;
        if (!this.strip) return;
        const tabsHost = this.doc.getElementById("tabbrowser-tabs");
        const pinned = this.doc.getElementById("pinned-tabs-container");
        const sidebarReady = tabsHost && pinned && pinned.parentNode === tabsHost;
        // Re-place when detached, or when still parked in the nav-bar fallback
        // but the sidebar anchor has since become available.
        const parkedInFallback =
          this.strip.isConnected && this.strip.parentNode !== tabsHost;
        if (!this.strip.isConnected || !this.frame.attached ||
            (sidebarReady && (parkedInFallback || !this.media.section.isConnected))) {
          if (sidebarReady && parkedInFallback) this.strip.remove();
          this.#place();
        }
      });
    };
    this._observer = new this.win.MutationObserver(reattach);
    this._observer.observe(this.doc.documentElement, {
      childList: true,
      subtree: true,
    });
  }

  destroy() {
    if (this._unsub) this._unsub();
    this._stopAppearance?.();
    this._stopPreferences?.();
    this.pinSheet?.remove();
    this.motion?.destroy();
    this.media?.destroy();
    this.doc.documentElement.removeAttribute("sine-rounded");
    this.doc.documentElement.removeAttribute("sine-container-indicator");
    delete this.doc.documentElement.dataset.sinePins;
    this.doc.documentElement.removeAttribute("sine-square-pins");
    this.doc.documentElement.style.removeProperty("--sw-pin-columns");
    this.doc.documentElement.style.removeProperty("--sw-pin-min");
    delete this.doc.documentElement.dataset.sinePalette;
    delete this.doc.documentElement.dataset.sineFont;
    this.doc.documentElement.style.removeProperty("--sw-font-size");
    this.frame?.destroy();
    this._observer?.disconnect();
    this._observer = null;
    this.strip?.remove();
    this.strip = null;
    this._chips.clear();
    this.doc.getElementById(MENU_ID)?.remove();
    this.lookPopup?.remove();
  }

  #applyLook(id) {
    Appearance.applyStyle(this.doc.documentElement);
    // XUL uses checked="true" and removes the attribute for unchecked items.
    const check = (item, on) => {
      if (on === (item.getAttribute("checked") === "true")) return;
      if (on) item.setAttribute("checked", "true");
      else item.removeAttribute("checked");
    };
    const rounded = Appearance.rounded;
    this.doc.documentElement.toggleAttribute("sine-rounded", rounded);
    check(this.roundedItem, rounded);
    const indicator = Appearance.indicator;
    const liveTabs = Appearance.liveTabs;
    this.media.setMode(liveTabs);
    this.doc.documentElement.setAttribute("sine-container-indicator", indicator);
    const root = this.doc.documentElement;
    root.dataset.sinePins = Appearance.pinStyle;
    root.toggleAttribute("sine-square-pins", !!Appearance.columns);
    root.style.setProperty("--sw-pin-columns", Appearance.columns);
    root.style.setProperty("--sw-pin-min", Appearance.pinSize + "px");
    this.paletteMenu.disabled = id === "native";
    const follow = Appearance.followTheme;
    check(this.followItem, follow);
    const selected = {
      "sine-ws-look": id, "sine-ws-indicator": indicator, "sine-ws-palette": Appearance.palette,
      "sine-ws-live-tabs": liveTabs,
      "sine-ws-family": Appearance.family, "sine-ws-size": String(Appearance.size),
    };
    for (const item of this.lookPopup.querySelectorAll('menuitem[type="radio"]')) {
      const name = item.getAttribute("name");
      if (name === "sine-ws-family" || name === "sine-ws-size") item.disabled = follow;
      check(item, item.getAttribute("value") === selected[name]);
    }
    // Independent preferences must preserve the open filter and reading mode.
    if (this.frame.look === id) return this.frame.menu.sync();
    this.frame.apply(id);
    this.render();
  }

  openMenu(anchor, wsId) {
    this.menuTargetWs = wsId;
    this.doc.getElementById(MENU_ID).openPopup(anchor, "after_start", 0, 0, true, false);
  }

  // The popover opens the native Appearance submenu on its own. Lend it to
  // the popup set, because a submenu only opens from its parent item.
  openAppearance(anchor) {
    const popup = this.lookPopup, home = popup.parentNode;
    if (home.localName !== "menu") return;
    this.doc.getElementById(MENU_ID).parentNode.append(popup);
    popup.addEventListener("popuphidden", function hidden(event) {
      if (event.target !== popup) return;
      popup.removeEventListener("popuphidden", hidden);
      if (home.isConnected) home.append(popup);
    });
    popup.openPopup(anchor, "after_end", 0, 0, false, false);
  }

  #buildMenu() {
    this.doc.getElementById(MENU_ID)?.remove();
    const popupset =
      this.doc.getElementById("mainPopupSet") || this.doc.documentElement;
    const menu = this.doc.createXULElement("menupopup");
    menu.id = MENU_ID;

    // One list for this menu and the ••• popover: [label, command, options].
    const { snapshots, tools } = this.controller;
    const disabled = !snapshots.available;
    this.commands = [
      ["Find a tab…", () => tools.search(), { hint: "Ctrl+Shift+F" }],
      ["Unload all tabs", () => this.controller.unloadWorkspace(this.menuTargetWs)],
      ["Save workspace snapshot…", () => snapshots.prompt(this.menuTargetWs), { disabled }],
      ["Workspace snapshots…", () => snapshots.library(), { disabled }],
      ["Workspace settings…", () => this.win.openPreferences("paneWorkspaces")],
      ["Manage workspaces…", () => this.openManage()],
    ];
    const items = this.commands.map(([label, command, options = {}]) => {
      const item = this.doc.createXULElement("menuitem");
      item.setAttribute("label", label);
      if (options.hint) item.setAttribute("acceltext", options.hint);
      item.disabled = !!options.disabled;
      item.addEventListener("command", command);
      return item;
    });
    const looks = this.doc.createXULElement("menu");
    looks.setAttribute("label", "Appearance");
    this.lookPopup = this.doc.createXULElement("menupopup");
    this.lookPopup.id = "sine-ws-appearance";
    const radios = (popup, name, choices, choose) => {
      for (const [id, label] of choices) {
        const item = this.doc.createXULElement("menuitem");
        item.setAttribute("type", "radio");
        item.setAttribute("name", name);
        item.setAttribute("label", label);
        item.setAttribute("value", id);
        item.addEventListener("command", () => choose(id));
        popup.append(item);
      }
    };
    radios(this.lookPopup, "sine-ws-look", Appearance.choices, id => { Appearance.value = id; });
    const submenu = label => {
      const entry = this.doc.createXULElement("menu");
      entry.setAttribute("label", label);
      const popup = this.doc.createXULElement("menupopup");
      entry.append(popup);
      this.lookPopup.append(entry);
      return popup;
    };
    const checkbox = (label, toggle) => {
      const item = this.doc.createXULElement("menuitem");
      item.setAttribute("type", "checkbox");
      item.setAttribute("autocheck", "false");
      item.setAttribute("label", label);
      item.addEventListener("command", toggle);
      return item;
    };
    this.lookPopup.append(this.doc.createXULElement("menuseparator"));
    const palettes = submenu("Color scheme");
    this.paletteMenu = palettes.parentElement;
    radios(palettes, "sine-ws-palette", Appearance.palettes, id => { Appearance.palette = id; });
    const fontPopup = submenu("Font");
    this.followItem = checkbox("Follow theme", () => { Appearance.followTheme = !Appearance.followTheme; });
    fontPopup.append(this.followItem, this.doc.createXULElement("menuseparator"));
    radios(fontPopup, "sine-ws-family", Appearance.families, id => { Appearance.family = id; });
    fontPopup.append(this.doc.createXULElement("menuseparator"));
    radios(fontPopup, "sine-ws-size", Appearance.sizes, px => { Appearance.size = px; });
    radios(submenu("Container indicator"), "sine-ws-indicator", Appearance.indicators,
      id => { Appearance.indicator = id; });
    radios(submenu("Live Tabs"), "sine-ws-live-tabs", Appearance.liveTabModes,
      mode => { Appearance.liveTabs = mode; });
    this.roundedItem = checkbox("Round website corners", () => { Appearance.rounded = !Appearance.rounded; });
    this.lookPopup.append(this.roundedItem);
    looks.append(this.lookPopup);
    menu.append(...items.slice(0, 4), looks, ...items.slice(4));
    popupset.appendChild(menu);
  }

  openManage() {
    const gBrowser = this.win.gBrowser;
    // Reuse an existing Manage tab if one is open.
    for (const tab of gBrowser.tabs) {
      if (tab.linkedBrowser?.currentURI?.spec === MANAGE_URL) {
        this.controller.select(tab);
        return;
      }
    }
    gBrowser.selectedTab = gBrowser.addTrustedTab
      ? gBrowser.addTrustedTab(MANAGE_URL)
      : gBrowser.addTab(MANAGE_URL, {
          triggeringPrincipal: Services.scriptSecurityManager.getSystemPrincipal(),
        });
  }

  // Manage replaces the configuration on reload. Ordinary tab events only
  // need to update the existing chips, using one set of counts for the window.
  render(snapshot = null) {
    if (!this.strip) return;
    if (this._config !== Store.config || this._chips.size !== Store.workspaces.length) {
      this.#buildChips();
    }
    const tabs = snapshot || this.controller.workspaceTabs();
    this.frame.update(tabs.get(this.controller.activeId) || []);
    for (const [id, { chip, badge }] of this._chips) {
      const active = id === this.controller.activeId;
      if (active !== chip.hasAttribute("active")) {
        chip.setAttribute("aria-pressed", String(active));
        if (active) chip.setAttribute("active", "true");
        else chip.removeAttribute("active");
      }
      const count = tabs.get(id)?.length || 0;
      if (badge.getAttribute("value") !== String(count)) {
        badge.setAttribute("value", String(count));
        badge.hidden = count === 0;
      }
    }
    this.media.updateChips();
    this.motion.sync(this.controller.activeId);
  }

  #buildChips() {
    this._config = Store.config;
    this._chips.clear();
    this.strip.replaceChildren();

    // Global badge background color (empty → theme accent via the CSS fallback).
    const badgeColor = Store.config?.badgeColor || "";
    if (badgeColor) this.strip.style.setProperty("--sine-badge-bg", badgeColor);
    else this.strip.style.removeProperty("--sine-badge-bg");

    for (const ws of Store.workspaces) {
      // A plain hbox (not toolbarbutton) so the label isn't suppressed by the
      // toolbar's icons-only display mode.
      const chip = this.doc.createXULElement("hbox");
      chip.className = "sine-ws-chip";
      chip.setAttribute("align", "center");
      chip.setAttribute("tooltiptext", ws.name);
      chip.setAttribute("aria-label", ws.name);
      chip.setAttribute("role", "button");
      chip.setAttribute("aria-pressed", "false");
      chip.setAttribute("tabindex", "0");
      if (ws.color) chip.style.setProperty("--sine-ws-color", ws.color);

      const icon = this.doc.createXULElement("label");
      icon.className = "sine-ws-chip-icon";
      icon.setAttribute("value", ws.icon);
      chip.append(icon);
      this.frame.addSymbol(chip, ws.icon);

      // Tab count as a small badge at the top-right of the icon (hidden when 0).
      const badge = this.doc.createXULElement("label");
      badge.className = "sine-ws-chip-count";
      chip.append(badge);
      this._chips.set(ws.id, { chip, badge, name: ws.name });

      chip.addEventListener("click", (e) => {
        if (e.button === 0) this.controller.switchTo(ws.id);
      });
      chip.addEventListener("keydown", e => {
        if (e.key !== "Enter" && e.key !== " ") return;
        e.preventDefault();
        e.stopPropagation();
        this.controller.switchTo(ws.id);
      });
      chip.addEventListener("contextmenu", (e) => {
        e.preventDefault();
        this.openMenu(chip, ws.id);
      });
      this.strip.appendChild(chip);
    }
  }
}
