// ==UserScript==
// @ignorecache
// ==/UserScript==
//
// The popover under the ••• button of the built-in looks: palette circles, the
// light or dark counterpart and the workspace commands. It writes the same
// preferences as Settings. Right-clicking a workspace keeps the native menu.
import { Appearance } from "./store.sys.mjs";

export class AppearanceMenu {
  constructor(owner) {
    this.owner = owner;
    this.win = owner.win;
    this.tools = owner.controller.tools;
    this.outside = event => {
      // The button toggles by itself. Page clicks also arrive here, on <browser>.
      if (!this.box.contains(event.target) && !this.anchor.contains(event.target)) this.close(false);
    };
    // Pages that share the browser's process, like Manage and about: pages,
    // pass their own resize events up to this window. Only its own one counts.
    this.resized = event => {
      if (event.target === this.win) this.close(false);
    };
  }

  get open() { return !!this.box; }

  // A click from the keyboard has no click count. Only then, or once a key
  // is used inside, does moving the focus also draw the focus ring.
  toggle(anchor, event) {
    this.keys = !event.detail;
    if (this.open) this.close();
    else this.show(anchor);
  }

  show(anchor) {
    const { tools } = this;
    this.anchor = anchor;
    this.owner.menuTargetWs = this.owner.controller.activeId;
    const box = this.box = tools.element("div");
    box.className = "sine-ws-popover";
    box.id = "sine-ws-popover";
    box.setAttribute("popover", "manual");
    box.setAttribute("role", "dialog");
    box.setAttribute("aria-label", "Appearance and workspace tools");

    const colors = tools.element("div");
    colors.className = "sw-circles";
    colors.setAttribute("role", "radiogroup");
    colors.setAttribute("aria-label", "Color scheme");
    this.circles = Appearance.palettes.map(([id, label]) => {
      const circle = tools.button("", () => { Appearance.palette = id; });
      circle.title = label;
      circle.value = id;
      circle.setAttribute("aria-label", label);
      circle.setAttribute("role", "radio");
      // Original shows the look's own light accent, a pigment like the others.
      if (id === "original") circle.className = "sw-palette";
      else circle.dataset.sinePalette = id;
      return circle;
    });
    colors.append(...this.circles);

    const item = (label, command, { hint, disabled } = {}) => {
      const button = tools.button("", () => {
        this.close();
        command();
      });
      button.className = "sw-item";
      button.append(tools.element("span", label));
      if (hint) button.append(tools.element("kbd", hint));
      button.disabled = !!disabled;
      return button;
    };
    this.partner = item("", () => { Appearance.value = Appearance.counterpart[0]; });
    const more = item("All appearance options", () => this.owner.openAppearance(anchor));
    more.setAttribute("aria-haspopup", "menu");
    box.append(tools.element("b", "Appearance"), colors, this.partner, more, tools.element("hr"),
      ...this.owner.commands.map(([label, command, options]) => item(label, command, options)));

    box.addEventListener("keydown", event => this.#key(event));
    // Global search and other shortcuts can take the focus elsewhere.
    box.addEventListener("focusout", ({ relatedTarget: next }) => {
      if (this.open && next && !box.contains(next) && !anchor.contains(next)) this.close(false);
    });
    this.win.document.documentElement.append(box);
    box.showPopover();
    this.sync();
    this.#place();
    anchor.setAttribute("aria-expanded", "true");
    this.win.addEventListener("mousedown", this.outside, true);
    this.win.addEventListener("resize", this.resized);
    this.#focus(this.circles.find(c => c.tabIndex === 0));
  }

  #focus(node) {
    node.focus({ preventScroll: true, focusVisible: this.keys });
  }

  // Line up with the button's outer edge, inside the window at any width.
  #place() {
    const { box, anchor, win } = this;
    const button = anchor.getBoundingClientRect();
    const width = box.getBoundingClientRect().width;
    const rtl = anchor.matches(":dir(rtl)");
    const left = rtl ? button.left - 7 : button.right + 7 - width;
    box.style.left = Math.max(8, Math.min(left, win.innerWidth - width - 8)) + "px";
    box.style.top = button.bottom + 3 + "px";
    box.style.maxHeight = win.innerHeight - button.bottom - 11 + "px";
  }

  // Runs for every appearance change, including ones made in Settings.
  sync() {
    if (!this.open) return;
    const partner = Appearance.counterpart;
    if (!partner) return this.close(false);
    const palette = Appearance.palette;
    for (const circle of this.circles) {
      const on = circle.value === palette;
      circle.setAttribute("aria-checked", String(on));
      circle.tabIndex = on ? 0 : -1;
    }
    this.circles[0].dataset.sineLook = [Appearance.value, partner[0]].find(id => Appearance.isLight(id));
    this.partner.firstChild.textContent = partner[1];
  }

  // Left and right pick a color, like any radio group. Up, down and Tab move
  // through the rows and wrap, so focus never falls out behind the popover.
  #key(event) {
    event.stopPropagation();
    const { key } = event;
    this.keys = true;
    const active = this.win.document.activeElement;
    const at = this.circles.indexOf(active);
    if (key === "Escape") this.close();
    else if ((key === "ArrowLeft" || key === "ArrowRight") && at >= 0) {
      const step = (key === "ArrowRight") === this.box.matches(":dir(ltr)") ? 1 : -1;
      const next = this.circles.at((at + step) % this.circles.length);
      this.#focus(next);
      next.click();
    } else if (["ArrowUp", "ArrowDown", "Tab", "Home", "End"].includes(key)) {
      const stops = [...this.box.querySelectorAll("button:enabled")].filter(b => b.tabIndex === 0);
      const back = key === "ArrowUp" || (key === "Tab" && event.shiftKey);
      const index = key === "Home" ? 0 : key === "End" ? -1 : stops.indexOf(active) + (back ? -1 : 1);
      const next = stops.at(index % stops.length);
      this.#focus(next);
      next.scrollIntoView({ block: "nearest" });
    } else return;
    event.preventDefault();
  }

  close(refocus = true) {
    const { box, anchor } = this;
    if (!box) return;
    this.box = null;
    this.win.removeEventListener("mousedown", this.outside, true);
    this.win.removeEventListener("resize", this.resized);
    anchor.setAttribute("aria-expanded", "false");
    box.remove();
    if (refocus) this.#focus(anchor);
  }
}
