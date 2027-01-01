pragma ComponentBehavior: Bound
// HabitHints.qml — "Found in your usage", above the jungle in HabitMenu. One row for each
// habit that usagebridge.py found: what it is, why, Track and ✕. Track only asks; HabitMenu
// then opens the Add habit form with the name filled in. ✕ dismisses a habit for good.
import QtQuick

Rectangle {
    id: root
    required property var theme
    property var hints: []                 // [{id, name, why}]
    signal tracked(var hint)
    signal dismissed(string id)

    visible: hints.length > 0
    height: visible ? Math.min(hints.length, 3) * 40 + title.height + 26 : 0
    radius: theme.radiusCard
    color: theme.row
    border.width: 1
    border.color: theme.border

    Text {
        id: title
        x: 12
        y: 8
        text: "Found in your usage · " + root.hints.length
        color: root.theme.faint
        font.family: root.theme.mono
        font.pixelSize: root.theme.fsSmall
        font.capitalization: Font.AllUppercase
        font.letterSpacing: root.theme.labelSpacing
    }
    // Three rows fit. More of them scroll.
    ListView {
        id: list
        anchors.fill: parent
        anchors.margins: 12
        anchors.topMargin: title.height + 14
        anchors.bottomMargin: 8
        clip: true
        boundsBehavior: Flickable.StopAtBounds
        model: root.hints
        delegate: Item {
            id: row
            required property var modelData
            width: list.width
            height: 40
            Column {
                anchors.left: parent.left
                anchors.right: buttons.left
                anchors.rightMargin: 12
                anchors.verticalCenter: parent.verticalCenter
                Text {
                    width: parent.width
                    text: row.modelData.name
                    textFormat: Text.PlainText
                    elide: Text.ElideRight
                    color: root.theme.text
                    font.family: root.theme.family
                    font.pixelSize: root.theme.fsNormal
                }
                Text {
                    width: parent.width
                    text: row.modelData.why
                    textFormat: Text.PlainText
                    elide: Text.ElideRight
                    color: root.theme.textDim
                    font.family: root.theme.family
                    font.pixelSize: root.theme.fsSmall
                }
            }
            Row {
                id: buttons
                anchors.right: parent.right
                anchors.verticalCenter: parent.verticalCenter
                spacing: 6
                OrbitButton { theme: root.theme; label: "Track"; accessibleName: "Track " + row.modelData.name; onTriggered: root.tracked(row.modelData) }
                OrbitButton { theme: root.theme; icon: "close"; quiet: true; accessibleName: "Dismiss " + row.modelData.name; onTriggered: root.dismissed(row.modelData.id) }
            }
        }
    }
}
