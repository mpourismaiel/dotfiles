// NotificationStack.qml — newest-first folded deck. Expands on hover or tap.
// The notification server continues to own expiry, actions and history.
pragma ComponentBehavior: Bound
import QtQuick
import QtQuick.Layouts
import QtQuick.Window
import Quickshell
import Quickshell.Widgets

Item {
    id: stack
    required property var theme
    required property var notifs
    property real maximumHeight: theme.orbitClockBody
    property bool pinnedOpen: false
    readonly property bool expanded: visible && (hover.hovered || pinnedOpen) && notifs.active.length > 0
    readonly property var newest: notifs.active[0] || null
    readonly property bool masked: notifs.privateMode === true
    readonly property int cardWidth: theme.orbitInboxWidth
    readonly property real topCardWidth: cardWidth
    readonly property real topCardHeight: face.height
    readonly property int layers: Math.min(notifs.active.length, theme.orbitNotificationStackSize)
    width: implicitWidth
    height: implicitHeight
    implicitWidth: cardWidth
    implicitHeight: !newest ? 0 : expanded ? Math.min(maximumHeight, spread.implicitHeight)
        : face.height + Math.max(0, layers - 1) * theme.orbitNotificationPeek

    onExpandedChanged: notifs.hold(expanded)
    onNewestChanged: if (!newest) pinnedOpen = false
    onVisibleChanged: if (!visible) pinnedOpen = false
    Component.onDestruction: if (expanded) notifs.hold(false)

    Behavior on implicitHeight {
        NumberAnimation { duration: stack.theme.orbitAnimation; easing.type: Easing.OutCubic }
    }
    HoverHandler { id: hover }

    // A card that stays counts as shown after the window put a picture with it on the screen.
    Connections {
        target: stack.visible && stack.newest?.whenShown && !stack.masked && stack.height > 0 ? stack.Window.window : null
        function onFrameSwapped() { stack.notifs.drawn(stack.newest); }
    }

    // Every new arrival becomes the only face above the two visible edges.
    Item {
        id: folded
        width: parent.width
        height: stack.implicitHeight
        visible: !stack.expanded && !!stack.newest

        Repeater {
            model: Math.max(0, stack.layers - 1)
            Rectangle {
                required property int index
                readonly property int depth: stack.layers - 1 - index
                x: depth * stack.theme.orbitGapWide
                y: depth * stack.theme.orbitNotificationPeek
                width: stack.width - x * 2
                height: face.height
                radius: stack.theme.orbitPanel
                color: depth === 1 ? stack.theme.bgHover : stack.theme.slate
            }
        }

        Rectangle {
            id: face
            width: parent.width
            height: stack.theme.orbitArrivalHeight
            radius: stack.theme.orbitPanel
            color: stack.theme.bg
            transformOrigin: Item.Top
            Connections {
                target: stack
                function onNewestChanged() {
                    if (stack.newest && !stack.expanded && !stack.theme.orbitReduceMotion) land.restart();
                }
            }
            ParallelAnimation {
                id: land
                NumberAnimation { target: face; property: "scale"; from: 0.965; to: 1; duration: stack.theme.orbitAnimation; easing.type: Easing.OutCubic }
                NumberAnimation { target: face; property: "opacity"; from: 0.4; to: 1; duration: stack.theme.orbitAnimation }
                NumberAnimation { target: face; property: "y"; from: -stack.theme.orbitGapWide; to: 0; duration: stack.theme.orbitAnimation; easing.type: Easing.OutCubic }
            }
            RowLayout {
                anchors.fill: parent
                anchors.margins: stack.theme.orbitButtonPad
                spacing: stack.theme.orbitGapWide
                IconImage {
                    visible: !stack.masked
                    Layout.preferredWidth: stack.theme.orbitAppIcon
                    Layout.preferredHeight: stack.theme.orbitAppIcon
                    source: {
                        if (!stack.newest || stack.masked) return "";
                        const icon = stack.newest.appIcon || "";
                        if (icon.startsWith("file:") || icon.startsWith("image:")) return icon;
                        if (icon.startsWith("/")) return "file://" + icon;
                        return Quickshell.iconPath(icon || "dialog-information", "dialog-information");
                    }
                }
                OrbitIcon { visible: stack.masked; name: "lock"; theme: stack.theme; color: stack.theme.accent }
                Column {
                    Layout.fillWidth: true
                    spacing: stack.theme.orbitInset
                    Text {
                        width: parent.width
                        text: stack.masked ? "Private notification" : stack.newest?.summary || ""
                        textFormat: Text.PlainText
                        elide: Text.ElideRight
                        font.family: stack.theme.orbitSans
                        font.weight: Font.DemiBold
                        font.pixelSize: stack.theme.orbitText + 2
                        color: stack.theme.text
                    }
                    Text {
                        width: parent.width
                        text: stack.masked ? "Open Inbox to change privacy" : (stack.newest?.body || "").replace(/<[^>]*>/g, "").replace(/\s+/g, " ")
                        textFormat: Text.PlainText
                        elide: Text.ElideRight
                        font.family: stack.theme.orbitSans
                        font.pixelSize: stack.theme.orbitText
                        color: stack.theme.textDim
                    }
                }
                OrbitButton {
                    theme: stack.theme
                    icon: "down"
                    label: String(stack.notifs.active.length)
                    checked: true
                    accessibleName: "Unfold notifications"
                    onTriggered: stack.pinnedOpen = true
                }
                OrbitButton { theme: stack.theme; icon: "close"; accessibleName: "Hide stack"; onTriggered: stack.notifs.dismissAll() }
            }
        }
    }

    Flickable {
        anchors.fill: parent
        visible: stack.expanded
        clip: true
        contentHeight: spread.implicitHeight
        boundsBehavior: Flickable.StopAtBounds
        Column {
            id: spread
            width: parent.width
            spacing: stack.theme.orbitGap
            Rectangle {
                width: parent.width
                height: stack.theme.orbitControl + stack.theme.orbitInset * 2
                radius: stack.theme.orbitCard
                color: stack.theme.bg
                RowLayout {
                    anchors.fill: parent
                    anchors.margins: stack.theme.orbitInset
                    anchors.leftMargin: stack.theme.orbitButtonPad
                    OrbitIcon { theme: stack.theme; name: "stack"; color: stack.theme.accent }
                    Text {
                        Layout.fillWidth: true
                        text: stack.notifs.active.length + " incoming"
                        color: stack.theme.text
                        font.family: stack.theme.orbitSans
                        font.pixelSize: stack.theme.orbitText
                    }
                    OrbitButton { theme: stack.theme; label: "Hide stack"; onTriggered: stack.notifs.dismissAll() }
                }
            }
            Repeater {
                model: stack.expanded && !stack.masked ? stack.notifs.active.length : 0
                NotificationView {
                    required property int index
                    width: spread.width
                    theme: stack.theme
                    notifs: stack.notifs
                    notification: stack.notifs.active[index] ?? null
                    visible: !!notification
                    showProgress: true
                }
            }
            Text {
                visible: stack.masked
                text: "Notification details hidden"
                color: stack.theme.textDim
                font.family: stack.theme.orbitSans
                font.pixelSize: stack.theme.orbitText
                padding: stack.theme.orbitButtonPad
            }
        }
    }
}
