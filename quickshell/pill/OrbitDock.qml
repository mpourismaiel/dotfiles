// OrbitDock.qml — resting Satellites, hover controls and the movable clock.
pragma ComponentBehavior: Bound
import QtQuick
import Quickshell
import Quickshell.Widgets

Item {
    id: root
    required property var theme
    required property var settings
    required property string clock
    required property string clockCaption
    required property int meetingMinutes
    required property var sources
    required property int unread
    required property int saved
    required property bool quiet
    required property bool privateMode
    required property bool sharing
    required property bool camera
    required property bool microphone
    property bool shown: true
    property string selected: ""
    property string keyboardTarget: ""
    property bool pinned: false
    property bool hoverReveal: false
    readonly property bool keepOpen: settings.orbitPinned === true
    readonly property bool revealed: shown && !minimal && (keepOpen || pinned || hoverReveal)
    readonly property bool minimal: settings.orbitMini || barDrag.active
    readonly property Item restRegion: shown && !minimal && !keepOpen ? rest : null
    readonly property Item barRegion: revealed ? bar : null
    readonly property Item clockRegion: shown && minimal ? mini : null
    readonly property Item sharingRegion: revealed && air.visible ? air : null
    readonly property int restHeight: theme.resolveOrbitRestHeight(settings.orbitRestHeight)
    property real revealProgress: revealed ? 1 : 0
    readonly property real barBottom: !shown ? 0 : minimal ? mini.y + mini.height
        : Math.max(rest.height, bar.y + bar.height, air.visible ? air.y + air.height : 0)
    readonly property real feedbackCenter: shown && minimal ? mini.x + mini.width / 2 : width / 2
    readonly property var position: (settings.orbitPositions || ({}))[screenKey] || { x: 0.5, y: 0 }
    required property string screenKey
    signal picked(string key)
    signal collapseRequested()
    signal muteRequested()
    signal volumeRequested(int direction)
    signal revealRequested()

    Behavior on revealProgress {
        NumberAnimation { duration: root.theme.orbitAnimation; easing.type: Easing.OutCubic }
    }
    readonly property bool hovering: restHover.hovered || barHover.hovered || airHover.hovered
    onHoveringChanged: {
        if (hovering && shown && !minimal) {
            hideTimer.stop();
            revealTimer.restart();
        } else {
            revealTimer.stop();
            hideTimer.restart();
        }
    }
    onMinimalChanged: if (minimal) hoverReveal = false
    onShownChanged: if (!shown) hoverReveal = false
    Timer {
        id: revealTimer
        interval: root.theme.orbitRevealDelay
        onTriggered: if (root.hovering && root.shown && !root.minimal) root.hoverReveal = true
    }
    Timer {
        id: hideTimer
        interval: root.theme.orbitHideDelay
        onTriggered: root.hoverReveal = false
    }

    function park(x, y) {
        let stored = Object.assign({}, settings.orbitPositions);
        stored[screenKey] = { x: x, y: y };
        settings.orbitPositions = stored;
    }
    function clamp(value, low, high) {
        return Math.max(low, Math.min(high, value));
    }
    function parkAt(left, top) {
        park((left + mini.width / 2) / width,
             (top - theme.orbitTop) / Math.max(1, mini.maxY - theme.orbitTop));
    }
    function clockInk(isDark) { return isDark ? theme.text : theme.orbitLightInk; }

    OrbitRest {
        id: rest
        x: (root.width - width) / 2
        height: root.restHeight
        theme: root.theme
        clock: root.clock
        meetingMinutes: root.meetingMinutes
        unread: root.unread
        saved: root.saved
        quiet: root.quiet
        privateMode: root.privateMode
        camera: root.camera
        sharing: root.sharing
        visible: root.shown && !root.minimal && !root.keepOpen
        opacity: 1 - root.revealProgress
        Accessible.role: Accessible.Button
        Accessible.name: "Show pill controls, " + root.clock
            + (root.meetingMinutes >= 0 ? ", meeting in " + root.meetingMinutes + " minutes" : "")
            + ", " + root.unread + " unread, " + root.saved + " saved"
        Accessible.onPressAction: root.revealRequested()
        HoverHandler { id: restHover }
        TapHandler { onTapped: root.revealRequested() }
        TapHandler { acceptedButtons: Qt.MiddleButton; onTapped: root.park(0.5, 0) }
        TapHandler { acceptedButtons: Qt.RightButton; onTapped: root.picked("agenda") }
        WheelHandler {
            onWheel: event => {
                const delta = event.angleDelta.y;
                if (delta !== 0) root.volumeRequested(delta > 0 ? 1 : -1);
            }
        }
    }

    Row {
        id: bar
        y: root.restHeight - height + (root.theme.orbitTop + height - root.restHeight) * root.revealProgress
        x: (root.width - width) / 2
        spacing: root.theme.orbitGap
        visible: opacity > 0 || barDrag.active
        enabled: root.revealed || barDrag.active
        opacity: root.shown ? root.revealProgress : 0
        HoverHandler { id: barHover }

        WheelHandler {
            onWheel: event => {
                const delta = event.angleDelta.y;
                if (delta !== 0) root.volumeRequested(delta > 0 ? 1 : -1);
            }
        }
        TapHandler { acceptedButtons: Qt.MiddleButton; onTapped: root.park(0.5, 0) }
        DragHandler {
            id: barDrag
            target: null
            grabPermissions: PointerHandler.CanTakeOverFromItems | PointerHandler.CanTakeOverFromHandlersOfDifferentType
            property point last: Qt.point(0, 0)
            function updateLast() {
                if (!active) return;
                const pointer = bar.mapToItem(root, centroid.position);
                last = Qt.point(
                    root.clamp(pointer.x - mini.width / 2, root.theme.orbitTop, root.width - mini.width - root.theme.orbitTop),
                    root.clamp(pointer.y - mini.height / 2, root.theme.orbitTop, mini.maxY));
            }
            onCentroidChanged: updateLast()
            onActiveChanged: {
                if (active) { updateLast(); root.collapseRequested(); }
                else if (root.settings.orbitMini) root.parkAt(last.x, last.y);
            }
        }

        Repeater {
            model: [
                [{ key: "windows", icon: "win", label: "Windows" }, { key: "clock", label: root.clockCaption }],
                [{ key: "inbox", icon: root.quiet ? "moon" : root.privateMode ? "lock" : "inbox", label: "Inbox", count: root.unread },
                 { key: "later", icon: "bookmark", label: "Later", count: root.saved }],
                [{ key: "tray", icon: "tray", label: "Tray" }, { key: "tools", icon: "grid", label: "Tools" },
                 { key: "pin", icon: "pin", label: "" }]
            ]
            Rectangle {
                id: capsule
                required property int index
                required property var modelData
                readonly property bool dark: index === 1
                width: ports.implicitWidth + root.theme.orbitInset * 2
                height: root.theme.orbitBarHeight
                color: dark ? root.theme.orbitInk : root.theme.orbitPaper
                radius: height / 2
                Row {
                    id: ports
                    anchors.centerIn: parent
                    spacing: 1
                    Repeater {
                        model: capsule.modelData
                        Rectangle {
                            id: port
                            required property var modelData
                            readonly property string key: modelData.key
                            readonly property bool isPin: key === "pin"
                            readonly property bool picked: isPin ? root.keepOpen : root.selected === key
                            readonly property bool outlined: root.keyboardTarget === key
                            readonly property color ink: root.clockInk(capsule.dark || picked || outlined)
                            readonly property bool appIcons: key === "inbox" && !root.quiet && !root.privateMode && root.sources.length > 0
                            width: isPin ? height : content.implicitWidth + 2 * (root.settings.orbitLabels
                                ? root.theme.orbitButtonPad : root.theme.orbitCompactPad)
                            height: root.theme.orbitBarHeight - root.theme.orbitInset * 2
                            radius: height / 2
                            color: picked || outlined ? (capsule.dark ? root.theme.orbitDarkHighlight : root.theme.orbitActive)
                                : hover.hovered ? (capsule.dark ? root.theme.orbitDarkHighlight : root.theme.orbitLightHover)
                                : "transparent"
                            border.width: outlined ? 1 : 0
                            border.color: root.theme.accent
                            Accessible.role: Accessible.Button
                            Accessible.name: isPin ? (root.keepOpen ? "Unpin controls" : "Pin controls")
                                : key === "clock" ? "Clock and agenda" : modelData.label
                            Accessible.checkable: isPin
                            Accessible.checked: isPin && root.keepOpen
                            Accessible.onPressAction: root.picked(key)
                            Row {
                                id: content
                                anchors.centerIn: parent
                                spacing: root.theme.orbitGap
                                OrbitIcon {
                                    theme: root.theme
                                    visible: port.key !== "clock" && !port.appIcons
                                    name: port.modelData.icon || ""
                                    color: (port.key === "later" || port.picked) ? root.theme.accent : port.ink
                                    rotation: port.isPin && !port.picked ? 35 : 0
                                    Behavior on rotation { NumberAnimation { duration: root.theme.orbitHover; easing.type: Easing.OutCubic } }
                                    anchors.verticalCenter: parent.verticalCenter
                                }
                                Row {
                                    anchors.verticalCenter: parent.verticalCenter
                                    visible: port.appIcons
                                    spacing: root.settings.orbitLabels ? -5 : 2
                                    Repeater {
                                        model: root.sources.slice(0, 3)
                                        IconImage {
                                            required property string modelData
                                            width: root.theme.orbitIcon
                                            height: width
                                            source: Quickshell.iconPath(modelData, "dialog-information")
                                        }
                                    }
                                }
                                Text {
                                    visible: port.key === "clock"
                                    text: root.clock
                                    color: port.ink
                                    font.family: root.theme.orbitClockFamily
                                    font.pixelSize: root.theme.orbitClockSize
                                    anchors.verticalCenter: parent.verticalCenter
                                }
                                Text {
                                    visible: root.settings.orbitLabels && !port.isPin
                                    text: port.modelData.label
                                    color: port.ink
                                    font.family: root.theme.orbitSans
                                    font.pixelSize: root.theme.orbitText
                                    font.weight: Font.DemiBold
                                    anchors.verticalCenter: parent.verticalCenter
                                }
                                Text {
                                    visible: (port.modelData.count || 0) > 0
                                    text: port.modelData.count || ""
                                    color: port.key === "later" ? root.theme.accent : port.ink
                                    font.family: root.theme.orbitSans
                                    font.pixelSize: root.theme.orbitText
                                    font.weight: Font.Bold
                                    anchors.verticalCenter: parent.verticalCenter
                                }
                            }
                            TapHandler {
                                acceptedButtons: Qt.LeftButton | Qt.RightButton
                                onTapped: (_, button) => {
                                    if (button === Qt.LeftButton) root.picked(port.key);
                                    else if (port.key === "clock") root.picked("agenda");
                                }
                            }
                            HoverHandler { id: hover; cursorShape: Qt.PointingHandCursor }
                            Behavior on color { ColorAnimation { duration: root.theme.orbitHover } }
                        }
                    }
                }
            }
        }
    }

    Rectangle {
        id: air
        x: Math.max(root.theme.orbitTop, Math.min(root.width - width - root.theme.orbitTop, bar.x + bar.width + root.theme.orbitGap))
        y: x < bar.x + bar.width ? bar.y + bar.height + root.theme.orbitGap : bar.y
        width: airRow.implicitWidth + root.theme.orbitInset * 2
        height: root.theme.orbitBarHeight
        radius: height / 2
        color: root.theme.orbitInk
        visible: root.shown && !root.minimal && root.revealProgress > 0 && (root.sharing || root.camera)
        enabled: root.revealed
        opacity: root.revealProgress
        HoverHandler { id: airHover }
        Row {
            id: airRow
            anchors.centerIn: parent
            spacing: root.theme.orbitInset
            OrbitButton { theme: root.theme; icon: root.sharing ? "cast" : "video"; label: root.sharing ? "Sharing" : "Camera"; quiet: true; checked: true; onTriggered: root.picked("inbox") }
            OrbitButton { theme: root.theme; icon: root.microphone ? "mic" : "mute"; quiet: true; accessibleName: "Toggle default microphone"; onTriggered: root.muteRequested() }
        }
    }

    Rectangle {
        id: mini
        readonly property bool dragging: barDrag.active || miniDrag.active
        // The mini drag starts from a fixed scene position. Use translation, since
        // mapping local coordinates through a moving target would feed back into x/y.
        x: root.clamp(barDrag.active ? barDrag.last.x
            : miniDrag.active ? miniDrag.startX + miniDrag.activeTranslation.x
            : root.position.x * root.width - width / 2,
            root.theme.orbitTop, Math.max(root.theme.orbitTop, root.width - width - root.theme.orbitTop))
        y: root.clamp(barDrag.active ? barDrag.last.y
            : miniDrag.active ? miniDrag.startY + miniDrag.activeTranslation.y
            : root.theme.orbitTop + root.position.y * Math.max(1, maxY - root.theme.orbitTop),
            root.theme.orbitTop, maxY)
        readonly property real maxY: Math.max(root.theme.orbitTop,
            root.height - height - root.theme.orbitFeedbackHeight - root.theme.orbitGapWide)
        width: miniRow.implicitWidth + 2 * root.theme.orbitMiniPad
        height: root.theme.orbitMiniHeight
        radius: height / 2
        color: root.theme.orbitInk
        opacity: root.shown && root.minimal ? 1 : 0
        visible: opacity > 0
        enabled: root.shown && root.minimal && !barDrag.active
        Accessible.role: Accessible.Button
        Accessible.name: "Restore pills"
        Accessible.onPressAction: restore()
        Behavior on opacity { NumberAnimation { duration: root.theme.orbitAnimation } }
        Behavior on x { enabled: !mini.dragging; NumberAnimation { duration: root.theme.orbitAnimation; easing.type: Easing.OutCubic } }
        Behavior on y { enabled: !mini.dragging; NumberAnimation { duration: root.theme.orbitAnimation; easing.type: Easing.OutCubic } }

        Row {
            id: miniRow
            anchors.centerIn: parent
            spacing: root.theme.orbitGap
            Text { text: root.clock; font.family: root.theme.orbitClockFamily; font.pixelSize: root.theme.orbitClockSize; color: root.theme.text; anchors.verticalCenter: parent.verticalCenter }
            OrbitIcon { visible: root.sharing; name: "cast"; theme: root.theme; color: root.theme.orbitLive; anchors.verticalCenter: parent.verticalCenter }
            OrbitIcon { visible: root.camera; name: "video"; theme: root.theme; color: root.theme.good; anchors.verticalCenter: parent.verticalCenter }
            OrbitIcon { visible: (root.sharing || root.camera) && root.microphone; name: "mic"; theme: root.theme; color: root.theme.accent; anchors.verticalCenter: parent.verticalCenter }
        }
        HoverHandler { cursorShape: Qt.OpenHandCursor }
        function restore() {
            root.settings.orbitMini = false;
            root.revealRequested();
        }
        TapHandler { onTapped: mini.restore() }
        TapHandler { acceptedButtons: Qt.MiddleButton; onTapped: root.park(0.5, 0) }
        DragHandler {
            id: miniDrag
            target: null
            property real startX: 0
            property real startY: 0
            property point endPoint: Qt.point(0, 0)
            onActiveTranslationChanged: if (active) endPoint = activeTranslation
            onActiveChanged: {
                if (active) {
                    startX = root.clamp(root.position.x * root.width - mini.width / 2,
                        root.theme.orbitTop, root.width - mini.width - root.theme.orbitTop);
                    startY = root.theme.orbitTop + root.position.y * Math.max(1, mini.maxY - root.theme.orbitTop);
                    endPoint = activeTranslation;
                } else {
                    const x = root.clamp(startX + endPoint.x, root.theme.orbitTop, root.width - mini.width - root.theme.orbitTop);
                    const y = root.clamp(startY + endPoint.y, root.theme.orbitTop, mini.maxY);
                    root.parkAt(x, y);
                }
            }
        }
    }
}
