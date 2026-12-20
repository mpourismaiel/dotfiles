// OrbitHeader.qml — the sheet title, optional back and actions, and close affordance.
import QtQuick
import QtQuick.Layouts

RowLayout {
    id: root
    required property var theme
    required property string title
    property bool canGoBack: false
    default property alias actions: actionRow.data
    signal back()
    signal close()
    spacing: theme.orbitGapWide
    OrbitButton {
        theme: root.theme
        visible: root.canGoBack
        icon: "left"
        accessibleName: "Back"
        onTriggered: root.back()
    }
    Text {
        Layout.fillWidth: true
        text: root.title
        elide: Text.ElideRight
        color: root.theme.text
        font.family: root.theme.orbitSerif
        font.pixelSize: root.theme.orbitHeading
    }
    Row {
        id: actionRow
        spacing: root.theme.orbitGap
    }
    OrbitButton {
        theme: root.theme
        icon: "close"
        accessibleName: "Close panel"
        onTriggered: root.close()
    }
}
