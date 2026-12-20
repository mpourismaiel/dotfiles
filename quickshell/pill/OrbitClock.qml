// OrbitClock.qml — local time, selectable IANA clocks, and today's real agenda.
pragma ComponentBehavior: Bound
import QtQuick
import QtQuick.Layouts
import Quickshell
import Quickshell.Io

FocusScope {
    id: root
    required property var theme
    required property var settings
    required property var org
    required property var calendars
    required property date now
    required property bool privateMode
    signal closeRequested()
    signal calendarRequested()
    signal openedTask()

    property bool editing: false
    property var catalogue: []
    property var clocks: []
    property string home: "Local time"
    readonly property var zones: settings.orbitZones
    implicitHeight: header.height + theme.orbitGapWide + Math.min(body.height, theme.orbitClockBody)

    function refresh() {
        times.command = ["python3", Quickshell.shellPath("worldclock.py")].concat(root.zones);
        if (!times.running) times.running = true;
    }
    function toggleZone(zone) {
        const add = zones.indexOf(zone) === -1;
        if (add && zones.length >= theme.orbitMaxClocks) return;
        settings.orbitZones = add ? zones.concat([zone]) : zones.filter(id => id !== zone);
        filter.clear();
    }
    function done() { root.editing = false; flick.contentY = 0; }
    Keys.onEscapePressed: event => {
        if (root.editing) { root.done(); event.accepted = true; }
    }
    onNowChanged: refresh()
    onZonesChanged: refresh()
    Component.onCompleted: {
        root.refresh();
        calendars.read();
        if (!root.privateMode) org.loadDeadlines();
    }
    Process {
        id: times
        stdout: StdioCollector {
            onStreamFinished: {
                try {
                    const data = JSON.parse(this.text);
                    root.home = data.home || "Local time";
                    root.clocks = data.clocks;
                } catch (err) {
                    console.warn("World-clock data:", err);
                }
            }
        }
        onExited: if (command.slice(2).join("/") !== root.zones.join("/")) root.refresh()
    }
    Process {
        id: zoneList
        command: ["python3", Quickshell.shellPath("worldclock.py"), "--list"]
        stdout: StdioCollector { onStreamFinished: root.catalogue = JSON.parse(this.text || "[]") }
    }

    OrbitHeader {
        id: header
        theme: root.theme
        title: root.editing ? "World clocks" : "Clock & agenda"
        canGoBack: root.editing
        width: parent.width
        height: root.theme.orbitControl
        onBack: root.done()
        onClose: root.closeRequested()
        OrbitButton {
            theme: root.theme
            icon: root.editing ? "" : "plus"
            label: root.editing ? "Done" : "Clocks"
            prominent: root.editing
            onTriggered: {
                if (root.editing) root.done();
                else {
                    root.editing = true;
                    if (!root.catalogue.length) zoneList.running = true;
                    filter.keyClick();
                }
            }
        }
    }

    Flickable {
        id: flick
        anchors.top: header.bottom
        anchors.topMargin: root.theme.orbitGapWide
        anchors.bottom: parent.bottom
        width: parent.width
        contentHeight: body.height
        clip: true
        boundsBehavior: Flickable.StopAtBounds
        Column {
            id: body
            width: parent.width
            spacing: root.theme.orbitGap

            OrbitDaylight {
                theme: root.theme
                visible: !root.editing
                width: parent.width
                height: root.theme.orbitTimeCard
                OrbitButton {
                    anchors.bottom: parent.bottom
                    anchors.right: parent.right
                    anchors.margins: root.theme.orbitGapWide
                    theme: root.theme
                    icon: "agenda"
                    label: "Calendar"
                    onTriggered: root.calendarRequested()
                }
                Column {
                    anchors.verticalCenter: parent.verticalCenter
                    x: root.theme.orbitPad
                    spacing: root.theme.orbitInset
                    Text { text: root.home; color: root.theme.orbitPaper; font.family: root.theme.orbitSans; font.pixelSize: root.theme.orbitText }
                    Text { text: Qt.formatTime(root.now, "hh:mm"); color: root.theme.orbitPaper; font.family: root.theme.orbitClockFamily; font.pixelSize: root.theme.orbitTimeSize }
                    Text { text: Qt.formatDate(root.now, "dddd, MMMM d"); color: root.theme.orbitPaper; font.family: root.theme.orbitSans; font.pixelSize: root.theme.orbitText }
                }
            }

            GridLayout {
                visible: !root.editing && root.clocks.length > 0
                width: parent.width
                columns: Math.max(1, Math.min(3, root.clocks.length))
                rowSpacing: root.theme.orbitGap
                columnSpacing: root.theme.orbitGap
                Repeater {
                    model: root.clocks
                    Rectangle {
                        id: city
                        required property var modelData
                        Layout.fillWidth: true
                        Layout.preferredWidth: 1
                        Layout.minimumWidth: 0
                        implicitHeight: root.theme.orbitCityHeight
                        radius: root.theme.orbitTile
                        color: root.theme.row
                        ColumnLayout {
                            anchors.fill: parent
                            anchors.margins: root.theme.orbitGapWide
                            spacing: 1
                            RowLayout {
                                spacing: root.theme.orbitInset
                                OrbitIcon { theme: root.theme; name: city.modelData.light ? "sun" : "moon"; color: city.modelData.light ? root.theme.accent : root.theme.event; size: root.theme.orbitCaption }
                                Text { Layout.fillWidth: true; text: city.modelData.name; elide: Text.ElideRight; color: root.theme.text; font.family: root.theme.orbitSans; font.pixelSize: root.theme.orbitCaption }
                            }
                            Text { text: city.modelData.time; color: root.theme.text; font.family: root.theme.orbitSans; font.pixelSize: root.theme.orbitCityTime }
                            Text { text: city.modelData.note; color: root.theme.textDim; font.family: root.theme.orbitSans; font.pixelSize: root.theme.orbitCaption }
                        }
                    }
                }
            }

            AgendaList {
                visible: !root.editing && !root.privateMode
                width: body.width
                theme: root.theme
                org: visible ? root.org : null
                cal: visible ? root.calendars : null
                now: root.now
                onOpened: root.openedTask()
            }
            Text {
                visible: !root.editing && root.privateMode
                topPadding: root.theme.orbitGapWide
                text: "Agenda hidden"
                color: root.theme.textDim
                font.family: root.theme.orbitSans
                font.pixelSize: root.theme.orbitText
            }
            SearchField {
                id: filter
                visible: root.editing
                width: body.width
                theme: root.theme
                placeholder: "Find a city or time zone"
            }
            Text {
                visible: root.editing
                text: root.zones.length + " of " + root.theme.orbitMaxClocks + " clocks"
                color: root.theme.textDim
                font.family: root.theme.orbitSans
                font.pixelSize: root.theme.orbitText
            }
            Repeater {
                model: root.editing ? root.zones.concat(root.catalogue.filter(zone =>
                    root.zones.indexOf(zone) < 0 && zone.replace(/_/g, " ").toLowerCase()
                        .includes(filter.text.toLowerCase().trim())).slice(0, 30)) : []
                delegate: OrbitButton {
                    id: zoneButton
                    required property string modelData
                    width: body.width
                    theme: root.theme
                    readonly property bool added: root.zones.indexOf(modelData) >= 0
                    enabled: added || root.zones.length < root.theme.orbitMaxClocks
                    opacity: enabled ? 1 : 0.45
                    checked: added
                    icon: added ? "minus" : "plus"
                    label: modelData.replace(/_/g, " ")
                    onTriggered: root.toggleZone(modelData)
                }
            }
        }
    }
}
