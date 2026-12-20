pragma ComponentBehavior: Bound
// CaptureState.qml — the capture-tool controller (owned once, like NetState /
// Brightness in the pill; no singletons). Holds the mode machine, the selected
// region, the active annotation tool + its style, and the swappable grab seam.
//
// Spectacle writes a PNG. Sidecar and the harness both use the file seam.
// `grab()` shells out to a swappable grabber (`grabCmd`) that must write a PNG
// to `grabPath`. On success we set
// `frozenSource` and the overlay freezes on it. The whole annotation editor
// downstream is testable headlessly against any PNG — the harness sets
// `frozenSource` directly and never calls a live grabber.
import QtQuick
import Quickshell
import Quickshell.Io

QtObject {
    id: root
    required property var theme

    // ---- mode machine -------------------------------------------------------
    // screenshot: idle -> grabbing -> selecting (draw region on frozen img) -> annotating
    // record:     idle -> recConfig (transparent overlay: region + options) -> recording
    property string mode: "idle"          // idle | grabbing | selecting | annotating | recConfig | recording
    readonly property bool editing: mode === "selecting" || mode === "annotating"
    property rect lastArea: Qt.rect(0, 0, 0, 0)
    property int nextNumber: 1
    property string problem: ""
    property bool busy: false
    signal boardRequested()
    signal boardReady(string path, string screenName, int w, int h)
    readonly property bool active: mode !== "idle"
    readonly property bool isRecord: mode === "recConfig" || mode === "recording"

    // ---- the frozen capture -------------------------------------------------
    property url frozenSource: ""          // file:// of the grabbed PNG (or a fixture)
    property real frozenW: 0               // natural pixel size of the grab
    property real frozenH: 0

    // ---- region (in logical overlay coordinates) ------------------------------------
    property rect region: Qt.rect(0, 0, 0, 0)
    readonly property bool hasRegion: region.width > 1 && region.height > 1
    // set by a full-screen grab: the overlay pre-selects the WHOLE screen and jumps
    // straight to annotating, so the toolbar is up instantly for a quick
    // full-screen copy/save/annotate (drag on empty canvas to draw a smaller
    // region). Cleared once applied, and by reselect/reset so those draw manually.
    property bool pendingFull: false
    // which flavour of screenshot is in flight, read by the grabber on a clean exit:
    //   "full"   → pre-select the whole screen (screenshot IPC / "Take screenshot")
    //   "region" → reuse the last committed crop, or draw one if there is none
    //              (screenshotRegion IPC / "Screenshot region")
    property string shotMode: "full"

    // ---- annotation tool + style -------------------------------------------
    // select = move/resize/delete existing; the rest create on press-drag.
    property string tool: "select"         // select | text | arrow | line | rect | rectFill | freehand
    property color strokeColor: palette[0]
    property color fillColor: palette[0]
    property int strokeWidth: theme.inkDefaultWidth
    property int fontSize: theme.inkTextSize
    readonly property var palette: theme.shotPalette

    // ---- attribute context: what the toolbar's style controls act on --------
    // With something selected the controls edit THAT annotation; otherwise they set
    // the default for the next drawn one. attrType is the effective type either way
    // (rectFill tool folds to "rect"); the toolbar shows only the controls that type
    // supports — stroke width for shapes, font size for text, fill for a rectangle.
    readonly property string attrType: selected
        ? (selected.annType || "")
        : (tool === "select" ? "" : (tool === "rectFill" ? "rect" : tool))
    readonly property bool attrHasStroke: attrType === "rect" || attrType === "arrow"
                                       || attrType === "line" || attrType === "freehand"
    readonly property bool attrHasFont: attrType === "text"
    readonly property bool attrIsRect: attrType === "rect"
    // current values shown by the controls (selected's, or the draw defaults)
    readonly property color curColor: selected ? selected.annColor : strokeColor
    readonly property int   curWidth: selected ? selected.annWidth : strokeWidth
    readonly property int   curFont:  selected ? selected.fontPx : fontSize
    readonly property bool  curFilled: selected ? (selected.filled || false) : (tool === "rectFill")
    readonly property color curFill:  selected ? selected.fillColor : fillColor

    // monotonic z for annotations: bumped each time one is selected so the selected
    // annotation rises to the top of the stack (AnnItem.onIsSelectedChanged).
    property int _annZ: 0
    function nextAnnZ() { root._annZ += 1; return root._annZ; }

    // the currently selected annotation Item (a live object — NOT an index into a
    // rebuilt array; mutated in place so drags survive, per the pill's slider rule)
    property var selected: null

    // where the grab lands, and the SWAPPABLE grabber. `%o` is replaced with
    // grabPath; the grabber just has to WRITE a PNG there (stdout is ignored — we
    // load the file on a clean exit). Default = Spectacle non-interactive current
    // monitor, which is the only grabber verified working on this KWin:
    //   - the KWin ScreenShot2 DBus iface refuses unauthorized callers ("NoAuthorized")
    //   - the freedesktop Screenshot portal returns code 2 here (backend refuses
    //     non-interactive grabs)
    //   - grim needs wlr-screencopy, which KWin doesn't implement
    // Swap this ONE string to change grabbers (e.g. `screenshotbridge.py %o` for the
    // portal on a machine where it works, or a KWin ScreenShot2 helper). Spectacle
    // needs the Wayland env, which it inherits from the running qs instance.
    // `-m` = current monitor (the one under the cursor when the hotkey fires).
    property string grabPath: (Quickshell.env("XDG_RUNTIME_DIR") || Quickshell.stateDir) + "/qs-capture-grab.png"
    property string grabCmd: "spectacle -b -n -m -o %o"
    property int _grabSeq: 0

    // ---- signals for the host (pill) ---------------------------------------
    signal copied()                        // finished -> image on clipboard
    signal saved(string path)              // finished -> written to disk (+copied)
    signal shotReady(string path, bool copiedToClipboard)          // cropped PNG written -> host shows the card
    signal cancelled()
    signal grabFailed(string why)
    signal clearAnnotations()              // overlay destroys all placed annotations
    signal deleteSelectedRequested()       // overlay removes the selected annotation
    // undo/redo live in the overlay (it owns the annotation objects); the toolbar
    // drives them through these. commitHistory() is emitted after any committed edit
    // (create/move/resize/attr/text) so the overlay snapshots a new undo step.
    signal undoRequested()
    signal redoRequested()
    signal commitHistory()
    // kept in sync by the overlay so the toolbar can enable/disable the buttons.
    property bool canUndo: false
    property bool canRedo: false
    // Sidecar and keyboard shortcuts share the same export request.
    signal exportRequested(string savePath)

    property string saveDir: (Quickshell.env("HOME") || "") + "/Pictures/Screenshots"
    function requestCopy() { root.exportRequested(""); }
    function requestSave() {
        const d = new Date();
        const p = (n) => (n < 10 ? "0" : "") + n;
        root.exportRequested(root.saveDir + "/Screenshot_" + d.getFullYear() + p(d.getMonth()+1)
            + p(d.getDate()) + "_" + p(d.getHours()) + p(d.getMinutes()) + p(d.getSeconds()) + "_" + d.getMilliseconds() + ".png");
    }

    // ---- lifecycle ----------------------------------------------------------
    // Start a screenshot: fire the grabber, then freeze + let the user draw a
    // region. The pill hotkey / IPC verb calls this.
    // full-screen-first: grab, then pre-select the whole screen + show the toolbar.
    // The pill is left in whatever state it was in for the grab (so a shot can
    // capture an expanded dashboard / open menu); it collapses only once the grab
    // lands and we enter selecting/annotating (host onModeChanged skips "grabbing").
    function beginScreenshot() {
        if (busy || isRecord || grabber.running) return;
        if (editing) { reselectRegion(); return; }
        root.reset();
        root.shotMode = "full";
        root.mode = "grabbing";
        root.grab();
    }

    // A full-screen shot never replaces the last custom crop.
    function beginScreenshotRegion() {
        if (busy || isRecord || grabber.running) return;
        if (editing) { reselectRegion(); return; }
        root.reset();
        root.region = lastArea;
        root.shotMode = "region";
        root.mode = "grabbing";
        root.grab();
    }

    // Start a screen recording: no grab, just a transparent overlay to pick a
    // region (optional) + configure sources, then the record button fires the
    // RecordController. The pill hotkey / IPC `record` calls this.
    function beginRecord() {
        if (busy || isRecord || grabber.running) return;
        root.reset();
        // region + all record options (sources / quality / webcam) are PRESERVED
        // across recordings: the region persists here (like screenshots), and the
        // rest live in RecordController, which is owned once. Reopening record thus
        // restores the last setup. (region is opt-in via the "Select area" chip.)
        root.mode = "recConfig";
    }

    // re-draw the crop region without losing annotations (toolbar "reselect").
    // an explicit reselect draws by hand, so it does NOT re-apply the full default.
    function reselectRegion() {
        if (busy) return;
        selected = null;
        tool = "select";
        pendingFull = false;
        mode = "selecting";
    }

    // select the WHOLE screen as the crop (toolbar fullscreen button). Reuses the
    // pendingFull seam: the overlay commits Qt.rect(0,0,width,height) the moment it
    // sees the flag (it knows the screen size — the state doesn't). Stays in
    // annotating so the toolbar keeps its place.
    function selectFullScreen() { root.pendingFull = true; }

    // Feed a pre-grabbed image straight in (used by the headless harness and by
    // any alternate grabber that already has a file). Skips the live grab.
    function freezeOn(fileUrl, w, h) {
        root.frozenSource = fileUrl;
        root.frozenW = w;
        root.frozenH = h;
        root.mode = "selecting";
    }

    // NOTE: region is intentionally PRESERVED across screenshots (so the next grab
    // reuses the same crop for a quick same-area shot). Annotations are cleared.
    function reset() {
        root.selected = null;
        root.tool = "select";
        root.nextNumber = 1;
        root.problem = "";
        root.pendingFull = false;
        root.frozenSource = "";
        root.mode = "idle";
        root.clearAnnotations();
    }

    function cancel() {
        if (busy) return;
        root.reset();
        root.cancelled();
    }

    // region committed by the rubber-band -> move to annotating
    function commitRegion(r) {
        root.region = r;
        if (root.hasRegion) root.mode = "annotating";
    }

    // each style setter updates the "next draw" default AND, when an annotation is
    // selected, edits it in place + commits an undo step.
    function pickColor(c) {
        root.strokeColor = c;
        if (root.selected && root.selected.setColor) { root.selected.setColor(c); root.commitHistory(); }
    }
    function pickWidth(w) {
        root.strokeWidth = w;
        if (root.selected && root.selected.setWidth) { root.selected.setWidth(w); root.commitHistory(); }
    }
    function pickFont(s) {
        root.fontSize = s;
        if (root.selected && root.selected.setFont) { root.selected.setFont(s); root.commitHistory(); }
    }
    function pickFill(c) {
        root.fillColor = c;
        if (root.selected && root.selected.setFill) { root.selected.setFill(c); root.commitHistory(); }
    }
    function toggleFill() {
        if (root.selected && root.selected.toggleFilled) {
            root.selected.toggleFilled();
            root.commitHistory();
        }
    }
    function deleteSelected() {
        if (root.selected) root.deleteSelectedRequested();
    }

    // ---- the swappable grabber ---------------------------------------------
    // Fire immediately: the grab captures the screen in its CURRENT state — the pill
    // INCLUDED, in whatever expanded/menu state it's in when the shortcut fires. The
    // mode machine leaves the pill untouched during "grabbing" and only collapses it
    // AFTER the grab lands (see beginScreenshot + the host's onModeChanged), so a
    // shot can capture any pill state and the editor opens over it afterwards.
    function grab() {
        root._grabSeq += 1;
        grabber.command = ["sh", "-c",
            root.grabCmd.replace("%o", '"$1"'), "pill-grab", root.grabPath];
        grabber.running = true;
    }
    property Process grabber: Process {
        stderr: StdioCollector {
            onStreamFinished: if (this.text.trim()) console.warn("capture grab:", this.text.trim())
        }
        // load the file on a clean exit (grabber-agnostic — spectacle writes a file
        // and prints nothing). The `#seq` fragment forces the Image to reload even
        // though grabPath is constant; QUrl drops the fragment when opening the file.
        onExited: (code) => {
            if (root.mode !== "grabbing") return;
            if (code === 0) {
                root.frozenW = 0; root.frozenH = 0;
                root.frozenSource = "";
                root.frozenSource = "file://" + root.grabPath + "#" + root._grabSeq;
                if (root.shotMode === "region") {
                    // reuse the last crop (→ toolbar) if there is one; else draw fresh.
                    root.pendingFull = false;
                    root.mode = root.hasRegion ? "annotating" : "selecting";
                } else {
                    // full-screen: pre-select the WHOLE screen and jump to annotating so
                    // the toolbar is up instantly (fast full-screen copy/save/annotate).
                    // The overlay flips selecting → annotating once it knows its size
                    // (`pendingFull`); if no overlay is present (headless) it stays in
                    // region-select. A smaller crop is one drag away: with the select
                    // tool, drag on empty canvas to draw a fresh region. (mode first so
                    // the canvas is on its way visible when the flag change fires.)
                    root.mode = "selecting";
                    root.pendingFull = true;
                }
            } else if (root.mode === "grabbing") {
                root.grabFailed("grabber exit " + code);
                root.reset();
            }
        }
    }
}
