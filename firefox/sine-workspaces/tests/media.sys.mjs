// Exercise native Firefox sharing updates and mute targets without capturing
// anything or requiring audio hardware in the headless test profile.
export async function runMedia(win, c, strip) {
  const { Appearance } = ChromeUtils.importESModule("chrome://sine-workspaces/content/src/store.sys.mjs");
  const b = win.gBrowser;
  const host = b.tabContainer;
  const sidebar = win.SidebarController._state;
  const expanded = sidebar.launcherExpanded;
  const selected = b.selectedTab;
  const add = () => b.addTrustedTab("about:blank", { inBackground: true, skipAnimation: true });
  const meeting = add(), music = add(), pin = add();
  const enabled = Ci.nsIMediaManagerService.STATE_CAPTURE_ENABLED;
  const disabled = Ci.nsIMediaManagerService.STATE_CAPTURE_DISABLED;
  const share = (tab, webRTC) => b.updateBrowserSharing(tab.linkedBrowser, { webRTC });
  const state = { sharing: "screen", screen: "Window", camera: enabled, microphone: enabled };
  const activity = tab => tab.getAttribute("sine-media");
  const sound = (tab, on = true, attr = "soundplaying") => {
    tab.toggleAttribute(attr, on);
    b._tabAttrModified(tab, [attr]);
  };
  const check = (value, label) => {
    if (!value) throw new Error(label);
    dump("SW PASS " + label + "\n");
  };
  const icons = tab => [...tab.querySelectorAll(".sine-capture image")];
  const rect = node => node.getBoundingClientRect();
  const css = node => win.getComputedStyle(node);
  const wait = ms => new Promise(resolve => win.setTimeout(resolve, ms));
  const visible = el => rect(el).width > 0 && css(el).visibility === "visible";
  const click = node => node.dispatchEvent(new win.MouseEvent("click", { bubbles: true, button: 0 }));
  // Changing the tab strip attribute alone leaves a collapsed sidebar at
  // icon width when the profile was last closed with the launcher folded.
  sidebar.launcherExpanded = true;
  c.select(meeting);
  b.pinTab(pin);
  await wait(100);
  sound(music);
  sound(meeting);
  share(meeting, state);
  share(pin, { sharing: "microphone", microphone: enabled });
  for (const id of ["native", "porcelain", "porcelain-dark", "copper", "copper-light", "graphite", "graphite-light"]) {
    Appearance.value = id;
    const badges = icons(meeting);
    check(activity(meeting) === "screen camera microphone audio" && badges.length === 3 &&
      badges.every(el => visible(el) && css(el).backgroundImage.includes(el.getAttribute("sine-device") + ".svg")) &&
      new Set(badges.map(el => css(el).backgroundColor)).size === 3 &&
      visible(meeting.audioButton) && visible(music.audioButton) && visible(icons(pin)[0]) &&
      css(music.audioButton).backgroundColor !== "rgba(0, 0, 0, 0)" &&
      css(meeting.sharingIcon).display === "none" && css(pin.sharingIcon).display === "none",
      id + " shows simultaneous devices, background audio and a pinned mic");
  }
  share(meeting, { ...state, microphone: disabled });
  check(activity(meeting) === "screen camera audio" && icons(meeting).length === 2,
    "pausing only the microphone updates the badges while the primary device stays unchanged");
  share(meeting, { ...state, sharing: "camera", screen: "BrowserPaused", microphone: disabled });
  check(activity(meeting) === "camera audio", "paused tab sharing and a disabled mic are not live");
  share(meeting, { ...state, paused: true, camera: disabled, microphone: disabled, screen: "WindowPaused" });
  check(activity(meeting) === "audio" && !icons(meeting).length,
    "pausing every capture device leaves just the playing indicator");
  share(meeting, state);
  const screenIcon = icons(meeting)[0];
  click(meeting.audioButton);
  check(meeting.muted && activity(meeting) === "screen camera microphone" && visible(meeting.audioButton) &&
    icons(meeting)[0] === screenIcon,
    "clicking Firefox's speaker mutes only playback and keeps capture visible");
  click(meeting.audioButton);
  check(!meeting.muted && activity(meeting)?.includes("audio"), "the same native control unmutes");
  sound(music, true, "soundplaying-scheduledremoval");
  check(!activity(music) && music.soundPlaying, "Firefox's delayed speaker removal does not imply live audio");
  sound(music, false, "soundplaying-scheduledremoval");
  sound(music, true, "activemedia-blocked");
  check(!activity(music), "blocked autoplay is not shown as playing");
  sound(music, false, "activemedia-blocked");
  host.removeAttribute("expanded");
  check(icons(meeting).every(visible) && visible(music.querySelector(".tab-icon-overlay")) &&
    css(meeting.querySelector(".sine-capture")).position === "absolute",
    "collapsed rows keep capture visible and use Firefox's corner mute target");
  click(music.querySelector(".tab-icon-overlay"));
  check(music.muted && meeting.selected && !activity(music),
    "the compact speaker mutes the background tab without selecting it");
  click(music.querySelector(".tab-icon-overlay"));
  host.setAttribute("expanded", "true");
  const split = b.addTabSplitView([meeting, music]);
  await wait(120);
  const pane = rect(meeting);
  check([...icons(meeting), meeting.audioButton, meeting.querySelector(".tab-close-button")].every(el =>
    visible(el) && rect(el).left >= pane.left && rect(el).right <= pane.right),
    "split indicators and close target stay in their own pane");
  split.unsplitTabs();
  c.select(selected);
  const other = c.activeId === "ws6" ? "ws5" : "ws6";
  const chip = strip._chips.get(other).chip;
  const name = chip.getAttribute("aria-label");
  const peer = add();
  c.moveTabsToWorkspace([meeting, peer], other);
  const callBrowser = meeting.linkedBrowser;
  const kept = () => c.isLoaded(meeting) && meeting.linkedBrowser === callBrowser;
  c.unloadWorkspace(other);
  check(kept() && !c.isLoaded(peer), "workspace unload keeps a live call and unloads its ordinary neighbor");
  share(meeting, { ...state, paused: true, camera: disabled, microphone: disabled, screen: "WindowPaused" });
  sound(meeting, false);
  c.unloadWorkspace(other);
  check(kept() && !meeting.hasAttribute("sharing") && !activity(meeting),
    "a fully paused call stays loaded without a live device indicator");
  c.tree.unload(meeting, true);
  check(kept(), "branch parking protects a call even when every track is paused");
  c.tools.dismiss();
  b.removeTab(peer, { animate: false, skipSessionStore: true });
  share(meeting, state);
  sound(meeting);
  c.moveTabsToWorkspace([music], other);
  check(chip.getAttribute("sine-device") === "screen" &&
    ["Sharing screen", "Using microphone", "Using camera", "Playing audio"].every(s =>
      chip.getAttribute("aria-label").includes(s)) &&
    c.tools.entries().find(item => item.tab === meeting)?.meta.includes("Using microphone"),
    "hidden workspace names all live devices and tab search identifies their source");
  c.tools.search();
  const input = c.tools.panel.querySelector("input");
  input.value = "sharing screen";
  input.dispatchEvent(new win.Event("input"));
  input.dispatchEvent(new win.KeyboardEvent("keydown", { key: "Enter" }));
  check(meeting.selected && c.activeId === other && !chip.hasAttribute("sine-device"),
    "searching for screen sharing reveals the source and clears the destination workspace badge");
  c.select(selected);
  b.resetBrowserSharing(meeting.linkedBrowser);
  sound(meeting, false);
  check(chip.getAttribute("sine-device") === "audio" && !activity(meeting) && !icons(meeting).length,
    "stopping sharing clears the tab and reveals remaining workspace activity");
  b.removeTab(music, { animate: false, skipSessionStore: true });
  check(!chip.hasAttribute("sine-device") && chip.getAttribute("aria-label") === name,
    "closing the last playing tab clears the workspace badge");
  b.resetBrowserSharing(pin.linkedBrowser);
  for (const tab of [meeting, pin]) b.removeTab(tab, { animate: false, skipSessionStore: true });
  sidebar.launcherExpanded = expanded;
  Appearance.value = "native";
}
