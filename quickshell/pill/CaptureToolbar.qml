// CaptureToolbar.qml — Sidecar follows the selection inside the same keyboard surface.
pragma ComponentBehavior: Bound
import QtQuick
import QtQuick.Layouts

Item {
    id: bar
    required property var theme
    required property var state
    required property var editor
    property string popup: ""
    readonly property rect crop: state.region
    readonly property bool full: crop.width >= width - 1 && crop.height >= height - 1
    readonly property bool choosing: state.mode === "selecting"
    readonly property bool tiny: width < tools.width + actions.width + theme.orbitPad * 2
    readonly property int pad: theme.orbitGap
    readonly property real mid: crop.x + crop.width / 2
    readonly property real panelHeight: tools.height + (tiny ? actions.height + pad : 0)
    readonly property real below: crop.y + crop.height + theme.orbitPad
    readonly property real above: crop.y - panelHeight - theme.orbitPad
    readonly property real homeY: below + panelHeight + pad < height ? below
        : above > header.y + header.height + pad ? above : height - panelHeight - theme.orbitPad
    property real freeX: -1
    property real freeY: -1
    function choose(tool) {
        bar.editor.forceActiveFocus();
        state.selected = null;
        state.tool = tool;
        popup = "";
    }
    function resetPosition() { freeX = -1; freeY = -1; popup = ""; }
    function clamp(v, size, limit) { return Math.max(pad, Math.min(v, limit - size - pad)); }
    Connections {
        target: bar.state
        function onModeChanged() { bar.resetPosition(); }
    }
    component Button: InkButton {
        theme: bar.theme
        implicitHeight: bar.theme.inkButton
    }
    component Tool: Button {
        required property var modelData
        icon: modelData[1]
        hint: modelData[2]
        checked: bar.state.tool === modelData[0]
        onTriggered: bar.choose(modelData[0])
    }
    component Island: Rectangle {
        radius: height / 2
        color: bar.theme.bg
        // Consume clicks in the padding as well as over tools.
        MouseArea { anchors.fill: parent; z: -1 }
    }
    component Line: Rectangle {
        width: 1; height: bar.theme.orbitToolIcon
        color: bar.theme.border
        anchors.verticalCenter: parent.verticalCenter
    }

    Island {
        id: header
        anchors.horizontalCenter: parent.horizontalCenter
        y: bar.theme.orbitPad
        width: modes.implicitWidth + bar.pad * 2
        height: modes.implicitHeight + bar.pad * 2
        visible: !bar.editor._dragging
        Row {
            id: modes
            anchors.centerIn: parent
            spacing: bar.pad
            Button {
                icon: "crop"; label: "Region"; hint: "Redraw region (R)"
                checked: bar.choosing || !bar.full
                onTriggered: bar.state.reselectRegion()
            }
            Button {
                icon: "screen"; label: "Screen"; checked: bar.full && !bar.choosing
                onTriggered: bar.state.selectFullScreen()
            }
            Button {
                icon: "refresh"; label: "Last area"
                enabled: bar.state.lastArea.width > 1
                onTriggered: bar.editor.restoreArea()
            }
            Line {}
            Button { icon: "close"; hint: "Cancel (Esc)"; onTriggered: bar.state.cancel() }
        }
    }
    Rectangle {
        visible: bar.editor.showRegion && !bar.full
        width: measure.implicitWidth + bar.theme.orbitPad
        height: bar.theme.orbitControl
        radius: height / 2
        color: bar.theme.bg
        x: bar.clamp(bar.mid - width / 2, width, bar.width)
        y: bar.crop.y > height + bar.pad * 2 ? bar.crop.y - height - bar.pad : bar.crop.y + bar.pad
        Text {
            id: measure
            anchors.centerIn: parent
            text: Math.round(bar.crop.width * (bar.state.frozenW || bar.width) / Math.max(1, bar.width))
                + " × " + Math.round(bar.crop.height * (bar.state.frozenH || bar.height) / Math.max(1, bar.height))
            color: bar.theme.text
            font.family: bar.theme.orbitSans
            font.pixelSize: bar.theme.orbitCaption
        }
    }
    Item {
        id: sidecar
        width: bar.tiny ? Math.max(tools.width, actions.width) : tools.width + bar.pad + actions.width
        height: bar.panelHeight
        visible: !bar.choosing && !bar.editor._dragging
        x: bar.clamp(bar.freeX < 0 ? bar.mid - width / 2 : bar.freeX, width, bar.width)
        y: bar.clamp(bar.freeY < 0 ? bar.homeY : bar.freeY, height, bar.height)
        Island {
            id: tools
            width: line.implicitWidth + bar.pad * 2
            height: line.implicitHeight + bar.pad * 2
            Row {
                id: line
                anchors.centerIn: parent
                Item {
                    width: bar.theme.orbitToolIcon; height: bar.theme.inkButton
                    OrbitIcon { anchors.centerIn: parent; theme: bar.theme; name: "drag"; color: bar.theme.textDim }
                    MouseArea {
                        anchors.fill: parent
                        cursorShape: Qt.SizeAllCursor
                        property point start
                        onPressed: e => start = mapToItem(sidecar, e.x, e.y)
                        onPositionChanged: e => {
                            const p = mapToItem(bar, e.x, e.y);
                            bar.freeX = Math.max(0, p.x - start.x);
                            bar.freeY = Math.max(0, p.y - start.y);
                        }
                        onDoubleClicked: bar.resetPosition()
                    }
                }
                Repeater {
                    model: [["select","cursor","Move crop or annotation (V)"],["freehand","pen","Pen (P)"],
                        ["arrow","arrow","Arrow (A)"],["rect","rect","Rectangle"],["text","text","Text (T)"]]
                    Tool {}
                }
                Button {
                    hint: "Numbered marker (N)"
                    checked: bar.state.tool === "number"
                    onTriggered: bar.choose("number")
                    Rectangle {
                        anchors.centerIn: parent
                        color: bar.state.strokeColor
                        width: bar.theme.orbitToolIcon + bar.theme.orbitInset
                        height: width; radius: width / 2
                        Text { anchors.centerIn: parent; font.family: bar.theme.orbitSans; font.pixelSize: bar.theme.orbitCaption; font.bold: true; color: bar.state.strokeColor.hslLightness > 0.58 ? bar.theme.orbitLightInk : bar.theme.orbitPaper; text: bar.state.nextNumber }
                    }
                }
                Button { icon: "dots"; hint: "More tools"; checked: bar.popup === "more"; onTriggered: bar.popup = checked ? "" : "more" }
                Line {}
                Button {
                    hint: "Colour and style"
                    checked: bar.popup === "style"
                    onTriggered: bar.popup = checked ? "" : "style"
                    Rectangle { anchors.centerIn: parent; width: bar.theme.orbitIcon; height: width; radius: width / 2; color: bar.state.curColor; border.width: 1; border.color: bar.theme.textDim }
                }
                Line {}
                Button { icon: "undo"; hint: "Undo (Ctrl+Z)"; enabled: bar.state.canUndo; onTriggered: bar.state.undoRequested() }
                Button { icon: "redo"; hint: "Redo (Ctrl+Shift+Z)"; enabled: bar.state.canRedo; onTriggered: bar.state.redoRequested() }
            }
        }
        Island {
            id: actions
            x: bar.tiny ? (sidecar.width - width) / 2 : tools.width + bar.pad
            y: bar.tiny ? tools.height + bar.pad : 0
            width: finish.implicitWidth + bar.pad * 2
            height: finish.implicitHeight + bar.pad * 2
            Row {
                id: finish
                anchors.centerIn: parent
                enabled: !bar.state.busy
                Button { icon: "board"; label: "Board"; hint: "Open on a new whiteboard page (Ctrl+B)"; onTriggered: bar.state.boardRequested() }
                Button { icon: "download"; hint: "Save PNG (Ctrl+S)"; onTriggered: bar.state.requestSave() }
                Button { icon: "copy"; label: "Copy"; hint: "Copy (Ctrl+C)"; prominent: true; onTriggered: bar.state.requestCopy() }
            }
        }
        Island {
            visible: bar.popup !== ""
            radius: bar.theme.inkPanel
            width: panel.implicitWidth + bar.theme.orbitPad
            height: panel.implicitHeight + bar.theme.orbitPad
            x: Math.max(0, (tools.width - width) / 2)
            y: sidecar.y > height + header.height + bar.theme.orbitPad * 2 ? -height - bar.pad : sidecar.height + bar.pad
            Column {
                id: panel
                anchors.centerIn: parent
                spacing: bar.pad
                Row {
                    visible: bar.popup === "more"
                    Repeater {
                        model: [["marker","mark","Highlighter"],["line","line","Line"],["rectFill","fill","Filled rectangle"],["erase","erase","Eraser (E)"]]
                        Tool {}
                    }
                    Button { icon: "clear"; hint: "Delete selection"; enabled: !!bar.state.selected; onTriggered: bar.state.deleteSelected() }
                    Button { icon: "refresh"; label: "Clear"; onTriggered: { bar.editor.clearScene(); bar.popup = ""; } }
                }
                Row {
                    visible: bar.popup === "style"
                    spacing: bar.pad
                    Repeater {
                        model: bar.state.palette
                        Button {
                            required property string modelData
                            hint: "Use " + modelData; checked: bar.state.curColor.toString() === modelData
                            onTriggered: bar.state.pickColor(modelData)
                            Rectangle { anchors.centerIn: parent; width: bar.theme.orbitToolIcon; height: width; radius: width / 2; color: parent.modelData; border.width: 1; border.color: bar.theme.textDim }
                        }
                    }
                }
                Row {
                    visible: bar.popup === "style"
                    Button { icon: "minus"; hint: "Smaller"; onTriggered: bar.adjust(-1) }
                    Button { enabled: false; label: (bar.state.attrHasFont ? bar.state.curFont : bar.state.curWidth) + " px" }
                    Button { icon: "plus"; hint: "Larger"; onTriggered: bar.adjust(1) }
                    Button { visible: !!bar.state.selected && bar.state.attrIsRect; icon: "fill"; label: "Fill"; checked: bar.state.curFilled; onTriggered: bar.state.toggleFill() }
                }
                Row {
                    visible: bar.popup === "style" && bar.state.attrIsRect && !!bar.state.selected && bar.state.curFilled
                    Repeater {
                        model: bar.state.palette
                        Button {
                            required property string modelData
                            hint: "Fill " + modelData
                            onTriggered: bar.state.pickFill(modelData)
                            Rectangle { anchors.centerIn: parent; width: bar.theme.orbitToolIcon; height: width; radius: bar.theme.orbitInset; color: parent.modelData }
                        }
                    }
                }
            }
        }
    }
    function adjust(d) {
        if (state.attrHasFont) state.pickFont(Math.max(8, Math.min(128, state.curFont + d * 2)));
        else state.pickWidth(Math.max(1, Math.min(32, state.curWidth + d)));
    }
    Rectangle {
        visible: !!bar.state.problem || (bar.choosing && !bar.editor._dragging)
        anchors.centerIn: parent
        color: bar.theme.bg; radius: height / 2
        width: help.implicitWidth + bar.theme.orbitPad * 2
        height: bar.theme.inkHeader
        Text { id: help; anchors.centerIn: parent; text: bar.state.problem || "Drag to select an area"; color: bar.theme.text; font.family: bar.theme.orbitSans; font.pixelSize: bar.theme.orbitText }
    }
}
