// OrbitDaylight.qml — shared mountain backdrop for local time and the selected date.
pragma ComponentBehavior: Bound
import QtQuick

Rectangle {
    id: root
    required property var theme
    radius: theme.orbitCard
    gradient: Gradient {
        orientation: Gradient.Horizontal
        GradientStop { position: 0; color: root.theme.orbitDawnLeft }
        GradientStop { position: 1; color: root.theme.orbitDawnRight }
    }
    // Clip only the photograph. The text and buttons remain ordinary items
    // even with the software scene graph, which cannot mask a whole layer.
    Image {
        id: ridges
        visible: false
        source: Qt.resolvedUrl("orbit-ridges.webp")
        onStatusChanged: if (status === Image.Ready) backdrop.requestPaint()
    }
    Canvas {
        id: backdrop
        anchors.fill: parent
        opacity: 0.28
        onPaint: {
            if (!width || !height || ridges.status !== Image.Ready) return;
            const ctx = getContext("2d");
            ctx.reset();
            ctx.beginPath();
            ctx.roundedRect(0, 0, width, height, root.radius, root.radius);
            ctx.clip();
            const size = ridges.sourceSize;
            const scale = Math.max(width / size.width, height / size.height);
            const w = size.width * scale, h = size.height * scale;
            ctx.drawImage(ridges, (width - w) / 2, (height - h) / 2, w, h);
        }
    }
    Rectangle {
        width: Math.min(root.theme.orbitMiniHeight, root.height * 0.3)
        height: width
        radius: width / 2
        anchors.right: parent.right
        anchors.rightMargin: parent.width * 0.12
        y: parent.height * 0.15
        color: root.theme.orbitSun
    }
}
