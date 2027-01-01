// OrbitButton.qml — one rounded action used throughout the Orbit panels.
import QtQuick

Rectangle {
    id: root
    required property var theme
    property string label: ""
    property string icon: ""
    property string accessibleName: label
    property bool checked: false
    property bool tab: false
    property bool prominent: false
    property bool quiet: false
    property bool kbFocused: false
    readonly property bool kbFocusable: visible && enabled
    readonly property alias pressed: tap.pressed
    signal triggered()
    function keyClick() { triggered(); }

    implicitHeight: theme.orbitControl
    implicitWidth: label.length ? line.implicitWidth + theme.orbitButtonPad * 2 : height
    width: implicitWidth
    height: implicitHeight
    radius: height / 2
    color: prominent ? theme.accent : tab && checked ? theme.orbitPaper : (hover.hovered || kbFocused) ? theme.bgHover
        : checked ? theme.accentDim : quiet ? "transparent" : theme.row
    border.width: kbFocused ? 1 : 0
    border.color: theme.accent
    readonly property color ink: prominent || (tab && checked) ? theme.orbitLightInk : checked ? theme.accent : theme.text

    Accessible.role: Accessible.Button
    Accessible.name: accessibleName
    Accessible.onPressAction: root.triggered()

    Row {
        id: line
        anchors.centerIn: parent
        spacing: root.theme.orbitGap
        OrbitIcon {
            visible: root.icon.length > 0
            name: root.icon
            theme: root.theme
            color: root.ink
            anchors.verticalCenter: parent.verticalCenter
        }
        Text {
            visible: root.label.length > 0
            text: root.label
            color: root.ink
            font.family: root.theme.orbitSans
            font.pixelSize: root.theme.orbitText
            font.weight: Font.Medium
            anchors.verticalCenter: parent.verticalCenter
        }
    }
    HoverHandler { id: hover; cursorShape: Qt.PointingHandCursor }
    TapHandler { id: tap; onTapped: root.triggered() }
    Behavior on color { ColorAnimation { duration: root.theme.orbitHover } }
}
