// OrbitRest.qml — top-edge Satellites with time, the next meeting and unread counts.
pragma ComponentBehavior: Bound
import QtQuick

Row {
    id: root
    required property var theme
    required property string clock
    required property int meetingMinutes
    required property int unread
    required property int saved
    required property bool quiet
    required property bool privateMode
    required property bool camera
    required property bool sharing
    readonly property int pad: height / 2
    readonly property int textSize: theme.orbitRestText + Math.sign(height - theme.orbitDefaultRestHeight)
    width: implicitWidth
    spacing: theme.orbitRestGap

    component Satellite: Rectangle {
        default property alias contents: body.data
        height: root.height
        width: body.implicitWidth + root.pad * 2
        bottomLeftRadius: height / 2
        bottomRightRadius: height / 2
        Row {
            id: body
            spacing: root.theme.orbitRestGap
            anchors.centerIn: parent
        }
    }
    component Caption: Text {
        color: root.theme.text
        font.family: root.theme.orbitSans
        font.pixelSize: root.textSize
        font.weight: Font.DemiBold
        anchors.verticalCenter: parent.verticalCenter
    }
    component Glyph: OrbitIcon {
        theme: root.theme
        size: root.textSize + 1
        // Shape can replace its implicit bounds with those of the 24 px SVG path.
        width: size
        height: size
        anchors.verticalCenter: parent.verticalCenter
    }

    Satellite {
        visible: root.meetingMinutes >= 0
        color: root.theme.orbitRestMeeting
        Glyph { name: "agenda"; color: root.theme.orbitRestAmber }
        Caption { text: root.meetingMinutes === 0 ? "Now" : root.meetingMinutes + "m"; color: root.theme.orbitRestAmber }
    }
    Satellite {
        color: root.theme.orbitRestClock
        Caption { text: root.clock; font.family: root.theme.orbitClockFamily; font.pixelSize: root.textSize + 1 }
    }
    Satellite {
        visible: root.unread > 0 || root.saved > 0
        color: root.theme.orbitRestNotice
        Glyph { visible: root.unread > 0; name: root.quiet ? "moon" : root.privateMode ? "lock" : "inbox" }
        Caption { visible: root.unread > 0; text: root.unread }
        Glyph { visible: root.saved > 0; name: "bookmark"; color: root.theme.orbitRestAmber }
        Caption { visible: root.saved > 0; text: root.saved; color: root.theme.orbitRestAmber }
    }
    Satellite {
        visible: root.sharing || root.camera
        color: root.theme.orbitRestNotice
        Glyph { visible: root.sharing; name: "cast"; color: root.theme.orbitLive }
        Glyph { visible: root.camera; name: "video"; color: root.theme.good }
    }
}
