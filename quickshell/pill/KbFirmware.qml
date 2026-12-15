pragma ComponentBehavior: Bound
// KbFirmware.qml — Settings → Keyboard → Firmware: the options aulactl settings
// writes (Win / Alt+Tab / Alt+F4 locks, Fn hold-or-toggle, sleep timer, key
// debounce). They go as one packet, so Send always writes all of them.
import QtQuick

Column {
    id: root
    required property var theme
    required property var kb
    readonly property var fw: kb.cfg.fw
    spacing: 12

    function set(patch) { root.kb.save({ fw: Object.assign({}, root.fw, patch) }); }

    KbHeading { theme: root.theme; text: "Locks"; note: "Handy for gaming: stop these from firing by accident." }
    Repeater {
        model: [
            { k: "disableWin", l: "Disable the Windows key" },
            { k: "disableAltTab", l: "Disable Alt + Tab" },
            { k: "disableAltF4", l: "Disable Alt + F4" }
        ]
        delegate: Row {
            required property var modelData
            spacing: 10
            PillToggle {
                anchors.verticalCenter: parent.verticalCenter
                theme: root.theme
                checked: !!root.fw[modelData.k]
                onToggled: (v) => { var p = {}; p[modelData.k] = v; root.set(p); }
            }
            Text {
                anchors.verticalCenter: parent.verticalCenter
                text: modelData.l
                color: root.theme.text
                font.family: root.theme.family
                font.pixelSize: root.theme.fsSmall
            }
        }
    }

    KbHeading { theme: root.theme; text: "Fn key" }
    Row {
        spacing: 6
        KbChip { theme: root.theme; text: "Hold for the Fn layer"; on: !root.fw.fnToggle; onClicked: root.set({ fnToggle: false }) }
        KbChip { theme: root.theme; text: "Tap to toggle the Fn layer"; on: !!root.fw.fnToggle; onClicked: root.set({ fnToggle: true }) }
    }

    KbHeading { theme: root.theme; text: "Sleep"; note: "Idle time before the keyboard sleeps." }
    Row {
        spacing: 6
        Repeater {
            model: [{ v: "never", l: "Never" }, { v: "1m", l: "1 min" }, { v: "5m", l: "5 min" }, { v: "30m", l: "30 min" }]
            delegate: KbChip {
                required property var modelData
                theme: root.theme
                text: modelData.l
                on: root.fw.sleep === modelData.v
                onClicked: root.set({ sleep: modelData.v })
            }
        }
    }

    KbHeading { theme: root.theme; text: "Debounce"; note: "Higher filters chatter on a worn switch but adds a little latency. Default 2." }
    KbLevel {
        theme: root.theme
        label: "Level"
        from: 1; to: 5
        value: root.fw.debounce
        onPicked: (v) => root.set({ debounce: v })
    }

    Rectangle { width: root.width; height: 1; color: root.theme.divider }
    Row {
        spacing: 8
        DiskBtn {
            theme: root.theme
            primary: true
            icon: "send"
            text: "Send firmware settings"
            on: root.kb.connected
            onClicked: root.kb.sendFirmware(root.fw)
        }
        DiskBtn {
            theme: root.theme
            icon: "restart_alt"
            text: "Defaults"
            onClicked: root.kb.save({ fw: root.kb.defaults().fw })
        }
    }
    Text {
        width: root.width
        wrapMode: Text.WordWrap
        text: "The driver has only confirmed the Windows-key lock on real hardware; the other options follow the protocol notes."
        color: root.theme.textDim
        font.family: root.theme.family
        font.pixelSize: root.theme.fsSmall
    }
}
