// OrbitTools.qml — the approved three-column Tools grid over the existing panes.
pragma ComponentBehavior: Bound
import QtQuick
import QtQuick.Layouts

Item {
    id: root
    required property var theme
    property bool financeEnabled: true
    property bool habitsEnabled: true
    property bool updatesEnabled: true
    signal picked(string key)
    signal closeRequested()
    implicitHeight: content.implicitHeight

    readonly property var tools: [
        ["launcher", "Launcher", "search"], ["emoji", "Emoji picker", "smile"], ["clipboard", "Clipboard", "clip"],
        ["settings", "Settings", "adjust"], ["voice", "Voice memo", "mic"], ["capture", "Capture", "capture"],
        ["whiteboard", "Whiteboard", "board"],
        ["calendar", "Calendar", "agenda"], ["finance", "Finance", "wallet"], ["habits", "Habits", "plant"],
        ["disk", "Disk manager", "disk"], ["updates", "Updates", "refresh"], ["games", "Minigames", "game"]
    ].filter(tool => (tool[0] !== "finance" || financeEnabled)
        && (tool[0] !== "habits" || habitsEnabled) && (tool[0] !== "updates" || updatesEnabled))

    ColumnLayout {
        id: content
        width: parent.width
        spacing: root.theme.orbitGapWide
        OrbitHeader {
            Layout.fillWidth: true
            title: "Tools"
            theme: root.theme
            onClose: root.closeRequested()
        }
        SearchField {
            id: filter
            Layout.fillWidth: true
            theme: root.theme
            placeholder: "Search tools"
        }
        GridLayout {
            Layout.fillWidth: true
            columns: 3
            rowSpacing: root.theme.orbitGap
            columnSpacing: root.theme.orbitGap
            Repeater {
                model: root.tools.filter(tool => tool[1].toLowerCase().includes(filter.text.toLowerCase().trim()))
                delegate: Rectangle {
                    id: tool
                    required property int index
                    required property var modelData
                    property bool kbFocused: false
                    readonly property bool kbFocusable: visible
                    function keyClick() { root.picked(modelData[0]); }
                    Layout.fillWidth: true
                    Layout.preferredWidth: 1
                    implicitHeight: root.theme.orbitToolHeight
                    radius: root.theme.orbitCard
                    readonly property bool primary: ["launcher", "emoji", "clipboard"].includes(modelData[0])
                    color: hover.hovered || kbFocused ? root.theme.bgHover : primary ? root.theme.accentDim : root.theme.row
                    Accessible.role: Accessible.Button
                    Accessible.name: modelData[1]
                    Accessible.onPressAction: tool.keyClick()
                    Column {
                        anchors.centerIn: parent
                        spacing: root.theme.orbitGap
                        OrbitIcon {
                            name: tool.modelData[2]
                            theme: root.theme
                            size: root.theme.orbitToolIcon
                            color: tool.primary ? root.theme.accent : root.theme.text
                            anchors.horizontalCenter: parent.horizontalCenter
                        }
                        Text {
                            text: tool.modelData[1]
                            color: tool.primary ? root.theme.accent : root.theme.text
                            font.family: root.theme.orbitSans
                            font.pixelSize: root.theme.orbitText
                            anchors.horizontalCenter: parent.horizontalCenter
                        }
                    }
                    HoverHandler { id: hover; cursorShape: Qt.PointingHandCursor }
                    TapHandler { onTapped: tool.keyClick() }
                    Behavior on color { ColorAnimation { duration: root.theme.orbitHover } }
                }
            }
        }
        Text {
            visible: !root.tools.some(tool => tool[1].toLowerCase().includes(filter.text.toLowerCase().trim()))
            text: "No matching tools"
            color: root.theme.textDim
            font.family: root.theme.orbitSans
            font.pixelSize: root.theme.orbitText
            Layout.alignment: Qt.AlignHCenter
        }
    }
}
