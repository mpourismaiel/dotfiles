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
  // Firefox clears a tab's speaker and title when its first page arrives, even
  // for about:blank. Let that finish before simulating media on the tab.
  const loaded = tab => new Promise((resolve, reject) => {
    const browser = tab.linkedBrowser;
    const { STATE_STOP, STATE_IS_NETWORK } = Ci.nsIWebProgressListener;
    let arrived = false;
    const finish = settle => {
      win.clearTimeout(timer);
      browser.removeProgressListener(listener);
      settle();
    };
    const listener = {
      QueryInterface: ChromeUtils.generateQI(["nsIWebProgressListener", "nsISupportsWeakReference"]),
      onLocationChange(progress) { arrived ||= progress.isTopLevel; },
      onStateChange(progress, request, flags) {
        if (arrived && progress.isTopLevel && flags & STATE_STOP && flags & STATE_IS_NETWORK) finish(resolve);
      },
    };
    const timer = win.setTimeout(() => finish(() => reject(new Error("Media fixture page did not load"))), 30000);
    browser.addProgressListener(listener, Ci.nsIWebProgress.NOTIFY_LOCATION | Ci.nsIWebProgress.NOTIFY_STATE_NETWORK);
  });
  const meeting = add(), music = add(), pin = add();
  await Promise.all([meeting, music, pin].map(loaded));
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
  const live = host.querySelector(".sine-live-tabs");
  const divider = () => css(live).borderBottomWidth === "1px";
  const first = () => live.querySelector(".sine-live-jump");
  // Changing the tab strip attribute alone leaves a collapsed sidebar at
  // icon width when the profile was last closed with the launcher folded.
  sidebar.launcherExpanded = true;
  c.select(meeting);
  b.pinTab(pin);
  await wait(100);
  check(!visible(live) && !divider(), "pins alone have no Live Tabs divider or reserved space");
  const order = [...b.tabs];
  sound(music);
  sound(meeting);
  share(meeting, state);
  share(pin, { sharing: "microphone", microphone: enabled });
  check([...live.children].map(node => node.getAttribute("sine-device")).join() === "screen,microphone,audio" &&
    first().querySelectorAll("[sine-device]").length === 3 && b.tabs.length === order.length &&
    order.every((tab, i) => tab === b.tabs[i]), "Live Tabs prioritizes capture and mirrors each tab once in place");
  meeting.setAttribute("label", "Design review");
  meeting.setAttribute("image", "chrome://browser/skin/tabs.svg");
  b._tabAttrModified(meeting, ["label", "image"]);
  check(first().querySelector("strong").textContent === "Design review" &&
    first().querySelector("img").src === meeting.getAttribute("image"),
    "live titles and favicons follow Firefox tab changes");
  for (const id of ["native", "porcelain", "porcelain-dark", "copper", "copper-light", "graphite", "graphite-light"]) {
    Appearance.value = id;
    const badges = icons(meeting);
    check(visible(live) && divider() && rect(live).bottom <= rect(pin).top &&
      live.scrollHeight > live.clientHeight && visible(live.querySelector('button[sine-device="audio"]')),
      id + " limits Live Tabs to a scrolling list above the visible pins");
    check(activity(meeting) === "screen camera microphone audio" && badges.length === 3 &&
      badges.every(el => visible(el) && css(el).backgroundImage.includes(el.getAttribute("sine-device") + ".svg")) &&
      new Set(badges.map(el => css(el).backgroundColor)).size === 3 &&
      visible(meeting.audioButton) && visible(music.audioButton) && visible(icons(pin)[0]) &&
      css(music.audioButton).backgroundColor !== "rgba(0, 0, 0, 0)" &&
      css(meeting.sharingIcon).display === "none" && css(pin.sharingIcon).display === "none",
      id + " shows simultaneous devices, background audio and a pinned mic");
  }
  Appearance.liveTabs = "capture";
  check(live.childElementCount === 2 && activity(music) === "audio", "capture mode omits only audio-only rows");
  Appearance.liveTabs = "off";
  check(!live.childElementCount && !visible(live) && !divider() && icons(meeting).length === 3,
    "disabling shortcuts keeps the original tab indicators");
  Appearance.liveTabs = "all";
  c.setSuperPinned([music, pin], true);
  const favorite = live.firstElementChild;
  check(live.childElementCount === 3 && favorite.hasAttribute("data-super-pinned") &&
    favorite.getAttribute("sine-device") === "audio" && visible(favorite.querySelector(".sine-unpin")) &&
    live.lastElementChild.getAttribute("sine-device") === "screen",
    "a super-pinned audio source appears only once, above automatic media rows");
  sound(music, false);
  check(live.firstElementChild === favorite && !favorite.hasAttribute("sine-device") &&
    favorite.textContent.includes("Super-pinned"), "stopping playback keeps a favorite in place");
  Appearance.liveTabs = "off";
  check(live.childElementCount === 2 && visible(favorite), "turning off automatic shortcuts keeps super-pins");
  favorite.querySelector(".sine-unpin").click();
  check(!c.superPins.has(music) && meeting.selected && music.isOpen && live.childElementCount === 1,
    "the shortcut pin removes only the favorite without switching tabs");
  c.setSuperPinned([pin], false);
  sound(music);
  Appearance.liveTabs = "all";
  strip.frame.show("sleeping");
  check(visible(live) && !divider(), "the divider disappears when a filter hides the pins");
  strip.frame.show("all");
  Appearance.value = "porcelain-dark";
  strip.frame.setReading(true);
  check(!visible(live), "reading mode keeps its narrow sidebar");
  strip.frame.setReading(false);
  Appearance.value = "graphite-light";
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
  const shortcutIcon = first().querySelector('[sine-device="screen"]');
  click(meeting.audioButton);
  check(meeting.muted && activity(meeting) === "screen camera microphone" && visible(meeting.audioButton) &&
    icons(meeting)[0] === screenIcon && first().contains(shortcutIcon) &&
    !visible(live.firstElementChild.querySelector('button[sine-device="audio"]')),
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
  check(!visible(live) && icons(meeting).every(visible) && visible(music.querySelector(".tab-icon-overlay")) &&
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
  // The snapshot test leaves a pin in ws6. Exercise a destination without pins.
  const other = [...strip._chips.keys()].find(id =>
    id !== c.activeId && !c.orderedTabs(id).some(tab => tab.pinned));
  const chip = strip._chips.get(other).chip;
  const name = chip.getAttribute("aria-label");
  const peer = add();
  c.moveTabsToWorkspace([meeting, peer], other);
  const callBrowser = meeting.linkedBrowser;
  const kept = () => c.isLoaded(meeting) && meeting.linkedBrowser === callBrowser;
  c.unloadWorkspace(other);
  check(kept() && !c.isLoaded(peer), "workspace unload keeps a live call and unloads its ordinary neighbor");
  c.setSuperPinned([peer], true);
  check(!c.isLoaded(peer) && first().getAttribute("aria-label").includes(name),
    "an unloaded favorite in another workspace stays asleep until selected");
  share(meeting, { ...state, paused: true, camera: disabled, microphone: disabled, screen: "WindowPaused" });
  sound(meeting, false);
  c.unloadWorkspace(other);
  check(kept() && !meeting.hasAttribute("sharing") && !activity(meeting),
    "a fully paused call stays loaded without a live device indicator");
  c.tree.unload(meeting, true);
  check(kept(), "branch parking protects a call even when every track is paused");
  c.tools.dismiss();
  b.removeTab(peer, { animate: false, skipSessionStore: true });
  check(!c.superPins.has(peer) && !live.querySelector("[data-super-pinned]"),
    "closing a sleeping favorite removes its shortcut");
  share(meeting, state);
  sound(meeting);
  c.moveTabsToWorkspace([music], other);
  check(first().getAttribute("aria-label").includes(name), "live shortcuts follow workspace moves");
  live.lastElementChild.querySelector('button[sine-device="audio"]').click();
  check(music.muted && selected.selected && c.activeId !== other && live.childElementCount === 2,
    "muting a remote shortcut leaves the workspace and selection alone");
  music.toggleMuteAudio();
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
  check(visible(live) && !divider() && !visible(pin), "pins in other workspaces do not add a divider");
  Appearance.liveTabs = "off";
  check(!visible(live) && !divider(), "no shortcuts and no pins leave no separator");
  Appearance.liveTabs = "all";
  const folder = b.addTabGroup([music, meeting], { label: "Meetings", insertBefore: music });
  await wait(100);
  c.select(selected);
  c.tree.attach(meeting, music);
  c.tree.toggle(music);
  folder.collapsed = true;
  check(c.tree.folded(music) && folder.collapsed && divider(), "the source can be folded and hidden under a folder");
  strip.frame.show("loaded");
  first().click();
  check(meeting.selected && c.activeId === other && !c.tree.folded(music) && !folder.collapsed &&
    meeting.group === folder && c.tree.parent(meeting) === music && !host.hasAttribute("sine-filter"),
    "clicking Live Tabs reveals the original nested tab across workspaces and exits the filter");
  c.select(selected);
  b.resetBrowserSharing(meeting.linkedBrowser);
  sound(meeting, false);
  check(chip.getAttribute("sine-device") === "audio" && !activity(meeting) && !icons(meeting).length,
    "stopping sharing clears the tab and reveals remaining workspace activity");
  b.removeTab(music, { animate: false, skipSessionStore: true });
  check(!chip.hasAttribute("sine-device") && chip.getAttribute("aria-label") === name,
    "closing the last playing tab clears the workspace badge");
  b.resetBrowserSharing(pin.linkedBrowser);
  check(!live.childElementCount && !visible(live) && !divider(), "quiet tabs leave no shortcuts or divider");
  for (const tab of [meeting, pin]) b.removeTab(tab, { animate: false, skipSessionStore: true });
  sidebar.launcherExpanded = expanded;
  Appearance.value = "native";
}
