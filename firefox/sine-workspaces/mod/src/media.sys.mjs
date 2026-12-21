// ==UserScript==
// @ignorecache
// ==/UserScript==
//
// Show Firefox's current media activity without opening a device, changing
// permissions or binding a discarded browser. Keep native audio controls.
import Store from "./store.sys.mjs";

const labels = {
  screen: "Sharing screen",
  camera: "Using camera",
  microphone: "Using microphone",
  audio: "Playing audio",
};
const events = ["TabAttrModified", "TabOpen", "TabClose"];
const attributes = new Set(["sharing", "soundplaying", "soundplaying-scheduledremoval", "muted", "activemedia-blocked"]);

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
    for (const type of events) this.host.addEventListener(type, this);
    for (const tab of owner.win.gBrowser.tabs) this.update(tab);
  }

  handleEvent({ type, target, detail }) {
    if (type === "TabAttrModified" && !detail.changed.some(key => attributes.has(key))) return;
    if (this.update(target, type === "TabClose")) this.updateChips();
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
      const kinds = Object.keys(labels).filter(kind => live?.has(kind));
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
    for (const tab of this.live.keys()) this.update(tab, true);
  }
}
