pragma ComponentBehavior: Bound
// KbLighting.qml — Settings → Keyboard → Lighting: one of the firmware's 19
// effects (or off) with colour, colourful, brightness 0–5 and speed 0–5. Edits
// are a draft in settings.aula.lighting; Send writes them. Also hosts the live
// rainbow stream (aulactl rainbow — USB only, never stored on the keyboard).
import QtQuick
import "aulalayout.js" as L

Column {
    id: root
    required property var theme
    required property var kb                   // KeyboardState
    readonly property var l: kb.cfg.lighting
    spacing: 14

    function set(patch) { root.kb.save({ lighting: Object.assign({}, root.l, patch) }); }

    // ---- effect ----
    KbHeading { theme: root.theme; text: "Effect"; note: "The keyboard's own screen shows these as “Effect 1–19” in a different order." }
    Flow {
        width: root.width
        spacing: 6
        KbChip {
            theme: root.theme
            text: "Off"
            icon: "light_off"
            on: root.l.effect === "off"
            onClicked: root.set({ effect: "off" })
        }
        Repeater {
            model: L.EFFECTS
            delegate: KbChip {
                required property string modelData
                theme: root.theme
                text: modelData.replace(/([a-z])([A-Z])/g, "$1 $2")
                on: root.l.effect === modelData
                onClicked: root.set({ effect: modelData })
            }
        }
    }

    // ---- colour ----
    KbHeading { theme: root.theme; text: "Colour" }
    Row {
        spacing: 18
        KbColor {
            theme: root.theme
            value: root.l.color
            opacity: root.l.colorful ? 0.45 : 1
            onPicked: (h) => root.set({ color: h })
        }
    }
    Row {
        spacing: 10
        PillToggle {
            anchors.verticalCenter: parent.verticalCenter
            theme: root.theme
            checked: !!root.l.colorful
            onToggled: (v) => root.set({ colorful: v })
        }
        Text {
            anchors.verticalCenter: parent.verticalCenter
            text: "Colourful — cycle through colours instead of the one above"
            color: root.theme.text
            font.family: root.theme.family
            font.pixelSize: root.theme.fsSmall
        }
    }

    // ---- brightness + speed ----
    KbLevel {
        theme: root.theme
        label: "Brightness"
        value: root.l.brightness
        onPicked: (v) => root.set({ brightness: v })
    }
    KbLevel {
        theme: root.theme
        label: "Speed"
        value: root.l.speed
        onPicked: (v) => root.set({ speed: v })
    }

    Rectangle { width: root.width; height: 1; color: root.theme.divider }

    Row {
        spacing: 8
        DiskBtn {
            theme: root.theme
            primary: true
            icon: "send"
            text: "Send lighting"
            on: root.kb.connected && !root.kb.rainbowOn
            onClicked: root.kb.sendLighting({ effect: root.l.effect, color: root.l.color,
                colorful: !!root.l.colorful, brightness: root.l.brightness, speed: root.l.speed })
        }
        DiskBtn {
            theme: root.theme
            icon: root.kb.rainbowOn ? "stop" : "looks"
            text: root.kb.rainbowOn ? "Stop rainbow" : "Live rainbow"
            on: root.kb.rainbowOn || (root.kb.connected && root.kb.usb)
            onClicked: root.kb.toggleRainbow()
        }
    }
    Text {
        width: root.width
        wrapMode: Text.WordWrap
        text: "Live rainbow streams colours from this computer (USB only) until you press Stop. "
            + "Nothing is stored on the keyboard; send lighting again to get your effect back."
        color: root.theme.textDim
        font.family: root.theme.family
        font.pixelSize: root.theme.fsSmall
    }
}
