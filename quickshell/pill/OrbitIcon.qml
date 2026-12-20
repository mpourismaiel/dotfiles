// OrbitIcon.qml — the approved mockup's stroke icons rendered as vector paths.
import QtQuick
import QtQuick.Shapes

Shape {
    id: root
    required property var theme
    required property string name
    property color color: theme.text
    property real size: theme.orbitIcon
    implicitWidth: size
    implicitHeight: size
    width: implicitWidth
    height: implicitHeight
    preferredRendererType: Shape.CurveRenderer

    transform: Scale { xScale: root.width / 24; yScale: root.height / 24 }
    // Reserve the displayed size in layouts. Path geometry is drawn on a 24 px viewbox.
    ShapePath {
        strokeColor: root.color
        fillColor: "transparent"
        strokeWidth: 1.75
        capStyle: ShapePath.RoundCap
        joinStyle: ShapePath.RoundJoin
        PathSvg { path: root.theme.orbitIcons[root.name] || "" }
    }
}
