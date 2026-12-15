pragma ComponentBehavior: Bound
// KbBoard.qml — the AULA F75 Max drawn from aulalayout.js (the driver's own key
// rects), scaled to the given width. Used by Settings → Keyboard's Key colours
// (paint by click/drag) and Remap (pick a key) tabs.
//   fills    { keyName: "#rrggbb" } — cap colour (key colours tab)
//   marks    { keyName: "label" }   — a remapped key's new action, drawn on the cap
//   selected { keyName: true }
// keyHit(name, first) fires on press (first=true) and for every new key the
// pointer drags over while held (first=false), so a tab can paint strokes.
import QtQuick
import "aulalayout.js" as L

Item {
    id: root
    required property var theme
    property var fills: ({})
    property var marks: ({})
    property var selected: ({})
    property bool paint: false                 // drag across keys emits keyHit for each
    signal keyHit(string name, bool first)

    readonly property real k: width / L.WIDTH
    implicitHeight: Math.round(L.HEIGHT * k) + 14
    property string hover: ""

    // the case behind the caps
    Rectangle {
        anchors.fill: parent
        radius: root.theme.radiusCard
        color: root.theme.desk
        border.width: 1
        border.color: root.theme.border
    }

    Item {
        id: caps
        x: 7; y: 7
        width: root.width - 14
        height: root.height - 14
        readonly property real k: width / L.WIDTH
        Repeater {
            model: L.KEYS
            delegate: Rectangle {
                id: cap
                required property var modelData
                readonly property string fill: root.fills[modelData.n] || ""
                readonly property string mark: root.marks[modelData.n] || ""
                readonly property bool sel: !!root.selected[modelData.n]
                x: modelData.x * caps.k
                y: modelData.y * caps.k
                width: modelData.w * caps.k
                height: modelData.h * caps.k
                radius: 4
                color: fill !== "" ? fill : (root.hover === modelData.n ? root.theme.rowHi : root.theme.card)
                border.width: sel ? 2 : 1
                border.color: sel ? root.theme.accent : (mark !== "" ? root.theme.accentDim : root.theme.border)
                // a lit cap keeps its label readable: dark ink on light fills
                readonly property color _c: fill !== "" ? Qt.color(fill) : "black"
                readonly property bool light: fill !== "" && (0.299 * _c.r + 0.587 * _c.g + 0.114 * _c.b) > 0.55
                Text {
                    anchors.left: parent.left
                    anchors.top: parent.top
                    anchors.leftMargin: 4
                    anchors.topMargin: 2
                    anchors.right: parent.right
                    elide: Text.ElideRight
                    text: cap.modelData.l
                    color: cap.light ? "#1a1a1a" : (cap.mark !== "" ? root.theme.textDim : root.theme.text)
                    font.family: root.theme.mono
                    font.pixelSize: Math.max(7, Math.round(10 * caps.k / 0.98))
                }
                Text {
                    visible: cap.mark !== ""
                    anchors.left: parent.left
                    anchors.right: parent.right
                    anchors.bottom: parent.bottom
                    anchors.margins: 2
                    horizontalAlignment: Text.AlignHCenter
                    elide: Text.ElideRight
                    text: cap.mark
                    color: root.theme.accent
                    font.family: root.theme.mono
                    font.pixelSize: Math.max(7, Math.round(9 * caps.k / 0.98))
                    font.weight: Font.DemiBold
                }
            }
        }
        function keyAt(px, py) {
            var lx = px / caps.k, ly = py / caps.k;
            for (var i = 0; i < L.KEYS.length; i++) {
                var c = L.KEYS[i];
                if (lx >= c.x && lx < c.x + c.w && ly >= c.y && ly < c.y + c.h) return c.n;
            }
            return "";
        }
        MouseArea {
            anchors.fill: parent
            hoverEnabled: true
            cursorShape: root.hover !== "" ? Qt.PointingHandCursor : Qt.ArrowCursor
            property string last: ""
            onPressed: (m) => {
                last = caps.keyAt(m.x, m.y);
                if (last !== "") root.keyHit(last, true);
            }
            onPositionChanged: (m) => {
                var n = caps.keyAt(m.x, m.y);
                root.hover = n;
                if (pressed && root.paint && n !== "" && n !== last) {
                    last = n;
                    root.keyHit(n, false);
                }
            }
            onExited: root.hover = ""
            onReleased: last = ""
        }
    }
}
