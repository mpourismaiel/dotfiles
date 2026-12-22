// Firefox inherits the tab's label and image into separate child elements.
// Check what is actually displayed on lazy tabs, including after teardown.
export async function runTabDisplay(win, c, store) {
  const { WorkspaceTabMenu } = ChromeUtils.importESModule("chrome://sine-workspaces/content/src/tabmenu.sys.mjs");
  const menu = new WorkspaceTabMenu(win, c);
  const waitFor = async (condition, label) => {
    for (let i = 0; i < 80; i++) {
      if (condition()) {
        dump("SW PASS " + label + "\n");
        return;
      }
      await new Promise(resolve => win.setTimeout(resolve, 25));
    }
    throw new Error(label);
  };
  const entry = { url: "https://icon.invalid/page", title: "Test page" };
  const [tab, donor] = c.openTabs([entry, entry], { wsId: c.activeId });
  const [other] = c.openTabs([entry], { wsId: c.activeId, userContextId: 1 });
  const png = "data:image/png;base64,iVBORw0KGgoAAAANSUhEUgAAAAEAAAABCAQAAAC1HAwCAAAAC0lEQVR42mP8/x8AAwMCAO+jRZkAAAAASUVORK5CYII=";
  const icon = tab.iconImage;
  store.setNickname(tab, "  Short  ");
  menu.build();
  await waitFor(() => tab.textLabel.textContent === "Short" && icon.naturalWidth === 32 &&
    !tab.hasAttribute("image") && !c.isLoaded(tab),
    "a nickname and decoded fallback icon appear without waking the tab");
  tab.setAttribute("label", "Updated title");
  await new Promise(resolve => win.setTimeout(resolve, 0)); // allow Firefox's label inheritance to run
  await waitFor(() => tab.label === "Updated title" && tab.textLabel.textContent === "Short" &&
    c.tools.entries().some(e => e.tab === tab && e.title === "Short" && e.text.includes("updated title")),
    "native title updates keep the short name and both search terms");
  donor.setAttribute("image", png);
  await waitFor(() => icon.getAttribute("src") === png && other.iconImage.naturalWidth === 32 &&
    win.getComputedStyle(icon).opacity === win.getComputedStyle(donor.iconImage).opacity &&
    !c.isLoaded(tab) && !c.isLoaded(other),
    "a sleeping tab only borrows a PNG within its container and keeps native sleeping opacity");
  menu.destroy();
  if (tab.textLabel.textContent !== tab.label || icon.hasAttribute("src") ||
      donor.iconImage.getAttribute("src") !== png || store.nickname(tab) !== "Short") {
    throw new Error("Tab display teardown failed");
  }
  dump("SW PASS teardown restores native titles and icons without losing saved names\n");
  for (const t of [tab, donor, other]) win.gBrowser.removeTab(t, { animate: false, skipSessionStore: true });
}
