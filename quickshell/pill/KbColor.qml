pragma ComponentBehavior: Bound
// KbColor.qml — Settings → Keyboard colour control: a swatch + hex field, a row
// of quick swatches, and (when `expanded`) the HSV ColorPicker inline. Emits
// picked("#rrggbb") as the user drags / types / taps a swatch.
import QtQuick

Column {
    id: root
    required property var theme
    property string value: "#ffffff"
    property bool expanded: false
    signal picked(string hex)
    spacing: 8

    readonly property var quick: ["#ffffff", "#ff2a2a", "#ff8a00", "#ffd400", "#3cff5a",
        "#00e5ff", "#2f6bff", "#9b3dff", "#ff3dc8", "#000000"]

    function _hex(c) {
        function h(v) { var s = Math.round(v * 255).toString(16); return s.length < 2 ? "0" + s : s; }
        return "#" + h(c.r) + h(c.g) + h(c.b);
    }
    onExpandedChanged: if (expanded) picker.seedFrom(root.value)

    Row {
        spacing: 8
        Rectangle {
            width: 28; height: 28
            radius: root.theme.radiusBtn
            color: root.value
            border.width: 1
            border.color: root.expanded ? root.theme.accent : root.theme.borderStrong
            MouseArea {
                anchors.fill: parent
                cursorShape: Qt.PointingHandCursor
                onClicked: root.expanded = !root.expanded
            }
        }
        KbField {
            width: 92
            theme: root.theme
            value: root.value
            bad: !/^#?[0-9a-fA-F]{6}$/.test(input.text)
            onCommitted: (t) => {
                if (/^#?[0-9a-fA-F]{6}$/.test(t)) {
                    var v = (t[0] === "#" ? t : "#" + t).toLowerCase();
                    root.picked(v);
                    picker.seedFrom(v);
                }
            }
        }
        Repeater {
            model: root.quick
            delegate: Rectangle {
                required property string modelData
                anchors.verticalCenter: parent.verticalCenter
                width: 18; height: 18; radius: 9
                color: modelData
                border.width: root.value.toLowerCase() === modelData ? 2 : 1
                border.color: root.value.toLowerCase() === modelData ? root.theme.accent : root.theme.borderStrong
                MouseArea {
                    anchors.fill: parent
                    cursorShape: Qt.PointingHandCursor
                    onClicked: { root.picked(parent.modelData); picker.seedFrom(parent.modelData); }
                }
            }
        }
    }
    ColorPicker {
        id: picker
        visible: root.expanded
        width: 260
        theme: root.theme
        showAlpha: false
        onPicked: (c) => root.picked(root._hex(c))
    }
}
