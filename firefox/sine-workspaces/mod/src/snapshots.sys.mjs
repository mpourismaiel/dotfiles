// ==UserScript==
// @ignorecache
// ==/UserScript==
//
// Named, profile-local workspace snapshots. Rebuild the native strip from
// URLs and structure only. Never replay session history or page scripts.
import Store from "./store.sys.mjs";
import Containers from "./containers.sys.mjs";
import { isPrivate } from "./tools.sys.mjs";

const DIR = PathUtils.join(PathUtils.profileDir, "sine-workspaces-snapshots");
const FILE = /^[a-f0-9-]{36}\.json$/;
const uuid = () => Services.uuid.generateUUID().toString().slice(1, -1);

function supported(url) {
  if (typeof url !== "string") return false;
  if (/^about:(blank|newtab|home|preferences|downloads|addons|robots|license)$/.test(url)) return true;
  try {
    return ["http", "https", "file"].includes(Services.io.newURI(url).scheme);
  } catch { return false; }
}

export class WorkspaceSnapshots {
  constructor(controller) {
    this.c = controller;
    this.ui = controller.tools;
    this.win = controller.win;
  }

  get available() { return !isPrivate(this.win); }

  path(file) {
    if (!this.available || !FILE.test(file)) throw new Error("Snapshot unavailable.");
    return PathUtils.join(DIR, file);
  }

  async save(wsId, name) {
    const file = uuid() + ".json";
    const path = this.path(file);
    const ws = Store.getWorkspace(wsId);
    if (!ws || !name.trim()) throw new Error("Choose a workspace and a snapshot name.");
    const { tree, gBrowser } = this.c;
    const tabs = this.c.orderedTabs(wsId);
    const indices = new Map(tabs.map((tab, i) => [tab, i]));
    const active = this.c.activeId === wsId ? gBrowser.selectedTab : this.c.lastActiveByWs.get(wsId);
    const folders = [...new Set(tabs.map(t => t.group).filter(Boolean))];
    const snapshot = {
      version: 1, name: name.trim(), created: Date.now(),
      workspace: { name: ws.name, color: ws.color, icon: ws.icon, containerId: ws.containerId },
      selected: active && this.c.isLoaded(active) ? indices.get(active) ?? -1 : -1,
      folders: folders.map(({ label, color, collapsed }) => ({ label, color, collapsed })),
      tabs: tabs.map(tab => {
        const url = this.ui.url(tab);
        return {
          url: supported(url) ? url : "about:blank", title: tab.label,
          userContextId: tab.userContextId, pinned: tab.pinned, folder: folders.indexOf(tab.group),
          superPinned: this.c.superPins.has(tab),
          parent: indices.get(tree.parent(tab)) ?? -1, folded: tree.folded(tab),
        };
      }),
    };
    await IOUtils.makeDirectory(DIR, { permissions: 0o700 });
    await IOUtils.writeJSON(path, snapshot, { tmpPath: path + ".tmp" });
    return file;
  }

  async list() {
    if (!this.available || !(await IOUtils.exists(DIR))) return [];
    const result = [];
    for (const path of await IOUtils.getChildren(DIR)) {
      const file = PathUtils.filename(path);
      if (!FILE.test(file)) continue;
      try {
        const { version, name, created, tabs, workspace } = await IOUtils.readJSON(this.path(file));
        if (version !== 1 || !Array.isArray(tabs)) throw new Error("Unknown snapshot format");
        result.push({ file, name, created, count: tabs.length, workspace: workspace.name });
      } catch {
        result.push({ file, name: "Unreadable snapshot", created: 0 });
      }
    }
    return result.sort((a, b) => b.created - a.created);
  }

  async remove(file) {
    await IOUtils.remove(this.path(file));
  }

  // Check all addresses, containers and links before creating any tabs.
  validate(data) {
    const { tabs, folders, workspace } = data;
    if (data.version !== 1 || !Array.isArray(tabs) || !Array.isArray(folders) ||
        typeof workspace?.name !== "string") throw new Error("Invalid snapshot.");
    const containers = new Set(Containers.list().map(c => c.userContextId));
    for (const id of [Number(workspace.containerId || 0), ...tabs.map(t => t.userContextId)]) {
      if (id !== 0 && !containers.has(id)) throw new Error("A container in this snapshot is unavailable.");
    }
    for (const [i, t] of tabs.entries()) {
      if (!supported(t.url) || !Number.isInteger(t.folder) ||
          (t.folder !== -1 && (!folders[t.folder] || t.pinned)) ||
          (t.parent !== -1 && (!Number.isInteger(t.parent) || t.parent < 0 || t.parent >= i ||
            t.pinned || tabs[t.parent].pinned || tabs[t.parent].folder !== t.folder))) {
        throw new Error("Invalid address or tab hierarchy in snapshot.");
      }
    }
  }

  async restore(file) {
    const data = await IOUtils.readJSON(this.path(file));
    this.validate(data);
    const { name, icon, color, containerId } = data.workspace;
    const base = name + " (restored)";
    const ws = { id: uuid(), name: base, icon, color, containerId, rules: [] };
    const names = new Set(Store.workspaces.map(w => w.name));
    for (let n = 2; names.has(ws.name); n++) ws.name = base + " " + n;

    const { tree, gBrowser } = this.c;
    let tabs;
    try {
      tabs = this.c.openTabs(data.tabs, { wsId: ws.id, restoring: true });
      if (tabs.length !== data.tabs.length) throw new Error("Firefox could not create every tab.");
      const groups = data.folders.map(() => []);
      for (const [i, t] of data.tabs.entries()) {
        if (t.pinned) gBrowser.pinTab(tabs[i]);
        if (t.folder !== -1) groups[t.folder].push(tabs[i]);
      }
      for (const [i, { label, color, collapsed }] of data.folders.entries()) {
        const members = groups[i];
        const group = gBrowser.addTabGroup(members, { label, color, insertBefore: members[0] });
        group.collapsed = collapsed;
      }
      for (const [i, t] of data.tabs.entries()) {
        if (t.parent !== -1) tree.link(tabs[i], tabs[t.parent]);
        if (t.folded) tree.node(tabs[i]).folded = true;
      }
      tree.render();
      this.c.applyVisibility();
      const favorites = tabs.filter((_, i) => data.tabs[i].superPinned === true);
      if (favorites.length) this.c.setSuperPinned(favorites, true);
      await Store.addWorkspace(ws);
    } catch (e) {
      for (const t of this.c.orderedTabs(ws.id)) {
        gBrowser.removeTab(t, { animate: false, skipSessionStore: true });
      }
      throw e;
    }
    if (tabs[data.selected]?.isOpen) this.c.select(tabs[data.selected]);
    else this.c.switchTo(ws.id);
    this.c.emit();
    return ws;
  }

  async run(panel, action) {
    if (panel.inert) return;
    panel.inert = true;
    try {
      await action();
    } catch (e) {
      this.win.console.error("[sine-workspaces] snapshot failed", e);
      panel.querySelector("footer").textContent = e.message || "Snapshot operation failed.";
    } finally {
      panel.inert = false;
    }
  }

  prompt(wsId) {
    const ws = Store.getWorkspace(wsId);
    if (!this.available || !ws) return;
    const panel = this.ui.dialog("Save workspace snapshot");
    const input = this.ui.element("input");
    input.setAttribute("aria-label", "Snapshot name");
    input.value = ws.name + " · " + new Date().toLocaleString();
    const save = () => this.run(panel, async () => {
      await this.save(wsId, input.value);
      panel.close();
      this.ui.notice("Snapshot saved", [["View snapshots", () => this.library()]]);
    });
    input.addEventListener("keydown", e => {
      if (e.key === "Enter" && !e.isComposing) save();
    });
    const row = this.ui.element("div");
    row.className = "sine-ws-actions";
    row.append(input, this.ui.button("Save", save));
    panel.append(row, this.ui.element("footer",
      "Saves URLs and tab layout from this window in your profile. Unsupported pages become blank tabs."));
    panel.showModal();
    input.select();
  }

  library() {
    if (!this.available) return;
    const panel = this.ui.dialog("Workspace snapshots");
    const list = this.ui.element("div");
    const footer = this.ui.element("footer", "Restoring creates a new workspace without URL rules.");
    panel.append(list, footer);
    panel.showModal();
    const populate = async () => {
      const items = await this.list();
      list.replaceChildren();
      if (!items.length) list.append(this.ui.element("p", "No saved snapshots yet."));
      for (const snap of items) {
        const row = this.ui.element("div");
        row.className = "sine-ws-actions";
        const title = this.ui.element("span", snap.name);
        title.title = snap.name;
        row.append(title);
        if (snap.created) {
          title.append(this.ui.element("small", [snap.workspace, snap.count + " tabs",
            new Date(snap.created).toLocaleString()].join(" · ")));
          row.append(this.ui.button("Restore copy", () => this.run(panel, async () => {
            await this.restore(snap.file);
            panel.close();
          })));
        }
        row.append(this.ui.button("Delete", () => this.run(panel, async () => {
          if (!Services.prompt.confirm(this.win, "Delete snapshot", "Delete “" + snap.name + "”?")) return;
          await this.remove(snap.file);
          await populate();
        })));
        list.append(row);
      }
    };
    return this.run(panel, populate);
  }
}
