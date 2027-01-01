pragma ComponentBehavior: Bound
// ----------------------------------------------------------------------------
// WebPill.qml — the shared Pill (../pill-ui) as the bar of one monitor.
//
// Only loaded for `run-pill.sh --web`. It starts webhost.py, which draws the pages
// with WebKitGTK in its own window, and stays its only source of data and its only
// hands: state goes down as JSON lines, actions come back and run here, on the same
// state objects that the native menus use. So there is one notification service, one
// KWin bridge and one set of settings, whichever bar is on screen.
//
// `ready`  the page is up and may be shown.   `failed`  it gave up; the native bar is back.
// ----------------------------------------------------------------------------
import QtQuick
import Quickshell
import Quickshell.Io
import Quickshell.Bluetooth
import Quickshell.Networking
import Quickshell.Services.Mpris
import Quickshell.Services.Pipewire
import Quickshell.Services.UPower
import "ids.js" as Ids

Scope {
    id: root
    required property var shell          // ShellRoot: windows, desktops, launching, focus
    required property var theme
    required property var settings
    required property var notifs
    required property var finance
    required property var calEvents
    required property var orgAgenda
    required property var doneState
    required property var clipboard
    required property var brightness
    required property var net
    required property var usage          // UsageState: pages and controls, when it is on
    required property bool sharing       // the screen is shared or recorded
    required property bool camera
    required property bool waits         // private, quiet, a meeting, …: no card now

    // The bar's monitor: the first one, and the next first one when it is unplugged.
    readonly property var screen: Quickshell.screens.length ? Quickshell.screens[0] : null
    readonly property string screenName: screen ? screen.name : ""
    property bool ready: false
    property bool failed: false
    property string page: "idle"
    property real bottom: 0              // lower edge of the bar or page, for what goes below it
    property bool asking: false          // the card of a suggestion is up (suggest.py)
    property bool hidden: false          // set by the monitor's window (fullscreen, capture, …)

    // native: a page or tile that Quickshell has. capture: take a screenshot.
    signal nativeRequested(string key)
    signal captureRequested()
    signal opened()                      // a page opened, so the native panes should close

    function show(name, keys) { say({ show: name, keys: keys !== false }); }
    function toggle(name) { say({ toggle: name }); }
    // Close the page. With `handOver` something else takes the keyboard, so the last
    // window does not get it back.
    function close(handOver) {
        if (handOver) handing.restart();
        if (page !== "idle") show("idle");
    }
    Timer { id: handing; interval: 700 }

    // ---- the process ---------------------------------------------------------
    property var starts: []              // when it was started, for the give-up rule
    function start() {
        if (!screen || host.running || failed) return;
        starts = starts.filter(t => Date.now() - t < 300000).concat([Date.now()]);
        host.running = true;
    }
    function giveUp(why) {
        failed = true;
        ready = false;
        notifs.postLocal({ appName: "Pill", appIcon: "dialog-warning", tag: "web-pill", summary: "The web pill stopped",
                           body: why + " The usual bar is back. Start the pill again to retry." });
    }
    function say(line) { if (host.running) host.write(JSON.stringify(line) + "\n"); }
    function call(name, data) { if (ready) say({ call: name, data: data }); }
    function screenLine() {
        return { name: screenName, x: screen.x, y: screen.y, width: screen.width, height: screen.height };
    }
    onScreenChanged: if (screen) { if (host.running) say({ screen: screenLine() }); else if (starts.length) start(); }
    onHiddenChanged: say({ hide: hidden })
    // "Reduce motion" in Settings. Without it the pages follow the desktop's own setting.
    readonly property bool still: theme.orbitReduceMotion
    onStillChanged: say({ still: still })

    Process {
        id: host
        command: ["python3", Quickshell.shellPath("webhost.py")]
        stdinEnabled: true
        stdout: SplitParser {
            onRead: line => {
                let said;
                try { said = JSON.parse(line); } catch (e) { return; }
                root.heard(said);
            }
        }
        stderr: SplitParser { onRead: line => console.info("webhost:", line) }
        onStarted: {
            root.say({ start: store.prefs, screen: root.screenLine(), record: Quickshell.stateDir + "/usage" });
            // Only here: from now on the pages change these. Sent back later, an older
            // list could replace a newer one, and the next edit would save that.
            root.say({ set: { entries: root.demo ? [] : store.entries, journal: root.demo ? {} : store.journal } });
            if (root.hidden) root.say({ hide: true });
            if (root.still) root.say({ still: true });
            root.say({ suggest: root.asks });
            late.restart();
        }
        onExited: code => {
            root.ready = false;
            root.page = "idle";
            root.usage.page("idle", "web");
            root.unask();
            late.stop();
            if (code === 4) root.giveUp("It needs webkit2gtk-4.1, gtk-layer-shell and python-gobject.");
            else if (code === 3 || root.starts.length >= 3) root.giveUp("It stopped several times in a row.");
            else again.restart();
        }
    }
    Timer { id: late; interval: 30000; onTriggered: if (!root.ready) host.running = false }
    Timer { id: again; interval: 1500; onTriggered: root.start() }

    function heard(said) {
        switch (said.event) {
        case "up":
            ready = true;
            late.stop();
            sent = ({});
            sendState();
            sendCalendar();
            sendOrg();
            sendApps();
            sendSaved();
            if (weather.last) call("weatherUpdate", weather.last);
            break;
        case "page": pageIs(said.page, said.bottom); break;
        case "prefs":
            store.prefs = { look: said.look, theme: said.theme, open: said.open, closed: said.closed,
                            before: said.before, pinned: said.pinned, suggest: said.suggest };
            break;
        case "action": usage.action(said.action, said.value, said.control); act(said.action, said.value, said.control); break;
        case "used": usage.action(said.action, said.value); break;
        case "ask": ask(said.title, said.why); break;
        case "asked": unask(); break;
        case "released": if (!handing.running) shell.restoreFocus(); break;
        case "gone": ready = false; page = "idle"; usage.page("idle", "web"); break;
        }
    }
    // ---- suggestions: suggest.py decides, this shows its card ------------------
    readonly property var asks: ({ on: usage.on, here: usage.here, blocked: waits })
    onAsksChanged: say({ suggest: asks })
    // The card has no picture. A click on it opens the page that has one.
    function ask(title, why) {
        asking = true;
        const end = what => { asking = false; say({ answer: what }); };
        notifs.postLocal({ appName: "Pill", appIcon: "preferences-desktop-theme", tag: "suggestion", keep: true, summary: title, body: why,
            onClick: () => { end("closed"); call("openShelf", "For you"); show("appearance"); },
            actions: [{ text: "Try it", invoke: () => end("try") }, { text: "No", invoke: () => end("no") }],
            whenShown: () => say({ answer: "shown" }), whenClosed: () => end("closed") });
    }
    function unask() { asking = false; notifs.dropLocal("suggestion"); }

    function pageIs(name, edge) {
        bottom = edge;
        if (name === page) return;
        const left = page;
        page = name;
        usage.page(name, "web");
        if (name !== "idle" && name !== "home") { shell.keepFocus(); opened(); }
        if (name === "tray" || name === "tools") sendDevices();
        if (name === "clipboard") clipboard.refresh();
        if (name === "clock" || name === "agenda" || name === "calendar") {
            if (!orgAgenda.dayKey) orgAgenda.loadDay(dayKey(new Date()));
            orgAgenda.loadDeadlines();
        }
        if (name === "weather") weather.wake();
        if (left === "tray") { scanning.stop(); searching.stop(); quiet(); }
    }
    // A radio that searches costs power, so it stops with the page.
    function quiet() {
        if (net.wifiDev) net.wifiDev.scannerEnabled = false;
        if (adapter && adapter.discovering) adapter.discovering = false;
    }

    // ---- what the person changed on the pages ---------------------------------
    FileView {
        id: file
        path: Quickshell.stateDir + "/web.json"
        blockLoading: true
        blockWrites: true               // one after the other: of two at once the older can end last
        printErrors: false              // it is missing until something was changed
        onAdapterUpdated: writeAdapter()
        JsonAdapter {
            id: store
            property var prefs: ({})        // look, theme, both bars, pinned
            property var entries: []        // tasks and meetings made in the pill
            property var journal: ({})      // memos, cities, launch counts and page choices
            property bool weather: false    // Weather was opened once
            property var city: null
        }
    }

    // DEMO=true is for recordings: what was typed on the pages is not shown or changed.
    readonly property bool demo: !!Quickshell.env("DEMO")

    // ---- state: one property for each part, so a change sends only that part ----
    property var sent: ({})
    function sendState() {
        if (!ready) return;
        const all = Object.assign({}, windowState, alertState, otherState);
        const news = {};
        for (const k in all) {
            const text = JSON.stringify(all[k]);
            if (sent[k] !== text) { sent[k] = text; news[k] = all[k]; }
        }
        if (Object.keys(news).length) say({ set: news });
    }
    Timer { id: soon; interval: 30; onTriggered: root.sendState() }
    onWindowStateChanged: soon.start()
    onAlertStateChanged: soon.start()
    onOtherStateChanged: soon.start()

    // Windows and desktops get small numbers, which stay the same while they exist.
    // (Kept in one object that is never replaced: a binding reads it while it grows.)
    readonly property var numbers: ({ last: 0, of: {} })
    function numberOf(uuid) { return numbers.of[uuid] || (numbers.of[uuid] = ++numbers.last); }
    function uuidOf(number) { return Object.keys(numbers.of).find(u => numbers.of[u] === number) || ""; }
    function deskNumber(id) { return shell.desktops.findIndex(d => d.id === id) + 1; }
    readonly property var windowState: {
        const groups = shell.appGroups, pinned = groups.filter(g => g.pinned), open = groups.filter(g => !g.pinned);
        const title = g => g.entry ? g.entry.name : g.wins.length ? (g.wins[0].cls || g.wins[0].title || "App") : "App";
        const wins = [];
        pinned.concat(open).forEach((g, i) => {
            for (const w of g.wins) {
                const n = root.deskNumber(w.desk);
                wins.push({ id: root.numberOf(w.uuid), app: i + 1, title: w.title, desktop: w.desk === "all" ? "All desktops" : n ? "Desktop " + n : "",
                            spaces: n ? [n] : [], minimized: !!w.min, restore: !!w.max, active: w.uuid === shell.activeWindow });
            }
        });
        return {
            apps: pinned.map(title), appKeys: pinned.map(g => g.key), icons: pinned.map(g => g.icon),
            running: pinned.map(g => !g.wins.length ? 0 : g.wins.some(w => w.uuid === shell.activeWindow) ? 2 : 1),
            extras: open.map(g => ({ name: title(g), icon: g.icon, key: g.key })),
            windows: wins, desktops: shell.desktops.map((d, i) => ({ id: i + 1, regular: true })),
            spaces: shell.desktops.map((d, i) => i + 1), focused: root.deskNumber(shell.currentDesktop)
        };
    }
    function plain(body) {
        return String(body || "").replace(/<br\s*\/?>/gi, "\n").replace(/<[^>]*>/g, "").replace(/&lt;/g, "<").replace(/&gt;/g, ">")
            .replace(/&quot;/g, "\"").replace(/&(#39|apos);/g, "'").replace(/&amp;/g, "&");
    }
    readonly property var alertState: {
        const icons = {};
        const row = n => {
            if (n.appIcon) icons[n.appName] = String(n.appIcon).replace(/\.desktop$/, "");
            return { id: String(n.id), app: n.appName, title: n.summary, text: root.plain(n.body), at: Math.round((notifs.stamps[n.id] || 0) / 1000),
                     opens: (n.actions || []).some(a => a.identifier === "default") ? "Open" : "" };
        };
        return { alerts: notifs.inbox.map(row), later: notifs.saved.map(row), alertIcons: icons };
    }
    readonly property var speaker: Pipewire.defaultAudioSink
    readonly property int volume: speaker && speaker.audio ? Math.round(speaker.audio.volume * 100) : 0
    readonly property var otherState: ({
        private: finance.privacy, focus: root.focus, volume: root.volume, capture: true, hasPR: false,
        live: root.camera ? "Camera on" : root.sharing ? "Screen shared" : "",
        onAir: { camera: root.camera, sharing: root.sharing },
        battery: root.battery,
        hide: [settings.financeEnabled ? "" : "finance", settings.habitsEnabled ? "" : "habits", settings.updatesEnabled ? "" : "updates"].filter(n => n)
    })
    readonly property var battery: {
        const b = UPower.displayDevice;
        if (!b || !b.isPresent || !b.isLaptopBattery) return null;
        return { level: Math.round(b.percentage * 100), source: UPower.onBattery ? "Battery" : "AC Power",
                 charging: b.state === UPowerDeviceState.Charging, full: b.state === UPowerDeviceState.FullyCharged };
    }

    // ---- focus: do-not-disturb, with an end when one was asked for --------------
    property double quietEnds: 0
    readonly property var focus: !notifs.dnd ? {} : quietEnds ? { kind: "quiet", ends: quietEnds } : { kind: "quiet" }
    onFocusChanged: if (!notifs.dnd && quietEnds) quietEnds = 0
    Timer {
        interval: 10000
        repeat: true
        running: root.quietEnds > 0
        onTriggered: {
            if (Date.now() / 1000 >= root.quietEnds) { root.quietEnds = 0; root.notifs.dnd = false; }
            else if (root.page !== "idle") root.call("focusTick", root.focus);
        }
    }

    // ---- calendar and Org -------------------------------------------------------
    function dayKey(d) { return Qt.formatDate(d, "yyyy-MM-dd"); }
    function at(day, time) { return new Date(day + "T" + (time || "00:00") + ":00").getTime(); }
    function sendCalendar() {
        const events = calEvents.events.filter(e => e.status !== "cancelled" && e.startKey).map((e, i) => ({
            uid: [e.account, e.id || e.uid || e.summary || i, e.startKey, e.startTime].join("|"), account: e.account || "", title: e.summary || "(untitled)",
            start: at(e.startKey, e.startTime), allDay: !!e.allDay,
            end: e.allDay ? at((e.days || []).slice(-1)[0] || e.startKey) + 86400000 : at(e.endKey || e.startKey, e.endTime || e.startTime),
            location: e.location || "", notes: plain(e.description), link: e.joinLink || "", conference: !!e.joinLink
        }));
        call("accountUpdate", { labels: calEvents.accounts, web: [], mail: {}, calendar: { status: calEvents.loading && !events.length ? "loading" : "ready",
                                late: calEvents.lastError !== "", connected: calEvents.accounts, events: events } });
    }
    Timer { id: calendarSoon; interval: 60; onTriggered: root.sendCalendar() }
    Connections {
        target: root.calEvents
        function onEventsChanged() { calendarSoon.start(); }
        function onAccountsChanged() { calendarSoon.start(); }
        function onLastErrorChanged() { calendarSoon.start(); }
        function onLoadingChanged() { calendarSoon.start(); }
    }
    property var orgFiles: ({})          // name shown on the page → file
    function orgName(file) {
        const parts = String(file).replace(/\.org$/, "").split("/");
        for (let n = 1; n <= parts.length; n++) {
            const name = parts.slice(-n).join("/");
            if (!orgFiles[name] || orgFiles[name] === file) { orgFiles[name] = file; return name; }
        }
        return String(file);
    }
    function sendOrg() {
        const seen = new Set(), rows = [];
        const add = (t, day) => {
            const mark = t.file + "|" + t.pos;
            if (!t.file || seen.has(mark)) return;
            seen.add(mark);
            const row = { ws: orgName(t.file), title: t.text, pos: t.pos, date: day, done: !!t.done };
            if (t.done) row.completed = at(day, "12:00");
            rows.push(row);
        };
        for (const t of orgAgenda.deadlines) add(t, t.date);
        for (const t of orgAgenda.dayItems) if (t.dated !== false) add(t, orgAgenda.dayKey);
        call("orgUpdate", { rows: rows, days: orgAgenda.rangeMap });
    }
    Timer { id: orgSoon; interval: 60; onTriggered: root.sendOrg() }
    Connections {
        target: root.orgAgenda
        function onDeadlinesChanged() { orgSoon.start(); }
        function onDayItemsChanged() { orgSoon.start(); }
        function onRangeMapChanged() { orgSoon.start(); }
    }

    // ---- Done -------------------------------------------------------------------
    property string period: "Week"
    readonly property var periodKeys: ({ "Week": "week", "Month": "month", "Quarter": "quarter", "Year": "year", "All time": "all" })
    function sendReport() {
        const c = doneState.code;
        if (page !== "done" || doneState.period !== periodKeys[period]) return;
        const rows = c.ready && c.configured && !c.empty ? [{ name: "", workspace: "", count: c.commits, branches: c.branches, merges: c.merges, added: 0, removed: 0,
            largest: (c.biggest || []).map(b => ({ title: b.subject, repo: b.repo, lines: (b.add || 0) + (b.del || 0) })) }] : [];
        call("report", { period: period, projects: c.projects, rows: rows, pending: !c.ready, configured: !!c.configured });
        if (rows.length && c.prs) call("pullReport", { period: period, rows: { "": c.prs } });
    }
    Connections { target: root.doneState; function onCodeChanged() { root.sendReport(); } }

    // ---- launcher ---------------------------------------------------------------
    function sendApps() {
        const icons = {};
        for (const a of shell.appList) icons[a.id] = a.icon || "application-x-executable";
        say({ apps: icons });
        call("launcherApps", shell.appList.map(a => ({ name: a.name, path: a.id, actions: Array.from(a.actions || []).map(x => ({ id: x.id, name: x.name })) })));
    }
    // Favorites and pins are the native launcher's own, in launcher.json. The page asks for
    // one change at a time and never sends a list, so an old page can't undo a newer edit.
    readonly property var saved: ({ favorites: Ids.list(settings.favorites), pinned: Ids.list(settings.pinned) })
    onSavedChanged: sendSaved()
    function sendSaved() { call("launcherSaved", saved); }
    function appOf(id) { return shell.appList.find(a => a.id === id) || null; }
    Connections { target: root.shell; function onAppListChanged() { root.sendApps(); } }

    // ---- clipboard ----------------------------------------------------------------
    function sendClips() {
        call("historyRows", { rows: clipboard.entries.map(e => e.kind === "image"
            ? { id: String(e.id), text: "", image: e.path, size: e.w + " × " + e.h, long: 0 }
            : { id: String(e.id), text: String(e.text || "").slice(0, 4000), long: String(e.text || "").length }) });
    }
    Connections { target: root.clipboard; function onEntriesChanged() { if (root.page === "clipboard") root.sendClips(); } }
    // Through a pipe: an argument would be readable by every process.
    Process {
        id: copier
        property string text: ""
        command: ["wl-copy"]
        stdinEnabled: true
        onStarted: { write(text); text = ""; stdinEnabled = false; }
        onExited: stdinEnabled = true
    }

    // ---- sound, screen and players --------------------------------------------------
    readonly property var soundNodes: (Pipewire.nodes ? Pipewire.nodes.values : []).filter(n => n.audio && !n.isStream)
    function sendDevices() {
        const display = brightness.displayForScreen(screenName);
        call("utilityUpdate", { kind: "Devices", brightness: display ? display.value : null, devices: soundNodes.map(n => ({
            id: n.id, kind: n.isSink ? "Output" : "Input", name: n.description || n.nickname || n.name, mutable: true, muted: n.audio.muted,
            active: n === (n.isSink ? Pipewire.defaultAudioSink : Pipewire.defaultAudioSource) })) });
    }
    readonly property string deviceMark: soundNodes.map(n => n.id + (n.audio.muted ? "m" : "")).join() + "/" + (Pipewire.defaultAudioSink?.id ?? "") + "/" + (Pipewire.defaultAudioSource?.id ?? "")
    onDeviceMarkChanged: if (page === "tray" || page === "tools") Qt.callLater(sendDevices)
    readonly property var player: {
        const all = Mpris.players ? Mpris.players.values : [];
        return all.find(p => p.isPlaying) || all[0] || null;
    }
    function sendQuick(kind) {
        if (kind === "sound") call("quickStatus", speaker && speaker.audio ? { kind: kind, level: volume, muted: speaker.audio.muted } : { kind: kind, text: "No output" });
        else if (kind === "wifi") call("quickStatus", { kind: kind, text: !net.wifiEnabled ? "Off" : net.activeWifi ? net.activeWifi.name : net.lanActive ? "Wired" : "Not connected" });
        else if (kind === "bluetooth") {
            const on = devices.filter(d => d.connected).map(d => d.name || d.deviceName);
            call("quickStatus", { kind: kind, on: !!(adapter && adapter.enabled), canToggle: !!adapter,
                                  text: !adapter ? "Not available" : !adapter.enabled ? "Off" : on.length ? on.join(", ") : "On" });
        } else if (kind === "battery") call("paintBattery", battery);
    }
    onVolumeChanged: if (page === "tray" || page === "home") sendQuick("sound")

    // ---- Wi-Fi --------------------------------------------------------------------
    property string joining: ""
    property string wifiFailed: ""
    property string wifiError: ""
    property string wifiAsk: ""
    readonly property var joiningNet: joining ? net.nets.find(n => n.name === joining) || null : null
    readonly property var workLogin: [WifiSecurityType.WpaEap, WifiSecurityType.Wpa2Eap, WifiSecurityType.Wpa3SuiteB192, WifiSecurityType.Leap, WifiSecurityType.DynamicWep]
    readonly property var wifiState: ({
        power: net.wifiEnabled, scanning: scanning.running, busy: joining, failed: wifiFailed, error: wifiError, ask: wifiAsk,
        rows: net.nets.filter(n => n.name).map(n => ({ name: n.name, on: n.connected, known: n.known, lock: n.security !== WifiSecurityType.Open && n.security !== WifiSecurityType.Owe,
            work: workLogin.includes(n.security), bars: Math.max(0, Math.min(3, Math.round(n.signalStrength * 3))) }))
    })
    onWifiStateChanged: if (page === "tray") { call("netUpdate", { kind: "wifi", state: wifiState }); sendQuick("wifi"); }
    Timer { id: scanning; interval: 8000; onTriggered: if (root.net.wifiDev) root.net.wifiDev.scannerEnabled = false }
    Timer { id: joinLate; interval: 30000; onTriggered: root.joinEnded("Could not connect.") }
    function joinEnded(error) {
        const locked = joiningNet && joiningNet.security !== WifiSecurityType.Open;
        wifiFailed = error ? joining : "";
        wifiError = error;
        wifiAsk = error && locked ? joining : "";
        joining = "";
        joinLate.stop();
    }
    Connections {
        target: root.joiningNet
        ignoreUnknownSignals: true
        function onConnectedChanged() { if (root.joiningNet.connected) root.joinEnded(""); }
        function onConnectionFailed(reason) { root.joinEnded(reason === ConnectionFailReason.NoSecrets || reason === ConnectionFailReason.WifiAuthTimeout ? "Check the password." : "Could not connect."); }
    }
    function join(name, password) {
        const n = net.nets.find(x => x.name === name);
        if (!n || joining || workLogin.includes(n.security) && !n.known) return;
        wifiFailed = wifiError = wifiAsk = "";
        joining = name;
        joinLate.restart();
        if (password) n.connectWithPsk(password); else n.connect();
    }

    // ---- Bluetooth ------------------------------------------------------------------
    readonly property var adapter: Bluetooth.defaultAdapter
    readonly property var devices: Bluetooth.devices ? Bluetooth.devices.values : []
    property string pairing: ""          // address of the device at work
    property string deviceFailed: ""
    property bool pairFirst: false
    readonly property var pairingDevice: pairing ? devices.find(d => d.address === pairing) || null : null
    readonly property var bluetoothState: {
        const row = d => ({ id: d.address, name: d.name || d.deviceName || d.address, type: d.icon || "", on: d.connected,
                            battery: d.batteryAvailable ? Math.round(d.battery * 100) + "%" : "" });
        return { power: !!(root.adapter && root.adapter.enabled), scanning: searching.running, can: !!root.adapter, busy: root.pairing, failed: root.deviceFailed,
                 error: root.deviceFailed ? "Could not connect." : "", rows: root.devices.filter(d => d.paired || d.connected).map(row),
                 near: root.searched ? root.devices.filter(d => !d.paired && !d.connected && (d.name || d.deviceName)).map(row) : null };
    }
    property bool searched: false
    onBluetoothStateChanged: if (page === "tray") { call("netUpdate", { kind: "bluetooth", state: bluetoothState }); sendQuick("bluetooth"); }
    Timer { id: searching; interval: 20000; onTriggered: if (root.adapter) root.adapter.discovering = false }
    Timer { id: pairLate; interval: 30000; onTriggered: { root.deviceFailed = root.pairing; root.pairing = ""; } }
    Connections {
        target: root.pairingDevice
        ignoreUnknownSignals: true
        function onConnectedChanged() { root.pairing = ""; pairLate.stop(); }
        function onPairedChanged() { if (root.pairFirst && root.pairingDevice.paired && !root.pairingDevice.connected) { root.pairFirst = false; root.pairingDevice.connect(); } }
    }
    function device(verb, id) {
        const d = devices.find(x => x.address === id);
        if (!d) return;
        deviceFailed = "";
        pairing = id;
        pairFirst = verb === "pair";
        pairLate.restart();
        if (verb === "pair") d.pair(); else if (verb === "connect") d.connect(); else d.disconnect();
    }

    // ---- weather: nothing is asked before Weather was opened once ---------------------
    Process {
        id: weather
        property var last: null
        property string zone: ""
        command: ["python3", Quickshell.shellPath("weatherbridge.py")]
        stdinEnabled: true
        running: store.weather && root.ready
        function ask(action, value) { if (running) write(JSON.stringify({ action: action, value: value }) + "\n"); }
        function wake() { store.weather = true; }
        onStarted: {
            write(JSON.stringify({ city: store.city }) + "\n");
            if (zone) ask("weather", zone);
        }
        stdout: SplitParser {
            onRead: line => {
                let said;
                try { said = JSON.parse(line); } catch (e) { return; }
                if ("city" in said) store.city = said.city;
                if (said.call === "weatherUpdate") weather.last = said.data;
                if (said.call) root.call(said.call, said.data);
            }
        }
    }

    // ---- what the pages ask for ---------------------------------------------------------
    function notes(ids) { const want = new Set(ids.map(String)); return notifs.history.filter(n => want.has(String(n.id))); }
    function native(key) { close(true); nativeRequested(key); }
    function act(action, v, control) {
        const sink = speaker ? speaker.audio : null;
        switch (action) {
        case "save": if (!demo) { usage.entries(store.entries, v); store.entries = v; } break;
        case "journal": if (!demo) store.journal = v; break;
        case "native": native(v); break;
        case "settings": native({ wifi: "network", bluetooth: "bluetooth", battery: "battery", sound: "audio" }[v]); break;
        case "accounts": native("accounts"); break;
        case "capture": close(true); captureRequested(); break;
        case "spotlight": close(true); shell.launchArgs(["krunner"]); break;
        case "presentation": finance.togglePrivacy(); break;

        case "space": if (shell.desktops[v - 1]) { close(true); shell.switchTo("desktop", shell.desktops[v - 1].id); } break;
        case "window": {
            const w = shell.windows.find(x => x.uuid === uuidOf(v));
            if (w) { close(true); shell.switchTo("window", w.id); }
            break;
        }
        case "windowAction": {
            const uuid = uuidOf(v.id), desk = shell.desktops[(v.destination || 0) - 1];
            if (uuid && v.verb !== "move") shell.windowAction([uuid], v.verb);
            else if (uuid && desk) shell.windowAction([uuid], "desktop:" + desk.id);
            break;
        }
        case "launch": {
            const groups = shell.appGroups, g = groups.filter(x => x.pinned).concat(groups.filter(x => !x.pinned))[v - 1];
            if (g) { close(true); shell.launchEntry(shell.appList.find(a => a.id === g.appId)); }
            break;
        }
        case "launchPath": {
            const app = appOf(v);
            if (app) { close(true); shell.launchEntry(app); }
            break;
        }
        // Only an installed app can be added; what is on a list can always go.
        case "favorite": if (!v.on || appOf(v.id)) settings.favorites = Ids.put(settings.favorites, v.id, v.on); break;
        case "pinApp": if (!v.on || appOf(v.id)) settings.pinned = Ids.put(settings.pinned, v.id, v.on); break;
        case "favoriteMove": settings.favorites = Ids.move(settings.favorites, v.id, v.by, id => appOf(id) !== null); break;
        case "appAction": {
            const app = appOf(v.id), one = app ? Array.from(app.actions || []).find(x => x.id === v.action) : null;
            if (one) { close(true); shell.launchEntry(one); }
            break;
        }

        case "quick":
            if (v === "sound" && sink && control !== null && control !== undefined) {
                if (control === "mute") sink.muted = !sink.muted;
                else if (typeof control === "number") sink.volume = control / 100;
            } else if (v === "bluetooth" && adapter && (control === "on" || control === "off")) adapter.enabled = control === "on";
            sendQuick(v);
            break;
        case "volume": if (sink) sink.volume = Math.max(0, Math.min(1, sink.volume + v / 100)); break;
        case "brightness": { const d = brightness.displayForScreen(screenName); if (d) brightness.setRatio(d, v); break; }
        case "audioDevice": {
            const n = soundNodes.find(x => x.id === v.id);
            if (!n) break;
            if (v.mute) n.audio.muted = !n.audio.muted;
            else if (n.isSink) Pipewire.preferredDefaultAudioSink = n;
            else Pipewire.preferredDefaultAudioSource = n;
            break;
        }
        case "utility": sendDevices(); break;
        case "media":
            if (player) { if (v === 0) player.previous(); else if (v === 1) player.togglePlaying(); else if (v === 2) player.next(); }
            break;
        case "connect": connectTo(v); break;

        case "focusMode":
            quietEnds = v.kind === "quiet" && v.minutes ? Date.now() / 1000 + v.minutes * 60 : 0;
            notifs.dnd = v.kind === "quiet";
            break;
        case "dismiss": if (v.scope) notifs.clearNew(); else notifs.forgetMany(notes(v.ids)); break;
        case "forgetAlert": notifs.forgetMany(notes(v.ids)); break;
        case "saveAlert": for (const n of notes(v.ids)) notifs.toggleSaved(n); break;
        case "openAlert": {
            const n = notes(v.ids)[0], open = n ? (n.actions || []).find(a => a.identifier === "default") : null;
            if (open) { close(true); notifs.invoke(n, open); }
            break;
        }

        case "clip":
            if (v.do === "clear") clipboard.wipe();
            else if (!clipboard.entries.some(e => String(e.id) === v.id)) break;
            else if (v.do === "copy") { clipboard.copy(v.id); close(); }
            else clipboard.remove(v.id);
            break;
        case "textCopy": if (!copier.running) { copier.text = v; copier.running = true; } break;

        case "sync": if (calEvents.accounts.length) calEvents.fetch(); else native("accounts"); break;
        case "calendarView":
            orgAgenda.loadDay(v.day);
            orgAgenda.loadRange(v.from, v.to);
            if (calEvents.accounts.length) calEvents.ensureCovers(v.from, v.to);
            break;
        case "org":
            if (!orgFiles[v.ws]) break;
            if (v.action === "toggle") orgAgenda.toggleDone(orgFiles[v.ws], v.pos);
            else { close(true); orgAgenda.gotoItem(orgFiles[v.ws], v.pos); }
            break;
        case "join": close(true); Qt.openUrlExternally(v.link); break;
        case "summary":
            period = v.period;
            if (v.force) doneState._cache = ({});
            if (doneState.period !== periodKeys[period]) doneState.setPeriod(periodKeys[period]); else doneState.reload();
            sendReport();
            break;

        case "weather": weather.zone = v; weather.ask(action, v); break;
        case "forecast": case "findCity": case "city": weather.ask(action, v); break;
        }
    }
    function connectTo(v) {
        switch (v.do) {
        case "wifi":
            if (net.wifiDev && net.wifiEnabled) { net.wifiDev.scannerEnabled = true; scanning.restart(); }
            call("netUpdate", { kind: "wifi", state: wifiState });
            break;
        case "wifiPower": Networking.wifiEnabled = v.on === true; break;
        case "leave": if (net.activeWifi) net.activeWifi.disconnect(); break;
        case "join": join(v.name, v.password || ""); break;
        case "bluetooth": searched = false; call("netUpdate", { kind: "bluetooth", state: bluetoothState }); break;
        case "bluetoothPower": if (adapter) adapter.enabled = v.on === true; break;
        case "nearby": if (adapter && adapter.enabled) { searched = true; adapter.discovering = true; searching.restart(); } break;
        default: device(v.do, v.id);
        }
    }

    Component.onCompleted: start()
}
