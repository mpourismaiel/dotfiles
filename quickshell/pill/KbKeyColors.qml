pragma ComponentBehavior: Bound
// KbKeyColors.qml — Settings → Keyboard → Key colours: static per-key RGB. Pick
// a brush, then click or drag across the board to paint; "Fill all" sets the
// base colour every unpainted key gets. Sending switches the keyboard from its
// effect to these colours (aulactl keys). "Read" pulls the stored colours back
// (USB only; the firmware scales them, so full ff reads back as a8).
import QtQuick
import "aulalayout.js" as L

Column {
    id: root
    required property var theme
    required property var kb
    spacing: 12

    property string brush: "#ffb347"
    property bool erase: false
    // a local draft while painting, flushed to settings a beat after the stroke
    property var draft: Object.assign({}, kb.cfg.keyColors)
    readonly property string base: kb.cfg.keyAll || "#000000"
    readonly property var fills: {
        var f = {};
        for (var i = 0; i < L.KEYS.length; i++) {
            var n = L.KEYS[i].n;
            f[n] = root.draft[n] || root.base;
        }
        return f;
    }
    readonly property int painted: Object.keys(root.draft).length

    Connections {
        target: root.kb
        function onKeysRead(colors) {
            root.draft = colors;
            root.kb.save({ keyColors: colors, keyAll: "#000000" });
        }
    }
    Timer { id: flush; interval: 350; onTriggered: root.kb.save({ keyColors: root.draft }) }

    function hit(name) {
        var d = Object.assign({}, root.draft);
        if (root.erase) delete d[name]; else d[name] = root.brush;
        root.draft = d;
        flush.restart();
    }

    KbHeading { theme: root.theme; text: "Brush"; note: "Click or drag across keys to paint them. Unpainted keys use the base colour." }
    Row {
        spacing: 14
        KbColor {
            theme: root.theme
            value: root.brush
            onPicked: (h) => { root.brush = h; root.erase = false; }
        }
    }
    Row {
        spacing: 6
        KbChip { theme: root.theme; icon: "brush"; text: "Paint"; on: !root.erase; onClicked: root.erase = false }
        KbChip { theme: root.theme; icon: "ink_eraser"; text: "Erase"; on: root.erase; onClicked: root.erase = true }
        Item { width: 10; height: 1 }
        KbChip {
            theme: root.theme
            icon: "format_color_fill"
            text: "Fill all with brush"
            onClicked: { root.draft = {}; root.kb.save({ keyColors: {}, keyAll: root.brush }); }
        }
        KbChip {
            theme: root.theme
            icon: "restart_alt"
            text: "Clear"
            onClicked: { root.draft = {}; root.kb.save({ keyColors: {}, keyAll: "#000000" }); }
        }
    }

    KbBoard {
        width: root.width
        theme: root.theme
        fills: root.fills
        paint: true
        onKeyHit: (name) => root.hit(name)
    }
    Text {
        text: root.painted + " painted · base " + root.base
        color: root.theme.textDim
        font.family: root.theme.mono
        font.pixelSize: root.theme.fsSmall
    }

    KbLevel {
        theme: root.theme
        label: "Brightness"
        value: root.kb.cfg.keyBrightness
        onPicked: (v) => root.kb.save({ keyBrightness: v })
    }

    Rectangle { width: root.width; height: 1; color: root.theme.divider }
    Row {
        spacing: 8
        DiskBtn {
            theme: root.theme
            primary: true
            icon: "send"
            text: "Send key colours"
            on: root.kb.connected && !root.kb.rainbowOn
            onClicked: { flush.stop(); root.kb.save({ keyColors: root.draft });
                         root.kb.sendKeyColors(root.kb.cfg.keyBrightness, root.base, root.draft); }
        }
        DiskBtn {
            theme: root.theme
            icon: "download"
            text: "Read from keyboard"
            on: root.kb.connected && root.kb.usb && !root.kb.rainbowOn
            onClicked: root.kb.readKeys()
        }
    }
}
