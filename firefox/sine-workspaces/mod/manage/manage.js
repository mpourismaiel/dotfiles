/*
 * sine-workspaces — Manage page.
 * Runs in a privileged chrome:// document. Reuses the mod's Store/Containers/Rules
 * modules (loaded in the system global so their IOUtils/Services refs resolve).
 */
"use strict";

const { default: Store, Appearance } = ChromeUtils.importESModule(
  "chrome://sine/content/sine-workspaces/src/store.sys.mjs"
);
const { fontControls, syncFonts } = ChromeUtils.importESModule(
  "chrome://sine/content/sine-workspaces/src/preferences.sys.mjs"
);
const { default: Containers } = ChromeUtils.importESModule(
  "chrome://sine/content/sine-workspaces/src/containers.sys.mjs"
);
const { default: Rules } = ChromeUtils.importESModule(
  "chrome://sine/content/sine-workspaces/src/rules.sys.mjs"
);

let state = null; // working copy of config
let baseline; // configuration at the start of this draft
let saving = false;
let containers = [];
let openPickerId = null; // workspace id whose emoji picker is open
let pickerQuery = ""; // emoji picker search text
let dragIndex = null; // index being dragged
let testUrl = ""; // live rule-tester input

const { EMOJIS } = ChromeUtils.importESModule(
  "chrome://sine/content/sine-workspaces/src/icons.sys.mjs"
);

const $ = (sel) => document.querySelector(sel);

function el(tag, props = {}, ...children) {
  const node = document.createElement(tag);
  for (const [k, v] of Object.entries(props)) {
    if (k === "class") node.className = v;
    else if (k === "value") node.value = v;
    else if (k === "html") node.innerHTML = v;
    else if (k.startsWith("on")) node.addEventListener(k.slice(2), v);
    else if (v !== null && v !== undefined && v !== false) node.setAttribute(k, v);
  }
  for (const c of children) if (c != null) node.append(c);
  return node;
}

let statusTimer = null;
function setStatus(msg) {
  const s = $("#status");
  if (!s) return;
  s.textContent = msg;
  clearTimeout(statusTimer);
  if (msg) statusTimer = setTimeout(() => (s.textContent = ""), 2500);
}

// ---- top bars ------------------------------------------------------------

function header() {
  return el(
    "header",
    {},
    el("h1", {}, "Workspaces"),
    el(
      "div",
      { class: "actions" },
      el("button", { onclick: addWorkspace }, "＋ Add workspace"),
      el("button", { class: "primary", onclick: save }, "Save"),
      el("span", { id: "status", "aria-live": "polite" })
    )
  );
}

function appearance() {
  const control = el("select", {
    id: "appearance",
    onchange: e => { Appearance.value = e.target.value; },
  });
  for (const [id, label] of Appearance.choices) control.append(el("option", { value: id }, label));
  control.value = Appearance.value;
  const palette = el("select", {
    id: "color-scheme", disabled: Appearance.value === "native",
    onchange: e => { Appearance.palette = e.target.value; },
  });
  for (const [id, label] of Appearance.palettes) palette.append(el("option", { value: id }, label));
  palette.value = Appearance.palette;
  const indicator = el("select", {
    id: "container-indicator",
    onchange: e => { Appearance.indicator = e.target.value; },
  });
  for (const [id, label] of Appearance.indicators) indicator.append(el("option", { value: id }, label));
  indicator.value = Appearance.indicator;
  const liveTabs = el("select", {
    id: "live-tabs",
    onchange: e => { Appearance.liveTabs = e.target.value; },
  });
  for (const [id, label] of Appearance.liveTabModes) liveTabs.append(el("option", { value: id }, label));
  liveTabs.value = Appearance.liveTabs;
  return el("div", { class: "appearance" },
    el("label", {}, "Appearance ", control),
    el("label", {}, "Color scheme ", palette),
    el("label", {}, "Container indicator ", indicator),
    el("label", {}, "Live Tabs ", liveTabs),
    el("label", { class: "inline" }, el("input", {
      type: "checkbox", id: "round-websites", checked: Appearance.rounded,
      onchange: e => { Appearance.rounded = e.target.checked; },
    }), "Round website corners"),
    fontControls(document),
    el("span", { class: "muted" }, "Applies immediately across this profile.")
  );
}

function toolbar() {
  // Badge color control.
  const useAccent = !state.badgeColor;
  const colorInput = el("input", {
    type: "color",
    value: state.badgeColor || "#e5484d",
    disabled: useAccent,
    oninput: (e) => {
      state.badgeColor = e.target.value;
      render();
    },
  });
  const accentToggle = el("label", { class: "inline" },
    el("input", {
      type: "checkbox",
      checked: useAccent,
      onchange: (e) => {
        state.badgeColor = e.target.checked ? "" : (colorInput.value || "#e5484d");
        render();
      },
    }),
    "Use theme accent"
  );

  // Live rule tester.
  const testInput = el("input", {
    type: "text",
    class: "test-input",
    value: testUrl,
    placeholder: "Paste a URL to test your rules…",
    oninput: (e) => {
      testUrl = e.target.value;
      updateTestResult();
    },
  });

  return el(
    "div",
    { class: "toolbar" },
    el("div", { class: "tool-group" },
      el("span", { class: "tool-label" }, "Badge color"),
      el("span", { class: "swatch", id: "badgeSwatch" }),
      colorInput,
      accentToggle
    ),
    el("div", { class: "tool-group grow" },
      el("span", { class: "tool-label" }, "Rule tester"),
      testInput,
      el("span", { class: "test-result", id: "testResult" })
    )
  );
}

function updateTestResult() {
  const r = $("#testResult");
  if (!r) return;
  const url = testUrl.trim();
  if (!url) { r.textContent = ""; r.className = "test-result"; return; }
  const hit = Rules.match(state.workspaces, url);
  if (hit) {
    const ws = hit.workspace;
    const cid = Rules.containerFor(hit);
    const ct = containers.find((c) => c.userContextId === cid);
    const where = cid ? ` · ${ct?.name || `container ${cid}`}` : " · no container";
    r.textContent = `→ ${ws.icon || ""} ${ws.name || ws.id}${where}`;
    r.className = "test-result match";
  } else {
    r.textContent = "→ no rule matches (active workspace, its default container)";
    r.className = "test-result nomatch";
  }
}

// ---- workspace cards -----------------------------------------------------

function render() {
  const app = $("#app");
  app.textContent = "";
  app.append(header(), appearance(), toolbar());

  const list = el("div", { id: "list" });
  state.workspaces.forEach((ws, index) => list.append(card(ws, index)));
  app.append(list);

  // reflect badge swatch + test result after (re)build
  const sw = $("#badgeSwatch");
  if (sw) sw.style.background = state.badgeColor || "var(--accent)";
  updateTestResult();
}

function card(ws, index) {
  const c = el("div", {
    class: "card",
    ondragover: (e) => {
      if (dragIndex === null) return;
      e.preventDefault();
      c.classList.add("drop-target");
    },
    ondragleave: () => c.classList.remove("drop-target"),
    ondrop: (e) => {
      e.preventDefault();
      c.classList.remove("drop-target");
      if (dragIndex !== null && dragIndex !== index) moveTo(dragIndex, index);
      dragIndex = null;
    },
  });

  const handle = el("div", {
    class: "drag-handle",
    title: "Drag to reorder",
    draggable: "true",
    ondragstart: (e) => {
      dragIndex = index;
      e.dataTransfer.effectAllowed = "move";
      c.classList.add("dragging");
    },
    ondragend: () => {
      dragIndex = null;
      c.classList.remove("dragging");
    },
  }, "⠿");

  const iconBtn = el("button", {
    class: "icon-btn",
    title: "Pick an icon",
    onclick: () => {
      openPickerId = openPickerId === ws.id ? null : ws.id;
      pickerQuery = "";
      render();
    },
  }, ws.icon);

  const nameInput = el("input", {
    class: "name-input",
    value: ws.name,
    placeholder: "Workspace name",
    oninput: (e) => (ws.name = e.target.value),
  });

  const containerSelect = el("select", {
    onchange: (e) => (ws.containerId = e.target.value ? Number(e.target.value) : null),
  }, el("option", { value: "" }, "No container"));
  for (const ct of containers) {
    const opt = el("option", { value: String(ct.userContextId) }, ct.name);
    if (Number(ws.containerId) === ct.userContextId) opt.selected = true;
    containerSelect.append(opt);
  }

  c.append(
    el("div", { class: "row head" },
      handle,
      iconBtn,
      nameInput,
      el("label", { class: "muted" }, "Container"),
      containerSelect,
      el("button", {
        class: "icon danger",
        title: "Delete workspace",
        disabled: state.workspaces.length <= 1,
        onclick: () => removeWorkspace(index),
      }, "🗑")
    )
  );

  if (openPickerId === ws.id) c.append(emojiPicker(ws));
  c.append(rulesBlock(ws));
  return c;
}

function emojiPicker(ws) {
  const pop = el("div", { class: "emoji-pop" });
  const search = el("input", {
    class: "emoji-search",
    value: pickerQuery,
    placeholder: "Search icons… (e.g. code, money, music)",
    oninput: (e) => {
      pickerQuery = e.target.value;
      grid.textContent = "";
      fillGrid();
    },
  });
  const grid = el("div", { class: "emoji-grid" });

  function fillGrid() {
    const q = pickerQuery.trim().toLowerCase();
    const items = q
      ? EMOJIS.filter((x) => x.k.includes(q) || x.e === q)
      : EMOJIS;
    for (const x of items) {
      grid.append(
        el("button", {
          class: "emoji-cell",
          title: x.k,
          onclick: () => {
            ws.icon = x.e;
            openPickerId = null;
            render();
          },
        }, x.e)
      );
    }
    if (!items.length) grid.append(el("div", { class: "muted pad" }, "No matches"));
  }
  fillGrid();

  pop.append(search, grid);
  return pop;
}

function rulesBlock(ws) {
  const rules = el("div", { class: "rules" }, el("h3", {}, "URL rules"));
  (ws.rules || []).forEach((rule, ri) => {
    const typeSel = el("select", { onchange: (e) => (rule.type = e.target.value) });
    for (const t of ["glob", "regex"]) {
      const opt = el("option", { value: t }, t);
      if (rule.type === t) opt.selected = true;
      typeSel.append(opt);
    }
    rules.append(
      el("div", { class: "rule-row" },
        typeSel,
        el("input", {
          class: "pattern-input",
          value: rule.pattern,
          placeholder: rule.type === "regex" ? "^https://…$" : "*://*.example.com/*",
          oninput: (e) => {
            rule.pattern = e.target.value;
            updateTestResult();
          },
        }),
        ruleContainerSelect(rule),
        el("button", {
          class: "icon danger",
          title: "Remove rule",
          onclick: () => { ws.rules.splice(ri, 1); render(); },
        }, "✕")
      )
    );
  });
  rules.append(
    el("button", { class: "small", onclick: () => { ws.rules = ws.rules || []; ws.rules.push({ type: "glob", pattern: "", containerId: null }); render(); } }, "＋ Add rule")
  );
  return rules;
}

// Per-rule container: inherit the workspace default, force none, or pick one.
function ruleContainerSelect(rule) {
  const sel = el("select", {
    class: "rule-container",
    title: "Container a matching link opens in",
    onchange: (e) => {
      const v = e.target.value;
      rule.containerId = v === "" ? null : v === "none" ? "none" : Number(v);
      updateTestResult();
    },
  });
  const cur = rule.containerId == null ? "" : String(rule.containerId);
  const opts = [["", "Workspace default"], ["none", "No container"]].concat(
    containers.map((ct) => [String(ct.userContextId), ct.name])
  );
  for (const [value, label] of opts) {
    const opt = el("option", { value }, label);
    if (value === cur) opt.selected = true;
    sel.append(opt);
  }
  return sel;
}

// ---- mutations -----------------------------------------------------------

function moveTo(from, to) {
  const [item] = state.workspaces.splice(from, 1);
  state.workspaces.splice(to, 0, item);
  render();
}

function removeWorkspace(index) {
  state.workspaces.splice(index, 1);
  render();
}

function addWorkspace() {
  state.workspaces.push({
    id: crypto.randomUUID(),
    name: "New workspace",
    icon: "◆",
    color: "",
    containerId: null,
    rules: [],
  });
  render();
}

async function save() {
  if (saving) return;
  saving = true;
  try {
    baseline = await Store.saveDraft(baseline, state);
    state = structuredClone(baseline);
  } catch (e) {
    setStatus("Could not save workspaces. " + e.message);
    return;
  } finally {
    saving = false;
  }
  render();
  setStatus("Saved ✓");
}

(async function init() {
  await Store.load();
  state = structuredClone(Store.config);
  baseline = Store.config;
  containers = Containers.list();
  const apply = id => {
    document.documentElement.dataset.sineLook = id;
    Appearance.applyStyle(document.documentElement);
    if ($("#appearance")) $("#appearance").value = id;
    if ($("#color-scheme")) {
      $("#color-scheme").disabled = id === "native";
      $("#color-scheme").value = Appearance.palette;
    }
    if ($(".sw-font-controls")) syncFonts($(".sw-font-controls"));
    if ($("#round-websites")) $("#round-websites").checked = Appearance.rounded;
    if ($("#container-indicator")) $("#container-indicator").value = Appearance.indicator;
    if ($("#live-tabs")) $("#live-tabs").value = Appearance.liveTabs;
  };
  apply(Appearance.value);
  const stop = Appearance.observe(apply);
  const stopConfig = Store.observeConfigChange(async () => {
    if (saving) return;
    const current = await Store.reload();
    if (window.closed || saving || JSON.stringify(state) !== JSON.stringify(baseline)) return;
    baseline = current;
    state = structuredClone(current);
    containers = Containers.list();
    render();
  });
  window.addEventListener("unload", () => { stop(); stopConfig(); }, { once: true });
  render();
})();
