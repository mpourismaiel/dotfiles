pragma ComponentBehavior: Bound
// KbCapture.qml — "press a key" box for Settings → Keyboard. Click it, then
// press a key: it maps Qt's key to the aulactl key name. Two modes:
//   single (default) → captured(name, mods) once, then lets go of focus
//   record           → stepped(name, down, ms) for every press/release, with
//                      the ms since the previous event (the macro recorder);
//                      Esc is passed through as a key — click Stop to end.
// Tagged "pillKbInput" so the pill grabs the keyboard while it listens.
import QtQuick

Rectangle {
    id: root
    required property var theme
    property bool record: false
    property string idleText: record ? "Record" : "Press to capture"
    readonly property bool listening: sink.activeFocus
    signal captured(string name, var mods)
    signal stepped(string name, bool down, int ms)
    signal stopped()

    implicitWidth: label.implicitWidth + 40
    implicitHeight: 28
    radius: theme.radiusBtn
    color: listening ? theme.accentSoft : (ma.containsMouse ? theme.rowHi : "transparent")
    border.width: 1
    border.color: listening ? theme.accent : theme.borderStrong

    function stop() { sink.focus = false; }

    // Qt key → aulactl key name ("" = not representable)
    function nameFor(e) {
        var k = e.key;
        if (k >= Qt.Key_A && k <= Qt.Key_Z) return String.fromCharCode(97 + k - Qt.Key_A);
        if (k >= Qt.Key_0 && k <= Qt.Key_9) return String.fromCharCode(48 + k - Qt.Key_0);
        if (k >= Qt.Key_F1 && k <= Qt.Key_F12) return "f" + (k - Qt.Key_F1 + 1);
        if (k >= Qt.Key_F13 && k <= Qt.Key_F24) return "0x" + (0x68 + k - Qt.Key_F13).toString(16);
        var right = e.nativeScanCode === 97 || e.nativeScanCode === 62 || e.nativeScanCode === 108 || e.nativeScanCode === 134;
        switch (k) {
        case Qt.Key_Escape: return "esc";
        case Qt.Key_Tab: case Qt.Key_Backtab: return "tab";
        case Qt.Key_Backspace: return "backspace";
        case Qt.Key_Return: case Qt.Key_Enter: return "enter";
        case Qt.Key_Delete: return "delete";
        case Qt.Key_Insert: return "0x49";
        case Qt.Key_Home: return "0x4a";
        case Qt.Key_End: return "end";
        case Qt.Key_PageUp: return "pageup";
        case Qt.Key_PageDown: return "pagedown";
        case Qt.Key_Left: return "left";
        case Qt.Key_Right: return "right";
        case Qt.Key_Up: return "up";
        case Qt.Key_Down: return "down";
        case Qt.Key_Space: return "space";
        case Qt.Key_Minus: case Qt.Key_Underscore: return "minus";
        case Qt.Key_Equal: case Qt.Key_Plus: return "equal";
        case Qt.Key_BracketLeft: case Qt.Key_BraceLeft: return "lbracket";
        case Qt.Key_BracketRight: case Qt.Key_BraceRight: return "rbracket";
        case Qt.Key_Backslash: case Qt.Key_Bar: return "backslash";
        case Qt.Key_Semicolon: case Qt.Key_Colon: return "semicolon";
        case Qt.Key_Apostrophe: case Qt.Key_QuoteDbl: return "quote";
        case Qt.Key_QuoteLeft: case Qt.Key_AsciiTilde: return "grave";
        case Qt.Key_Comma: case Qt.Key_Less: return "comma";
        case Qt.Key_Period: case Qt.Key_Greater: return "period";
        case Qt.Key_Slash: case Qt.Key_Question: return "slash";
        case Qt.Key_CapsLock: return "capslock";
        case Qt.Key_Print: return "0x46";
        case Qt.Key_ScrollLock: return "0x47";
        case Qt.Key_Pause: return "0x48";
        case Qt.Key_Menu: return "0x65";
        case Qt.Key_Exclam: return "1";
        case Qt.Key_At: return "2";
        case Qt.Key_NumberSign: return "3";
        case Qt.Key_Dollar: return "4";
        case Qt.Key_Percent: return "5";
        case Qt.Key_AsciiCircum: return "6";
        case Qt.Key_Ampersand: return "7";
        case Qt.Key_Asterisk: return "8";
        case Qt.Key_ParenLeft: return "9";
        case Qt.Key_ParenRight: return "0";
        case Qt.Key_Control: return right ? "rctrl" : "lctrl";
        case Qt.Key_Shift: return right ? "rshift" : "lshift";
        case Qt.Key_Alt: return "lalt";
        case Qt.Key_AltGr: return "ralt";
        case Qt.Key_Meta: case Qt.Key_Super_L: return "lwin";
        case Qt.Key_Super_R: return "rwin";
        }
        return "";
    }
    function modsOf(e) {
        var m = [];
        if (e.modifiers & Qt.ControlModifier) m.push("ctrl");
        if (e.modifiers & Qt.ShiftModifier) m.push("shift");
        if (e.modifiers & Qt.AltModifier) m.push("alt");
        if (e.modifiers & Qt.MetaModifier) m.push("win");
        return m;
    }
    readonly property var _modKeys: [Qt.Key_Control, Qt.Key_Shift, Qt.Key_Alt, Qt.Key_AltGr, Qt.Key_Meta, Qt.Key_Super_L, Qt.Key_Super_R]

    property real _last: 0
    Item {
        id: sink
        objectName: "pillKbInput"
        onActiveFocusChanged: { root._last = 0; if (!activeFocus && root.record) root.stopped(); }
        Keys.onPressed: (e) => {
            e.accepted = true;
            if (e.isAutoRepeat) return;
            var n = root.nameFor(e);
            if (!root.record) {
                if (e.key === Qt.Key_Escape && e.modifiers === Qt.NoModifier) { sink.focus = false; return; }
                // a bare modifier press waits for the real key, unless released alone
                if (root._modKeys.indexOf(e.key) >= 0) return;
                if (n === "") return;
                root.captured(n, root.modsOf(e));
                sink.focus = false;
                return;
            }
            if (n === "") return;
            var now = Date.now();
            root.stepped(n, true, root._last ? now - root._last : 0);
            root._last = now;
        }
        Keys.onReleased: (e) => {
            e.accepted = true;
            if (e.isAutoRepeat) return;
            var n = root.nameFor(e);
            if (!root.record) {
                // a modifier pressed and released on its own → capture the modifier key itself
                if (root._modKeys.indexOf(e.key) >= 0 && n !== "") { root.captured(n, []); sink.focus = false; }
                return;
            }
            if (n === "") return;
            var now = Date.now();
            root.stepped(n, false, root._last ? now - root._last : 0);
            root._last = now;
        }
    }

    Row {
        anchors.centerIn: parent
        spacing: 6
        MSym {
            anchors.verticalCenter: parent.verticalCenter
            icon: root.record ? (root.listening ? "stop_circle" : "radio_button_checked") : "keyboard"
            size: 14
            color: root.listening || root.record ? root.theme.accent : root.theme.textDim
        }
        Text {
            id: label
            anchors.verticalCenter: parent.verticalCenter
            text: root.listening ? (root.record ? "Recording — click to stop" : "Press a key…") : root.idleText
            color: root.listening ? root.theme.accent : root.theme.text
            font.family: root.theme.family
            font.pixelSize: root.theme.fsSmall
        }
    }
    MouseArea {
        id: ma
        anchors.fill: parent
        hoverEnabled: true
        cursorShape: Qt.PointingHandCursor
        onClicked: if (root.listening) sink.focus = false; else sink.forceActiveFocus()
    }
}
