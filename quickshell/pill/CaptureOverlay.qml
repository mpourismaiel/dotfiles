pragma ComponentBehavior: Bound
// CaptureOverlay.qml — the fullscreen screenshot surface (a plain Item; the host
// wraps it in a layer-shell window / the harness in a FloatingWindow). Shows the
// frozen grab, a Flameshot-style rubber-band region select, a dim mask outside the
// region, then the annotation editor.
//
// Annotations are drawn over the WHOLE frozen image (they are NOT clipped to the
// region — the region only CROPS the final composite). So the exportable content
// is `shot` (frozen image + annotations, no dim/border); export grabs it and crops
// to the region in studiobridge.py, then copies, saves or opens a board. Everything runs against any
// PNG in `state.frozenSource`, so the harness drives it with a fixture.
import QtQuick
import QtQuick.Window
import Quickshell
import Quickshell.Io

Item {
    id: overlay
    required property var state
    required property var theme
    // With one overlay per monitor but a single frozen grab of ONLY the grabbed
    // monitor, exactly one overlay is "primary" (the grabbed screen — set by the
    // host). Non-primary overlays must never apply the full-screen region default nor
    // export: they'd clobber the shared region with their own size and race the crop
    // (grabToImage of a stretched wrong-monitor copy). Defaults true for the harness,
    // which drives a single overlay against a fixture.
    property bool primary: true

    property string fullPath: (Quickshell.env("XDG_RUNTIME_DIR") || Quickshell.stateDir) + "/qs-capture-full.png"
    readonly property bool full: r.width >= width - 1 && r.height >= height - 1
    function restoreArea() {
        const a = state.lastArea;
        const w = Math.min(a.width, width), h = Math.min(a.height, height);
        if (w > 1 && h > 1)
            state.commitRegion(Qt.rect(Math.max(0, Math.min(width - w, a.x)), Math.max(0, Math.min(height - h, a.y)), w, h));
    }
    function rememberArea() {
        if (primary && showRegion && !full && !_dragging && state.mode === "annotating")
            state.lastArea = r;
    }
    onRChanged: rememberArea()
    function fitLastArea() {
        if (primary && state.shotMode === "region" && state.mode === "annotating"
                && width > 1 && height > 1 && (r.x+r.width > width || r.y+r.height > height))
            restoreArea();
    }
    onWidthChanged: Qt.callLater(fitLastArea)
    onHeightChanged: Qt.callLater(fitLastArea)
    Connections {
        target: overlay.state
        function onModeChanged() {
            if (!overlay.primary || !overlay.state.editing) return;
            overlay.forceActiveFocus();
            if (overlay.state.mode === "annotating") {
                overlay.rememberArea();
                Qt.callLater(overlay.fitLastArea);
            }
        }
    }
    focus: true
    // apply the full-screen default as soon as the grab is flagged AND we're sized.
    // The fullscreen window is mapped/sized AFTER the grab lands (and after the frozen
    // image loads), and the exact "now sized" signal is unreliable across compositors,
    // so instead of guessing which event arrives last a short timer retries while the
    // flag is up and stops itself the moment it commits (clearing pendingFull). The
    // instant paths below (flag-change + image-ready) usually win the race first.
    Connections {
        target: overlay.state
        function onPendingFullChanged() { overlay._applyFullDefault(); }
    }
    Timer {
        interval: 16; repeat: true
        running: overlay.state.pendingFull && overlay.primary
        onTriggered: overlay._applyFullDefault()
    }
    Keys.onEscapePressed: {
        if (sidecar.popup) sidecar.popup = "";
        else if (state.mode === "selecting" && showRegion) state.commitRegion(r);
        else state.cancel();
    }
    Keys.onPressed: (e) => {
        if (state.busy) { e.accepted = true; return; }
        if (e.modifiers & Qt.ControlModifier) {
            if (e.key === Qt.Key_B) { state.boardRequested(); e.accepted = true; return; }
            if (e.key === Qt.Key_C) { overlay.state.requestCopy(); e.accepted = true; }
            else if (e.key === Qt.Key_S) { overlay.state.requestSave(); e.accepted = true; }
            // Ctrl+Z undo, Ctrl+Shift+Z / Ctrl+Y redo
            else if (e.key === Qt.Key_Z && (e.modifiers & Qt.ShiftModifier)) { overlay._redo(); e.accepted = true; }
            else if (e.key === Qt.Key_Z) { overlay._undo(); e.accepted = true; }
            else if (e.key === Qt.Key_Y) { overlay._redo(); e.accepted = true; }
        } else if (e.key === Qt.Key_R) {
            state.reselectRegion(); e.accepted = true;
        } else if (state.mode === "annotating" && [Qt.Key_V, Qt.Key_P, Qt.Key_N, Qt.Key_A, Qt.Key_T, Qt.Key_E].includes(e.key)) {
            sidecar.choose(({V:"select", P:"freehand", N:"number", A:"arrow", T:"text", E:"erase"})[String.fromCharCode(e.key)]);
            e.accepted = true;
        } else if ((e.key === Qt.Key_Delete || e.key === Qt.Key_Backspace)
                   && overlay.state.selected && overlay.state.tool === "select") {
            overlay.state.deleteSelected(); e.accepted = true;
        }
    }
    // Sidecar and Ctrl+C/S ask the state to export. The canvas (which owns
    // grabToImage) does the work here.
    Connections {
        target: overlay.state
        function onExportRequested(savePath) { overlay._export(savePath, false); }
        function onBoardRequested() { overlay._export("", true); }
    }

    readonly property rect r: overlay.state.region
    readonly property bool showRegion: overlay.state.hasRegion
    // true only during the grabToImage pass: hides the crop grips (which live inside
    // the exported `shot`) so they don't bake into the saved/copied PNG.
    property bool exporting: false

    Rectangle { anchors.fill: parent; color: "black" }   // letterbox under the grab

    // ---- exportable composite: frozen grab + annotations (NOT clipped) ------
    Item {
        id: shot
        anchors.fill: parent

        Image {
            id: frozen
            anchors.fill: parent
            source: overlay.state.frozenSource
            fillMode: Image.Stretch
            asynchronous: false
            cache: false
            onStatusChanged: if (status === Image.Error && overlay.primary) {
                Qt.callLater(() => {
                    if (frozen.status !== Image.Error || !overlay.state.editing) return;
                    overlay.state.grabFailed("Could not open the captured image");
                    overlay.state.reset();
                });
            } else if (status === Image.Ready) {
                if (overlay.state.frozenW === 0) {
                    overlay.state.frozenW = sourceSize.width;
                    overlay.state.frozenH = sourceSize.height;
                }
                overlay._applyFullDefault();
            }
        }

        // annotations live in FULL-IMAGE coords, drawable anywhere
        Item {
            id: annLayer
            anchors.fill: parent

            MouseArea {                       // empty-click deselect (select tool only)
                anchors.fill: parent
                enabled: overlay.state.tool === "select" && overlay.state.mode === "annotating"
                onPressed: (e) => { overlay.state.selected = null; e.accepted = false; }
            }
            MouseArea {                       // create a new annotation (creation tools)
                id: creator
                anchors.fill: parent
                enabled: overlay.state.tool !== "select" && overlay.state.mode === "annotating"
                cursorShape: Qt.CrossCursor
                property var draft: null
                onPressed: (e) => {
                    const t = overlay.state.tool, st = overlay.state;
                    sidecar.popup = "";
                    overlay.forceActiveFocus();
                    if (t === "erase") {
                        const victim = overlay._annAt(e.x, e.y);
                        if (victim) { st.selected = null; overlay._remove(victim); overlay._commit(); }
                        return;
                    }
                    if (t === "number") {
                        const d = overlay.theme.inkStep;
                        st.selected = null;
                        overlay._create({
                            state: st, theme: overlay.theme, annType: "number",
                            textValue: String(st.nextNumber), annColor: st.strokeColor,
                            x1: e.x - d/2, y1: e.y - d/2, x2: e.x + d/2, y2: e.y + d/2
                        });
                        overlay._commit();
                        return;
                    }
                    if (t === "freehand" || t === "marker") {
                        creator.draft = overlay._create({
                            state: st, theme: overlay.theme, annType: t,
                            annColor: st.strokeColor, annWidth: st.strokeWidth * (t === "marker" ? 5 : 1),
                            x1: e.x, y1: e.y, x2: e.x, y2: e.y, points: [{ x: e.x, y: e.y }]
                        });
                        st.selected = creator.draft;
                        return;
                    }
                    // rect + rectFill both make an annType "rect"; rectFill just starts
                    // filled (a selected rect can toggle fill / recolour later).
                    const isRect = (t === "rect" || t === "rectFill");
                    creator.draft = overlay._create({
                        state: st, theme: overlay.theme,
                        annType: isRect ? "rect" : t,
                        annColor: st.strokeColor, annWidth: st.strokeWidth, fontPx: st.fontSize,
                        filled: t === "rectFill", fillColor: st.fillColor,
                        x1: e.x, y1: e.y,
                        x2: t === "text" ? e.x + 80 : e.x,
                        y2: t === "text" ? e.y + st.fontSize + 8 : e.y,
                        textValue: ""
                    });
                    st.selected = creator.draft;
                }
                onPositionChanged: (e) => {
                    if (!creator.draft || overlay.state.tool === "text") return;
                    if (creator.draft.isFreehand) { creator.draft.addPoint(e.x, e.y); return; }
                    creator.draft.x2 = e.x; creator.draft.y2 = e.y;
                }
                onReleased: () => {
                    const d = creator.draft; creator.draft = null;
                    if (!d) return;
                    const t = overlay.state.tool;
                    if (t === "text") { d.beginEditIfText(); overlay.state.tool = "select"; return; }
                    if (d.isFreehand) {
                        if ((d.points || []).length < 2) { overlay._remove(d); overlay.state.selected = null; }
                        else overlay._commit();
                        return;
                    }
                    // a bare click (no drag) makes a zero-size shape — discard it
                    if (d.bw < 4 && d.bh < 4) { overlay._remove(d); overlay.state.selected = null; }
                    else overlay._commit();
                }
            }

            // ---- crop-region 8-point resize (annotating) --------------------
            // Border grips fine-tune the crop without a full re-select. It lives
            // INSIDE annLayer, declared before the annotations (which createObject
            // appends after it), so annotations always stack ON TOP — grabbing one
            // to drag/resize is preferred over the region grips. A selection can also move.
            ResizeHandles {
                theme: overlay.theme
                // only with the SELECT tool — a creation tool (rect/arrow/text) needs
                // the whole crop, borders included, free to draw on, so the grips get
                // out of the way (they'd otherwise eat presses near the crop edge).
                active: overlay.state.mode === "annotating" && overlay.showRegion
                        && overlay.state.tool === "select" && !overlay.exporting
                rect_: overlay.state.region
                boundW: overlay.width; boundH: overlay.height
                minW: 20; minH: 20
                moveEnabled: !overlay.full
                onChanged: (r) => overlay.state.region = r
            }
        }
    }

    // ---- dim outside the region + border (VISUAL only — not exported) -------
    Item {
        anchors.fill: parent
        visible: overlay.state.frozenSource != ""
        Rectangle { color: Qt.rgba(0,0,0,0.45); x: 0; y: 0; width: parent.width
                    height: overlay.showRegion ? overlay.r.y : parent.height }
        Rectangle { color: Qt.rgba(0,0,0,0.45); visible: overlay.showRegion
                    x: 0; y: overlay.r.y + overlay.r.height; width: parent.width
                    height: parent.height - (overlay.r.y + overlay.r.height) }
        Rectangle { color: Qt.rgba(0,0,0,0.45); visible: overlay.showRegion
                    x: 0; y: overlay.r.y; width: overlay.r.x; height: overlay.r.height }
        Rectangle { color: Qt.rgba(0,0,0,0.45); visible: overlay.showRegion
                    x: overlay.r.x + overlay.r.width; y: overlay.r.y
                    width: parent.width - (overlay.r.x + overlay.r.width); height: overlay.r.height }
    }
    Rectangle {
        visible: overlay.showRegion
        x: overlay.r.x; y: overlay.r.y; width: overlay.r.width; height: overlay.r.height
        color: "transparent"; border.color: overlay.theme.accent; border.width: 1
    }

    // ---- rubber-band region select ----------------------------------------
    // Active in BOTH selecting and annotating so the crop is never one-shot:
    //   • selecting  — a click-DRAG draws a fresh crop, a plain CLICK reuses the
    //                  region already shown (quick same-area shot).
    //   • annotating — a drag that STARTS on the dimmed area OUTSIDE the crop draws a
    //                  fresh crop (redraw as often as you like); presses inside the
    //                  crop (plus a grip margin) fall through to annotating / the
    //                  resize grips. A plain click on the dim just deselects.
    // The persisted region is never wiped on press, so a click can still reuse it.
    property real _sx: 0
    property real _sy: 0
    property bool _dragging: false
    property rect _previous
    MouseArea {
        id: rubber
        anchors.fill: parent
        enabled: overlay.state.mode === "selecting" || overlay.state.mode === "annotating"
        // hoverEnabled stays false so this never claims the cursor on hover (annotations
        // keep their own); the crosshair only shows while actually dragging a crop.
        cursorShape: Qt.CrossCursor
        onPressed: (e) => {
            if (overlay.state.busy) return;
            sidecar.popup = "";
            overlay._dragging = false;
            if (overlay.state.mode === "annotating") {
                // creation tools (rect/arrow/text) always draw an annotation — fall
                // through to the layer below.
                if (overlay.state.tool !== "select") { e.accepted = false; return; }
                // SELECT tool: pass through when the press lands on an existing
                // annotation (move / resize / select it) or on a crop-region grip
                // (fine-tune the crop); anywhere else on empty canvas a drag draws a
                // FRESH region — so a smaller crop is one drag away even from the
                // full-screen default (which leaves no dim to grab).
                if (overlay._annAt(e.x, e.y) || overlay._nearCropBorder(e.x, e.y)
                    || (!overlay.full && e.x >= overlay.r.x && e.x < overlay.r.x + overlay.r.width && e.y >= overlay.r.y && e.y < overlay.r.y + overlay.r.height)) {
                    e.accepted = false; return;
                }
            }
            overlay.forceActiveFocus();
            overlay._previous = overlay.r;
            overlay._sx = e.x; overlay._sy = e.y;
        }
        onPositionChanged: (e) => {
            if (!overlay._dragging && Math.abs(e.x - overlay._sx) + Math.abs(e.y - overlay._sy) < 6)
                return;                       // ignore sub-pixel jitter so a click stays a click
            overlay._dragging = true;
            const x = Math.max(0, Math.min(overlay.width, e.x));
            const y = Math.max(0, Math.min(overlay.height, e.y));
            overlay.state.region = Qt.rect(Math.min(overlay._sx, x), Math.min(overlay._sy, y),
                                           Math.abs(x - overlay._sx), Math.abs(y - overlay._sy));
        }
        onReleased: () => {
            if (overlay._dragging && !overlay.showRegion) overlay.state.region = overlay._previous;
            if (overlay._dragging)
                overlay.state.commitRegion(overlay.state.region);            // new crop
            else if (overlay.state.mode === "selecting" && overlay.showRegion)
                overlay.state.commitRegion(overlay.state.region);            // click reuses
            else if (overlay.state.mode === "annotating")
                overlay.state.selected = null;                               // click on dim deselects
            overlay._dragging = false;
            overlay.rememberArea();
        }
    }
    CaptureToolbar {
        id: sidecar
        anchors.fill: parent
        editor: overlay
        state: overlay.state
        theme: overlay.theme
        enabled: !overlay.exporting
    }
    function clearScene() {
        if (_anns.length) { _clearAnns(); _commit(); }
    }

    Component {
        id: annProto
        AnnItem {
            id: note
            onEditEnded: {
                if (!note.textValue.trim()) {
                    overlay.state.selected = null;
                    overlay._remove(note);
                }
                overlay._commit();
                overlay.forceActiveFocus();
            }
        }
    }

    // ---- annotation bookkeeping + undo/redo ---------------------------------
    // Annotations are stable QML objects (see AnnItem); we hold explicit refs in
    // `_anns` rather than scanning annLayer.children so snapshot/hit-test never see
    // an object mid-destroy. Undo/redo is a linear history of scene snapshots (plain
    // JS, so colours/points serialise): `_history[_hi]` is the current scene; a
    // commit truncates any redo branch and pushes a fresh snapshot; undo/redo just
    // restore a neighbouring snapshot by rebuilding the objects.
    property var _anns: []
    property var _history: [ [] ]
    property int _hi: 0

    function _create(props) {
        const o = annProto.createObject(annLayer, props);
        if (o) { o.z = state.nextAnnZ(); overlay._anns.push(o); }
        return o;
    }
    function _remove(o) {
        const i = overlay._anns.indexOf(o);
        if (i >= 0) overlay._anns.splice(i, 1);
        if (o) { o.visible = false; o.destroy(); }
    }
    function _clearAnns() {
        if (primary) overlay.state.selected = null;
        for (const item of overlay._anns) { item.visible = false; item.destroy(); }
        overlay._anns = [];
    }
    function _snapshot() {
        const out = [];
        for (let i = 0; i < overlay._anns.length; i++) {
            const k = overlay._anns[i];
            if (!k) continue;
            out.push({
                annType: k.annType, annColor: "" + k.annColor, annWidth: k.annWidth,
                fontPx: k.fontPx, filled: k.filled, fillColor: "" + k.fillColor,
                textValue: k.textValue, x1: k.x1, y1: k.y1, x2: k.x2, y2: k.y2,
                points: (k.points || []).map(p => ({ x: p.x, y: p.y })), z: k.z
            });
        }
        return out;
    }
    function _restore(list) {
        overlay._clearAnns();
        let maxZ = 0;
        for (let i = 0; i < list.length; i++) {
            const d = list[i];
            const o = overlay._create({
                state: overlay.state, theme: overlay.theme,
                annType: d.annType, annColor: d.annColor, annWidth: d.annWidth,
                fontPx: d.fontPx, filled: d.filled, fillColor: d.fillColor,
                textValue: d.textValue, x1: d.x1, y1: d.y1, x2: d.x2, y2: d.y2,
                points: d.points ? d.points.slice() : []
            });
            if (o && d.z !== undefined) { o.z = d.z; if (d.z > maxZ) maxZ = d.z; }
        }
        overlay.state.selected = null;
        if (overlay.state._annZ < maxZ) overlay.state._annZ = maxZ;
    }
    function _commit() {
        const snapshot = overlay._snapshot();
        if (!snapshot.length && !_history[_hi].length) return;
        overlay._history = overlay._history.slice(0, overlay._hi + 1);
        overlay._history.push(snapshot);
        if (_history.length > 80) _history.shift();
        overlay._hi = overlay._history.length - 1;
        overlay._syncHistoryFlags();
    }
    function _undo() {
        if (overlay._hi <= 0) return;
        overlay._hi -= 1;
        overlay._restore(overlay._history[overlay._hi]);
        overlay._syncHistoryFlags();
    }
    function _redo() {
        if (overlay._hi >= overlay._history.length - 1) return;
        overlay._hi += 1;
        overlay._restore(overlay._history[overlay._hi]);
        overlay._syncHistoryFlags();
    }
    function _syncHistoryFlags() {
        if (!primary) return;
        overlay.state.nextNumber = 1 + _anns.reduce((n, a) => a.annType === "number" ? Math.max(n, Number(a.textValue)) : n, 0);
        overlay.state.canUndo = overlay._hi > 0;
        overlay.state.canRedo = overlay._hi < overlay._history.length - 1;
    }

    // test/programmatic helper: place an annotation directly (full-image coords).
    function addAnnotation(t, ax, ay, bx, by, c, tv) {
        return overlay._create({
            state: overlay.state, theme: overlay.theme, annType: t,
            annColor: c || overlay.state.strokeColor, annWidth: overlay.state.strokeWidth,
            fontPx: overlay.state.fontSize, x1: ax, y1: ay, x2: bx, y2: by, textValue: tv || ""
        });
    }
    // destroy every placed annotation + reset history (a new screenshot starts
    // clean); the state fires clearAnnotations() from reset()/beginScreenshot().
    function clearAnnotations() {
        overlay._clearAnns();
        overlay._history = [ [] ];
        overlay._hi = 0;
        overlay._syncHistoryFlags();
    }
    Connections {
        target: overlay.state
        function onClearAnnotations() { overlay.clearAnnotations(); }
        function onCommitHistory() { if (overlay.primary) overlay._commit(); }
        function onUndoRequested() { if (overlay.primary) overlay._undo(); }
        function onRedoRequested() { if (overlay.primary) overlay._redo(); }
        function onDeleteSelectedRequested() {
            if (!overlay.primary) return;
            const s = overlay.state.selected;
            if (!s) return;
            overlay._remove(s);
            overlay.state.selected = null;
            overlay._commit();
        }
    }

    // a fresh grab asks for the full-screen default: once we know our size, pre-select
    // the whole screen and commit → annotating (toolbar up instantly). Region lives in
    // overlay coords (export grabs `shot` at this size), so full = the overlay box.
    function _applyFullDefault() {
        if (!overlay.primary) return;
        if (!overlay.state.pendingFull) return;
        if (overlay.width < 2 || overlay.height < 2 || frozen.status !== Image.Ready) return;
        overlay.state.pendingFull = false;
        overlay.state.commitRegion(Qt.rect(0, 0, overlay.width, overlay.height));
    }

    // topmost annotation whose bounding box covers (px,py) — annLayer shares the
    // overlay's origin, so its children's x/y are directly comparable. Used to let a
    // press fall through to an annotation instead of starting a region draw.
    function _annAt(px, py) {
        for (let i = overlay._anns.length - 1; i >= 0; i--) {
            const k = overlay._anns[i];
            if (k && k.visible
                && px >= k.x && px <= k.x + k.width
                && py >= k.y && py <= k.y + k.height)
                return k;
        }
        return null;
    }
    // true when (px,py) sits in the grip band hugging the crop outline (within `m` of
    // an edge) — those presses go to the region ResizeHandles, not a fresh draw.
    function _nearCropBorder(px, py) {
        if (!overlay.showRegion) return false;
        const r = overlay.r, m = 16;
        const inOuter = px >= r.x - m && px <= r.x + r.width + m
                     && py >= r.y - m && py <= r.y + r.height + m;
        const inInner = px >= r.x + m && px <= r.x + r.width - m
                     && py >= r.y + m && py <= r.y + r.height - m;
        return inOuter && !inInner;
    }

    // Snapshot geometry before the asynchronous render. The bridge crops in the
    // actual output pixel space, including screens with fractional scale.
    function _export(savePath, toBoard) {
        if (!primary || !showRegion || state.mode !== "annotating" || state.busy || frozen.status !== Image.Ready) return;
        forceActiveFocus();
        state.problem = "";
        state.selected = null;
        state.busy = true;
        exporting = true;
        const data = {op:"crop", source: fullPath, file:savePath, board:toBoard,
            pixels:[frozen.sourceSize.width, frozen.sourceSize.height],
            area:[r.x / width, r.y / height, r.width / width, r.height / height]};
        Qt.callLater(() => {
            const started = shot.grabToImage(result => {
                if (!result || !result.saveToFile(fullPath)) { failed("Could not render the screenshot"); return; }
                exportJob.run(data);
            }, Qt.size(frozen.sourceSize.width, frozen.sourceSize.height));
            if (!started) failed("Could not start the screenshot render");
        });
    }
    function failed(message) { state.problem = message; state.busy = false; exporting = false; }
    MouseArea { anchors.fill: parent; visible: overlay.exporting }
    StudioJob {
        id: exportJob
        onFinished: response => {
            if (!response.ok) { overlay.failed(response.error); return; }
            overlay.exporting = false;
            overlay.state.busy = false;
            if (response.board) {
                const monitor = overlay.Screen.name;
                overlay.state.reset();
                overlay.state.boardReady(response.path, monitor, response.width, response.height);
            } else {
                if (response.saved) overlay.state.saved(response.path);
                else overlay.state.copied();
                overlay.state.shotReady(response.path, response.copied);
            }
        }
    }
}
