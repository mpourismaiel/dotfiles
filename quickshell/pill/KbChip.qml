pragma ComponentBehavior: Bound
// KbChip.qml — a small selectable chip for Settings → Keyboard (effects, levels,
// modes, tabs). `on` fills it with the accent tint; `swatch` adds a colour dot.
import QtQuick

Rectangle {
    id: root
    required property var theme
    property string text: ""
    property string icon: ""
    property bool on: false
    property bool enabled_: true
    property color swatch: "transparent"
    property bool mono: false
    signal clicked()

    implicitWidth: row.implicitWidth + 18
    implicitHeight: 26
    radius: theme.radiusBtn
    opacity: enabled_ ? 1 : 0.4
    color: on ? theme.accentSoft : (ma.containsMouse && enabled_ ? theme.rowHi : "transparent")
    border.width: 1
    border.color: on ? theme.accent : theme.border
    Behavior on color { ColorAnimation { duration: root.theme.animFast } }

    Row {
        id: row
        anchors.centerIn: parent
        spacing: 6
        Rectangle {
            visible: root.swatch.a > 0
            anchors.verticalCenter: parent.verticalCenter
            width: 10; height: 10; radius: 5
            color: root.swatch
            border.width: 1
            border.color: root.theme.borderStrong
        }
        MSym {
            visible: root.icon !== ""
            anchors.verticalCenter: parent.verticalCenter
            icon: root.icon
            size: 14
            color: root.on ? root.theme.accent : root.theme.textDim
        }
        Text {
            visible: root.text !== ""
            anchors.verticalCenter: parent.verticalCenter
            text: root.text
            color: root.on ? root.theme.accent : root.theme.text
            font.family: root.mono ? root.theme.mono : root.theme.family
            font.pixelSize: root.theme.fsSmall
        }
    }
    MouseArea {
        id: ma
        anchors.fill: parent
        hoverEnabled: true
        enabled: root.enabled_
        cursorShape: Qt.PointingHandCursor
        onClicked: root.clicked()
    }
}
