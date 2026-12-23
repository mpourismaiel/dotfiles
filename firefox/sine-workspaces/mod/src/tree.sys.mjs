// ==UserScript==
// @ignorecache
// ==/UserScript==
//
// A per-window forest over Firefox's flat strip. Only tabs participating in
// trees need records. Persist stable IDs, never native indexes or tab objects.
import Store from "./store.sys.mjs";
import { hasCaptureSession } from "./media.sys.mjs";
import { TreeDrag } from "./tree-drag.sys.mjs";

export class TabTree {
  constructor(controller) {
    this.c = controller;
    this.b = controller.gBrowser;
    this.nodes = new Map();
    this.moves = new Set();
    this.restoring = false;
    this.muted = false;
    this.onEvent = e => {
      if (this.muted) return;
      if (e.type === "SSTabRestoring") {
        if (Store.treeData(e.target)) this.scheduleRestore();
        return;
      }
      const tab = e.target;
      if (e.type === "TabPinned") {
        this.remove(tab);
        Store.setTreeData(tab, null);
      } else if (e.type === "TabMove" && this.nodes.has(tab)) {
        // Native drag/drop can dispatch multiple moves for one folder.
        // Wait until the strip has finished updating its indexes.
        this.moves.add(tab);
        if (this.moves.size === 1) controller.win.queueMicrotask(() => this.finishMoves());
      }
    };
  }

  init() {
    this.restore();
    this.drag = new TreeDrag(this);
    for (const type of ["TabMove", "TabPinned", "SSTabRestoring"]) {
      this.b.tabContainer.addEventListener(type, this.onEvent);
    }
  }

  destroy() {
    this.drag?.destroy();
    for (const type of ["TabMove", "TabPinned", "SSTabRestoring"]) {
      this.b.tabContainer.removeEventListener(type, this.onEvent);
    }
    this.destroyed = true;
    for (const tab of this.nodes.keys()) this.paint(tab, 0, false, 0);
    this.nodes.clear();
  }

  scheduleRestore() {
    if (this.restoring) return;
    this.restoring = true;
    this.c.win.queueMicrotask(() => {
      this.restoring = false;
      if (!this.destroyed) this.restore();
    });
  }

  restore() {
    const ids = new Map();
    const previous = this.nodes;
    this.nodes = new Map();
    for (const tab of this.b.tabs) {
      if (tab.closing || tab.pinned) continue;
      const data = Store.treeData(tab);
      if (!data || typeof data.id !== "string") continue;
      const node = this.node(tab);
      node.saved = JSON.stringify(data);
      // A Firefox duplicate may carry the original tab's SessionStore values.
      if (!ids.has(data.id)) {
        node.id = data.id;
        ids.set(node.id, tab);
      }
      node.folded = !!data.folded;
      const parent = ids.get(data.parent);
      // Requiring an earlier parent also rejects cycles and orphaned IDs.
      if (parent && parent !== tab && this.compatible(tab, parent)) {
        this.link(tab, parent);
      }
    }
    for (const tab of previous.keys()) {
      if (!this.nodes.has(tab) && tab.isOpen) this.paint(tab, 0, false, 0);
    }
    this.reveal(this.b.selectedTab);
    this.render();
  }

  node(tab) {
    if (!this.nodes.has(tab)) {
      this.nodes.set(tab, {
        id: Services.uuid.generateUUID().toString(), children: new Set(),
        parent: null, folded: false,
      });
    }
    return this.nodes.get(tab);
  }

  compatible(tab, parent) {
    return tab.isOpen && parent.isOpen && !tab.pinned && !parent.pinned &&
      tab.group === parent.group && Store.getTabWorkspace(tab) === Store.getTabWorkspace(parent);
  }

  parent(tab) { return this.nodes.get(tab)?.parent || null; }
  folded(tab) { return !!this.nodes.get(tab)?.folded; }
  hidden(tab) { return tab.hasAttribute("sine-tree-hidden"); }

  branch(tab) {
    const result = [];
    const stack = [tab];
    while (stack.length) {
      const current = stack.pop();
      result.push(current);
      const children = this.nodes.get(current)?.children;
      if (children?.size) stack.push(...[...children].sort((a, b) => b.index - a.index));
    }
    return result;
  }

  link(tab, parent) {
    const node = this.node(tab);
    if (node.parent) this.nodes.get(node.parent)?.children.delete(tab);
    node.parent = parent;
    if (parent) this.node(parent).children.add(tab);
  }

  attach(tab, parent) {
    if (parent && this.compatible(tab, parent) && !this.branch(tab).includes(parent)) {
      this.link(tab, parent);
      this.render();
    }
  }

  // Removing just a parent promotes its immediate children one level.
  remove(tab) {
    const node = this.nodes.get(tab);
    if (!node) return;
    this.moves.delete(tab);
    for (const child of [...node.children]) this.link(child, node.parent);
    this.link(tab, null);
    this.nodes.delete(tab);
    if (tab.isOpen) this.paint(tab, 0, false, 0);
    this.render();
  }

  replace(tab, replacement) {
    const node = this.nodes.get(tab);
    if (!node) return;
    this.link(replacement, node.parent);
    this.node(replacement).folded = node.folded;
    for (const child of [...node.children]) this.link(child, replacement);
    this.remove(tab);
  }

  // A single-tab workspace move cuts links across the boundary. An explicit
  // branch move retains all of its internal edges.
  separate(tabs) {
    const moving = new Set(tabs);
    for (const [tab, node] of this.nodes) {
      if (node.parent && moving.has(tab) !== moving.has(node.parent)) this.link(tab, null);
    }
    this.render();
  }

  // Commit physical order and parentage together. The normal TabMove
  // heuristic would otherwise undo explicit sibling and top-level drops.
  moveBranch(tab, { anchor, before, parent }) {
    const branch = this.branch(tab);
    const ws = this.c.activeId;
    const ordinary = t => t.isOpen && !t.pinned && !t.splitview &&
      Store.getTabWorkspace(t) === ws;
    if (!branch.every(ordinary) || branch.includes(anchor) || branch.includes(parent) ||
        (parent && !ordinary(parent)) || (anchor && anchor.localName !== "tab-group" && !ordinary(anchor))) return;
    this.muted = true;
    try {
      for (const t of branch) this.moves.delete(t);
      if (before) this.b.moveTabsBefore(branch, anchor);
      else this.b.moveTabsAfter(branch, anchor);
      if (parent) this.node(parent).folded = false;
      if (this.parent(tab) !== parent) this.link(tab, parent);
    } finally {
      this.muted = false;
    }
    this.render();
    this.c.emit();
  }

  finishMoves() {
    if (this.destroyed || !this.moves.size) return;
    this.muted = true;
    try {
      for (const tab of this.moves) {
        if (!tab.isOpen || tab.pinned || tab.splitview) continue;
        const branch = this.branch(tab);
        const members = new Set(branch);
        const parent = this.parent(tab);
        if (parent) {
          const siblings = this.branch(parent).filter(t => !members.has(t));
          const before = this.b.tabs.slice(0, tab.index).filter(t =>
            !members.has(t) && Store.getTabWorkspace(t) === Store.getTabWorkspace(tab)).at(-1);
          if (!this.compatible(tab, parent) || !siblings.includes(before)) this.link(tab, null);
        }
        let anchor = tab;
        for (const child of branch.slice(1)) {
          if (!child.isOpen || child.splitview) continue;
          if (child.index !== anchor.index + 1 || child.group !== anchor.group) {
            this.b.moveTabAfter(child, anchor);
          }
          anchor = child;
        }
      }
    } finally {
      this.muted = false;
      this.moves.clear();
    }
    this.render();
  }

  reveal(tab) {
    let changed = false;
    for (let t = this.parent(tab); t; t = this.parent(t)) {
      if (this.folded(t)) {
        this.node(t).folded = false;
        changed = true;
      }
    }
    if (changed) this.render();
  }

  toggle(tab) {
    const node = this.nodes.get(tab);
    if (!node?.children.size) return;
    if (!node.folded && this.branch(tab).slice(1).includes(this.b.selectedTab)) {
      if (this.c.isLoaded(tab)) this.b.selectedTab = tab;
      else this.c.focusOutside(this.branch(tab));
      if (this.branch(tab).slice(1).includes(this.b.selectedTab)) return;
    }
    node.folded = !node.folded;
    this.render();
  }

  unload(tab, park = false) {
    const tabs = this.branch(tab);
    if (!this.c.focusOutside(tabs)) return;
    if (park && tabs.length > 1) this.node(tab).folded = true;
    this.render();
    let kept = 0;
    for (const t of tabs) {
      if (!this.c.isLoaded(t)) continue;
      if (t.pinned || t.soundPlaying || hasCaptureSession(t) ||
          !this.b.discardBrowser(t, { renderDiscarded: true, skipOnClose: true })) kept++;
    }
    if (kept) this.c.tools.notice(kept === 1 ? "One protected or active tab stayed loaded."
      : kept + " protected or active tabs stayed loaded.");
  }

  render() {
    // Postorder calculates descendant counts without a scan for every tab.
    const rows = [];
    for (const [tab, node] of this.nodes) {
      if (!node.parent) rows.push({ tab, depth: 0, hidden: false });
    }
    for (const row of rows) {
      const n = this.nodes.get(row.tab);
      n.count = 0;
      if (!n.children.size) n.folded = false;
      for (const tab of n.children) {
        rows.push({ tab, depth: row.depth + 1, hidden: row.hidden || n.folded });
      }
    }
    for (const { tab, depth, hidden } of rows.reverse()) {
      const n = this.nodes.get(tab);
      const parent = this.nodes.get(n.parent);
      if (parent) parent.count += n.count + 1;
      const data = { id: n.id, parent: parent?.id || null, folded: n.folded };
      const key = JSON.stringify(data);
      if (n.saved !== key) {
        Store.setTreeData(tab, data);
        n.saved = key;
      }
      // Most branches are untouched by a single new link or fold. Avoid
      // querying their chrome DOM and invalidating styles on every open.
      if (n.depth !== depth || n.hidden !== hidden || n.paintedCount !== n.count ||
          n.paintedFolded !== n.folded) {
        this.paint(tab, depth, hidden, n.count);
        n.depth = depth;
        n.hidden = hidden;
        n.paintedCount = n.count;
        n.paintedFolded = n.folded;
      }
    }
  }

  paint(tab, depth, hidden, count) {
    tab.toggleAttribute("sine-tree-folded", !!count && this.folded(tab));
    if (this.hidden(tab) !== hidden) {
      tab.toggleAttribute("sine-tree-hidden", hidden);
      this.c.syncVisibility(tab);
    }
    const indent = Math.min(depth, 8) * 13 + "px";
    if (!depth) tab.style.removeProperty("--sine-tree-indent");
    else if (tab.style.getPropertyValue("--sine-tree-indent") !== indent) {
      tab.style.setProperty("--sine-tree-indent", indent);
    }
    const content = tab.querySelector(".tab-content");
    if (!content) return;
    let arrow = content.querySelector(".sine-tree-toggle");
    if (!count) {
      arrow?.remove();
      return;
    }
    if (!arrow) {
      arrow = this.c.win.document.createElementNS("http://www.w3.org/1999/xhtml", "button");
      arrow.className = "sine-tree-toggle";
      arrow.tabIndex = -1;
      for (const event of ["mousedown", "mouseup", "dblclick"]) {
        arrow.addEventListener(event, e => { e.preventDefault(); e.stopPropagation(); });
      }
      arrow.addEventListener("click", e => {
        e.stopPropagation();
        this.toggle(tab);
      });
      content.prepend(arrow);
    }
    const folded = this.folded(tab);
    const label = (folded ? "Expand" : "Collapse") + " branch (" + count + ")";
    if (arrow.title !== label) {
      arrow.title = label;
      arrow.setAttribute("aria-label", label);
      arrow.setAttribute("aria-expanded", String(!folded));
      arrow.textContent = folded ? "▸ " + count : "▾";
    }
  }
}
