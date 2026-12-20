// AgendaTask.qml — a shared Org task or timestamp in Calendar, Clock and Agenda.
pragma ComponentBehavior: Bound
import QtQuick
import QtQuick.Layouts

Rectangle {
    id: root
    required property var theme
    required property var entry
    property bool selected: false
    signal open()
    signal toggle()
    readonly property bool canOpen: !!entry.file
    readonly property bool deadline: entry.delta !== undefined
    readonly property bool checkable: deadline || !!entry.todo
    readonly property bool late: deadline && entry.delta < 0
    readonly property string title: (entry.text || "").replace(/\s{2,}/g, " ").trim()
    readonly property string annotation: {
        if (late) return Math.abs(entry.delta) + "d late";
        if (deadline && entry.delta === 0) return "Today";
        if (deadline && entry.delta === 1) return "Tomorrow";
        if (deadline && entry.date) {
            const parts = entry.date.split("-");
            return Qt.formatDate(new Date(+parts[0], +parts[1] - 1, +parts[2]), "MMM d");
        }
        const kind = (entry.type || "").toLowerCase();
        if (kind.includes("deadline")) return "Deadline";
        if (kind.includes("scheduled")) return "Scheduled";
        return "";
    }
    property bool done: !!entry.done
    implicitHeight: Math.max(theme.orbitRowHeight, line.implicitHeight + theme.orbitGap * 2)
    radius: theme.orbitTile
    color: selected || hover.hovered ? theme.rowHi : theme.row
    Behavior on color { ColorAnimation { duration: root.theme.orbitHover } }
    HoverHandler { id: hover }
    RowLayout {
        id: line
        anchors.left: parent.left
        anchors.right: parent.right
        anchors.leftMargin: root.theme.orbitGap
        anchors.rightMargin: root.theme.orbitButtonPad
        anchors.verticalCenter: parent.verticalCenter
        spacing: root.theme.orbitGap
        Item {
            id: tick
            implicitWidth: root.theme.orbitControl - root.theme.orbitInset
            implicitHeight: implicitWidth
            Rectangle {
                anchors.centerIn: parent
                width: root.checkable ? root.theme.orbitIcon : root.theme.orbitGap
                height: width
                radius: height / 2
                color: !root.checkable ? root.theme.event : root.done ? root.theme.accent : "transparent"
                border.width: root.checkable && !root.done ? 1 : 0
                border.color: tickHover.hovered || root.late ? root.theme.accent : root.theme.faint
                OrbitIcon {
                    anchors.centerIn: parent
                    visible: root.checkable && root.done
                    theme: root.theme
                    name: "check"
                    width: root.theme.orbitText
                    height: width
                    color: root.theme.orbitLightInk
                }
            }
            enabled: root.canOpen && root.checkable
            Accessible.role: Accessible.CheckBox
            Accessible.name: root.title
            Accessible.checked: root.done
            Accessible.onPressAction: flip()
            function flip() {
                if (!enabled) return;
                root.done = !root.done;
                root.toggle();
            }
            HoverHandler { id: tickHover; cursorShape: Qt.PointingHandCursor }
            TapHandler { onTapped: tick.flip() }
        }
        RowLayout {
            Layout.fillWidth: true
            spacing: root.theme.orbitGap
            Text {
                Layout.fillWidth: true
                Layout.minimumWidth: 0
                text: root.title
                textFormat: Text.PlainText
                wrapMode: Text.Wrap
                color: root.done ? root.theme.textDim : root.theme.text
                font.family: root.theme.orbitSans
                font.pixelSize: root.theme.orbitText
                font.weight: Font.Medium
                font.strikeout: root.done
            }
            Text {
                visible: !!root.entry.priority
                text: root.entry.priority || ""
                color: text === "A" ? root.theme.accent : text === "B" ? root.theme.money : root.theme.textDim
                font.family: root.theme.orbitSans
                font.weight: Font.Bold
                font.pixelSize: root.theme.orbitCaption
                Accessible.name: "Priority " + text
            }
            Text {
                visible: root.annotation !== ""
                text: root.annotation
                color: root.late ? root.theme.orbitLive : root.theme.textDim
                font.family: root.theme.orbitSans
                font.pixelSize: root.theme.orbitCaption
            }
            HoverHandler { enabled: root.canOpen; cursorShape: Qt.PointingHandCursor }
            TapHandler { enabled: root.canOpen; onTapped: root.open() }
        }
    }
}
