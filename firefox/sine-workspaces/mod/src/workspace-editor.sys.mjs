// Workspace definitions are saved together. Each modal edits a local copy
// until Done, so closing with Escape never changes the list's draft.
import Store from "./store.sys.mjs";
import Containers from "./containers.sys.mjs";
import Rules from "./rules.sys.mjs";
import { EMOJIS } from "./icons.sys.mjs";

export function workspaceEditor(pane, el) {
  const page = pane.ownerDocument.defaultView;
  const button = (label, action, attrs = {}) => {
    const node = el("button", { type: "button", ...attrs }, label);
    node.addEventListener("click", action);
    return node;
  };
  const icon = (glyph, title, action, disabled = false) => {
    const node = button(glyph, action, { title, "aria-label": title, class: "sw-icon-button" });
    node.disabled = disabled;
    return node;
  };
  const editor = el("div", { class: "sw-editor" });
  const list = el("div", { class: "sw-list" });
  const status = el("span", { role: "status" });
  const save = button("Save changes", persist, { class: "primary", id: "sw-save" });
  const reset = button("Reset", () => load(Store.config), { id: "sw-reset" });
  const add = button("＋ Add workspace", () => {
    draft.workspaces.push({ id: page.crypto.randomUUID(), name: "New workspace",
      icon: "◆", color: "", containerId: null, rules: [] });
    render();
    const name = list.lastChild.querySelector("input");
    name.focus();
    name.select();
  }, { id: "sw-add" });
  const accent = el("input", { type: "checkbox" });
  const badge = el("input", { type: "color", "aria-label": "Custom badge color" });
  const modal = el("dialog", { class: "sw-modal", "aria-labelledby": "sw-dialog-title" });
  modal.addEventListener("close", () => {
    if (!modal.open) modal.replaceChildren();
  });
  let baseline, draft, saving = false, disposed = false, stale = false;
  const dirty = () => JSON.stringify(draft) !== JSON.stringify(baseline);
  const changed = () => {
    save.disabled = !dirty();
    reset.disabled = save.disabled && !stale;
    status.textContent = stale ? "Workspaces changed elsewhere. Reset to reload."
      : save.disabled ? "" : "Unsaved changes";
  };
  accent.addEventListener("change", () => {
    badge.disabled = accent.checked;
    draft.badgeColor = accent.checked ? "" : badge.value;
    changed();
  });
  badge.addEventListener("input", () => {
    draft.badgeColor = badge.value;
    changed();
  });
  editor.append(
    el("div", { class: "sw-toolbar" }, el("h2", {}, "Workspace order"), add),
    el("small", {}, "Drag or use the arrows to reorder. The first matching rule wins."),
    list,
    el("div", { class: "sw-toolbar sw-badge" }, "Badge color", badge, el("label", {}, accent, "Use theme accent")),
    el("div", { class: "sw-toolbar sw-actions" }, status, reset, save), modal
  );
  pane.append(editor);

  function load(config) {
    stale = false;
    baseline = config;
    draft = page.structuredClone(config);
    badge.value = draft.badgeColor || "#e5484d";
    badge.disabled = accent.checked = !draft.badgeColor;
    render();
  }

  async function persist() {
    if (saving || !dirty()) return;
    saving = editor.inert = true;
    try {
      const config = await Store.saveDraft(baseline, draft);
      if (!disposed) {
        load(config);
        status.textContent = "Saved";
      }
    } catch (error) {
      status.textContent = "Could not save. " + error.message;
    } finally {
      saving = editor.inert = false;
    }
  }

  // Reordering uses the same array order as Rules.match and the sidebar.
  function render() {
    list.replaceChildren();
    const spaces = draft.workspaces;
    let dragging = null;
    const move = (from, to) => {
      if (from === to) return;
      spaces.splice(to, 0, ...spaces.splice(from, 1));
      render();
      list.children[to].querySelector("input").focus();
    };
    spaces.forEach((ws, i) => {
      const handle = el("span", { class: "sw-grip", draggable: "true", title: "Drag to reorder" }, "⠿");
      const name = el("input", { type: "text", class: "sw-name", "aria-label": "Workspace " + (i + 1) + " name" });
      name.value = ws.name;
      name.addEventListener("input", () => { ws.name = name.value; changed(); });
      const row = el("div", { class: "sw-space" }, handle,
        button(ws.icon, () => pickIcon(ws), { class: "sw-icon-button sw-emoji", title: "Choose icon" }),
        name, icon("↑", "Move workspace up", () => move(i, i - 1), !i),
        icon("↓", "Move workspace down", () => move(i, i + 1), i === spaces.length - 1),
        button("Container & rules…", () => editRules(ws), { class: "sw-routing" }),
        icon("×", "Remove workspace", () => confirmRemoval(ws), spaces.length === 1));
      handle.addEventListener("dragstart", e => {
        dragging = i;
        e.dataTransfer.effectAllowed = "move";
        e.dataTransfer.setData("text/plain", ws.name);
      });
      handle.addEventListener("dragend", () => { dragging = null; });
      row.addEventListener("dragover", e => {
        if (dragging === null) return;
        e.preventDefault();
        row.classList.add("sw-target");
      });
      row.addEventListener("dragleave", () => row.classList.remove("sw-target"));
      row.addEventListener("drop", e => {
        if (dragging === null) return;
        e.preventDefault();
        row.classList.remove("sw-target");
        move(dragging, i);
        dragging = null;
      });
      list.append(row);
    });
    changed();
  }

  const close = () => modal.close();
  function open(title, content, confirm, label) {
    const heading = el("h2", { id: "sw-dialog-title" }, title);
    const footer = el("div", { class: "sw-toolbar sw-actions" }, button("Cancel", close));
    if (confirm) footer.append(button(label, confirm, { class: "primary" }));
    modal.replaceChildren(heading, content, footer);
    modal.showModal();
  }

  function confirmRemoval(ws) {
    const remaining = draft.workspaces.filter(item => item !== ws);
    if (!remaining.length) return;
    open("Remove “" + ws.name + "”?", el("p", {},
      "Its tabs move to the first workspace when you save. Its rules will be removed."), () => {
      draft.workspaces = remaining;
      close();
      render();
    }, "Remove");
  }

  function pickIcon(ws) {
    const search = el("input", { type: "search", placeholder: "Search icons", "aria-label": "Search icons" });
    const grid = el("div", { class: "sw-icons" });
    const fill = () => {
      const q = search.value.trim().toLowerCase();
      grid.replaceChildren();
      for (const { e, k } of EMOJIS) {
        if (q && !k.includes(q) && q !== e) continue;
        grid.append(icon(e, k, () => { ws.icon = e; close(); render(); }));
      }
      if (!grid.childElementCount) grid.append("No matches");
    };
    search.addEventListener("input", fill);
    fill();
    open("Choose an icon", el("div", {}, search, grid));
  }

  function editRules(ws) {
    const work = page.structuredClone(ws);
    const containers = Containers.list();
    const rows = el("div", { class: "sw-rules" });
    const test = el("input", { type: "text", placeholder: "Paste a URL to test all workspaces",
      "aria-label": "Test URL", autocomplete: "off", spellcheck: "false" });
    const result = el("small", { role: "status" });
    const preview = () => {
      const url = test.value.trim();
      // Ignore empty rows just as Done does. An empty regex matches every URL.
      const candidate = { ...work, rules: work.rules.filter(rule => rule.pattern.trim()) };
      const hit = Rules.match(draft.workspaces.map(item => item === ws ? candidate : item), url);
      const cid = Rules.containerFor(hit);
      const ct = containers.find(c => c.userContextId === cid);
      const destination = cid ? ct?.name || "Missing container " + cid : "No container";
      result.textContent = !url ? "" : hit
        ? hit.workspace.name + " · " + destination + " · Rule " + (hit.workspace.rules.indexOf(hit.rule) + 1)
        : "No match. Uses the active workspace and its default container.";
    };
    const select = (title, options, current, update) => {
      const node = el("select", { "aria-label": title, title });
      for (const [value, text] of options) node.append(el("option", { value }, text));
      node.value = current;
      node.addEventListener("change", () => { update(node.value); preview(); });
      return node;
    };
    const containerSelect = (target, rule = false) => {
      const choices = rule ? [["", "Use default"], ["none", "No container"]] : [["", "No container"]];
      for (const ct of containers) choices.push([String(ct.userContextId), ct.name]);
      let current = String(target.containerId ?? "");
      if (current === "0" || current === "none") current = rule ? "none" : "";
      if (!choices.some(([id]) => id === current)) choices.push([current, "Missing container " + current]);
      return select(rule ? "Rule container" : "Default container", choices, current, value => {
        target.containerId = value === "" ? null : value === "none" ? "none" : Number(value);
      });
    };
    const rules = work.rules;
    const move = (i, j) => {
      rules.splice(j, 0, ...rules.splice(i, 1));
      draw();
      rows.children[j].querySelector("input").focus();
    };
    function draw() {
      rows.replaceChildren();
      rules.forEach((rule, i) => {
        const pattern = el("input", { type: "text", "aria-label": "Rule " + (i + 1) + " pattern", spellcheck: "false" });
        pattern.value = rule.pattern;
        const validate = () => {
          pattern.placeholder = rule.type === "regex" ? "^https://…" : "*://*.example.org/*";
          pattern.setCustomValidity("");
          if (rule.type === "regex") {
            try { new RegExp(rule.pattern, "iu"); }
            catch { pattern.setCustomValidity("Enter a valid regular expression."); }
          }
        };
        pattern.addEventListener("input", () => { rule.pattern = pattern.value; validate(); preview(); });
        validate();
        const type = select("Pattern type", [["glob", "Glob"], ["regex", "Regex"]], rule.type,
          value => { rule.type = value; validate(); });
        rows.append(el("div", { class: "sw-rule-row" }, type, pattern, containerSelect(rule, true),
          icon("↑", "Move rule up", () => move(i, i - 1), !i),
          icon("↓", "Move rule down", () => move(i, i + 1), i === rules.length - 1),
          icon("×", "Remove rule", () => { rules.splice(i, 1); draw(); })));
      });
      preview();
    }
    const addRule = button("＋ Add rule", () => {
      rules.push({ type: "glob", pattern: "", containerId: null });
      draw();
      rows.lastChild.querySelector("input").focus();
    }, { id: "sw-add-rule" });
    test.addEventListener("input", preview);
    draw();
    open(ws.icon + "  " + ws.name, el("div", { class: "sw-rule-body" },
      el("label", {}, "Default container", containerSelect(work)),
      el("div", { class: "sw-toolbar" }, el("strong", {}, "URL rules"), addRule),
      el("small", {}, "First match wins. Glob uses * for any text and ? for one character."),
      rows, el("strong", {}, "Rule tester"), test, result,
      el("small", {}, "Choose Done, then Save changes in the workspace list.")), () => {
      for (const field of rows.querySelectorAll("input")) if (!field.reportValidity()) return;
      ws.rules = rules.filter(r => r.pattern.trim());
      ws.containerId = work.containerId;
      close();
      changed();
    }, "Done");
  }

  load(Store.config);
  const stop = Store.observeConfigChange(async () => {
    if (saving) return;
    const current = await Store.reload();
    if (disposed || saving) return;
    if (dirty() || modal.open) {
      stale = true;
      changed();
    } else load(current);
  });
  return () => {
    disposed = true;
    stop();
    if (modal.open) close();
  };
}
