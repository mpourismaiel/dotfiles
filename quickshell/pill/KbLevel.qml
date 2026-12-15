pragma ComponentBehavior: Bound
// KbLevel.qml — a labelled row of numbered chips for a small integer range
// (brightness / speed 0–5, debounce 1–5, macro slot…). Emits picked(n).
import QtQuick

Row {
    id: root
    required property var theme
    property string label: ""
    property int value: 0
    property int from: 0
    property int to: 5
    property int labelWidth: 96
    property var labels: []            // chip texts, overriding the numbers
    signal picked(int value)
    spacing: 6

    Text {
        width: root.labelWidth
        anchors.verticalCenter: parent.verticalCenter
        text: root.label
        color: root.theme.text
        font.family: root.theme.family
        font.pixelSize: root.theme.fsSmall
    }
    Repeater {
        model: root.to - root.from + 1
        delegate: KbChip {
            required property int index
            readonly property int n: root.from + index
            theme: root.theme
            width: root.labels.length ? Math.max(30, implicitWidth) : 30
            mono: true
            text: root.labels.length ? "" + root.labels[index] : "" + n
            on: root.value === n
            onClicked: root.picked(n)
        }
    }
}
