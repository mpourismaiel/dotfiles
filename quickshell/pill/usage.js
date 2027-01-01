// usage.js — what the usage record may be told (UsageState.qml → usagebridge.py).
//
// Everything that leaves a window, a page or a list passes one of these functions first,
// so a title, text, link or amount never reaches the recorder. Tested with node.
.pragma library

// The app's own name from its desktop file, else its window class. A browser gives the
// window of an installed site a class with the address in it, so that becomes "Web app".
function appName(name, cls) {
    if (name) return String(name);
    const c = String(cls || "");
    return /^(chrome|chromium|msedge|brave|vivaldi|opera)[-_].*(\.|__|-default$|-profile)/i.test(c) || /^crx_|[\/:]/i.test(c) ? "Web app" : c;
}

// A PipeWire stream that records from a microphone, which is how a call looks from here.
// Left out: level meters, filters that always run, and programs that listen to the speakers.
function isCall(p) {
    if (!p || p["media.class"] !== "Stream/Input/Audio") return false;
    const yes = k => String(p[k]) === "true";
    if (yes("stream.monitor") || yes("stream.capture.sink") || yes("resample.peaks") || yes("node.passive")) return false;
    return !/quickshell|easyeffects|^ee_|rnnoise|filter-chain|peak detect/i.test([p["node.name"], p["application.id"], p["application.name"], p["media.name"]].join("\n"));
}

// The name a native pane has in the record. The same page has the same name on the web bar.
const panes = ["network", "audio", "bluetooth", "battery", "inbox", "clipboard", "calendar", "voice", "finance", "games", "games", "games", "games",
               "settings", "games", "done", "emoji", "games", "games", "habits", "updates", "windows", "clock", "inbox", "tray", "menu"];
function pane(menu) { return panes[menu] || "other"; }

// These are the page talking to itself, not the person using it.
const quiet = ["ready", "region", "surface", "fit", "hang", "launcherIcons", "weather", "findCity", "forecast", "city", "sync", "calendarView", "connect", "open", "save", "journal",
               "summary", "utility", "suggestDrawn"];
// Only these say more than their name, and only one word out of a fixed few.
const named = ["look", "theme", "layout", "openBar", "closedBar", "quick", "tool", "native", "settings", "clip", "focusMode", "org", "windowAction", "suggest"];
// `control` is what a quick control was told to do. Without it the page only reads a value,
// as it does for sound, Wi-Fi and Bluetooth each time the Tray opens.
function action(name, value, control) {
    if (quiet.includes(name) || name === "quick" && (control === undefined || control === null)) return null;
    // The view a visit to a page ended in, such as calendar:persian.
    if (name === "viewed") return /^(calendar|done|inbox):[A-Za-z ]{1,12}$/.test(value) ? { action: name, detail: value } : null;
    const v = value && typeof value === "object" ? value.kind || value.do || value.verb || value.action : value;
    return named.includes(name) && typeof v === "string" && /^\w{1,20}$/.test(v) ? { action: name, detail: v } : { action: name };
}

function dayNumber(text) {
    const m = /^(\d{4})-(\d\d)-(\d\d)$/.exec(String(text || ""));
    return m ? Math.round(Date.UTC(+m[1], m[2] - 1, +m[3]) / 86400000) : null;
}
// What changed between two lists of tasks and meetings: what was done, its kind and how many
// days away its day is. `today` is "yyyy-MM-dd".
function changes(before, after, today) {
    const group = all => {
        const out = new Map();
        for (const e of all || []) {
            const k = JSON.stringify([e.kind, e.date, e.time, e.title]);
            out.set(k, (out.get(k) || []).concat([e]));
        }
        return out;
    };
    const was = group(before), is = group(after), rows = [];
    const row = (verb, e) => {
        const a = dayNumber(e.date), b = dayNumber(today), r = { task: verb, kind: e.kind };
        if (a !== null && b !== null) r.due = a - b;
        rows.push(r);
    };
    for (const k of new Set([...was.keys(), ...is.keys()])) {
        const a = was.get(k) || [], b = is.get(k) || [];
        b.forEach((e, i) => { if (!a[i]) row("add", e); else if (!a[i].done !== !e.done) row(e.done ? "done" : "undone", e); });
        a.slice(b.length).forEach(e => row("remove", e));
    }
    return rows;
}

// A meeting with a link to join is on now. One that fills the whole day is not a call.
function meetingOn(events, now) {
    const at = (day, time) => new Date(day + "T" + time + ":00").getTime();
    return (events || []).some(e => {
        if (e.allDay || !e.joinLink || !e.startKey || !e.startTime || e.status === "cancelled") return false;
        const start = at(e.startKey, e.startTime), end = e.endTime ? at(e.endKey || e.startKey, e.endTime) : start + 3600000;
        return start <= now && now < end && end - start < 8 * 3600000;
    });
}

// An id for a habit that is made from a found one: one word, as habiq wants it.
function slug(name) { return String(name || "").toLowerCase().replace(/[^a-z0-9]+/g, "-").replace(/^-+|-+$/g, "").slice(0, 40); }
