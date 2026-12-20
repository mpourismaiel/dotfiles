// BoardDocument.qml — one journal of editable pages, with a separate undo stack per page.
// Pictures are immutable PNGs. Undo retains references, never copies of the image data.
pragma ComponentBehavior: Bound
import QtQuick
import Quickshell
import Quickshell.Io

QtObject {
    id: doc
    property var pages: []
    property int index: 0
    property bool trace: false
    property var geometry: ({})
    property bool ready: false
    property string status: "Loading…"
    readonly property var page: pages[index] || null
    readonly property var marks: page?.marks || []
    readonly property var photo: page?.photo || null
    property var undoLists: ({})
    property var redoLists: ({})
    property int revision: 0
    property string lastWrite: ""
    readonly property bool canUndo: { const _ = revision; return !!undoLists[index]?.length; }
    readonly property bool canRedo: { const _ = revision; return !!redoLists[index]?.length; }

    property FileView journal: FileView {
        path: Quickshell.stateDir + "/whiteboard.json"
        printErrors: false
        atomicWrites: true
        onLoaded: {
            if (doc.ready) return;
            try {
                const data = JSON.parse(text());
                if (data.version !== 1 || !Array.isArray(data.pages) || !data.pages.length)
                    throw Error("Invalid board");
                doc.lastWrite = text();
                doc.pages = data.pages;
                doc.index = Math.max(0, Math.min(data.index, doc.pages.length - 1));
                doc.trace = !!data.trace;
                doc.geometry = data.geometry || {};
                doc.ready = true;
                doc.status = "Saved";
            } catch (_) { doc.status = "Cannot read whiteboard.json"; }
        }
        onLoadFailed: error => {
            if (error === FileViewError.FileNotFound && !doc.ready) {
                doc.ready = true;
                Qt.callLater(() => { if (!doc.pages.length) doc.add(); });
            } else if (!doc.ready) doc.status = "Cannot load whiteboard";
        }
        onSaved: doc.status = "Saved"
        onSaveFailed: { doc.lastWrite = ""; doc.status = "Not saved • check storage"; }
    }
    function save() {
        if (!ready || !pages.length) return;
        const data = JSON.stringify({version:1, pages, index, trace, geometry});
        if (data === lastWrite) return;
        lastWrite = data;
        status = "Saving…";
        journal.setText(data);
    }
    function replace(data) {
        if (!page) return;
        const list = pages.slice();
        list[index] = Object.assign({}, page, data);
        pages = list;
        save();
    }
    function add(path, w, h) {
        if (!ready) return;
        const item = {title:(path ? "Capture " : "Page ") + (pages.length + 1), marks:[],
            x:0, y:0, zoom:1, photo:path ? {path, rect:[0,0,w,h]} : null, showPhoto:true};
        pages = pages.concat([item]);
        index = pages.length - 1;
        save();
    }
    function select(i) {
        if (i < 0 || i >= pages.length) return;
        index = i;
        save();
    }
    function snapshot() { return {marks, photo, showPhoto:page.showPhoto}; }
    function record(data) {
        if (!page) return;
        const stack = undoLists[index] || [];
        stack.push(snapshot());
        if (stack.length > 64) stack.shift();
        undoLists[index] = stack;
        redoLists[index] = [];
        revision++;
        replace(data);
    }
    function undo(redo) {
        const src = redo ? redoLists : undoLists;
        const dest = redo ? undoLists : redoLists;
        if (!src[index]?.length) return;
        if (!dest[index]) dest[index] = [];
        dest[index].push(snapshot());
        replace(src[index].pop());
        revision++;
    }
    function clear() {
        // Keep the original capture so a fresh explanation can start on the same page.
        if (marks.length) record({marks:[]});
    }
    function bounds(inkOnly) {
        let left = Infinity, top = Infinity, right = -Infinity, bottom = -Infinity;
        function include(x,y,r) {
            left = Math.min(left,x-r); top = Math.min(top,y-r);
            right = Math.max(right,x+r); bottom = Math.max(bottom,y+r);
        }
        if (!inkOnly && photo && page.showPhoto) {
            const r = photo.rect;
            include(r[0],r[1],0); include(r[0]+r[2],r[1]+r[3],0);
        }
        for (const m of marks) for (const p of m.points) include(p[0],p[1],m.size/2);
        return isFinite(left) ? [left,top,right-left,bottom-top] : null;
    }
}
