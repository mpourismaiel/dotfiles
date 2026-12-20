// BoardView.qml — Slate and Trace share one viewport, document and tool palette.
pragma ComponentBehavior: Bound
import QtQuick
import QtQuick.Layouts
import Quickshell

FocusScope {
    id: board
    required property var theme
    required property var book
    required property var host
    signal grabRequested()
    property bool pagesShown: true
    property bool palette: false
    property bool rename: false
    property bool preview: false
    property bool busy: false
    property string kind: ""
    property string message: ""
    property var frame: ({})
    property string result: ""
    property int pixelsW: 0
    property int pixelsH: 0
    readonly property bool compact: width < theme.boardMinWidth + theme.boardRail
    readonly property bool sidebar: pagesShown && !compact
    readonly property bool overPhoto: !!book.photo && book.page.showPhoto
    readonly property int rail: sidebar ? theme.boardRail : 0
    readonly property real dpr: host.windowHost.screen?.devicePixelRatio || 1
    focus: true

    function saveViewport() { if (book.page) pad.remember(); }
    function restore() { pad.restore(); }
    function closePreview() { preview=false; palette=false; rename=false; result=""; }
    function importImage(path,w,h) {
        saveViewport();
        closePreview();
        book.trace=false;
        book.add(path,w,h);
        pad.restore();
        Qt.callLater(() => pad.fit());
    }
    function changePage(i) {
        saveViewport();
        if (i < 0) book.add(); else book.select(i);
        pad.restore(); palette=false; rename=false;
        Qt.callLater(() => pages.positionViewAtIndex(book.index,ListView.Contain));
    }
    function setSurface(trace) { book.trace=trace; book.save(); palette=false; }
    function announce(text) { message=text; clearMessage.restart(); }
    Timer { id: clearMessage; interval: board.theme.orbitMotion * 12; onTriggered: board.message="" }

    function run(request) {
        busy=true;
        message="";
        job.run(request);
    }
    function openPreview() {
        if (busy || !book.page || pad.width < 1 || pad.height < 1) return;
        closePreview();
        const start = pad.mapToItem(host,0,0);
        frame = {view:pad.view(), pixels:[Math.round(pad.width*dpr),Math.round(pad.height*dpr)],
            area:[start.x/host.width,start.y/host.height,pad.width/host.width,pad.height/host.height],
            marks:book.marks,photo:overPhoto ? book.photo : null,photoAlpha:pad.photoAlpha,paper:String(theme.boardPaper)};
        kind = book.trace ? "both" : "slate";
        busy = true;
        if (book.trace) grabRequested();
        else render(kind);
    }
    function takePhoto() { run(Object.assign({},frame,{op:"grab",kind})); }
    function render(which) {
        kind=which;
        const options=Object.assign({},frame,{op:"preview",kind:which});
        if (which==="whole") {
            const box=book.bounds(false);
            options.kind="slate";
            if (box) {
                const gap=theme.orbitPad/pad.zoom;
                options.view=[box[0]-gap,box[1]-gap,box[2]+gap*2,box[3]+gap*2];
                const scale=Math.max(pad.zoom*dpr, Math.min(1, 4096/Math.max(box[2],box[3])));
                options.pixels=[Math.max(1,Math.round(options.view[2]*scale)),Math.max(1,Math.round(options.view[3]*scale))];
            }
        }
        run(options);
    }
    function finish(op) {
        if (busy || !result) return;
        run({op,file:Quickshell.env("HOME")+"/Pictures/Screenshots/Board_"+Date.now()+".png"});
    }
    StudioJob {
        id: job
        onFinished: reply => {
            const op = job.request.op;
            board.host.shutter=false;
            board.busy=false;
            if (!reply.ok) {
                if (op==="preview" || op==="grab") board.result="";
                board.announce(reply.error);
                return;
            }
            if (op==="copy" || op==="save") board.announce(op==="copy" ? "PNG copied" : "Saved to Pictures/Screenshots");
            else if (op==="page") {
                board.importImage(reply.path,board.pixelsW,board.pixelsH);
                board.announce("Captured on a new page");
            } else {
                board.pixelsW=reply.width; board.pixelsH=reply.height;
                board.result="file://"+reply.path+"#"+Date.now();
                board.preview=true;
            }
        }
    }
    Keys.onPressed: e => {
        const ctrl = !!(e.modifiers & Qt.ControlModifier);
        if (e.key === Qt.Key_Escape) {
            if (board.preview || board.palette || board.rename) board.closePreview();
            else board.host.dismiss();
        } else if (ctrl && (e.key===Qt.Key_C || e.key===Qt.Key_S)) {
            if (board.preview) board.finish(e.key===Qt.Key_C ? "copy" : "save");
            else board.openPreview();
        } else if (board.preview || board.busy) return;
        else if (ctrl && (e.key===Qt.Key_Z || e.key===Qt.Key_Y)) board.book.undo(e.key===Qt.Key_Y || !!(e.modifiers & Qt.ShiftModifier));
        else if (ctrl && e.key===Qt.Key_N) board.changePage(-1);
        else if (e.key===Qt.Key_Space) pad.space=true;
        else if (e.key===Qt.Key_PageUp) board.changePage(Math.max(0,board.book.index-1));
        else if (e.key===Qt.Key_PageDown) board.changePage(Math.min(board.book.pages.length-1,board.book.index+1));
        else return;
        e.accepted=true;
    }
    Keys.onReleased: e => { if (e.key===Qt.Key_Space && !e.isAutoRepeat) pad.space=false; }
    onActiveFocusChanged: if (!activeFocus) pad.space=false

    component Tool: InkButton { theme: board.theme }
    component Label: Text {
        font.family: board.theme.orbitSans
        font.pixelSize: board.theme.orbitText
        color: board.theme.text
        elide: Text.ElideRight
        textFormat: Text.PlainText
    }
    component FrameDrag: MouseArea {
        property bool resize: false
        property point start
        property rect frameRect
        cursorShape: resize ? Qt.SizeFDiagCursor : Qt.SizeAllCursor
        onPressed: e => {
            start = mapToItem(board.host,e.x,e.y);
            frameRect = Qt.rect(board.x,board.y,board.width,board.height);
        }
        onPositionChanged: e => {
            if (board.host.maximized) return;
            const p = mapToItem(board.host,e.x,e.y);
            const dx = p.x-start.x, dy = p.y-start.y;
            if (resize) board.host.resizeFrame(frameRect.x,frameRect.y,frameRect.width+dx,frameRect.height+dy);
            else {
                board.host.frameX=Math.max(0,Math.min(board.host.width-board.width,frameRect.x+dx));
                board.host.frameY=Math.max(0,Math.min(board.host.height-board.height,frameRect.y+dy));
            }
        }
        onReleased: board.host.remember()
    }
    Rectangle {
        id: header
        width: parent.width
        height: board.theme.inkHeader
        topLeftRadius: board.theme.inkPanel
        topRightRadius: topLeftRadius
        color: board.theme.bg
        FrameDrag { anchors.fill: parent }
        RowLayout {
            anchors.fill: parent
            anchors.leftMargin: board.theme.orbitGapWide
            anchors.rightMargin: board.theme.orbitGapWide
            spacing: board.theme.orbitInset
            OrbitIcon { name: "drag"; theme: board.theme; color: board.theme.textDim }
            Tool {
                visible: !board.compact
                icon: "margin"; hint: "Toggle pages"
                onTriggered: board.pagesShown = !board.pagesShown
            }
            Label {
                visible: !board.rename
                Layout.maximumWidth: board.compact ? board.theme.orbitConnection : board.theme.boardRail
                text: board.book.page?.title || "Whiteboard"
                font.weight: Font.DemiBold
                TapHandler {
                    onTapped: {
                        board.rename=true;
                        titleEdit.text=board.book.page.title;
                        titleEdit.forceActiveFocus(); titleEdit.selectAll();
                    }
                }
            }
            TextInput {
                id: titleEdit
                visible: board.rename
                Layout.preferredWidth: board.compact ? board.theme.orbitConnection : board.theme.boardRail
                clip: true
                maximumLength: 45
                color: board.theme.accent
                font.family: board.theme.orbitSans
                font.pixelSize: board.theme.orbitText
                selectByMouse: true
                onEditingFinished: {
                    if (board.rename && text.trim()) board.book.replace({title:text.trim()});
                    board.rename=false;
                    board.forceActiveFocus();
                }
                Keys.onEscapePressed: { board.rename=false; board.forceActiveFocus(); }
            }
            Label {
                visible: board.width > board.theme.boardRail * 5
                Layout.maximumWidth: board.theme.boardRail
                text: board.book.status
                font.pixelSize: board.theme.orbitCaption
                color: board.theme.textDim
            }
            Item { Layout.fillWidth: true }
            Rectangle {
                implicitWidth: surfaces.implicitWidth + board.theme.orbitInset*2
                implicitHeight: board.theme.inkButton
                radius: height/2; color: board.theme.boardPaper
                Row {
                    id: surfaces
                    anchors.centerIn: parent
                    Tool { label: "Slate"; icon: board.compact ? "" : "board"; implicitHeight: board.theme.orbitControl; checked: !board.book.trace; onTriggered: board.setSurface(false) }
                    Tool { label: "Trace"; icon: board.compact ? "" : "trace"; implicitHeight: board.theme.orbitControl; checked: board.book.trace; onTriggered: board.setSurface(true) }
                }
            }
            Item { Layout.fillWidth: true }
            Tool {
                visible: !!board.book.photo
                checked: board.overPhoto
                icon: "eye"; hint: checked ? "Hide screenshot" : "Show screenshot"
                onTriggered: board.book.replace({showPhoto:!board.overPhoto})
            }
            Tool {
                icon: "clear"; label: board.compact ? "" : "Clear"
                hint: "Clear ink on this page"
                enabled: board.book.marks.length > 0
                onTriggered: { board.book.clear(); board.announce("Ink cleared · Ctrl+Z to undo"); }
            }
            Tool { icon: "full"; hint: "Maximize or restore"; onTriggered: board.host.maximized=!board.host.maximized }
            Tool { icon: "close"; hint: "Hide board (Esc)"; onTriggered: board.host.dismiss() }
        }
    }

    Rectangle {
        id: shelf
        visible: board.sidebar
        width: board.rail; y: header.height; height: pad.height
        color: board.theme.bg
        Label { anchors.left: parent.left; anchors.leftMargin: board.theme.orbitButtonPad; y: board.theme.orbitGapWide; text: "Pages"; color: board.theme.textDim }
        Tool { anchors.right: parent.right; icon: "plus"; hint: "Add page (Ctrl+N)"; onTriggered: board.changePage(-1) }
        ListView {
            id: pages
            anchors.fill: parent
            anchors.margins: board.theme.orbitButtonPad
            anchors.topMargin: board.theme.orbitRowHeight
            clip: true
            spacing: board.theme.orbitGapWide
            model: board.book.pages
            currentIndex: board.book.index
            delegate: Item {
                id: card
                required property var modelData
                required property int index
                width: pages.width
                height: thumb.height + board.theme.orbitControl
                Rectangle {
                    id: thumb
                    width: parent.width
                    height: width * 0.57
                    radius: board.theme.orbitGap
                    color: board.theme.row
                    border.width: card.index===board.book.index ? 2 : 0
                    border.color: board.theme.accent
                    BoardArt {
                        anchors.fill: parent; anchors.margins: board.theme.orbitInset
                        page: card.modelData; theme: board.theme
                        zoom: page.zoom*Math.min(width/Math.max(1,pad.width), height/Math.max(1,pad.height))
                    }
                }
                Label {
                    y: thumb.height + board.theme.orbitGap
                    width: parent.width
                    font.pixelSize: board.theme.orbitCaption
                    color: card.index===board.book.index ? board.theme.accent : board.theme.text
                    text: (card.index+1) + ". " + card.modelData.title
                }
                HoverHandler { cursorShape: Qt.PointingHandCursor }
                TapHandler { onTapped: board.changePage(card.index) }
            }
        }
    }

    Rectangle {
        x: pad.x; y: pad.y; width: pad.width; height: pad.height
        color: board.theme.boardPaper
        opacity: board.book.trace ? 0 : 1
        Behavior on opacity { NumberAnimation { duration: board.theme.orbitFast } }
    }
    BoardCanvas {
        id: pad
        x: board.rail; y: header.height
        width: Math.max(1, board.width - x - rail.width)
        height: Math.max(1,board.height-header.height-footer.height)
        theme: board.theme
        book: board.book
        onInteracted: { board.palette=false; board.forceActiveFocus(); }
    }
    Rectangle {
        visible: board.book.trace
        x: pad.x; y: pad.y; width: pad.width; height: pad.height
        color: "transparent"; border.color: board.theme.textDim
        Repeater {
            model: 4
            Item {
                required property int index
                width: board.theme.orbitToolIcon; height: width
                x: index%2 ? pad.width-width : 0
                y: index<2 ? 0 : pad.height-height
                rotation: [0,90,-90,180][index]
                Rectangle { width: parent.width; height: board.theme.orbitSelection; color: board.theme.accent }
                Rectangle { height: parent.height; width: board.theme.orbitSelection; color: board.theme.accent }
            }
        }
    }

    Rectangle {
        id: rail
        anchors.right: parent.right
        y: header.height
        width: board.theme.inkHeader; height: pad.height
        color: board.theme.bg
        Column {
            anchors.centerIn: parent
            Repeater {
                model: [["pen","Pen"],["mark","Highlighter"],["erase","Eraser"],["hand","Pan (Space)"],["laser","Laser pointer"]]
                Tool {
                    required property var modelData
                    icon: modelData[0]; hint: modelData[1]
                    implicitHeight: Math.min(board.theme.inkButton,rail.height/8)
                    checked: pad.tool===icon
                    onTriggered: { pad.tool=icon; board.palette=false; }
                }
            }
            Tool {
                implicitHeight: Math.min(board.theme.inkButton,rail.height/8)
                hint: "Colour and thickness"
                onTriggered: board.palette=!board.palette
                Rectangle { anchors.centerIn: parent; width: board.theme.orbitToolIcon; height: width; radius: width/2; color: pad.inkColor; border.width: 1; border.color: board.theme.textDim }
            }
            Tool { icon: "undo"; hint: "Undo (Ctrl+Z)"; implicitHeight: Math.min(board.theme.inkButton,rail.height/8); enabled: board.book.canUndo; onTriggered: board.book.undo(false) }
            Tool { icon: "redo"; hint: "Redo (Ctrl+Shift+Z)"; implicitHeight: Math.min(board.theme.inkButton,rail.height/8); enabled: board.book.canRedo; onTriggered: board.book.undo(true) }
        }
    }
    Rectangle {
        visible: board.palette
        anchors.right: rail.left
        anchors.bottom: rail.bottom
        anchors.margins: board.theme.orbitGap
        width: colors.implicitWidth + board.theme.orbitPad
        height: colors.implicitHeight + board.theme.orbitPad
        radius: board.theme.inkPanel; color: board.theme.bg
        MouseArea { anchors.fill: parent }
        Column {
            id: colors
            anchors.centerIn: parent
            Row {
                Repeater {
                    model: board.theme.inkPalette
                    Tool {
                        required property string modelData
                        hint: "Use " + modelData; checked: pad.inkColor.toString()===modelData
                        onTriggered: { pad.inkColor=modelData; if (pad.tool!=="mark") pad.tool="pen"; }
                        Rectangle { anchors.centerIn: parent; width: board.theme.orbitToolIcon; height: width; radius: width/2; color: parent.modelData; border.color: board.theme.textDim; border.width: 1 }
                    }
                }
            }
            Row {
                Repeater {
                    model: [2,4,7,12]
                    Tool {
                        required property int modelData
                        label: modelData+" px"; checked: pad.stroke===modelData
                        onTriggered: { pad.stroke=modelData; board.palette=false; }
                    }
                }
            }
        }
    }
    Rectangle {
        id: footer
        anchors.bottom: parent.bottom
        width: parent.width
        height: board.theme.inkHeader
        bottomLeftRadius: board.theme.inkPanel
        bottomRightRadius: bottomLeftRadius
        color: board.theme.bg
        RowLayout {
            anchors.fill: parent
            anchors.leftMargin: board.theme.orbitGapWide
            anchors.rightMargin: board.theme.orbitToolIcon
            spacing: 0
            Tool { visible: !board.sidebar; icon: "left"; enabled: board.book.index>0; hint: "Previous page"; onTriggered: board.changePage(board.book.index-1) }
            Label { visible: !board.sidebar; text: (board.book.index+1)+"/"+board.book.pages.length }
            Tool { visible: !board.sidebar; icon: "right"; enabled: board.book.index+1<board.book.pages.length; hint: "Next page"; onTriggered: board.changePage(board.book.index+1) }
            Tool { icon: "plus"; label: board.sidebar ? "New page" : ""; hint: "New page (Ctrl+N)"; onTriggered: board.changePage(-1) }
            Item { Layout.fillWidth: true }
            Tool { icon: "minus"; hint: "Zoom out"; onTriggered: pad.zoomTo(pad.zoom/1.2) }
            Tool { label: Math.round(pad.zoom*100)+"%"; hint: "Reset zoom"; onTriggered: pad.zoomTo(1) }
            Tool { icon: "plus"; hint: "Zoom in"; onTriggered: pad.zoomTo(pad.zoom*1.2) }
            Tool { icon: "fit"; hint: "Fit page"; onTriggered: pad.fit() }
            Item { Layout.fillWidth: true }
            Label {
                visible: board.width>board.theme.boardRail*5
                text: Math.round(pad.width*board.dpr)+" × "+Math.round(pad.height*board.dpr)
                font.pixelSize: board.theme.orbitCaption; color: board.theme.textDim
                Layout.rightMargin: board.theme.orbitGapWide
            }
            Tool {
                label: board.book.trace ? "Capture" : "Export"
                icon: board.book.trace ? "crop" : "download"; prominent: true
                enabled: !board.busy && board.book.ready
                onTriggered: board.openPreview()
            }
        }
        FrameDrag {
            resize: true
            visible: !board.host.maximized
            anchors.bottom: parent.bottom; anchors.right: parent.right
            width: board.theme.orbitToolIcon; height: width
            OrbitIcon { anchors.centerIn: parent; theme: board.theme; name: "resize"; color: board.theme.textDim }
        }
    }
    Rectangle {
        id: output
        anchors.fill: parent
        visible: board.preview
        radius: board.theme.inkPanel
        color: board.theme.bg
        MouseArea { anchors.fill: parent }
        ColumnLayout {
            anchors.fill: parent
            anchors.margins: board.theme.orbitPad
            spacing: board.theme.orbitGapWide
            RowLayout {
                Layout.fillWidth: true
                Label { text: board.book.trace ? "Capture area" : "Export drawing"; font.pixelSize: board.theme.orbitHeading; Layout.fillWidth: true }
                Label { text: "PNG · "+board.pixelsW+" × "+board.pixelsH; color: board.theme.textDim }
                Tool { icon: "close"; hint: "Return to board"; enabled: !board.busy; onTriggered: board.closePreview() }
            }
            RowLayout {
                Layout.alignment: Qt.AlignHCenter
                Repeater {
                    model: board.book.trace ? [["both","Screen + ink"],["screen","Screen only"],["ink","Ink only"]]
                        : [["slate","Current view"],["whole","Whole page"],["ink","Ink only"]]
                    Tool {
                        required property var modelData
                        label: modelData[1]; checked: board.kind===modelData[0]
                        enabled: !board.busy
                        onTriggered: board.render(modelData[0])
                    }
                }
            }
            Rectangle {
                Layout.fillWidth: true; Layout.fillHeight: true
                color: board.kind==="ink" ? board.theme.row : board.theme.boardPaper
                radius: board.theme.orbitTile
                Image {
                    anchors.fill: parent; source: board.result; cache: false
                    fillMode: Image.PreserveAspectFit
                }
            }
            RowLayout {
                Layout.fillWidth: true
                enabled: !board.busy && !!board.result
                Tool { visible: board.book.trace && board.kind!=="ink"; icon: "plus"; label: "New page"; onTriggered: board.finish("page") }
                Item { Layout.fillWidth: true }
                Tool { icon: "download"; label: "Save PNG"; onTriggered: board.finish("save") }
                Tool { icon: "copy"; label: "Copy"; prominent: true; onTriggered: board.finish("copy") }
            }
        }
    }
    Rectangle {
        visible: !!board.message || !board.book.ready
        anchors.horizontalCenter: parent.horizontalCenter
        anchors.bottom: parent.bottom; anchors.bottomMargin: board.theme.inkHeader + board.theme.orbitPad
        width: Math.min(board.width-board.theme.orbitPad,feedback.implicitWidth+board.theme.orbitPad*2)
        height: board.theme.orbitRowHeight
        radius: height/2; color: board.theme.row
        Label { id: feedback; anchors.centerIn: parent; width: parent.width-board.theme.orbitPad*2; text: board.message || board.book.status }
    }
}
