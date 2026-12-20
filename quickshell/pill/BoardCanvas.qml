// BoardCanvas.qml — infinite pan/zoom viewport, ink, marker, stroke eraser and temporary laser.
pragma ComponentBehavior: Bound
import QtQuick

BoardArt {
    id: pad
    required property var book
    page: book.page
    dots: !book.trace
    photoAlpha: book.trace ? theme.tracePhotoOpacity : 1
    property string tool: "pen"
    property int stroke: theme.inkDefaultWidth
    property color inkColor: theme.inkPalette[0]
    property bool space: false
    property bool panning: false
    readonly property bool hand: space || tool === "hand"
    signal interacted()
    function view() { return [originX, originY, width/zoom, height/zoom]; }
    function point(px,py) { return [originX+px/zoom,originY+py/zoom]; }
    function remember() { book.replace({x:originX,y:originY,zoom}); }
    function restore() {
        wheelSave.stop(); laser.stop(); draft = null;
        originX = page?.x || 0; originY = page?.y || 0; zoom = page?.zoom || 1;
        invalidate();
    }
    function zoomTo(level,px=width/2,py=height/2) {
        const target = point(px,py);
        zoom = Math.min(16,Math.max(0.02,level));
        originX = target[0]-px/zoom; originY = target[1]-py/zoom;
        wheelSave.restart();
    }
    function fit() {
        wheelSave.stop();
        const bounds = book.bounds(false);
        const inset = theme.orbitPad * 2;
        if (!bounds) { originX=0; originY=0; zoom=1; }
        else {
            zoom = Math.max(0.02,Math.min(4,(width-inset)/bounds[2],(height-inset)/bounds[3]));
            originX = bounds[0] + (bounds[2] - width/zoom) / 2;
            originY = bounds[1] + (bounds[3] - height/zoom) / 2;
        }
        remember();
    }
    function erase(x,y) {
        const [px,py] = point(x,y);
        // A fast stroke may have few points. Measure to segments, including their caps.
        for (let i=book.marks.length-1; i>=0; --i) {
            const stroke = book.marks[i], pts = stroke.points;
            for (let k=0; k<pts.length; ++k) {
                const a=pts[Math.max(0,k-1)], b=pts[k], dx=b[0]-a[0], dy=b[1]-a[1];
                const t = Math.max(0,Math.min(1,((px-a[0])*dx+(py-a[1])*dy)/(dx*dx+dy*dy || 1)));
                if (Math.hypot(px-a[0]-t*dx,py-a[1]-t*dy) <= stroke.size/2+theme.orbitGap/zoom) {
                    book.record({marks:book.marks.filter((_,j)=>j!==i)});
                    return;
                }
            }
        }
    }
    Timer { id: wheelSave; interval: pad.theme.orbitFast; onTriggered: pad.remember() }
    NumberAnimation {
        id: laser
        target: pad; property: "laserAlpha"
        from: 1; to: 0; duration: pad.theme.orbitMotion * 2
        onFinished: pad.draft = null
    }
    MouseArea {
        id: pointer
        anchors.fill: parent
        enabled: !!pad.page
        acceptedButtons: Qt.LeftButton | Qt.MiddleButton
        cursorShape: pad.panning ? Qt.ClosedHandCursor : pad.hand ? Qt.OpenHandCursor : Qt.CrossCursor
        property point start
        property real oldX
        property real oldY
        onWheel: e => pad.zoomTo(pad.zoom * Math.pow(1.2,e.angleDelta.y/120),e.x,e.y)
        onPressed: e => {
            pad.interacted();
            laser.stop(); pad.laserAlpha=1; pad.draft=null;
            pad.panning = pad.hand || e.button === Qt.MiddleButton;
            if (pad.panning) { start=Qt.point(e.x,e.y); oldX=pad.originX; oldY=pad.originY; return; }
            if (pad.tool === "erase") { pad.erase(e.x,e.y); return; }
            const marker=pad.tool === "mark";
            pad.draft = {points:[pad.point(e.x,e.y)],color:pad.tool === "laser" ? pad.theme.inkPalette[7] : String(pad.inkColor),
                size:(marker ? 5 : 1)*pad.stroke/pad.zoom,alpha:marker ? pad.theme.inkHighlightOpacity : 1};
        }
        onPositionChanged: e => {
            if (pad.panning) {
                pad.originX=oldX-(e.x-start.x)/pad.zoom;
                pad.originY=oldY-(e.y-start.y)/pad.zoom;
            } else if (pad.tool === "erase") pad.erase(e.x,e.y);
            else if (pad.draft) { pad.draft.points.push(pad.point(e.x,e.y)); pad.invalidate(); }
        }
        onReleased: {
            if (pad.panning) { pad.panning=false; pad.remember(); return; }
            if (!pad.draft) return;
            if (pad.tool === "laser") { laser.restart(); return; }
            pad.book.record({marks:pad.book.marks.concat([pad.draft])});
            pad.draft=null;
        }
        onCanceled: { pad.draft=null; pad.panning=false; }
    }
}
