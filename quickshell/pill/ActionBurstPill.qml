// ActionBurstPill.qml — Ribbon, a single passive strip between Orbit and incoming
// notifications. Each reading owns its reveal so overlapping changes stay in place.
pragma ComponentBehavior: Bound
import QtQuick

Item {
    id: root
    required property var theme
    required property var model
    required property real maximumWidth

    // Measure before fitting. Widths depend on the window, never on the
    // notification deck, whose position is itself driven by this item's size.
    readonly property var measurements: {
        let width = 0, peak = 0;
        for (let i = 0; i < readings.count; ++i) {
            const item = readings.itemAt(i);
            if (!item) continue;
            width += item.preferred * item.progress;
            peak = Math.max(peak, item.progress);
        }
        return { width, peak };
    }
    readonly property real reveal: measurements.peak
    readonly property real fit: Math.min(1, Math.max(0, maximumWidth) / Math.max(1, measurements.width))
    implicitWidth: Math.round(measurements.width * fit)
    implicitHeight: theme.orbitFeedbackHeight * reveal
    visible: implicitWidth > 0 && reveal > 0

    Rectangle {
        id: ribbon
        width: root.width
        height: root.height
        y: -root.theme.orbitGap * (1 - root.reveal)
        radius: height / 2
        color: root.theme.orbitRestClock
        border.color: root.theme.border
        opacity: Math.min(1, root.reveal * 2)

        Row {
            height: parent.height
            Repeater {
                id: readings
                model: root.model

                Item {
                    id: slot
                    required property int index
                    required property string kind
                    required property string icon
                    required property string label
                    required property string previous
                    required property int percent
                    required property int desktopCount
                    required property int desktopIndex
                    required property bool muted
                    required property bool closing

                    readonly property bool level: percent >= 0
                    readonly property bool desktop: kind === "desktop"
                    readonly property bool keyboard: kind === "keyboard"
                    readonly property bool toggle: !desktop && !keyboard && !level
                    readonly property color ink: muted ? root.theme.orbitLive : root.theme.accent
                    readonly property real allocated: preferred * root.fit
                    readonly property bool compact: allocated < preferred * 0.9
                    readonly property bool tiny: allocated < (level ? root.theme.orbitFeedbackLevelWidth * 0.6
                        : desktop ? root.theme.orbitFeedbackDesktopWidth * 0.82 : root.theme.orbitFeedbackTrack)
                    readonly property int gap: compact ? root.theme.orbitGap : root.theme.orbitCompactPad
                    readonly property int textSize: tiny ? root.theme.orbitCaption
                        : compact ? root.theme.orbitText : root.theme.orbitFeedbackText
                    readonly property bool dots: desktop && !tiny && desktopCount > 0
                        && desktopCount <= root.theme.orbitFeedbackDotsLimit
                    // Keep the long custom names that fit, then elide at the display edge.
                    property real preferred: {
                        if (level) return root.theme.orbitFeedbackLevelWidth;
                        const base = desktop ? root.theme.orbitFeedbackDesktopWidth : keyboard ? root.theme.orbitFeedbackLayoutWidth
                            : kind === "volume" ? root.theme.orbitFeedbackSpeakerWidth : root.theme.orbitFeedbackMicWidth;
                        const markerWidth = desktop ? Math.max(root.theme.orbitFeedbackIcon,
                            Math.min(desktopCount, root.theme.orbitFeedbackDotsLimit)
                            * (root.theme.orbitFeedbackDot + root.theme.orbitFeedbackDotGap)
                            + root.theme.orbitFeedbackText - root.theme.orbitFeedbackDot - root.theme.orbitFeedbackDotGap)
                            : root.theme.orbitFeedbackIcon;
                        const desired = textMeasure.advanceWidth + markerWidth + root.theme.orbitCompactPad * 3
                            + (keyboard && previous ? root.theme.orbitFeedbackText + root.theme.orbitCompactPad : 0);
                        return Math.min(root.theme.orbitFeedbackMaxWidth, Math.max(base, Math.ceil(desired)));
                    }
                    TextMetrics {
                        id: textMeasure
                        font.family: root.theme.orbitSans
                        font.pixelSize: root.theme.orbitFeedbackText
                        font.weight: Font.DemiBold
                        text: slot.previous + slot.label
                    }
                    Behavior on preferred { NumberAnimation { duration: root.theme.orbitFeedbackChange; easing.type: Easing.OutCubic } }

                    property bool ready: false
                    Component.onCompleted: ready = true
                    property real progress: ready && !closing ? 1 : 0
                    Behavior on progress {
                        NumberAnimation {
                            duration: slot.closing ? root.theme.orbitFeedbackExit : root.theme.orbitFeedbackEnter
                            easing.type: slot.closing ? Easing.InOutCubic : Easing.OutCubic
                        }
                    }
                    property real reading: Math.max(0, percent)
                    Behavior on reading {
                        enabled: slot.level && slot.ready
                        NumberAnimation { duration: root.theme.orbitFeedbackChange; easing.type: Easing.OutCubic }
                    }

                    width: allocated * progress
                    height: ribbon.height
                    clip: true
                    // Fade before the strip gets too narrow to read. Tying the
                    // fade to progress also makes interrupted exits reversible.
                    opacity: progress * progress
                    Accessible.role: Accessible.StaticText
                    Accessible.name: label + (level ? " " + percent + "%" : "") + (level && muted ? ", muted" : "")

                    Rectangle {
                        visible: slot.index > 0 && slot.x >= ribbon.radius
                        opacity: Math.min(1, slot.x / Math.max(1, root.theme.orbitFeedbackMicWidth * root.fit))
                        anchors.verticalCenter: parent.verticalCenter
                        width: 1
                        height: root.theme.orbitIcon
                        color: root.theme.orbitFeedbackRule
                    }
                    Row {
                        id: content
                        anchors.centerIn: parent
                        spacing: slot.gap
                        // Measure at rest to avoid reflow. Keep even vector
                        // glyphs inside the slot throughout the reveal.
                        readonly property real room: Math.max(0, slot.allocated - slot.gap * 2)
                        scale: Math.min(1, slot.width / Math.max(1, width + slot.gap))
                        OrbitIcon {
                            id: symbol
                            visible: !slot.desktop && !(slot.keyboard && slot.compact)
                            anchors.verticalCenter: parent.verticalCenter
                            theme: root.theme
                            name: slot.icon
                            size: slot.tiny ? root.theme.orbitSmall : root.theme.orbitFeedbackIcon
                            width: size
                            height: size
                            color: slot.ink
                            rotation: slot.kind === "brightness" ? slot.reading * 0.6 : 0
                        }
                        Row {
                            id: meter
                            visible: slot.level && !slot.tiny
                            anchors.verticalCenter: parent.verticalCenter
                            height: root.theme.orbitFeedbackTallTick
                            spacing: root.theme.orbitFeedbackTickGap
                            width: Math.min(root.theme.orbitFeedbackTrack, Math.max(0,
                                content.room - symbol.width - value.width - slot.gap * 2))
                            Repeater {
                                id: ticks
                                model: meter.visible ? (slot.compact ? root.theme.orbitFeedbackCompactTicks : root.theme.orbitFeedbackTicks) : 0
                                Rectangle {
                                    required property int index
                                    anchors.verticalCenter: meter.verticalCenter
                                    width: Math.max(0, (meter.width + meter.spacing) / Math.max(1, ticks.count) - meter.spacing)
                                    height: (index + 1) % 5 === 0 ? meter.height : root.theme.orbitFeedbackTick
                                    radius: width / 2
                                    color: slot.ink
                                    opacity: 0.2 + 0.8 * Math.max(0, Math.min(1, slot.reading * ticks.count / 100 - index))
                                }
                            }
                        }
                        Text {
                            id: value
                            visible: slot.level
                            anchors.verticalCenter: parent.verticalCenter
                            width: Math.max(implicitWidth, root.theme.orbitFeedbackPercentWidth)
                            horizontalAlignment: Text.AlignRight
                            text: Math.round(slot.reading) + "%"
                            color: root.theme.text
                            font.family: root.theme.orbitSans
                            font.pixelSize: slot.compact ? root.theme.orbitText : root.theme.orbitFeedbackText
                            font.weight: Font.DemiBold
                            font.features: ({ "tnum": 1 })
                        }
                        Row {
                            id: dots
                            visible: slot.dots
                            anchors.verticalCenter: parent.verticalCenter
                            spacing: root.theme.orbitFeedbackDotGap
                            Repeater {
                                model: slot.dots ? slot.desktopCount : 0
                                Rectangle {
                                    required property int index
                                    readonly property bool current: slot.desktopIndex === index
                                    width: current ? root.theme.orbitFeedbackText : root.theme.orbitFeedbackDot
                                    height: root.theme.orbitFeedbackDot
                                    radius: height / 2
                                    color: current ? slot.ink : root.theme.text
                                    opacity: current ? 1 : 0.3
                                    Behavior on width { NumberAnimation { duration: root.theme.orbitFeedbackChange; easing.type: Easing.OutCubic } }
                                    Behavior on color { ColorAnimation { duration: root.theme.orbitHover } }
                                }
                            }
                        }
                        Text {
                            id: position
                            visible: slot.desktop && !slot.dots && slot.desktopIndex >= 0
                            anchors.verticalCenter: parent.verticalCenter
                            text: (slot.desktopIndex + 1) + (slot.tiny ? "" : " / " + slot.desktopCount)
                            font.family: root.theme.orbitSans
                            font.pixelSize: slot.textSize
                            font.weight: Font.DemiBold
                            color: slot.ink
                        }
                        Row {
                            id: before
                            visible: slot.keyboard && slot.previous.length > 0 && !slot.tiny
                            anchors.verticalCenter: parent.verticalCenter
                            spacing: slot.gap
                            opacity: 0.65
                            Text {
                                anchors.verticalCenter: parent.verticalCenter
                                width: Math.min(implicitWidth, content.room / 3)
                                text: slot.previous
                                textFormat: Text.PlainText
                                elide: Text.ElideRight
                                font.family: root.theme.orbitSans
                                font.pixelSize: slot.textSize
                                color: root.theme.text
                            }
                            OrbitIcon {
                                anchors.verticalCenter: parent.verticalCenter
                                theme: root.theme
                                name: "arrow"
                                size: root.theme.orbitFeedbackText
                                width: size
                                height: size
                            }
                        }
                        Text {
                            visible: !slot.level
                            anchors.verticalCenter: parent.verticalCenter
                            readonly property real leading: (symbol.visible ? symbol.width + slot.gap : 0)
                                + (before.visible ? before.width + slot.gap : 0)
                                + (dots.visible ? dots.width + slot.gap : 0)
                                + (position.visible ? position.width + slot.gap : 0)
                            width: Math.min(implicitWidth, Math.max(0, content.room - leading))
                            text: slot.toggle && slot.compact ? (slot.muted ? "Muted" : "On") : slot.label
                            textFormat: Text.PlainText
                            elide: Text.ElideRight
                            font.family: root.theme.orbitSans
                            font.pixelSize: slot.textSize
                            font.weight: Font.DemiBold
                            color: slot.keyboard || slot.muted ? slot.ink : root.theme.text
                        }
                    }
                }
            }
        }
    }
}
