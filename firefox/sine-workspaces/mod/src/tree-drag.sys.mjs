// ==UserScript==
// @ignorecache
// ==/UserScript==
//
// Intercept single, same-window tab moves before Firefox starts its hover
// timer for creating a group. Firefox still owns dragstart and dragend.
const TAB_TYPE = "application/x-moz-tabbrowser-tab";
const events = ["dragover", "drop", "dragleave", "dragend"];

export class TreeDrag {
  constructor(tree) {
    this.tree = tree;
    this.host = tree.b.tabContainer;
    for (const type of events) this.host.addEventListener(type, this, true);
  }

  destroy() {
    this.mark(null);
    for (const type of events) this.host.removeEventListener(type, this, true);
  }

  mark(tab, kind) {
    if (this.marker === tab && this.kind === kind) return;
    this.marker?.removeAttribute("sine-drop");
    this.marker = tab;
    this.kind = kind;
    if (tab) tab.setAttribute("sine-drop", kind);
  }

  source(event) {
    const dt = event.dataTransfer;
    if (!this.host.verticalMode || !this.host.hasAttribute("expanded") ||
        this.host.hasAttribute("sine-filter") || this.host.ownerDocument.documentElement.hasAttribute("sine-reading") ||
        !dt || dt.mozItemCount !== 1 || dt.mozTypesAt(0)[0] !== TAB_TYPE ||
        dt.dropEffect === "copy" || event.ctrlKey) return null;
    const tab = dt.mozGetDataAt(TAB_TYPE, 0);
    if (!tab?.classList?.contains("tabbrowser-tab") || tab.container !== this.host ||
        !tab.isOpen || tab.pinned || tab.multiselected || tab.splitview || tab._dragData?.fromTabList) return null;
    return tab;
  }

  handleEvent(event) {
    const { type, target } = event;
    if (type === "dragleave" && this.host.contains(event.relatedTarget)) return;
    if (type === "dragleave" || type === "dragend") return this.mark(null);
    const source = this.source(event);
    if (!source) return this.mark(null);
    let tab = target.closest?.(".tabbrowser-tab");
    const box = this.host.arrowScrollbox;
    let end = target.closest?.("#tabbrowser-arrowscrollbox-periphery, #vertical-tabs-newtab-button");
    if (target === box) {
      // The scroll buttons belong to Firefox. A folder's outer margin and
      // tiny gaps between rows also hit the scrollbox, even mid-list.
      if (event.originalTarget === box._scrollButtonUp || event.originalTarget === box._scrollButtonDown) {
        return this.mark(null);
      }
      const bounds = box.getBoundingClientRect();
      const x = bounds.left + bounds.width / 2;
      for (const dy of [0, -2, 2]) {
        tab = box.ownerDocument.elementFromPoint(x, event.clientY + dy)?.closest(".tabbrowser-tab");
        if (tab) break;
      }
      if (!tab) {
        const last = this.lastRow();
        end = last && event.clientY >= last.getBoundingClientRect().bottom;
      }
    }
    if (!end && (!tab?.visible || tab.pinned || tab.splitview || tab.hasAttribute("sine-ws-hidden"))) {
      return this.mark(null);
    }

    // A previous pass over a native target (a pin or group label) may have
    // absolutely positioned the dragged tab and translated its neighbors.
    const native = this.host.tabDragAndDrop;
    if (source.hasAttribute("dragtarget")) {
      native.finishAnimateTabMove();
      native._resetTabsAfterDrop(source);
    }
    event.preventDefault();
    event.stopImmediatePropagation();
    const plan = this.plan(source, tab, event);
    event.dataTransfer.dropEffect = plan ? "move" : "none";
    if (type === "dragover") {
      this.mark(plan?.marker, plan?.kind);
      return;
    }
    this.mark(null);
    native.finishAnimateTabMove();
    delete source._dragData;
    if (plan) this.tree.moveBranch(source, plan);
  }

  lastRow() {
    return this.tree.b.visibleTabs.findLast(t => !t.pinned && !t.hasAttribute("sine-ws-hidden"));
  }

  // The marker follows the visible boundary. The native insertion anchor
  // can instead be the last hidden descendant of a folded branch.
  plan(source, tab, event) {
    const tree = this.tree;
    if (!tab) {
      const marker = this.lastRow();
      return marker && { marker, kind: "root-after", anchor: null, parent: null };
    }
    const rect = tab.getBoundingClientRect();
    const y = (event.clientY - rect.top) / rect.height;
    const bg = tab.querySelector(".tab-background").getBoundingClientRect();
    const gutter = tab.matches(":dir(rtl)") ? event.clientX > bg.right : event.clientX < bg.left;
    const before = y < .25;
    if (gutter) {
      let root = tab;
      while (tree.parent(root)) root = tree.parent(root);
      const branch = root.group ? [...root.group.tabs] : tree.branch(root);
      const marker = before ? branch[0] : branch.findLast(t => t.visible);
      if (root.group) return { marker, kind: before ? "root-before" : "root-after",
        anchor: root.group, before, parent: null };
      if (source === root) return null;
      const moving = new Set(tree.branch(source));
      const anchor = before ? root : branch.findLast(t => !moving.has(t));
      return { marker, kind: before ? "root-before" : "root-after", anchor, before, parent: null };
    }

    for (let t = tab; t; t = tree.parent(t)) {
      if (t === source) return null;
    }
    const parent = tree.parent(tab);
    if (before) return { marker: tab, kind: "before", anchor: tab, before, parent };
    if (y < .75) return { marker: tab, kind: "nest", anchor: tab, parent: tab };
    // The gap between an expanded parent and its first child belongs to
    // the children. Dropping there must not split the existing subtree.
    if (!tree.folded(tab) && tree.nodes.get(tab)?.children.size) {
      return { marker: tab, kind: "child", anchor: tab, parent: tab };
    }
    return { marker: tab, kind: "after", anchor: tree.branch(tab).at(-1), parent };
  }
}
