// ==UserScript==
// @ignorecache
// ==/UserScript==
//
// Browser chrome for tab search and non-blocking, opt-in duplicate handling.
// Read currentURI and the tab label only. Both work on a lazy browser.
import Store from "./store.sys.mjs";
import Containers from "./containers.sys.mjs";
import { mediaDescription } from "./media.sys.mjs";

export function isPrivate(win) {
  return win.docShell.QueryInterface(Ci.nsILoadContext).usePrivateBrowsing;
}

function score(haystack, word) {
  const pos = haystack.indexOf(word);
  if (pos >= 0) return pos === 0 ? 100 : 75;
  let index = 0, first = -1;
  for (const char of word) {
    const found = haystack.indexOf(char, index);
    if (found < 0) return -1;
    if (first < 0) first = found;
    index = found + 1;
  }
  return 50 / (1 + index - first - word.length);
}

export class WorkspaceTools {
  constructor(controller) {
    this.c = controller;
    this.win = controller.win;
    this.doc = this.win.document;
    this.offers = new WeakMap();
    this.opening = new WeakMap();
  }

  element(tag, text = "") {
    const el = this.doc.createElementNS("http://www.w3.org/1999/xhtml", tag);
    if (text) el.textContent = text;
    return el;
  }

  button(label, command) {
    const button = this.element("button", label);
    button.type = "button";
    button.addEventListener("click", command);
    return button;
  }

  // Keep normal and private windows separate, including their search lists.
  *windows() {
    yield this.c;
    const privateMode = isPrivate(this.win);
    for (const win of Services.wm.getEnumerator("navigator:browser")) {
      if (win === this.win || win.closed) continue;
      const controller = win.__sineWorkspacesAPI?.controller;
      if (controller && isPrivate(win) === privateMode) yield controller;
    }
  }

  url(tab) {
    const current = tab.linkedBrowser?.currentURI?.spec || "";
    return (!current || current === "about:blank") ? this.opening.get(tab)?.url || current : current;
  }

  // Binding a lazy browser briefly clears currentURI. Remember its address
  // without treating the restored page as a newly opened link.
  rememberLazyURL(tab) {
    if (!tab.linkedPanel && !this.opening.has(tab)) {
      this.opening.set(tab, { url: this.url(tab), checkRedirect: false });
    }
  }

  // A full URL, including its query and fragment, is the unit of comparison.
  // Never deduplicate blank pages, privileged pages, restores or script opens.
  track(tab, url, { opening = false } = {}) {
    if (!/^(https?|file):/i.test(url)) return;
    try {
      url = Services.io.newURI(url).spec;
    } catch { return; }
    if (opening) this.opening.set(tab, { url, checkRedirect: true });
    // Capture the older tab now. Selecting a background tab later must
    // never turn it into the "copy" of a newer tab.
    const found = this.match(tab, url);
    if (!found) return;
    this.offers.set(tab, { url, original: new WeakRef(found.other) });
    if (tab.selected) this.selected(tab);
  }

  match(tab, url) {
    if (!tab.isOpen || this.url(tab) !== url) return null;
    const wsId = Store.getTabWorkspace(tab);
    if (!wsId || !Store.hasWorkspace(wsId)) return null;
    for (const controller of this.windows()) {
      for (const other of controller.gBrowser.tabs) {
        if (other !== tab && other.isOpen && other.userContextId === tab.userContextId &&
            controller.tools.url(other) === url && Store.getTabWorkspace(other) === wsId) {
          return { controller, other };
        }
      }
    }
    return null;
  }

  selected(tab) {
    if (this.offerTab && this.offerTab !== tab) this.dismiss();
    const offer = this.offers.get(tab);
    if (!offer) return;
    const { url, original } = offer;
    this.win.setTimeout(() => {
      if (!tab.isOpen || !tab.selected || this.offers.get(tab) !== offer) return;
      this.offers.delete(tab);
      const found = this.match(tab, url);
      if (!found || found.other !== original.deref()) return;
      const { controller, other } = found;
      this.notice("Already open in " + Store.getWorkspace(Store.getTabWorkspace(tab)).name, [
        ["Switch and close copy", () => {
          // A move, a navigation or an intervening close invalidates the offer.
          if (!tab.selected || this.match(tab, url)?.other !== other) return;
          controller.select(other);
          if (!other.selected) return;
          controller.win.focus();
          if (!tab.pinned && this.c.tree.branch(tab).length === 1) this.c.gBrowser.removeTab(tab);
        }],
        ["Keep both", () => {}],
      ]);
      this.offerTab = tab;
      this.offerURL = url;
    }, 0);
  }

  navigated(tab, url) {
    if (!url || url === "about:blank") return;
    const opening = this.opening.get(tab);
    this.opening.delete(tab);
    if (this.offers.get(tab)?.url !== url) this.offers.delete(tab);
    if (tab === this.offerTab && this.offerURL !== url) this.dismiss();
    // A link may redirect before Firefox commits its first real document.
    // Check that destination once. Later browsing must never trigger an
    // offer to close a tab with its own history.
    if (opening?.checkRedirect && opening.url !== url && !Store.isManual(tab)) {
      this.track(tab, url);
    }
  }

  notice(message, actions = []) {
    this.dismiss();
    const box = this.element("div");
    box.className = "sine-ws-notice";
    box.setAttribute("role", "status");
    box.setAttribute("popover", "manual");
    box.append(this.element("span", message));
    for (const [label, command] of actions) {
      box.append(this.button(label, () => {
        this.dismiss();
        command();
      }));
    }
    this.doc.documentElement.append(box);
    box.showPopover();
    this.toast = box;
    this.timeout = this.win.setTimeout(() => this.dismiss(), actions.length ? 12000 : 4500);
  }

  dismiss() {
    this.win.clearTimeout(this.timeout);
    this.toast?.remove();
    this.toast = this.offerTab = this.offerURL = null;
  }

  dialog(title) {
    this.dismiss();
    this.panel?.remove();
    const panel = this.element("dialog");
    panel.className = "sine-ws-dialog";
    panel.setAttribute("aria-label", title);
    const header = this.element("header", title);
    const close = this.button("×", () => panel.close());
    close.setAttribute("aria-label", "Close");
    header.append(close);
    panel.append(header);
    panel.addEventListener("close", () => {
      panel.remove();
      if (this.panel === panel) this.panel = null;
    });
    this.doc.documentElement.append(panel);
    this.panel = panel;
    return panel;
  }

  entries() {
    const containers = new Map(Containers.list().map(c => [c.userContextId, c.name]));
    const items = [];
    for (const controller of this.windows()) {
      for (const tab of controller.gBrowser.tabs) {
        if (!tab.isOpen) continue;
        const ws = Store.getWorkspace(Store.getTabWorkspace(tab));
        const url = controller.tools.url(tab);
        const title = Store.nickname(tab) || tab.label || url;
        const path = [ws?.name, tab.group?.label].filter(Boolean).join(" / ");
        const meta = [mediaDescription(tab), path, containers.get(tab.userContextId), !controller.isLoaded(tab) && "Unloaded",
          controller !== this.c && "Other window"].filter(Boolean).join(" · ");
        items.push({ controller, tab, title, meta, url,
          text: [title, tab.label || "", meta, url].map(s => s.toLowerCase()) });
      }
    }
    return items.sort((a, b) => b.tab.lastAccessed - a.tab.lastAccessed);
  }

  search() {
    const items = this.entries();
    const panel = this.dialog("Find a tab");
    const input = this.element("input");
    input.placeholder = "Search tabs, workspaces and folders";
    input.setAttribute("aria-label", input.placeholder);
    input.autocomplete = "off";
    const list = this.element("div");
    list.className = "sine-ws-results";
    list.id = "sine-ws-results";
    list.setAttribute("role", "listbox");
    input.setAttribute("aria-controls", list.id);
    input.setAttribute("role", "combobox");
    input.setAttribute("aria-expanded", "true");
    panel.append(input, list, this.element("footer", "↑ ↓ Navigate     Enter Switch     Esc Close"));
    let matches, index;
    const highlight = i => {
      if (!matches.length) return;
      list.children[index]?.removeAttribute("aria-selected");
      index = (i + matches.length) % matches.length;
      const row = list.children[index];
      row.setAttribute("aria-selected", "true");
      input.setAttribute("aria-activedescendant", row.id);
      row.scrollIntoView({ block: "nearest" });
    };
    const activate = item => {
      if (!item) return;
      if (!item.tab.isOpen) return render();
      panel.close();
      item.controller.select(item.tab);
      item.controller.win.focus();
    };
    const render = () => {
      const words = input.value.toLowerCase().trim().split(/\s+/).filter(Boolean);
      matches = [];
      for (const item of items) {
        if (!item.tab.isOpen) continue;
        let rank = 0;
        for (const word of words) {
          const value = Math.max(...item.text.map(s => score(s, word)));
          if (value < 0) { rank = -1; break; }
          rank += value;
        }
        if (rank >= 0) matches.push({ item, rank });
      }
      matches.sort((a, b) => b.rank - a.rank);
      list.replaceChildren();
      input.removeAttribute("aria-activedescendant");
      if (!matches.length) list.append(this.element("p", "No matching tabs"));
      for (const [i, { item }] of matches.entries()) {
        const row = this.button("", () => activate(item));
        row.tabIndex = -1;
        row.id = "sine-ws-result-" + i;
        row.setAttribute("role", "option");
        row.append(this.element("span", item.title), this.element("small", item.meta + " · " + item.url));
        list.append(row);
      }
      highlight(0);
    };
    input.addEventListener("input", render);
    input.addEventListener("keydown", e => {
      if (e.isComposing || !["ArrowDown", "ArrowUp", "Enter", "Escape"].includes(e.key)) return;
      e.stopPropagation();
      e.preventDefault();
      if (e.key === "Escape") panel.close();
      else if (e.key === "Enter") activate(matches[index]?.item);
      else highlight(index + (e.key === "ArrowDown" ? 1 : -1));
    });
    panel.showModal();
    render();
    input.focus();
  }

  destroy() {
    this.dismiss();
    this.panel?.remove();
  }
}
