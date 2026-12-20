// OrbitTray.qml — connection shortcuts, live audio and display controls.
pragma ComponentBehavior: Bound
import QtQuick
import QtQuick.Layouts
import Quickshell
import Quickshell.Bluetooth
import Quickshell.Services.Pipewire
import Quickshell.Services.SystemTray

Item {
    id: root
    required property var theme
    required property var settings
    required property var notifs
    required property var network
    required property var brightness
    required property string screenName
    signal picked(string key)
    signal trayRequested(var item)
    signal closeRequested()
    signal clockOnlyRequested()

    implicitHeight: body.implicitHeight
    readonly property var display: brightness.displayForScreen(screenName)
    PwObjectTracker {
        objects: [Pipewire.defaultAudioSink, Pipewire.defaultAudioSource].filter(n => !!n)
    }

    component Device: ColumnLayout {
        id: device
        required property var node
        required property string kind
        required property string glyph
        spacing: root.theme.orbitInset
        RowLayout {
            Layout.fillWidth: true
            OrbitButton {
                theme: root.theme
                icon: device.glyph
                label: device.node?.description || device.kind
                quiet: true
                onTriggered: root.picked("audio")
            }
            Item { Layout.fillWidth: true }
            OrbitButton {
                theme: root.theme
                visible: !!device.node?.audio
                label: device.node?.audio?.muted ? "Muted" : "Mute"
                checked: device.node?.audio?.muted ?? false
                onTriggered: device.node.audio.muted = !device.node.audio.muted
            }
        }
        RowLayout {
            Layout.fillWidth: true
            visible: !!device.node?.audio
            PillSlider {
                Layout.fillWidth: true
                theme: root.theme
                value: device.node?.audio?.volume ?? 0
                onMoved: value => { if (device.node?.audio) device.node.audio.volume = value; }
            }
            Text {
                text: Math.round((device.node?.audio?.volume ?? 0) * 100) + "%"
                color: root.theme.text
                font.family: root.theme.orbitSans
                font.pixelSize: root.theme.orbitText
            }
        }
    }

    component Connection: Rectangle {
        id: connection
        required property string title
        required property string detail
        required property string glyph
        required property string target
        Layout.fillWidth: true
        Layout.preferredWidth: 1
        implicitHeight: root.theme.orbitConnection
        color: hover.hovered ? root.theme.bgHover : root.theme.accentDim
        radius: root.theme.orbitTile
        readonly property bool kbFocusable: true
        property bool kbFocused: false
        function keyClick() { root.picked(target); }
        Accessible.role: Accessible.Button
        Accessible.name: title + ", " + detail
        Accessible.onPressAction: keyClick()

        RowLayout {
            anchors.fill: parent
            anchors.margins: root.theme.orbitButtonPad
            spacing: root.theme.orbitGap
            OrbitIcon { theme: root.theme; name: connection.glyph; color: root.theme.accent }
            Column {
                Layout.fillWidth: true
                Text { width: parent.width; text: connection.title; color: root.theme.accent; font.family: root.theme.orbitSans; font.pixelSize: root.theme.orbitText }
                Text { width: parent.width; text: connection.detail; elide: Text.ElideRight; color: root.theme.textDim; font.family: root.theme.orbitSans; font.pixelSize: root.theme.orbitSmall }
            }
            OrbitIcon { theme: root.theme; name: "right"; size: root.theme.orbitSmall; color: root.theme.textDim }
        }
        HoverHandler { id: hover; cursorShape: Qt.PointingHandCursor }
        TapHandler { onTapped: connection.keyClick() }
    }

    ColumnLayout {
        id: body
        width: parent.width
        spacing: root.theme.orbitGapWide
        OrbitHeader {
            Layout.fillWidth: true
            theme: root.theme
            title: "System tray"
            OrbitButton { theme: root.theme; icon: "battery"; accessibleName: "Power and displays"; onTriggered: root.picked("battery") }
            onClose: root.closeRequested()
        }
        RowLayout {
            Layout.fillWidth: true
            spacing: root.theme.orbitGap
            Connection {
                title: "Wi-Fi"
                detail: root.network.wifiEnabled ? (root.network.activeWifi?.ssid || "Offline") : "Off"
                glyph: "wifi"
                target: "network"
            }
            Connection {
                title: "Bluetooth"
                detail: Bluetooth.defaultAdapter?.enabled ? (Bluetooth.devices?.values || []).filter(d => d.connected).length + " connected" : "Off"
                glyph: "bluetooth"
                target: "bluetooth"
            }
        }
        RowLayout {
            Layout.fillWidth: true
            Text { Layout.fillWidth: true; text: "Audio"; font.family: root.theme.orbitSans; font.pixelSize: root.theme.orbitText; color: root.theme.text }
            OrbitButton { theme: root.theme; icon: "adjust"; label: "All devices"; onTriggered: root.picked("audio") }
        }
        Device { Layout.fillWidth: true; node: Pipewire.defaultAudioSink; kind: "Speakers"; glyph: "speaker" }
        Device { Layout.fillWidth: true; node: Pipewire.defaultAudioSource; kind: "Microphone"; glyph: "mic" }
        RowLayout {
            Layout.fillWidth: true
            visible: !!root.display
            OrbitButton { theme: root.theme; icon: "sun"; accessibleName: "Displays and brightness"; onTriggered: root.picked("battery") }
            PillSlider {
                Layout.fillWidth: true
                theme: root.theme
                value: root.display?.value ?? 0
                onMoved: value => { if (root.display) root.brightness.setRatio(root.display, value); }
            }
            Text { text: Math.round((root.display?.value ?? 0) * 100) + "%"; font.family: root.theme.orbitSans; font.pixelSize: root.theme.orbitText; color: root.theme.text }
        }
        RowLayout {
            Layout.fillWidth: true
            OrbitButton { Layout.fillWidth: true; theme: root.theme; label: "Clock only"; icon: "time"; onTriggered: root.clockOnlyRequested() }
            OrbitButton { Layout.fillWidth: true; theme: root.theme; label: "Labels"; icon: "label"; checked: root.settings.orbitLabels; onTriggered: root.settings.orbitLabels = !root.settings.orbitLabels }
            OrbitButton { Layout.fillWidth: true; theme: root.theme; label: "Quiet"; icon: "moon"; checked: root.notifs.dnd; onTriggered: root.notifs.dnd = !root.notifs.dnd }
        }
        Text { text: "Tray apps"; visible: trayApps.count > 0; color: root.theme.text; font.family: root.theme.orbitSans; font.pixelSize: root.theme.orbitText }
        Flickable {
            id: trayScroll
            Layout.fillWidth: true
            Layout.preferredHeight: trayApps.count ? root.theme.orbitControl : 0
            contentWidth: icons.implicitWidth
            clip: true
            Row {
                id: icons
                spacing: root.theme.orbitGap
                Repeater {
                    id: trayApps
                    model: SystemTray.items
                    Rectangle {
                        id: trayIcon
                        required property SystemTrayItem modelData
                        width: root.theme.orbitControl
                        height: width
                        radius: root.theme.orbitTile
                        color: trayHover.hovered ? root.theme.row : "transparent"
                        Image { anchors.centerIn: parent; width: root.theme.orbitToolIcon; height: width; source: trayIcon.modelData.icon; fillMode: Image.PreserveAspectFit }
                        HoverHandler { id: trayHover; cursorShape: Qt.PointingHandCursor }
                        TapHandler {
                            acceptedButtons: Qt.LeftButton | Qt.RightButton | Qt.MiddleButton
                            onTapped: (_, button) => {
                                const item = trayIcon.modelData;
                                if (button === Qt.MiddleButton) item.secondaryActivate();
                                else if (button === Qt.RightButton || item.onlyMenu) {
                                    if (item.hasMenu) root.trayRequested(item);
                                } else item.activate();
                            }
                        }
                    }
                }
            }
        }
    }
}
