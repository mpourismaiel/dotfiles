pragma ComponentBehavior: Bound
// KbHeading.qml — a section label (uppercase mono) with an optional dim note,
// used across the Settings → Keyboard tabs.
import QtQuick

Column {
    id: root
    required property var theme
    property string text: ""
    property string note: ""
    width: parent ? parent.width : 300
    spacing: 3
    Text {
        text: root.text.toUpperCase()
        color: root.theme.textDim
        font.family: root.theme.mono
        font.pixelSize: 10
        font.letterSpacing: 1.2
        font.weight: Font.Medium
    }
    Text {
        visible: root.note !== ""
        width: root.width
        wrapMode: Text.WordWrap
        text: root.note
        color: root.theme.faint
        font.family: root.theme.family
        font.pixelSize: root.theme.fsSmall - 1
    }
}
