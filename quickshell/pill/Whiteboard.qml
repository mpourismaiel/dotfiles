// Whiteboard.qml — persistent board and frame inside init.qml's masked layer surface.
// Hiding the surface never destroys the document. Trace hides the frame before a live grab.
pragma ComponentBehavior: Bound
import QtQuick
import Quickshell

Item {
    id: win
    required property var theme
    required property var windowHost
    readonly property alias frame: sheet
    property bool opened: false
    property bool shutter: false
    property var incoming: null
    property bool placed: false
    property bool maximized: false
    property real frameX: 0
    property real frameY: 0
    property real frameW: theme.boardWidth
    property real frameH: theme.boardHeight

    BoardDocument { id: book }
    function present(name, path, w, h) {
        const target = Quickshell.screens.find(s => s.name === name) || Quickshell.screens[0];
        if (target && target !== windowHost.screen) windowHost.screen = target;
        if (path) incoming = {path,w,h};
        opened = true;
        place.restart();
    }
    function dismiss() {
        if (shutter) return;
        sheet.closePreview();
        remember();
        opened = false;
    }
    function remember() {
        if (!placed) return;
        book.geometry = {left:frameX,top:frameY,w:frameW,h:frameH};
        sheet.saveViewport();
    }
    function resizeFrame(x,y,w,h) {
        frameX = x; frameY = y;
        frameW = Math.max(theme.boardMinWidth,Math.min(width-x,w));
        frameH = Math.max(theme.boardMinHeight,Math.min(height-y,h));
    }
    Timer {
        id: place
        interval: win.theme.orbitFocusDelay
        onTriggered: {
            if (!win.opened) return;
            if (!win.windowHost.visible || win.width < 2 || win.height < 2 || (!book.ready && book.status === "Loading…")) {
                restart(); return;
            }
            if (!win.placed) {
                const g = book.geometry;
                win.frameW = g.w || win.theme.boardWidth;
                win.frameH = g.h || win.theme.boardHeight;
                win.frameX = g.left ?? (win.width-win.frameW)/2;
                win.frameY = g.top ?? (win.height-win.frameH)/2;
                win.placed = true;
            }
            if (win.incoming && book.ready) {
                const img = win.incoming;
                win.incoming = null;
                sheet.importImage(img.path,img.w,img.h);
            } else sheet.restore();
            sheet.forceActiveFocus();
        }
    }
    BoardView {
        id: sheet
        theme: win.theme
        book: book
        host: win
        visible: !win.shutter && win.placed
        width: Math.min(win.width, win.maximized ? win.width : win.frameW)
        height: Math.min(win.height, win.maximized ? win.height : win.frameH)
        x: Math.max(0,Math.min(win.frameX,win.width-width))
        y: Math.max(0,Math.min(win.frameY,win.height-height))
        onGrabRequested: { win.shutter = true; exposure.restart(); }
    }
    Timer {
        id: exposure
        interval: win.theme.boardGrabDelay
        onTriggered: sheet.takePhoto()
    }
}
