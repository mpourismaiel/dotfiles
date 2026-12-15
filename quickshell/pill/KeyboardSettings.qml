pragma ComponentBehavior: Bound
// KeyboardSettings.qml — Settings → Keyboard: the AULA F75 Max, through the
// AulaF75Driver CLI (aulactl) via KeyboardState / aulabridge.py. A status line
// (connection · battery · Resync), tabs for everything the driver can do —
// Lighting, Key colours, Remap, Macros, Screen, Firmware — and a result footer.
// When aulactl or its udev rule is missing or the board is unplugged, a setup
// card explains what to do; the Send buttons stay disabled until it's reachable.
import QtQuick

Item {
    id: root
    required property var theme
    property var kb: null                      // KeyboardState
    property var filePicker: null
    property int tab: 0
    readonly property alias page: pageLoader.item   // the open tab (the harness seeds it)
    readonly property var tabs: [
        { l: "Lighting", i: "light_mode" },
        { l: "Key colours", i: "palette" },
        { l: "Remap", i: "keyboard_alt" },
        { l: "Macros", i: "playlist_play" },
        { l: "Screen", i: "wallpaper" },
        { l: "Firmware", i: "tune" }
    ]

    onVisibleChanged: if (kb) kb.watching = visible
    Component.onCompleted: if (kb) kb.watching = visible
    Component.onDestruction: if (kb) kb.watching = false

    // ---- header: title + status ----
    Item {
        id: head
        anchors.top: parent.top
        anchors.left: parent.left
        anchors.right: parent.right
        height: 34
        Text {
            id: title
            anchors.left: parent.left
            anchors.verticalCenter: parent.verticalCenter
            text: "Keyboard"
            color: root.theme.text
            font.family: root.theme.serif
            font.pixelSize: root.theme.fsLarge + 4
        }
        Row {
            anchors.right: parent.right
            anchors.verticalCenter: parent.verticalCenter
            spacing: 10
            Rectangle {
                anchors.verticalCenter: parent.verticalCenter
                width: 8; height: 8; radius: 4
                color: !root.kb || !root.kb.checked ? root.theme.faint
                     : root.kb.connected ? root.theme.success : root.theme.danger
            }
            Text {
                anchors.verticalCenter: parent.verticalCenter
                text: !root.kb || !root.kb.checked ? "Looking for the keyboard…"
                    : !root.kb.found ? "Driver not installed"
                    : root.kb.connection === "" ? "AULA F75 Max · not connected"
                    : !root.kb.access ? "AULA F75 Max · no permission"
                    : "AULA F75 Max · " + (root.kb.usb ? "USB" : "2.4 GHz")
                      + (root.kb.battery >= 0 ? " · " + root.kb.battery + "%" : "")
                color: root.theme.textDim
                font.family: root.theme.mono
                font.pixelSize: root.theme.fsSmall
            }
            DiskBtn {
                theme: root.theme
                icon: "sync"
                text: "Resync"
                on: !!root.kb && root.kb.connected && !root.kb.busy
                onClicked: root.kb.resync()
                visible: !!root.kb && root.kb.hasApplied
            }
        }
    }

    // ---- tabs ----
    Row {
        id: tabRow
        anchors.top: head.bottom
        anchors.topMargin: 8
        anchors.left: parent.left
        spacing: 4
        Repeater {
            model: root.tabs
            delegate: KbChip {
                required property int index
                required property var modelData
                theme: root.theme
                text: modelData.l
                icon: modelData.i
                on: root.tab === index
                onClicked: root.tab = index
            }
        }
    }

    // ---- setup card: driver / udev missing, keyboard unplugged ----
    Rectangle {
        id: setup
        readonly property bool show: !!root.kb && root.kb.checked && !root.kb.connected
        visible: show
        anchors.top: tabRow.bottom
        anchors.topMargin: 10
        anchors.left: parent.left
        anchors.right: parent.right
        height: show ? setupText.implicitHeight + 20 : 0
        radius: root.theme.radiusRow
        color: root.theme.row
        border.width: 1
        border.color: root.theme.border
        Text {
            id: setupText
            anchors.fill: parent
            anchors.margins: 10
            wrapMode: Text.WordWrap
            textFormat: Text.PlainText
            text: !root.kb ? "" : !root.kb.found
                ? "aulactl isn't installed. Build it from github.com/DonAsako/AulaF75Driver (cargo build --release) and put target/release/aulactl in ~/.local/bin. You can still prepare everything here; it's sent once the driver is found."
                : root.kb.connection === ""
                ? "The keyboard isn't connected. Plug in the cable (or the 2.4 GHz dongle). Edits are kept and can be sent when it's back."
                : "The keyboard is connected but its device files aren't writable. Install the driver's udev rule, then replug:\n  sudo install -m 644 udev/70-aula-f75.rules /etc/udev/rules.d/\n  sudo udevadm control --reload"
            color: root.theme.textDim
            font.family: root.theme.family
            font.pixelSize: root.theme.fsSmall
        }
    }

    // ---- tab body ----
    Flickable {
        id: body
        anchors.top: setup.visible ? setup.bottom : tabRow.bottom
        anchors.topMargin: 12
        anchors.left: parent.left
        anchors.right: parent.right
        anchors.bottom: foot.top
        anchors.bottomMargin: 6
        contentHeight: pageLoader.item ? pageLoader.item.implicitHeight + 8 : 0
        clip: true
        boundsBehavior: Flickable.StopAtBounds
        Loader {
            id: pageLoader
            width: body.width - 8
            active: !!root.kb
            sourceComponent: [cLight, cKeys, cRemap, cMacros, cScreen, cFw][root.tab]
            onLoaded: body.contentY = 0
        }
    }
    Component { id: cLight; KbLighting { theme: root.theme; kb: root.kb } }
    Component { id: cKeys; KbKeyColors { theme: root.theme; kb: root.kb } }
    Component { id: cRemap; KbRemap { theme: root.theme; kb: root.kb } }
    Component { id: cMacros; KbMacros { theme: root.theme; kb: root.kb } }
    Component { id: cScreen; KbScreen { theme: root.theme; kb: root.kb; filePicker: root.filePicker } }
    Component { id: cFw; KbFirmware { theme: root.theme; kb: root.kb } }

    // ---- footer: busy / last result ----
    Item {
        id: foot
        anchors.left: parent.left
        anchors.right: parent.right
        anchors.bottom: parent.bottom
        height: 26
        Rectangle { anchors.top: parent.top; width: parent.width; height: 1; color: root.theme.divider }
        Row {
            anchors.left: parent.left
            anchors.verticalCenter: parent.verticalCenter
            anchors.verticalCenterOffset: 2
            spacing: 6
            MSym {
                anchors.verticalCenter: parent.verticalCenter
                icon: !root.kb ? "" : root.kb.busy ? "progress_activity"
                    : root.kb.message === "" ? "info" : root.kb.messageOk ? "check_circle" : "error"
                size: 14
                color: !root.kb || root.kb.busy || root.kb.message === "" ? root.theme.textDim
                     : root.kb.messageOk ? root.theme.success : root.theme.danger
                RotationAnimation on rotation { running: !!root.kb && root.kb.busy; from: 0; to: 360; duration: 900; loops: Animation.Infinite; alwaysRunToEnd: true }
            }
            Text {
                anchors.verticalCenter: parent.verticalCenter
                width: foot.width - 30
                elide: Text.ElideRight
                text: !root.kb ? "" : root.kb.busy ? "Sending " + root.kb.busyWhat + "…"
                    : root.kb.message !== "" ? root.kb.message
                    : "Edits are saved here as you go; nothing reaches the keyboard until you press Send."
                color: !root.kb || root.kb.busy || root.kb.message === "" || root.kb.messageOk ? root.theme.textDim : root.theme.danger
                font.family: root.theme.family
                font.pixelSize: root.theme.fsSmall
            }
        }
    }
}
