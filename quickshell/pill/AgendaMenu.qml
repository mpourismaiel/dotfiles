// AgendaMenu.qml — floating keyboard-accessible view of the shared Clock agenda.
pragma ComponentBehavior: Bound
import QtQuick

Item {
    id: root
    required property var theme
    required property var org
    property var cal: null
    property bool open: false
    property real px: 0
    property real py: 0
    property int bodyMax: theme.orbitAgendaHeight
    readonly property real panelBottom: open ? panel.y + panel.height : 0
    signal dismissed()
    signal openedTask()
    anchors.fill: parent
    visible: open
    focus: open
    onOpenChanged: {
        if (!open) return;
        list.selected = 0;
        flick.contentY = 0;
        org?.loadDeadlines();
        cal?.read();
        forceActiveFocus();
        appear.restart();
    }
    Keys.onPressed: event => {
        switch (event.key) {
        case Qt.Key_Escape: root.dismissed(); break;
        case Qt.Key_Down: list.selected = Math.min(list.selected + 1, Math.max(0, list.tasks.length - 1)); break;
        case Qt.Key_Up: list.selected = Math.max(0, list.selected - 1); break;
        case Qt.Key_Space: list.toggle(list.tasks[list.selected]); break;
        case Qt.Key_Return: case Qt.Key_Enter: list.openTask(list.tasks[list.selected]); break;
        default: return;
        }
        event.accepted = true;
    }
    MouseArea {
        anchors.fill: parent
        acceptedButtons: Qt.LeftButton | Qt.RightButton
        onClicked: root.dismissed()
    }
    Rectangle {
        id: panel
        x: Math.max(root.theme.orbitGap, Math.min(root.px, root.width - width - root.theme.orbitGap))
        y: Math.max(root.theme.orbitGap, Math.min(root.py, root.height - height - root.theme.orbitGap))
        width: Math.min(root.theme.orbitClockWidth, root.width - root.theme.orbitGap * 2)
        height: content.implicitHeight + root.theme.orbitPad * 2
        radius: root.theme.orbitPanel
        color: root.theme.bg
        transformOrigin: Item.Top
        ParallelAnimation {
            id: appear
            NumberAnimation { target: panel; property: "opacity"; from: 0; to: 1; duration: root.theme.orbitHover }
            NumberAnimation { target: panel; property: "scale"; from: 0.96; to: 1; duration: root.theme.orbitAnimation; easing.type: Easing.OutCubic }
        }
        MouseArea { anchors.fill: parent; acceptedButtons: Qt.AllButtons }
        Column {
            id: content
            x: root.theme.orbitPad
            y: x
            width: parent.width - x * 2
            spacing: root.theme.orbitGapWide
            OrbitHeader {
                theme: root.theme
                width: parent.width
                title: "Agenda"
                onClose: root.dismissed()
            }
            Flickable {
                id: flick
                width: parent.width
                height: Math.max(0, Math.min(list.implicitHeight, root.bodyMax,
                    root.height - root.py - root.theme.orbitPad * 2 - root.theme.orbitControl
                    - root.theme.orbitGapWide - root.theme.orbitFeedbackHeight - root.theme.orbitGap * 2))
                clip: true
                contentHeight: list.implicitHeight
                boundsBehavior: Flickable.StopAtBounds
                AgendaList {
                    id: list
                    width: flick.width
                    theme: root.theme
                    org: root.open ? root.org : null
                    cal: root.open ? root.cal : null
                    now: new Date(root.cal?.nowMs || Date.now())
                    keyboardMode: true
                    onOpened: root.openedTask()
                    onRevealItem: row => {
                        if (row.y < flick.contentY) flick.contentY = row.y;
                        else if (row.y + row.height > flick.contentY + flick.height)
                            flick.contentY = row.y + row.height - flick.height;
                    }
                }
            }
        }
    }
}
