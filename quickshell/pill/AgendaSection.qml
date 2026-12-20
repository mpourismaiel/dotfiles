// AgendaSection.qml — section title, optional count and trailing calendar actions.
pragma ComponentBehavior: Bound
import QtQuick
import QtQuick.Layouts

RowLayout {
    id: root
    required property var theme
    required property string title
    property int count: 0
    property color ink: theme.text
    default property alias actions: buttons.data
    spacing: theme.orbitGap
    height: Math.max(implicitHeight, theme.orbitControl)

    Text {
        text: root.title
        font.family: root.theme.orbitSerif
        font.pixelSize: root.theme.orbitSectionTitle
        color: root.ink
    }
    Text {
        visible: root.count > 0
        text: root.count
        color: root.theme.textDim
        font.family: root.theme.orbitSans
        font.pixelSize: root.theme.orbitCaption
    }
    Item { Layout.fillWidth: true }
    Row { id: buttons; spacing: root.theme.orbitGap }
}
