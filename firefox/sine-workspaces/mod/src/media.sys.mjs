// ==UserScript==
// @ignorecache
// ==/UserScript==
//
// Show Firefox's current media activity without opening a device, changing
// permissions or binding a discarded browser. Live Tabs mirrors each source
// in this window while leaving its native tab and audio controls in place.
import Store from "./store.sys.mjs";
import { displayedIcon } from "./tab-display.sys.mjs";

const labels = {
  screen: "Sharing screen",
  camera: "Using camera",
  microphone: "Using microphone",
  audio: "Playing audio",
};
const events = ["TabAttrModified", "TabOpen", "TabClose"];
const attributes = new Set(["sharing", "soundplaying", "soundplaying-scheduledremoval", "muted", "activemedia-blocked"]);
const priority = Object.keys(labels);
const silent = [];

// Firefox clears the visible sharing attribute when all tracks are paused.
// The capture session still belongs to the page and must survive an unload.
export function hasCaptureSession(tab) {
  return tab.hasAttribute("sharing") ||
    !!(tab.linkedPanel && tab.linkedBrowser?._sharingState?.webRTC?.sharing);
}

function activity(tab) {
  const devices = [];
  const primary = tab.getAttribute("sharing");
  if (["screen", "camera", "microphone"].includes(primary)) {
    // The tab attribute reports only the highest-priority live device.
    // getTabSharingState normalizes paused streams to true, so read the
    // individual capture states before Firefox discards that distinction.
    const rtc = tab.linkedBrowser?._sharingState?.webRTC;
    if (!rtc?.paused) {
      if (rtc?.screen && !String(rtc.screen).endsWith("Paused")) devices.push("screen");
      for (const kind of ["camera", "microphone"]) {
        if (rtc?.[kind] === Ci.nsIMediaManagerService.STATE_CAPTURE_ENABLED) devices.push(kind);
      }
      if (!devices.includes(primary)) devices.unshift(primary);
    }
  }
  if (tab.soundPlaying && !tab.muted && !tab.hasAttribute("soundplaying-scheduledremoval") &&
      !tab.hasAttribute("activemedia-blocked")) devices.push("audio");
  return devices;
}

export function mediaDescription(tab) {
  return activity(tab).map(kind => labels[kind]).join(", ");
}

export class TabMedia {
  constructor(owner) {
    this.owner = owner;
    this.host = owner.win.gBrowser.tabContainer;
    this.live = new Map();
    this.rows = new Map();
    this.section = owner.controller.tools.element("div");
    this.section.className = "sine-live-tabs";
    this.section.setAttribute("role", "group");
    this.section.setAttribute("aria-label", "Live Tabs");
    // The tab strip treats clicks in its empty space as browser commands.
    for (const type of ["click", "dblclick", "mousedown", "keydown"]) {
      this.section.addEventListener(type, e => e.stopPropagation());
    }
    for (const type of events) this.host.addEventListener(type, this);
    for (const tab of owner.win.gBrowser.tabs) this.update(tab);
  }

  handleEvent({ type, target, detail }) {
    if (type !== "TabAttrModified" || detail.changed.some(key => attributes.has(key))) {
      if (this.update(target, type === "TabClose")) return this.updateChips();
    }
    if (type === "TabAttrModified" && this.rows.has(target) &&
        detail.changed.some(key => key === "image" || key === "label")) {
      this.#refreshRow(target, this.rows.get(target));
    }
  }

  setMode(mode) {
    if (this.mode === mode) return;
    this.mode = mode;
    this.#syncRows();
  }

  #makeRow(tab) {
    const { controller, frame } = this.owner;
    const { tools } = controller;
    const node = tools.element("div");
    node.className = "sine-live-row";
    const jump = tools.button("", () => {
      if (!tab.isOpen) return;
      if (frame.view !== "all") frame.show("all");
      controller.select(tab);
      if (tab.selected) tab.scrollIntoView({ block: "nearest" });
    });
    jump.className = "sine-live-jump";
    const icon = tools.element("img");
    icon.alt = "";
    icon.draggable = false;
    const text = tools.element("span");
    const title = tools.element("strong");
    const detail = tools.element("small");
    const workspace = tools.element("span");
    const status = tools.element("span");
    detail.append(workspace, status);
    text.append(title, detail);
    const badges = tools.element("span");
    badges.className = "sine-live-devices";
    jump.append(icon, text, badges);
    const mute = tools.button("", () => {
      if (tab.isOpen && !tab.muted && this.live.get(tab)?.includes("audio")) tab.toggleMuteAudio();
    });
    mute.setAttribute("sine-device", "audio");
    const unpin = tools.button("", () => controller.setSuperPinned([tab], false));
    unpin.className = "sine-unpin";
    unpin.append(frame.icon("pin"));
    node.append(jump, mute, unpin);
    // Follow the painted image. Fallbacks and color scheme changes replace it
    // without a TabAttrModified event.
    const paint = () => {
      const src = displayedIcon(tab);
      if (icon.getAttribute("src") !== src) icon.setAttribute("src", src);
    };
    const observer = new this.owner.win.MutationObserver(paint);
    if (tab.iconImage) observer.observe(tab.iconImage, { attributeFilter: ["src"] });
    return { node, jump, paint, icon, observer, title, workspace, status, badges, mute, unpin };
  }

  #refreshRow(tab, row) {
    const devices = this.live.get(tab) || silent;
    const pinned = this.owner.controller.superPins.has(tab);
    if (row.pinned !== pinned) {
      row.pinned = pinned;
      row.node.toggleAttribute("data-super-pinned", pinned);
      row.unpin.hidden = !pinned;
    }
    const name = Store.getWorkspace(Store.getTabWorkspace(tab) || Store.defaultId)?.name || "";
    const title = tab.label || "Untitled tab";
    row.paint();
    if (row.title.textContent !== title) {
      row.title.textContent = title;
      row.mute.title = "Mute playback on " + title;
      row.mute.setAttribute("aria-label", row.mute.title);
      row.unpin.title = "Remove super-pin from " + title;
      row.unpin.setAttribute("aria-label", row.unpin.title);
    }
    if (row.workspace.textContent !== name) row.workspace.textContent = name;
    const description = [title, name, pinned && "Super-pinned", ...devices.map(kind => labels[kind])]
      .filter(Boolean).join(" · ");
    if (row.jump.title !== description) {
      row.jump.title = description;
      row.jump.setAttribute("aria-label", description);
    }
    if (row.devices === devices) return;
    row.devices = devices;
    row.mute.hidden = !devices.includes("audio");
    if (devices.length) row.node.setAttribute("sine-device", devices[0]);
    else row.node.removeAttribute("sine-device");
    row.status.textContent = devices[0] === "camera" && devices.includes("microphone")
      ? "Camera and mic" : labels[devices[0]] || "Super-pinned";
    // Audio can come and go between sentences. Leave capture badges alone.
    const capture = devices.filter(kind => kind !== "audio");
    const key = capture.join();
    if (row.capture === key) return;
    row.capture = key;
    row.badges.replaceChildren();
    for (const kind of capture) {
      const badge = this.owner.controller.tools.element("span");
      badge.setAttribute("sine-device", kind);
      badge.title = labels[kind];
      row.badges.append(badge);
    }
  }

  // Keep the original tabs in place and preserve focus on unchanged shortcuts.
  // Stable sorting keeps sources with equal priority in their original order.
  #syncRows() {
    const pins = this.owner.controller.superPins;
    if (!pins.size && !this.live.size && !this.rows.size) return;
    // The preference filters automatic shortcuts only. A favorite playing
    // audio stays in its own position with the usual speaker button.
    const tabs = new Set(pins);
    if (this.mode !== "off") {
      const active = [...this.live].filter(([, devices]) => this.mode === "all" || devices[0] !== "audio");
      active.sort(([, a], [, b]) => priority.indexOf(a[0]) - priority.indexOf(b[0]));
      for (const [tab] of active) tabs.add(tab);
    }
    for (const [tab, row] of this.rows) {
      if (tabs.has(tab)) continue;
      row.observer.disconnect();
      row.node.remove();
      this.rows.delete(tab);
    }
    const first = this.section.firstChild;
    let next = first;
    for (const tab of tabs) {
      if (!this.rows.has(tab)) this.rows.set(tab, this.#makeRow(tab));
      const row = this.rows.get(tab);
      this.#refreshRow(tab, row);
      if (row.node !== next) this.section.insertBefore(row.node, next);
      next = row.node.nextSibling;
    }
    if (this.section.firstChild !== first && this.section.firstChild?.getAttribute("sine-device") === "screen") {
      this.section.scrollTop = 0;
    }
  }

  update(tab, closing = false) {
    const devices = closing || tab.closing ? [] : activity(tab);
    const before = this.live.get(tab) || [];
    if (before.length === devices.length && before.every((kind, i) => kind === devices[i])) return false;
    if (devices.length) this.live.set(tab, devices);
    else this.live.delete(tab);

    if (devices.length) tab.setAttribute("sine-media", devices.join(" "));
    else tab.removeAttribute("sine-media");

    // Audio may start and stop frequently on calls. Leave the other devices
    // and their tooltips in place when only the speaker changes.
    const capture = devices.filter(kind => kind !== "audio");
    if (capture.join() === before.filter(kind => kind !== "audio").join()) return true;
    const content = tab.querySelector(".tab-content");
    content?.querySelector(".sine-capture")?.remove();
    if (content && capture.length) {
      const group = tab.ownerDocument.createXULElement("hbox");
      group.className = "sine-capture";
      for (const kind of capture) {
        const icon = tab.ownerDocument.createXULElement("image");
        icon.setAttribute("sine-device", kind);
        icon.setAttribute("role", "img");
        icon.setAttribute("aria-label", labels[kind]);
        icon.setAttribute("tooltiptext", labels[kind]);
        group.append(icon);
      }
      content.append(group);
    }
    return true;
  }

  // Only visit live tabs on workspace changes. A hidden workspace gets one
  // badge (screen first), with the full set in its accessible name and tooltip.
  updateChips() {
    this.#syncRows();
    const byWorkspace = new Map();
    for (const [tab, devices] of this.live) {
      const id = Store.getTabWorkspace(tab) || Store.defaultId;
      if (id === this.owner.controller.activeId) continue;
      if (!byWorkspace.has(id)) byWorkspace.set(id, new Set());
      for (const kind of devices) byWorkspace.get(id).add(kind);
    }
    for (const [id, { chip, name }] of this.owner._chips) {
      const live = byWorkspace.get(id);
      if (!live && !chip.hasAttribute("sine-device")) continue;
      const kinds = priority.filter(kind => live?.has(kind));
      const title = [name, ...kinds.map(kind => labels[kind])].join(" · ");
      if (title === chip.getAttribute("tooltiptext")) continue;
      if (live) chip.setAttribute("sine-device", kinds[0]);
      else chip.removeAttribute("sine-device");
      chip.setAttribute("tooltiptext", title);
      chip.setAttribute("aria-label", title);
    }
  }

  destroy() {
    for (const type of events) this.host.removeEventListener(type, this);
    this.section.remove();
    this.section.replaceChildren();
    for (const { observer } of this.rows.values()) observer.disconnect();
    this.rows.clear();
    for (const tab of this.live.keys()) this.update(tab, true);
  }
}
