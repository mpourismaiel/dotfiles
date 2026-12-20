// OrbitWindows.qml — grouped taskbar and title flyout. Pins and running apps share one slot.
pragma ComponentBehavior: Bound
import QtQuick
import QtQuick.Layouts
import Quickshell
import Quickshell.Widgets

FocusScope {
    id: root
    required property var theme
    required property var groups
    required property var desktops
    required property string currentDesktop
    required property string activeWindow
    required property bool privateMode
    signal pinRequested(var group)
    signal quitRequested(string uuid)
    signal closeRequested()
    signal desktopRequested(string id)
    signal reorderRequested(var keys)
    signal launchRequested(var group)
    signal contextRequested(var group)
    // KRunner IDs include the action prefix and the window UUID, e.g. 0_{…}.
    signal activateRequested(string id)
    signal launcherRequested()
    signal newRequested(var group)
    property string selectedKey: ""
    property int keyboardRow: -1
    onGroupChanged: { keyboardRow = -1; scroll.contentY = 0; }
    property string overflow: ""
    onOverflowChanged: { keyboardRow = -1; extraScroll.contentY = 0; }
    readonly property var pins: groups.filter(g => g.pinned)
    readonly property var running: groups.filter(g => !g.pinned)
    readonly property int slots: Math.max(4, Math.floor((width - theme.taskSlot - theme.orbitGapWide * 4) / theme.taskSlot))
    readonly property int rightCount: Math.min(running.length, Math.max(2, slots - pins.length, Math.floor(slots / 3)))
    readonly property int leftCount: slots - rightCount
    readonly property var extras: overflow === "pins" ? pins.slice(leftCount - 1)
        : overflow === "apps" ? running.slice(rightCount - 1) : []
    readonly property real targetX: {
        const section = overflow ? overflow === "pins" : group?.pinned;
        const entries = section ? pins : running;
        const n = section ? leftCount : rightCount;
        const index = overflow ? n - 1 : Math.min(n - 1, entries.indexOf(group));
        return bar.x + icons.x + (section ? pinnedStrip.x : runningStrip.x)
            + (Math.max(0, index) + 0.5) * theme.taskSlot;
    }
    function choose(g, right) {
        overflow = "";
        if (right) { contextRequested(g); return; }
        if (!g.wins.length) launchRequested(g);
        else if (g.wins.length === 1) activateRequested(g.wins[0].id);
        else selectedKey = g.key;
    }
    readonly property var group: groups.find(g => g.key === selectedKey)
        || groups.find(g => g.wins.some(w => w.uuid === activeWindow))
        || groups.find(g => g.wins.length) || null
    readonly property var windows: group ? group.wins : []
    implicitHeight: fly.y + fly.height

    function title(g) { return g.entry?.name || g.wins[0]?.cls || g.appId || "Application"; }
    function desktop(key) {
        if (key === "all") return "All desktops";
        return desktops.find(d => d.id === key)?.name || "";
    }
    function select(n) {
        if (overflow) { if (extras[n]) choose(extras[n],false); return; }
        if (n >= 0 && n < windows.length) activateRequested(windows[n].id);
    }
    Keys.onPressed: event => {
        if (event.key >= Qt.Key_1 && event.key <= Qt.Key_9) {
            root.select(event.key - Qt.Key_1);
        } else if (event.key === Qt.Key_Escape) {
            if (root.overflow) root.overflow = ""; else root.closeRequested();
        } else if (event.key === Qt.Key_Return || event.key === Qt.Key_Enter) {
            if (root.overflow) root.select(Math.max(0,root.keyboardRow));
            else if (root.windows.length) root.select(Math.max(0, root.keyboardRow));
            else if (root.group) root.launchRequested(root.group);
        } else if (event.key === Qt.Key_Left || event.key === Qt.Key_Right) {
            root.overflow = "";
            const index = root.groups.indexOf(root.group) + (event.key === Qt.Key_Left ? -1 : 1);
            const group = root.groups[Math.max(0, Math.min(root.groups.length - 1, index))];
            if (group) root.selectedKey = group.key;
        } else if (event.key === Qt.Key_Up || event.key === Qt.Key_Down) {
            const scroller = root.overflow ? extraScroll : scroll;
            const size = root.overflow ? root.extras.length : root.windows.length;
            root.keyboardRow = Math.max(0, Math.min(size - 1,
                root.keyboardRow + (event.key === Qt.Key_Up ? -1 : 1)));
            const top = root.keyboardRow * (root.theme.orbitRowHeight + (root.overflow ? 0 : root.theme.orbitGap));
            if (top < scroller.contentY) scroller.contentY = top;
            else if (top + root.theme.orbitRowHeight > scroller.contentY + scroller.height)
                scroller.contentY = top + root.theme.orbitRowHeight - scroller.height;
        } else {
            return;
        }
        event.accepted = true;
    }
    Component.onCompleted: forceActiveFocus()

    component Strip: Row {
        id: strip
        required property var entries
        required property int capacity
        required property string section
        readonly property bool more: entries.length > capacity
        Repeater {
            model: strip.entries.slice(0, strip.more ? strip.capacity - 1 : strip.capacity)
            delegate: Item {
                id: tile
                required property var modelData
                width: root.theme.taskSlot
                height: width
                readonly property bool active: modelData.wins.some(w => w.uuid === root.activeWindow)
                Accessible.role: Accessible.Button
                Accessible.name: root.title(modelData) + " · " + modelData.wins.length
                Accessible.onPressAction: root.choose(modelData, false)
                Rectangle {
                    anchors.fill: parent
                    anchors.margins: 1
                    radius: root.theme.orbitTile
                    color: hover.hovered ? root.theme.bgHover : root.group?.key === tile.modelData.key ? root.theme.row : "transparent"
                }
                IconImage {
                    anchors.centerIn: parent
                    anchors.verticalCenterOffset: -root.theme.orbitInset / 2
                    implicitSize: root.theme.orbitAppIcon
                    source: Quickshell.iconPath(tile.modelData.icon || "application-x-executable", "application-x-executable")
                }
                Rectangle {
                    visible: tile.modelData.wins.length > 1
                    anchors.right: parent.right
                    anchors.top: parent.top
                    radius: height / 2
                    width: Math.max(height, count.implicitWidth + root.theme.orbitInset * 2)
                    height: root.theme.orbitBadge
                    color: root.theme.orbitPaper
                    Text {
                        id: count
                        anchors.centerIn: parent
                        text: tile.modelData.wins.length
                        color: root.theme.orbitLightInk
                        font.family: root.theme.orbitSans
                        font.pixelSize: root.theme.taskBadgeText
                        font.bold: true
                    }
                }
                Rectangle {
                    visible: tile.modelData.wins.length > 0
                    anchors.horizontalCenter: parent.horizontalCenter
                    anchors.bottom: parent.bottom
                    anchors.bottomMargin: root.theme.orbitInset / 2
                    height: root.theme.orbitSelection + 1
                    width: tile.active ? root.theme.orbitToolIcon : height
                    radius: height / 2
                    color: tile.active ? root.theme.accent : root.theme.text
                }
                DragHandler {
                    id: drag
                    target: null
                    property real offset: 0
                    onActiveTranslationChanged: if (active) offset = activeTranslation.x
                    onActiveChanged: {
                        if (active) { offset = 0; return; }
                        const step = Math.round(offset / tile.width);
                        if (!step) return;
                        const keys = root.groups.map(g => g.key);
                        const from = keys.indexOf(tile.modelData.key);
                        if (from < 0) return;
                        const to = Math.max(0, Math.min(keys.length - 1, from + step));
                        keys.splice(to, 0, keys.splice(from, 1)[0]);
                        root.reorderRequested(keys);
                    }
                }
                HoverHandler { id: hover; cursorShape: Qt.PointingHandCursor }
                Timer {
                    interval: root.theme.taskDelay
                    running: hover.hovered && !drag.active && tile.modelData.wins.length && !root.overflow
                    onTriggered: root.selectedKey = tile.modelData.key
                }
                TapHandler {
                    acceptedButtons: Qt.LeftButton | Qt.RightButton
                    onTapped: (_, button) => root.choose(tile.modelData, button === Qt.RightButton)
                }
            }
        }
        OrbitButton {
            anchors.verticalCenter: parent.verticalCenter
            visible: strip.more
            width: root.theme.taskSlot
            label: "+" + (strip.entries.length - strip.capacity + 1)
            checked: root.overflow === strip.section
            theme: root.theme
            onTriggered: root.overflow = checked ? "" : strip.section
        }
    }
    Rectangle {
        id: bar
        anchors.horizontalCenter: parent.horizontalCenter
        height: root.theme.taskHeight
        width: icons.implicitWidth + root.theme.orbitGapWide * 2
        radius: root.theme.inkPanel
        color: root.theme.bg
        Row {
            id: icons
            anchors.centerIn: parent
            OrbitButton {
                anchors.verticalCenter: parent.verticalCenter
                theme: root.theme
                width: root.theme.taskSlot
                icon: "grid"
                accessibleName: "Launcher"
                quiet: true
                onTriggered: root.launcherRequested()
            }
            component Divider: Item {
                width: root.theme.orbitGapWide
                height: root.theme.taskSlot
                Rectangle { anchors.centerIn: parent; width: 1; height: root.theme.orbitControl; color: root.theme.border }
            }
            Divider { visible: root.groups.length > 0 }
            Strip { id: pinnedStrip; entries: root.pins; capacity: root.leftCount; section: "pins" }
            Divider { visible: root.running.length && root.pins.length }
            Strip { id: runningStrip; entries: root.running; capacity: root.rightCount; section: "apps" }
        }
    }
    Rectangle {
        id: fly
        y: bar.height + root.theme.orbitGapWide + root.theme.orbitInset
        x: root.groups.length ? Math.max(0, Math.min(root.width - width, root.targetX - width / 2)) : (root.width - width) / 2
        width: Math.min(root.width, root.theme.taskFlyWidth)
        height: content.implicitHeight + root.theme.orbitButtonPad * 2
        radius: root.theme.inkPanel
        color: root.theme.bg
        Behavior on x { NumberAnimation { duration: root.theme.orbitHover; easing.type: Easing.OutCubic } }
        Rectangle {
            visible: root.groups.length
            x: Math.max(root.theme.orbitTile, Math.min(fly.width - width - root.theme.orbitTile, root.targetX - fly.x - width / 2))
            y: -height / 2
            width: root.theme.orbitTile
            height: width
            rotation: 45
            color: fly.color
        }
    }
    ColumnLayout {
        id: content
        x: fly.x + root.theme.orbitButtonPad
        y: fly.y + root.theme.orbitButtonPad
        width: fly.width - root.theme.orbitButtonPad * 2
        spacing: root.theme.orbitGap
        RowLayout {
            Layout.fillWidth: true
            IconImage {
                visible: !!root.group && !root.overflow
                implicitSize: root.theme.orbitToolIcon
                source: Quickshell.iconPath(root.group?.icon || "application-x-executable", "application-x-executable")
            }
            Text {
                Layout.fillWidth: true
                text: root.overflow ? (root.overflow === "pins" ? "Pinned apps" : "Running apps")
                    : root.group ? root.title(root.group) : "Windows"
                elide: Text.ElideRight
                color: root.theme.text
                font.family: root.theme.orbitSans
                font.pixelSize: root.theme.orbitText
                font.weight: Font.DemiBold
            }
            OrbitButton { visible: !!root.group?.entry && !root.overflow; theme: root.theme; icon: "plus"; label: "New window"; onTriggered: root.newRequested(root.group) }
            OrbitButton { visible: !!root.group?.entry && !root.overflow; theme: root.theme; icon: "pin"; accessibleName: checked ? "Unpin" : "Pin"; checked: !!root.group?.pinned; quiet: true; onTriggered: root.pinRequested(root.group) }
            OrbitButton { theme: root.theme; icon: "close"; accessibleName: "Close"; quiet: true; onTriggered: root.overflow ? root.overflow = "" : root.closeRequested() }
        }
        Flickable {
            id: extraScroll
            visible: !!root.overflow
            Layout.fillWidth: true
            Layout.preferredHeight: Math.min(extraList.implicitHeight, root.theme.orbitListLimit)
            contentHeight: extraList.implicitHeight
            clip: true
            Column {
                id: extraList
                width: parent.width
                Repeater {
                    model: root.extras
                    Rectangle {
                        id: extra
                        required property int index
                        required property var modelData
                        width: extraList.width
                        height: root.theme.orbitRowHeight
                        radius: root.theme.orbitTile
                        color: over.hovered || root.keyboardRow === index ? root.theme.row : "transparent"
                        RowLayout {
                            anchors.fill: parent
                            anchors.margins: root.theme.orbitInset
                            IconImage { implicitSize: root.theme.orbitToolIcon; source: Quickshell.iconPath(extra.modelData.icon || "application-x-executable", "application-x-executable") }
                            Text { Layout.fillWidth: true; elide: Text.ElideRight; text: root.title(extra.modelData); color: root.theme.text; font.family: root.theme.orbitSans; font.pixelSize: root.theme.orbitText }
                            Text { text: extra.modelData.wins.length || "Launch"; color: root.theme.textDim; font.pixelSize: root.theme.orbitCaption }
                        }
                        HoverHandler { id: over; cursorShape: Qt.PointingHandCursor }
                        TapHandler { acceptedButtons: Qt.LeftButton | Qt.RightButton; onTapped: (_, button) => root.choose(extra.modelData, button === Qt.RightButton) }
                    }
                }
            }
        }
        Text {
            visible: !root.overflow && !root.windows.length
            Layout.fillWidth: true
            text: root.group ? "Press Enter to launch " + root.title(root.group) : root.groups.length ? "No windows open" : "No open or pinned apps"
            elide: Text.ElideRight
            color: root.theme.textDim
            font.family: root.theme.orbitSans
            font.pixelSize: root.theme.orbitText
            horizontalAlignment: Text.AlignHCenter
            topPadding: root.theme.orbitPad
            bottomPadding: topPadding
        }
        Flickable {
            id: scroll
            visible: !root.overflow && root.windows.length > 0
            Layout.fillWidth: true
            Layout.preferredHeight: Math.min(list.implicitHeight, root.theme.orbitListLimit)
            contentHeight: list.implicitHeight
            clip: true
            boundsBehavior: Flickable.StopAtBounds
            Column {
                id: list
                width: parent.width
                spacing: root.theme.orbitGap
                Repeater {
                    model: root.windows
                    Rectangle {
                        id: row
                        required property var modelData
                        required property int index
                        readonly property bool current: root.keyboardRow < 0 ? modelData.uuid === root.activeWindow : index === root.keyboardRow
                        width: list.width
                        height: root.theme.orbitRowHeight
                        radius: root.theme.orbitTile
                        color: current || hoverRow.hovered ? root.theme.accentDim : root.theme.row
                        RowLayout {
                            anchors.fill: parent
                            anchors.leftMargin: root.theme.orbitButtonPad
                            anchors.rightMargin: quit.width + root.theme.orbitGap
                            spacing: root.theme.orbitGapWide
                            Rectangle {
                                implicitWidth: root.theme.orbitControl - root.theme.orbitGap
                                implicitHeight: implicitWidth
                                radius: root.theme.orbitInset
                                color: root.theme.border
                                visible: row.index < 9
                                Text {
                                    anchors.centerIn: parent
                                    text: row.index + 1
                                    color: root.theme.textDim
                                    font.family: root.theme.orbitSans
                                    font.pixelSize: root.theme.orbitCaption
                                }
                            }
                            Text {
                                Layout.fillWidth: true
                                elide: Text.ElideRight
                                text: root.privateMode ? "Window " + (row.index + 1) : row.modelData.title
                                color: row.current ? root.theme.accent : root.theme.text
                                font.family: root.theme.orbitSans
                                font.pixelSize: root.theme.orbitText
                                font.weight: Font.Medium
                            }
                            Text {
                                visible: !root.privateMode
                                text: root.desktop(row.modelData.desk)
                                color: root.theme.textDim
                                font.family: root.theme.orbitSans
                                font.pixelSize: root.theme.orbitCaption
                            }
                        }
                        OrbitButton {
                            id: quit
                            anchors.verticalCenter: parent.verticalCenter
                            anchors.right: parent.right
                            visible: !!row.modelData.uuid
                            theme: root.theme
                            icon: "close"
                            quiet: true
                            accessibleName: "Close window"
                            onTriggered: root.quitRequested(row.modelData.uuid)
                        }
                        HoverHandler { id: hoverRow; cursorShape: Qt.PointingHandCursor }
                        TapHandler { onTapped: point => { if (point.position.x < quit.x) root.select(row.index); } }
                    }
                }
            }
        }
        Flickable {
            Layout.fillWidth: true
            Layout.preferredHeight: workspaces.height
            visible: !root.overflow && root.desktops.length > 1
            contentWidth: workspaces.implicitWidth
            clip: true
            boundsBehavior: Flickable.StopAtBounds
            Row {
                id: workspaces
                spacing: root.theme.orbitGap
                Repeater {
                    model: root.desktops
                    OrbitButton {
                        required property var modelData
                        theme: root.theme
                        label: modelData.name
                        checked: root.currentDesktop === modelData.id
                        onTriggered: root.desktopRequested(modelData.id)
                    }
                }
            }
        }
    }
}
