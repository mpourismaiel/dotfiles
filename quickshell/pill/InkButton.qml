// InkButton.qml — labelled or icon action shared by the editor and drawing board.
import QtQuick
import QtQuick.Controls as Controls

OrbitButton {
    id: button
    property string hint: label
    accessibleName: hint
    quiet: true
    implicitHeight: theme.inkButton
    opacity: enabled ? 1 : 0.35
    HoverHandler { id: pointer }
    Controls.ToolTip.visible: pointer.hovered && hint.length > 0 && hint !== label
    Controls.ToolTip.delay: theme.inkTooltipDelay
    Controls.ToolTip.text: hint
}
