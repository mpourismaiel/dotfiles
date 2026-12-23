// ==UserScript==
// @ignorecache
// ==/UserScript==
//
// Entrance motion for a workspace switch. The engine has already selected and
// revealed the real tabs by the time this runs, so motion is paint only: it
// never delays a selection, changes visibility or moves a tab.
import Store from "./store.sys.mjs";

const SLIDE = 26, STEP = 16, DURATION = 300;
// The last row starts within this time, however many rows are on screen.
const STAGGER = 240;

export class WorkspaceMotion {
  constructor(owner) {
    this.owner = owner;
    this.win = owner.win;
    this.c = owner.controller;
    this.reduced = this.win.matchMedia("(prefers-reduced-motion: reduce)");
    this.running = [];
    this.stop = () => this.cancel();
    this.reduced.addEventListener("change", this.stop);
    // A drag measures the rows, so give Firefox their resting positions.
    this.win.addEventListener("dragstart", this.stop, true);
  }

  destroy() {
    this.cancel();
    this.shown = null;
    this.reduced.removeEventListener("change", this.stop);
    this.win.removeEventListener("dragstart", this.stop, true);
  }

  cancel() {
    if (this.frame) this.win.cancelAnimationFrame(this.frame);
    this.frame = 0;
    for (const animation of this.running) animation.cancel();
    this.running = [];
  }

  // Called on every render. Only a change of workspace starts motion. Several
  // switches before the next frame become one, from where the user started.
  sync(id) {
    if (id === this.shown) return;
    const from = this.frame ? this.from : this.shown;
    this.shown = id;
    this.cancel();
    const order = Store.workspaces.map(ws => ws.id);
    const direction = Math.sign(order.indexOf(id) - order.indexOf(from));
    const host = this.c.gBrowser.tabContainer;
    if (!direction || !order.includes(from) || this.reduced.matches ||
        !host.verticalMode || host.hasAttribute("movingtab")) return;
    this.from = from;
    // Measure in the frame that first paints the new list. The click or
    // shortcut returns at once and the resting rows never flash beforehand.
    this.frame = this.win.requestAnimationFrame(() => {
      this.frame = 0;
      this.play(host, direction);
    });
  }

  // Rows on screen in strip order. Folder labels go ahead of their first tab
  // and a split moves as one. Long lists stop at the bottom edge.
  rows(host) {
    const rows = [], seen = new Set();
    const pins = this.win.document.getElementById("pinned-tabs-container")?.getBoundingClientRect();
    const list = host.arrowScrollbox.getBoundingClientRect();
    const add = (node, area) => {
      if (!node || !area || seen.has(node)) return true;
      seen.add(node);
      const box = node.getBoundingClientRect();
      if (!box.width || !box.height) return true;
      if (box.top >= area.bottom) return false;
      if (box.bottom > area.top) rows.push(node);
      return true;
    };
    for (const tab of this.c.orderedTabs(this.c.activeId)) {
      if (tab.hasAttribute("sine-ws-hidden") || tab.hidden) continue;
      if (tab.pinned) {
        add(tab, pins);
        continue;
      }
      if (tab.group && !add(tab.group.querySelector(".tab-group-label-container"), list)) break;
      if (!add(tab.splitview || tab, list)) break;
    }
    return rows;
  }

  play(host, direction) {
    const expanded = host.hasAttribute("expanded") &&
      !host.ownerDocument.documentElement.hasAttribute("sine-reading");
    // An icon-only column has no room for the full distance.
    const slide = (expanded ? SLIDE : SLIDE / 3) * (host.matches(":dir(rtl)") ? -direction : direction);
    const rows = this.rows(host);
    const step = Math.min(STEP, STAGGER / rows.length);
    const animations = rows.map((row, i) => row.animate(
      [{ opacity: 0, transform: `translateX(${slide}px)` }, { opacity: 1, transform: "none" }],
      { duration: DURATION, delay: i * step, easing: "cubic-bezier(.2,.9,.3,1)", fill: "backwards" }));
    // Only the words rise. The artwork, buttons and dock hold still.
    const { name, detail } = this.owner.frame;
    if (this.owner.frame.enabled) {
      for (const text of [name, detail]) {
        animations.push(text.animate([{ opacity: 0, transform: "translateY(9px)" }, {}],
          { duration: 350, easing: "cubic-bezier(.2,.8,.3,1)" }));
      }
    }
    this.running = animations;
    // Let go of tabs that may be closed later. A newer switch owns its own list.
    Promise.allSettled(animations.map(a => a.finished)).then(() => {
      if (this.running === animations) this.running = [];
    });
  }
}
