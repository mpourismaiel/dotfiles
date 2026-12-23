// ==UserScript==
// @ignorecache
// ==/UserScript==
//
// sine-workspaces — workspace, super-pin and branch commands on the native tab context menu.
//
// Firefox blocks dragging tabs out of the tab strip onto the toolbar, so this is
// the way to move tabs between workspaces: right-click a tab (or a multi-selection)
// → Move to workspace → pick one.

import Store from "./store.sys.mjs";
import { paintName, watchTabs } from "./tab-display.sys.mjs";

const MENU_ID = "sine-ws-move-menu";

export class WorkspaceTabMenu {
  constructor(win, controller) {
    this.win = win;
    this.doc = win.document;
    this.controller = controller;
    this.menu = null;
    this.popup = null;
    this._onShowing = null;
    this._ctx = null;
  }

  build() {
    const ctx = this.doc.getElementById("tabContextMenu");
    if (!ctx || this.doc.getElementById(MENU_ID)) return;
    this._ctx = ctx;

    const menu = this.doc.createXULElement("menu");
    menu.id = MENU_ID;
    menu.setAttribute("label", "Move to workspace");

    const popup = this.doc.createXULElement("menupopup");
    popup.id = "sine-ws-move-popup";
    menu.appendChild(popup);

    // Place it right after Firefox's own "Move Tab" submenu when present.
    const anchor = this.doc.getElementById("context_moveTabOptions");
    if (anchor && anchor.parentNode === ctx) ctx.insertBefore(menu, anchor.nextSibling);
    else ctx.appendChild(menu);

    this.rename = this.doc.createXULElement("menuitem");
    this.rename.id = "sine-rename-tab";
    this.rename.setAttribute("label", "Rename tab…");
    this.rename.addEventListener("command", () => {
      const [tab] = this.#targetTabs();
      if (!tab?.isOpen) return;
      const input = { value: Store.nickname(tab) || tab.label };
      if (Services.prompt.prompt(this.win, "Rename tab",
        "Short name (clear to restore the page title)", input, null, {}) && tab.isOpen) {
        Store.setNickname(tab, input.value);
        paintName(tab, Store.nickname(tab));
      }
    });
    menu.before(this.rename);
    this.stopWatching = watchTabs(this.win, Store);
    this.menu = menu;
    this.popup = popup;
    this.superPin = this.doc.createXULElement("menuitem");
    this.superPin.id = "sine-ws-super-pin";
    this.superPin.addEventListener("command", () => {
      const tabs = this.#targetTabs();
      this.controller.setSuperPinned(tabs, !tabs.every(tab => this.controller.superPins.has(tab)));
    });
    menu.before(this.superPin);
    this.branchMenu = this.doc.createXULElement("menu");
    this.branchMenu.id = "sine-ws-branch";
    this.branchPopup = this.doc.createXULElement("menupopup");
    this.branchMenu.append(this.branchPopup);
    menu.after(this.branchMenu);

    // Rebuild the submenu each time the context menu opens (workspaces and the
    // target tab change between invocations).
    this._onShowing = (e) => {
      if (e.target === ctx) this.#populate();
    };
    ctx.addEventListener("popupshowing", this._onShowing);
  }

  #targetTabs() {
    const gBrowser = this.win.gBrowser;
    const ctxTab = this.win.TabContextMenu?.contextTab || gBrowser.selectedTab;
    const sel = gBrowser.selectedTabs || [];
    // Acting on a tab inside a multi-selection moves the whole selection.
    if (ctxTab && ctxTab.multiselected && sel.length > 1) return [...sel];
    return ctxTab ? [ctxTab] : [];
  }

  #populate() {
    if (!this.popup) return;
    while (this.popup.firstChild) this.popup.firstChild.remove();

    const tabs = this.#targetTabs();
    const pinned = tabs.every(tab => this.controller.superPins.has(tab));
    this.superPin.hidden = !tabs.length;
    this.superPin.setAttribute("label", pinned
      ? (tabs.length === 1 ? "Remove super-pin" : "Remove super-pins")
      : (tabs.length === 1 ? "Super-pin tab" : `Super-pin ${tabs.length} tabs`));
    this.rename.hidden = tabs.length !== 1;
    this.#branch(tabs);
    this.menu.setAttribute(
      "label",
      tabs.length > 1 ? `Move ${tabs.length} tabs to workspace` : "Move to workspace"
    );
    // Hide the whole submenu if there's nothing to move (shouldn't happen).
    this.menu.hidden = tabs.length === 0;

    const currentWs = tabs.length
      ? Store.getTabWorkspace(tabs[0]) || Store.defaultId
      : null;

    for (const ws of Store.workspaces) {
      const item = this.doc.createXULElement("menuitem");
      item.setAttribute("type", "radio");
      item.setAttribute("name", "sine-ws-move");
      item.setAttribute("label", `${ws.icon}  ${ws.name}`);
      if (ws.id === currentWs) item.setAttribute("checked", "true");
      item.addEventListener("command", () =>
        this.controller.moveTabsToWorkspace(tabs, ws.id)
      );
      this.popup.appendChild(item);
    }
  }

  #branch(tabs) {
    const root = tabs[0];
    const tree = this.controller.tree;
    const branch = root ? tree.branch(root) : [];
    this.branchMenu.hidden = tabs.length !== 1 || branch.length < 2;
    if (this.branchMenu.hidden) return;
    this.branchMenu.setAttribute("label", `Branch (${branch.length} tabs)`);
    const popup = this.branchPopup;
    popup.replaceChildren();
    const item = (parent, label, action) => {
      const el = this.doc.createXULElement("menuitem");
      el.setAttribute("label", label);
      el.addEventListener("command", () => {
        if (root.isOpen) action(tree.branch(root));
      });
      parent.append(el);
    };
    item(popup, tree.folded(root) ? "Expand branch" : "Collapse branch", () => tree.toggle(root));
    item(popup, "Park branch", () => tree.unload(root, true));
    item(popup, "Unload branch", () => tree.unload(root));
    item(popup, "Bookmark branch…", list => this.win.PlacesCommandHook.bookmarkTabs(list));
    const move = this.doc.createXULElement("menu");
    move.setAttribute("label", "Move branch to workspace");
    const destinations = this.doc.createXULElement("menupopup");
    for (const ws of Store.workspaces) {
      if (ws.id !== Store.getTabWorkspace(root)) {
        item(destinations, ws.icon + "  " + ws.name,
          list => this.controller.moveTabsToWorkspace(list, ws.id));
      }
    }
    move.append(destinations);
    if (destinations.childElementCount) popup.append(move);
    item(popup, "Close branch…", list => {
      if (Services.prompt.confirm(this.win, "Close branch", `Close all ${list.length} tabs in this branch?`)) {
        this.win.gBrowser.removeTabs(list);
      }
    });
  }

  destroy() {
    if (this._ctx && this._onShowing) {
      this._ctx.removeEventListener("popupshowing", this._onShowing);
    }
    this.stopWatching?.();
    this.rename?.remove();
    this.menu?.remove();
    this.superPin?.remove();
    this.branchMenu?.remove();
  }
}
