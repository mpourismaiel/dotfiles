pragma ComponentBehavior: Bound
// KbMacros.qml — Settings → Keyboard → Macros: up to 100 macros, each a line of
// aulactl steps (`a` tap, `+a` press, `-a` release, `mouse:left` click, `50ms`
// pause after the previous step). Type them, or hit Record and play the keys —
// presses, releases and the pauses between them are written out for you.
// Send replaces every macro on the keyboard; a key plays macro N once it is
// remapped to `macro:N` (Remap tab → Macro).
import QtQuick

Column {
    id: root
    required property var theme
    required property var kb
    spacing: 12
    readonly property var list: kb.cfg.macros || []

    function setList(l) { root.kb.save({ macros: l }); }
    function setAt(i, text) {
        var l = root.list.slice();
        l[i] = text;
        root.setList(l);
    }

    // recorded events → step string: "+a" then "-a" with no real pause → "a";
    // a pause ≥ 10 ms becomes "Nms" after the step it follows (rounded to 10 ms)
    function render(evs) {
        var out = [];
        for (var i = 0; i < evs.length; i++) {
            var e = evs[i];
            if (i > 0 && e.ms >= 15) out.push(Math.round(e.ms / 10) * 10 + "ms");
            var nx = evs[i + 1];
            if (e.down && nx && !nx.down && nx.name === e.name && nx.ms < 15) {
                out.push(e.name);
                i++;
                continue;
            }
            out.push((e.down ? "+" : "-") + e.name);
        }
        return out.join(" ");
    }

    KbHeading {
        theme: root.theme
        text: "Macros"
        note: "Steps: a taps a key · +a presses · -a releases · mouse:left / right / middle clicks · 50ms pauses "
            + "after the previous step (10 ms minimum). Example: +lshift a 30ms -lshift"
    }

    Repeater {
        model: root.list.length
        delegate: Row {
            id: mrow
            required property int index
            property var evs: []
            spacing: 8
            Text {
                width: 30
                anchors.verticalCenter: parent.verticalCenter
                text: "M" + mrow.index
                color: root.theme.accent
                font.family: root.theme.mono
                font.pixelSize: root.theme.fsNormal
            }
            KbField {
                width: root.width - 30 - rec.width - del.width - 24
                theme: root.theme
                value: root.list[mrow.index] || ""
                placeholder: "+lctrl c -lctrl"
                onCommitted: (t) => { if (t !== root.list[mrow.index]) root.setAt(mrow.index, t.trim()); }
            }
            KbCapture {
                id: rec
                theme: root.theme
                record: true
                onStepped: (name, down, ms) => {
                    mrow.evs = mrow.evs.concat([{ name: name, down: down, ms: ms }]);
                    root.setAt(mrow.index, root.render(mrow.evs));
                }
                onListeningChanged: if (listening) mrow.evs = []
            }
            Rectangle {
                id: del
                width: 28; height: 28
                radius: root.theme.radiusBtn
                color: delMa.containsMouse ? root.theme.rowHi : "transparent"
                MSym { anchors.centerIn: parent; icon: "delete"; size: 16; color: delMa.containsMouse ? root.theme.danger : root.theme.textDim }
                MouseArea {
                    id: delMa
                    anchors.fill: parent
                    hoverEnabled: true
                    cursorShape: Qt.PointingHandCursor
                    onClicked: { var l = root.list.slice(); l.splice(mrow.index, 1); root.setList(l); }
                }
            }
        }
    }
    Text {
        visible: root.list.length === 0
        text: "No macros yet."
        color: root.theme.textDim
        font.family: root.theme.family
        font.pixelSize: root.theme.fsSmall
    }
    KbChip {
        theme: root.theme
        icon: "add"
        text: "Add macro"
        enabled_: root.list.length < 100
        onClicked: root.setList(root.list.concat([""]))
    }

    Rectangle { width: root.width; height: 1; color: root.theme.divider }
    Row {
        spacing: 8
        DiskBtn {
            theme: root.theme
            primary: true
            icon: "send"
            text: "Send macros"
            on: root.kb.connected
            onClicked: root.kb.sendMacros(root.list.filter((m) => m.trim() !== ""))
        }
    }
    Text {
        width: root.width
        wrapMode: Text.WordWrap
        text: "Sending replaces every macro stored on the keyboard. Empty lines are skipped, "
            + "so later macros move up — check your Macro remaps after deleting one."
        color: root.theme.textDim
        font.family: root.theme.family
        font.pixelSize: root.theme.fsSmall
    }
}
