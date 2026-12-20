// EventCard.qml — calendar time, meeting status, details and joining across all agenda views.
pragma ComponentBehavior: Bound
import QtQuick
import QtQuick.Layouts

Rectangle {
    id: root
    required property var theme
    required property var modelData
    property double nowMs: 0
    property bool showAccount: false
    property bool dimmed: false
    property bool expanded: false
    readonly property bool hasDetail: !!(modelData.description || modelData.location
        || modelData.joinLink || modelData.htmlLink || modelData.attendees?.length)
    readonly property color barColor: modelData.color || theme.event
    readonly property string sourceName: showAccount ? (modelData.calendar || modelData.account || "") : ""
    readonly property bool compact: past && !expanded
    readonly property bool live: !modelData.allDay && !past && minsToStart <= 0
    readonly property bool highlight: !past && (imminent || live)
    readonly property string status: imminent ? imminentLabel : live ? "In progress" : ""
    readonly property string start: modelData.allDay ? "All day" : modelData.startTime || ""
    readonly property string end: modelData.allDay || modelData.endTime === start ? "" : modelData.endTime || ""
    readonly property string subtitle: [sourceName, !expanded && !highlight ? modelData.location : ""].filter(Boolean).join(" · ")
    implicitHeight: header.height + details.height
    radius: theme.orbitTile
    color: highlight ? theme.accentDim : hover.hovered ? theme.rowHi : theme.row
    opacity: compact ? 0.65 : dimmed && !expanded ? 0.8 : 1
    Behavior on color { ColorAnimation { duration: root.theme.orbitHover } }
    Behavior on opacity { NumberAnimation { duration: root.theme.orbitHover } }

    // minutes until this timed event starts (negative once it has started); 9999
    // for all-day / undated so they never nag
    readonly property int minsToStart: {
        if (root.modelData.allDay || !root.modelData.startTime)
            return 9999;
        var p = ("" + root.modelData.startKey).split("-");
        var t = ("" + root.modelData.startTime).split(":");
        var start = new Date(+p[0], +p[1] - 1, +p[2],
                             +t[0], +t[1], 0).getTime();
        return Math.round((start - root.nowMs) / 60000);
    }
    // "imminent": from 10 min before the start until 5 min after it
    readonly property bool imminent: root.minsToStart <= 10
                                  && root.minsToStart >= -5
    readonly property string imminentLabel:
          root.minsToStart > 0 ? ("Starts in " + root.minsToStart + " min")
        : root.minsToStart === 0 ? "Starting now"
        : ("Started " + (-root.minsToStart) + " min ago")

    // wall-clock (ms) of the event's end; a "past" event is one now beyond it.
    // All-day: end key is the exclusive next-day date, so it turns past at midnight.
    readonly property double endMs: {
        var p = ("" + root.modelData.endKey).split("-");
        if (root.modelData.allDay)
            return new Date(+p[0], +p[1] - 1, +p[2], 0, 0, 0).getTime();
        var et = root.modelData.endTime || root.modelData.startTime;
        if (!et) return NaN;
        var t = ("" + et).split(":");
        return new Date(+p[0], +p[1] - 1, +p[2], +t[0], +t[1], 0).getTime();
    }
    readonly property bool past: !isNaN(root.endMs) && root.nowMs > root.endMs

    Item {
        id: header
        width: root.width
        height: Math.max(root.theme.orbitRowHeight, line.implicitHeight + root.theme.orbitGapWide * 2)
        Accessible.role: root.hasDetail ? Accessible.Button : Accessible.StaticText
        Accessible.name: [root.start, root.end, root.modelData.summary, root.status].filter(Boolean).join(", ")
        Accessible.onPressAction: if (root.hasDetail) root.expanded = !root.expanded
        HoverHandler { id: hover; enabled: root.hasDetail; cursorShape: Qt.PointingHandCursor }
        // The meeting action is a sibling above this hit area, so Join never
        // changes the disclosure state.
        MouseArea {
            anchors.fill: parent
            enabled: root.hasDetail
            onClicked: root.expanded = !root.expanded
        }
        RowLayout {
            id: line
            anchors.left: parent.left
            anchors.right: parent.right
            anchors.margins: root.theme.orbitGapWide
            anchors.verticalCenter: parent.verticalCenter
            spacing: root.theme.orbitGapWide
            Column {
                Layout.preferredWidth: root.theme.orbitEventTimeWidth
                spacing: root.theme.orbitCalendarInset
                Text {
                    text: root.start
                    font.family: root.theme.orbitSans
                    font.pixelSize: root.theme.orbitText
                    font.weight: Font.DemiBold
                    color: root.highlight ? root.theme.accent : root.theme.text
                }
                Text {
                    visible: !!root.end && !root.compact
                    text: root.end
                    font.family: root.theme.orbitSans
                    font.pixelSize: root.theme.orbitCaption
                    color: root.theme.textDim
                }
            }
            Rectangle {
                Layout.fillHeight: true
                Layout.preferredWidth: root.theme.orbitCalendarInset + 1
                radius: width / 2
                color: root.barColor
            }
            ColumnLayout {
                Layout.fillWidth: true
                Layout.minimumWidth: 0
                spacing: root.theme.orbitCalendarInset
                Text {
                    visible: root.highlight
                    text: root.status
                    color: root.theme.accent
                    font.family: root.theme.orbitSans
                    font.pixelSize: root.theme.orbitCaption
                    font.weight: Font.DemiBold
                }
                Text {
                    Layout.fillWidth: true
                    Layout.minimumWidth: 0
                    text: root.modelData.summary || "Untitled event"
                    textFormat: Text.PlainText
                    wrapMode: Text.Wrap
                    maximumLineCount: root.expanded ? 2147483647 : root.compact ? 1 : 2
                    elide: Text.ElideRight
                    font.family: root.theme.orbitSans
                    font.pixelSize: root.theme.orbitText
                    font.weight: Font.DemiBold
                    font.strikeout: root.compact
                    color: root.theme.text
                }
                Text {
                    visible: !root.compact && !!root.subtitle
                    Layout.fillWidth: true
                    Layout.minimumWidth: 0
                    text: root.subtitle
                    textFormat: Text.PlainText
                    elide: Text.ElideRight
                    color: root.theme.textDim
                    font.family: root.theme.orbitSans
                    font.pixelSize: root.theme.orbitCaption
                }
            }
            OrbitButton {
                visible: !!root.modelData.joinLink && (root.highlight || root.expanded)
                theme: root.theme
                label: "Join"
                accessibleName: "Join " + root.modelData.summary
                prominent: root.highlight
                onTriggered: Qt.openUrlExternally(root.modelData.joinLink)
            }
            OrbitIcon {
                visible: root.hasDetail
                theme: root.theme
                name: "down"
                color: root.theme.textDim
                Layout.preferredWidth: root.theme.orbitIcon
                Layout.preferredHeight: root.theme.orbitIcon
                rotation: root.expanded ? 180 : 0
                Behavior on rotation { NumberAnimation { duration: root.theme.orbitHover } }
            }
        }
    }

    Item {
        id: details
        y: header.height
        width: parent.width
        clip: true
        height: root.expanded ? body.implicitHeight + root.theme.orbitButtonPad : 0
        opacity: root.expanded ? 1 : 0
        enabled: root.expanded
        Behavior on height { NumberAnimation { duration: root.theme.orbitAnimation; easing.type: Easing.OutCubic } }
        Behavior on opacity { NumberAnimation { duration: root.theme.orbitHover } }
        Column {
            id: body
            x: root.theme.orbitButtonPad
            width: parent.width - x * 2
            spacing: root.theme.orbitGapWide
            Rectangle { width: parent.width; height: 1; color: root.theme.border }
            RowLayout {
                visible: !!root.modelData.location
                width: parent.width
                spacing: root.theme.orbitGap
                OrbitIcon { theme: root.theme; name: "map"; color: root.theme.textDim }
                Text {
                    Layout.fillWidth: true
                    text: root.modelData.location || ""
                    textFormat: Text.PlainText
                    wrapMode: Text.Wrap
                    color: root.theme.text
                    font.family: root.theme.orbitSans
                    font.pixelSize: root.theme.orbitText
                }
            }
            Text {
                visible: !!root.modelData.description
                width: parent.width
                text: root.modelData.description || ""
                textFormat: Text.PlainText
                wrapMode: Text.Wrap
                color: root.theme.textDim
                font.family: root.theme.orbitSans
                font.pixelSize: root.theme.orbitText
            }
            Column {
                visible: !!root.modelData.attendees?.length
                width: parent.width
                spacing: root.theme.orbitGap
                Text {
                    text: "Guests"
                    color: root.theme.text
                    font.family: root.theme.orbitSans
                    font.pixelSize: root.theme.orbitText
                    font.weight: Font.DemiBold
                }
                Repeater {
                    model: root.modelData.attendees || []
                    RowLayout {
                        id: guest
                        required property var modelData
                        width: body.width
                        spacing: root.theme.orbitGap
                        Text {
                            Layout.fillWidth: true
                            Layout.minimumWidth: 0
                            text: guest.modelData.self ? "You" : guest.modelData.name || guest.modelData.email || "Guest"
                            textFormat: Text.PlainText
                            elide: Text.ElideRight
                            color: root.theme.textDim
                            font.family: root.theme.orbitSans
                            font.pixelSize: root.theme.orbitCaption
                        }
                        Text {
                            readonly property string response: guest.modelData.response || ""
                            text: ({ accepted: "Accepted", declined: "Declined", tentative: "Maybe" })[response] || "Pending"
                            color: response === "accepted" ? root.theme.good : response === "declined" ? root.theme.danger
                                : response === "tentative" ? root.theme.money : root.theme.textDim
                            font.family: root.theme.orbitSans
                            font.pixelSize: root.theme.orbitCaption
                        }
                    }
                }
            }
            OrbitButton {
                visible: !!root.modelData.htmlLink
                theme: root.theme
                label: "Open event"
                icon: "leave"
                onTriggered: Qt.openUrlExternally(root.modelData.htmlLink)
            }
        }
    }
}
