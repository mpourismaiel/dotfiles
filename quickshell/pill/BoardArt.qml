// BoardArt.qml — the same world-space picture and strokes for a board and its page thumbnails.
pragma ComponentBehavior: Bound
import QtQuick

Item {
    id: root
    required property var theme
    required property var page
    property real zoom: page?.zoom || 1
    property real originX: page?.x || 0
    property real originY: page?.y || 0
    property bool dots: false
    property real photoAlpha: 1
    property var draft: null
    property real laserAlpha: 1
    clip: true

    function invalidate() { if (ink.available) ink.requestPaint(); }
    onPageChanged: invalidate()
    onZoomChanged: invalidate()
    onOriginXChanged: invalidate()
    onOriginYChanged: invalidate()
    onDraftChanged: invalidate()
    onLaserAlphaChanged: invalidate()
    onDotsChanged: invalidate()
    onVisibleChanged: invalidate()
    Image {
        id: background
        readonly property var photo: root.page?.photo
        opacity: root.photoAlpha
        visible: !!photo && root.page.showPhoto
        source: visible ? "file://" + photo.path : ""
        x: ((photo?.rect[0] || 0) - root.originX) * root.zoom
        y: ((photo?.rect[1] || 0) - root.originY) * root.zoom
        width: (photo?.rect[2] || 0) * root.zoom
        height: (photo?.rect[3] || 0) * root.zoom
        sourceSize.width: root.width < root.theme.boardRail ? root.theme.boardRail : -1
        fillMode: Image.Stretch
    }
    Canvas {
        id: ink
        anchors.fill: parent
        onAvailableChanged: if (available) requestPaint()
        onPaint: {
            const c = getContext("2d");
            c.reset();
            c.clearRect(0,0,width,height);
            if (!root.page) return;
            if (root.dots && !background.visible) {
                const pitch = Math.max(root.theme.boardDotPitch / 2, Math.min(root.theme.boardDotPitch*2, root.zoom*root.theme.boardDotPitch));
                c.fillStyle = root.theme.boardDot;
                for (let y = (-root.originY * root.zoom) % pitch; y < height; y += pitch)
                    for (let x = (-root.originX * root.zoom) % pitch; x < width; x += pitch)
                        c.fillRect(x,y,1.5,1.5);
            }
            c.scale(root.zoom, root.zoom);
            c.translate(-root.originX,-root.originY);
            c.lineCap = "round"; c.lineJoin = "round";
            const draw = (m,fade) => {
                const pts = m.points;
                if (!pts.length) return;
                c.globalAlpha = m.alpha * fade;
                c.strokeStyle = m.color;
                c.lineWidth = m.size;
                c.beginPath();
                c.moveTo(pts[0][0], pts[0][1]);
                if (pts.length === 1) c.lineTo(pts[0][0] + 0.01, pts[0][1]);
                for (let i=1; i<pts.length; ++i) c.lineTo(pts[i][0],pts[i][1]);
                c.stroke();
            };
            for (const stroke of root.page.marks) draw(stroke,1);
            if (root.draft) draw(root.draft,root.laserAlpha);
        }
    }
}
