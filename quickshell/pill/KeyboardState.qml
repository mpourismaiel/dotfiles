pragma ComponentBehavior: Bound
// KeyboardState.qml — everything the pill knows about the AULA F75 Max, and the
// only thing that talks to its driver (aulabridge.py → aulactl). One instance at
// the root of init.qml; Settings → Keyboard (KeyboardSettings) is its view.
//
// The keyboard cannot report its keymaps, macros or settings, so what the user
// configures lives in settings.aula (draft) and settings.aula.applied (what the
// keyboard last accepted, re-sent by resync()). Writes are explicit: each tab has
// its own Send, because a remap or a settings write replaces the whole section.
//
// Status is polled every 4 s while the page is open (`watching`), and every 2 min
// in the background when autoClock is on — a keyboard that (re)appears gets its
// clock set, since it forgets the time without power.
import QtQuick
import Quickshell
import Quickshell.Io

Item {
    id: root
    property var settings: null                 // the launcher settings JsonAdapter
    property bool watching: false               // the Keyboard page is on screen
    readonly property string bridge: Quickshell.shellPath("aulabridge.py")

    // ---- status (aulabridge status) ----
    property bool checked: false                // got at least one status reply
    property bool found: false                  // aulactl exists
    property string connection: ""              // "usb" | "dongle" | "" (absent)
    property bool access: false                 // hidraw is writable (udev rule)
    property int battery: -1
    property bool ffmpeg: false
    readonly property bool connected: connection !== "" && access
    readonly property bool usb: connection === "usb"

    // ---- writes ----
    property bool busy: false                   // a write / read is running
    property string busyWhat: ""
    property string message: ""                 // last result line, shown in the page footer
    property bool messageOk: true
    property string lastSent: ""                // kind of the last successful write
    signal keysRead(var colors)                 // read-keys reply
    signal probed(var info)                     // probe reply

    // ---- screen upload ----
    property bool uploading: false
    property string uploadPhase: ""             // convert | send
    property int uploadSent: 0
    property int uploadTotal: 0
    property int uploadFrames: 0
    property real uploadStarted: 0              // ms, first progress tick
    property int uploadStartSent: 0
    readonly property int uploadEta: {          // seconds left, -1 unknown
        if (uploadTotal <= 0 || uploadSent <= uploadStartSent) return -1;
        var rate = (Date.now() - uploadStarted) / (uploadSent - uploadStartSent);
        return Math.round(rate * (uploadTotal - uploadSent) / 1000);
    }

    // ---- live rainbow stream (not stored on the keyboard) ----
    readonly property bool rainbowOn: rainbowProc.running

    // ---- persisted config ----
    readonly property var cfg: root._merged(settings ? settings.aula : null)
    function defaults() {
        return {
            lighting: { effect: "Static", color: "#ffb347", colorful: false, brightness: 5, speed: 3 },
            keyColors: {}, keyBrightness: 5, keyAll: "#000000",
            keymaps: { base: {}, fn: {} },
            macros: [],
            fw: { disableAltTab: false, disableAltF4: false, disableWin: false,
                  fnToggle: false, sleep: "never", debounce: 2 },
            screenFile: "", screenSlot: 1, maxFrames: 60, fps: 10,
            clockSlot: 1, autoClock: true,
            applied: { settings: null, macros: null, base: null, fn: null, light: null }
        };
    }
    function _merged(saved) {
        var d = root.defaults();
        if (!saved) return d;
        for (var k in saved) {
            var v = saved[k];
            if (v && typeof v === "object" && !Array.isArray(v) && d[k] && typeof d[k] === "object" && !Array.isArray(d[k]))
                d[k] = Object.assign({}, d[k], v);
            else
                d[k] = v;
        }
        return d;
    }
    // reassign (never mutate) so the JsonAdapter flushes and bindings re-evaluate
    function save(patch) {
        if (!root.settings) return;
        root.settings.aula = Object.assign({}, root.cfg, patch);
    }
    function _remember(field, value) {
        var a = Object.assign({}, root.cfg.applied);
        a[field] = JSON.parse(JSON.stringify(value));
        root.save({ applied: a });
    }
    readonly property bool hasApplied: {
        var a = root.cfg.applied;
        return !!(a.settings || a.macros || a.base || a.fn || a.light);
    }

    // ---- status polling ----
    function refresh() { if (!statusProc.running) statusProc.running = true; }
    property Process statusProc: Process {
        command: ["python3", root.bridge, "status"]
        stdout: StdioCollector {
            onStreamFinished: {
                var d = null;
                try { d = JSON.parse(this.text); } catch (e) { return; }
                var was = root.connected;
                root.found = !!d.found;
                root.connection = d.connection || "";
                root.access = !!d.access;
                root.battery = d.battery === undefined ? -1 : d.battery;
                root.ffmpeg = !!d.ffmpeg;
                var first = !root.checked;
                root.checked = true;
                // the board (re)appeared → set its clock (it loses time unpowered)
                if (root.connected && (!was || first) && root.cfg.autoClock && !root.busy)
                    root.syncClock(true);
            }
        }
    }
    property Timer pollTimer: Timer {
        interval: root.watching ? 4000 : 120000
        repeat: true
        running: root.watching || root.cfg.autoClock
        triggeredOnStart: true
        onTriggered: root.refresh()
    }
    onWatchingChanged: if (watching) refresh()

    // ---- writes (one at a time, queued) ----
    property var _queue: []
    property var _current: null
    function _enqueue(job) {
        root._queue = root._queue.concat([job]);
        root._pump();
    }
    function _pump() {
        if (writeProc.running || root._queue.length === 0) return;
        var job = root._queue[0];
        root._queue = root._queue.slice(1);
        root._current = job;
        root.busy = true;
        root.busyWhat = job.label;
        writeProc.command = ["python3", root.bridge].concat(job.args);
        writeProc.running = true;
    }
    property Process writeProc: Process {
        stdout: StdioCollector {
            onStreamFinished: {
                var job = root._current;
                var d = null;
                try { d = JSON.parse(this.text); } catch (e) { d = { ok: false, error: "no reply from aulabridge" }; }
                if (job && job.done) job.done(d);
                if (job && !job.quiet || !d.ok) {
                    root.messageOk = !!d.ok;
                    root.message = d.ok ? (job ? job.okText : "Done") : (d.error || "failed");
                }
                if (d.ok && job && job.kind) root.lastSent = job.kind;
            }
        }
        onRunningChanged: if (!running) {
            root._current = null;
            root.busy = root._queue.length > 0;
            if (!root.busy) root.busyWhat = "";
            root._pump();
        }
    }

    // section writers — each sends its whole section, then remembers it
    function sendLighting(l) {
        root._enqueue({ label: "lighting", kind: "lighting", okText: "Lighting set",
            args: ["apply", "lighting", JSON.stringify(l)],
            done: (d) => { if (d.ok) root._remember("light", Object.assign({ kind: "effect" }, l)); } });
    }
    function sendKeyColors(brightness, all, colors) {
        var payload = { brightness: brightness, all: all, colors: colors };
        root._enqueue({ label: "key colours", kind: "keys", okText: "Key colours set",
            args: ["apply", "keys", JSON.stringify(payload)],
            done: (d) => { if (d.ok) root._remember("light", Object.assign({ kind: "keys" }, payload)); } });
    }
    function sendRemap(layer, keys) {
        root._enqueue({ label: layer === "fn" ? "Fn layer" : "base layer", kind: "remap",
            okText: (layer === "fn" ? "Fn layer" : "Base layer") + " remapped",
            args: ["apply", "remap", JSON.stringify({ layer: layer, keys: keys })],
            done: (d) => { if (d.ok) root._remember(layer, keys); } });
    }
    function sendMacros(list) {
        root._enqueue({ label: "macros", kind: "macros", okText: list.length + " macro" + (list.length === 1 ? "" : "s") + " stored",
            args: ["apply", "macros", JSON.stringify({ macros: list })],
            done: (d) => { if (d.ok) root._remember("macros", { macros: list }); } });
    }
    function sendFirmware(fw) {
        root._enqueue({ label: "firmware settings", kind: "settings", okText: "Firmware settings set",
            args: ["apply", "settings", JSON.stringify(fw)],
            done: (d) => { if (d.ok) root._remember("settings", fw); } });
    }
    function syncClock(quiet) {
        root._enqueue({ label: "clock", kind: "clock", okText: "Clock set to " + Qt.formatTime(new Date(), "hh:mm"),
            quiet: !!quiet, args: ["apply", "clock", JSON.stringify({ slot: root.cfg.clockSlot })] });
    }
    function resync() {
        var snap = Object.assign({ clockSlot: root.cfg.clockSlot }, root.cfg.applied);
        root._enqueue({ label: "everything", kind: "resync", okText: "Everything re-sent",
            args: ["resync", JSON.stringify(snap)] });
    }
    function readKeys() {
        root._enqueue({ label: "key colours", okText: "Read the key colours from the keyboard",
            args: ["read-keys"], done: (d) => { if (d.ok) root.keysRead(d.colors || {}); } });
    }
    function probe(path) {
        if (!path) return;
        probeProc.command = ["python3", root.bridge, "probe", path];
        probeProc.running = true;
    }
    property Process probeProc: Process {
        stdout: StdioCollector {
            onStreamFinished: {
                var d = null;
                try { d = JSON.parse(this.text); } catch (e) { return; }
                root.probed(d);
            }
        }
    }

    // ---- screen (GIF / image / video → 128×128) ----
    function uploadScreen(path) {
        if (root.uploading || !path) return;
        var c = root.cfg;
        root.uploadPhase = "convert";
        root.uploadSent = 0;
        root.uploadTotal = 0;
        root.uploadFrames = 0;
        root.uploadStarted = 0;
        root.message = "";
        screenProc.command = ["python3", root.bridge, "screen", path,
            "" + c.screenSlot, "" + c.maxFrames, "" + c.fps];
        root.uploading = true;
        screenProc.running = true;
    }
    function cancelUpload() {
        if (!screenProc.running) return;
        screenProc.running = false;
        root.messageOk = false;
        root.message = "Upload cancelled — the screen keeps its old picture until you send again";
    }
    property Process screenProc: Process {
        stdout: SplitParser {
            onRead: line => {
                var d = null;
                try { d = JSON.parse(line); } catch (e) { return; }
                if (d.phase) {
                    root.uploadPhase = d.phase;
                    if (d.frames) root.uploadFrames = d.frames;
                    if (d.total) {
                        if (root.uploadStarted === 0) {
                            root.uploadStarted = Date.now();
                            root.uploadStartSent = d.sent;
                        }
                        root.uploadTotal = d.total;
                        root.uploadSent = d.sent;
                    }
                    return;
                }
                root.messageOk = !!d.ok;
                root.message = d.ok ? ("Sent " + (d.frames || "") + (d.frames === 1 ? " frame" : " frames") + " to the screen")
                                    : (d.error || "upload failed");
                if (d.ok) root.lastSent = "screen";
            }
        }
        onRunningChanged: if (!running) { root.uploading = false; root.uploadPhase = ""; }
    }

    function toggleRainbow() { rainbowProc.running = !rainbowProc.running; }
    property Process rainbowProc: Process {
        command: ["python3", root.bridge, "rainbow"]
    }
}
