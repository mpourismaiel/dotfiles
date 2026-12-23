// Run against a temporary configuration in the guarded test profile, after
// the bulk editor and snapshot fixtures, before their file is restored.
export async function runSettings(win, c, store, path, check, wait) {
  const b = win.gBrowser;
  const before = b.selectedTab;
  await store.reload();
  const original = store.config;
  const count = original.workspaces.length;
  win.document.querySelector('#sine-workspaces-menu [label="Workspace settings…"]').doCommand();
  const tab = b.selectedTab;
  const page = tab.linkedBrowser;
  const field = sel => page.contentDocument?.querySelector("#sine-ws-settings " + sel);
  for (let i = 0; i < 100 && !field("#sw-add"); i++) await wait(25);
  const input = (element, value, event = "input") => {
    element.value = value;
    element.dispatchEvent(new page.contentWindow.Event(event, { bubbles: true }));
  };
  const change = (sel, value) => input(field(sel), value, "change");
  const click = sel => field(sel).click();
  const status = () => field(".sw-actions [role=status]").textContent;
  const save = async () => {
    click("#sw-save");
    for (let i = 0; i < 100 && field(".sw-editor").inert; i++) await wait(20);
    if (status() !== "Saved") throw new Error("Settings save failed: " + status());
    c.onConfigReloaded();
  };
  const last = ".sw-space:last-child ";
  const dialog = () => field("dialog");
  const done = "dialog .primary";
  try {
    check(page.currentURI.spec === "about:preferences#workspaces" &&
      field(".sw-list").children.length === count && !dialog().open,
      "workspace menu opens the compact list inside Firefox Settings");
    const root = win.document.documentElement;
    click('[name="sw-pins"][value="filled"]');
    change("#sw-columns", "4");
    change("#sw-pinSize", "48");
    check(root.dataset.sinePins === "filled" && root.style.getPropertyValue("--sw-pin-columns") === "4" &&
      root.style.getPropertyValue("--sw-pin-min") === "48px" && field("#sw-save").disabled,
      "tile style, minimum size and row limit apply independently of workspace drafts");
    change("#sw-columns", "0");
    check(field("#sw-pinSize").disabled && !root.hasAttribute("sine-square-pins"), "Firefox layout disables minimum tile size");
    click('[name="sw-pins"][value="framed"]');
    change("#sw-columns", "6");
    change("#sw-pinSize", "32");

    const transfer = new page.contentWindow.DataTransfer();
    const drag = (selector, type) => field(selector).dispatchEvent(new page.contentWindow.DragEvent(type,
      { bubbles: true, cancelable: true, dataTransfer: transfer }));
    drag(".sw-grip", "dragstart");
    drag(".sw-space:nth-child(2)", "dragover");
    drag(".sw-space:nth-child(2)", "drop");
    check(field(".sw-name").value === original.workspaces[1].name, "a drag from the handle changes workspace order");
    click("#sw-reset");
    click("#sw-add");
    input(field(last + ".sw-name"), "Design");
    click(last + ".sw-emoji");
    input(field('dialog input[type="search"]'), "art");
    click('dialog [title="art design paint"]');
    click(last + '.sw-routing');
    change('dialog [aria-label="Default container"]', "2");
    click("#sw-add-rule");
    click("dialog .sw-actions button");
    click(last + ".sw-routing");
    check(dialog().open && !field(".sw-rule-row") && !field('dialog select').value,
      "cancel discards the default container and new rules");
    change('dialog [aria-label="Default container"]', "2");
    click("#sw-add-rule");
    input(field(".sw-rule-row input"), "https://design.invalid/*");
    click("#sw-add-rule");
    change(".sw-rule-row:last-child select", "regex");
    input(field(".sw-rule-row:last-child input"), "[");
    check(!field(".sw-rule-row:last-child input").validity.valid, "invalid regular expressions are flagged");
    input(field(".sw-rule-row:last-child input"), "^https://design[.]invalid/private");
    change('.sw-rule-row:last-child [aria-label="Rule container"]', "none");
    input(field('dialog [aria-label="Test URL"]'), "https://design.invalid/private");
    const result = () => field("dialog [role=status]").textContent;
    check(result().includes("Design") && !result().includes("No container"), "rule tester honors the inherited workspace default");
    click('.sw-rule-row:last-child [title="Move rule up"]');
    check(result().includes("No container"), "reordering rules changes the first match in the tester");
    click("#sw-add-rule");
    input(field(".sw-rule-row:last-child input"), "https://other-design.invalid/*");
    change('.sw-rule-row:last-child [aria-label="Rule container"]', "1");
    click(done);
    click(last + '[title="Move workspace up"]');
    click('.sw-badge input[type="checkbox"]');
    input(field('.sw-badge input[type="color"]'), "#1199bb");
    check(!dialog().open && (await IOUtils.readJSON(path)).workspaces.length === count,
      "Done updates the list draft and leaves the saved configuration alone");
    await save();
    const config = await IOUtils.readJSON(path);
    const ws = config.workspaces.at(-2);
    check(ws.name === "Design" && ws.icon === "🎨" && config.badgeColor === "#1199bb" &&
      ws.containerId === 2 && ws.rules.length === 3 && ws.rules[0].type === "regex" &&
      ws.rules[0].containerId === "none" && ws.rules[1].containerId === null && ws.rules[2].containerId === 1,
      "saving persists order, name, icon, badge color, ordered rules and all container modes");
    const routed = b.addTrustedTab("https://design.invalid/project", { inBackground: true, skipAnimation: true });
    check(store.getTabWorkspace(routed) === ws.id && routed.userContextId === 2,
      "a saved rule routes a new tab into its workspace and container");
    const stale = win.structuredClone(original);
    stale.workspaces[0].name = "Old draft";
    let blocked = false;
    try { await store.saveDraft(original, stale); } catch (error) { blocked = error.message.includes("changed"); }
    check(blocked && (await IOUtils.readJSON(path)).workspaces.at(-2).id === ws.id,
      "an older editor cannot overwrite another tab's changes");
    click('.sw-space:nth-last-child(2) [title="Remove workspace"]');
    click(done);
    click("#sw-reset");
    check(field(".sw-list").children.length === count + 1, "Reset restores unsaved removals");
    click('.sw-space:nth-last-child(2) [title="Remove workspace"]');
    click(done);
    await save();
    check(!store.hasWorkspace(ws.id) && routed.isOpen && store.getTabWorkspace(routed) === store.defaultId,
      "deleting a workspace keeps its tabs accessible in the first workspace");
    b.removeTab(routed, { animate: false, skipSessionStore: true });
  } finally {
    if (dialog()?.open) dialog().close();
    if (tab !== before) b.removeTab(tab, { animate: false, skipSessionStore: true });
    await store.save(original);
    c.onConfigReloaded();
    c.select(before);
  }
}
