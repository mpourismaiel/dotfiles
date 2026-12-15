pragma ComponentBehavior: Bound
// KbField.qml — a one-line mono text field for Settings → Keyboard. Tagged
// "pillKbInput" so the pill grabs the keyboard while it has focus. Seeds from
// `value` whenever it isn't being edited; emits edited(text) on every change
// and committed(text) on Enter / focus loss.
import QtQuick

Rectangle {
    id: root
    required property var theme
    property string value: ""
    property string placeholder: ""
    property bool bad: false
    property alias input: inp
    signal edited(string text)
    signal committed(string text)

    implicitWidth: 200
    implicitHeight: 28
    radius: theme.radiusBtn
    color: theme.row
    border.width: 1
    border.color: root.bad ? theme.danger : (inp.activeFocus ? theme.accent : theme.border)

    function _seed() { if (!inp.activeFocus && inp.text !== root.value) inp.text = root.value; }
    onValueChanged: _seed()
    Component.onCompleted: _seed()

    TextInput {
        id: inp
        objectName: "pillKbInput"
        anchors.fill: parent
        anchors.leftMargin: 9
        anchors.rightMargin: 9
        verticalAlignment: TextInput.AlignVCenter
        color: root.theme.text
        font.family: root.theme.mono
        font.pixelSize: root.theme.fsSmall
        clip: true
        selectByMouse: true
        selectionColor: root.theme.accentDim
        onTextEdited: root.edited(text)
        onAccepted: { root.committed(text); focus = false; }
        onActiveFocusChanged: if (!activeFocus) { root.committed(text); root._seed(); }
        Keys.onEscapePressed: { text = root.value; focus = false; }
        Text {
            anchors.fill: parent
            verticalAlignment: Text.AlignVCenter
            visible: inp.text.length === 0
            text: root.placeholder
            color: root.theme.faint
            font: inp.font
            elide: Text.ElideRight
        }
    }
}
