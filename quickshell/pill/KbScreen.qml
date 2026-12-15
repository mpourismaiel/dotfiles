pragma ComponentBehavior: Bound
// KbScreen.qml — Settings → Keyboard → Screen: the 128×128 display. Pick a GIF,
// a still image or a video; aulabridge centre-crops it, scales it to 128×128
// and caps the frame count (ffmpeg), then aulactl streams it over USB at about
// a second per frame. Also the clock: set it now, and keep it set whenever the
// keyboard appears (it forgets the time without power). Which page the screen
// shows (clock / animation / status) is switched on the keyboard itself — the
// driver has no command for it.
import QtQuick

Column {
    id: root
    required property var theme
    required property var kb
    property var filePicker: null              // root.pickFile(cb) from init.qml
    spacing: 12

    readonly property string file: kb.cfg.screenFile || ""
    readonly property string ext: file.toLowerCase().replace(/^.*\./, "")
    readonly property string kind: ext === "gif" ? "gif"
        : (["png", "jpg", "jpeg", "webp", "bmp", "tif", "tiff", "avif"].indexOf(ext) >= 0 ? "image" : "video")
    property var info: null
    // what will actually be sent
    readonly property int outFrames: {
        if (!info || !info.ok) return 0;
        if (info.kind === "image") return 1;
        var src = info.frames || 0;
        if (info.kind === "video" && info.fps > 0)
            src = Math.round(src / info.fps * kb.cfg.fps);
        return Math.max(1, Math.min(src, kb.cfg.maxFrames));
    }
    Component.onCompleted: if (file) kb.probe(file)
    Connections {
        target: root.kb
        function onProbed(d) { root.info = d; }
    }
    function choose() {
        if (!root.filePicker) return;
        root.filePicker(function (p) {
            root.kb.save({ screenFile: p });
            root.info = null;
            root.kb.probe(p);
        });
    }
    function fmtTime(s) {
        if (s < 60) return s + " s";
        return Math.floor(s / 60) + " min " + (s % 60 ? (s % 60) + " s" : "");
    }

    KbHeading { theme: root.theme; text: "Animation"; note: "GIF, image or video. Centre-cropped to a square and scaled to 128 × 128. USB only." }
    Row {
        spacing: 16
        // preview, at the screen's true size ×1.25
        Rectangle {
            width: 164; height: 164
            radius: root.theme.radiusCard
            color: "#000"
            border.width: 1
            border.color: root.theme.borderStrong
            Item {
                anchors.centerIn: parent
                width: 160; height: 160
                clip: true
                AnimatedImage {
                    anchors.fill: parent
                    visible: root.kind === "gif" && root.file !== ""
                    source: visible ? "file://" + root.file : ""
                    fillMode: Image.PreserveAspectCrop
                    playing: visible && root.visible
                    smooth: true
                }
                Image {
                    anchors.fill: parent
                    visible: root.kind === "image" && root.file !== ""
                    source: visible ? "file://" + root.file : ""
                    fillMode: Image.PreserveAspectCrop
                    sourceSize.width: 320
                    asynchronous: true
                }
                Column {
                    anchors.centerIn: parent
                    visible: root.file === "" || root.kind === "video"
                    spacing: 6
                    MSym {
                        anchors.horizontalCenter: parent.horizontalCenter
                        icon: root.file === "" ? "image" : "movie"
                        size: 32
                        color: root.theme.textDim
                    }
                    Text {
                        anchors.horizontalCenter: parent.horizontalCenter
                        text: root.file === "" ? "128 × 128" : "video"
                        color: root.theme.textDim
                        font.family: root.theme.mono
                        font.pixelSize: root.theme.fsSmall
                    }
                }
            }
        }
        Column {
            width: root.width - 180
            spacing: 8
            Text {
                width: parent.width
                elide: Text.ElideMiddle
                text: root.file === "" ? "No file chosen" : root.file.replace(/^.*\//, "")
                color: root.theme.text
                font.family: root.theme.mono
                font.pixelSize: root.theme.fsNormal
            }
            Text {
                width: parent.width
                wrapMode: Text.WordWrap
                visible: root.file !== ""
                text: !root.info ? "Reading…"
                    : !root.info.ok ? (root.info.error || "can't read this file")
                    : (root.info.width + " × " + root.info.height + " · "
                       + (root.info.kind === "image" ? "still image"
                          : root.info.frames + " frames" + (root.info.fps ? " @ " + root.info.fps + " fps" : ""))
                       + "\nSends " + root.outFrames + (root.outFrames === 1 ? " frame" : " frames")
                       + " · about " + root.fmtTime(Math.max(2, Math.round(root.outFrames * 1.15))))
                color: root.info && !root.info.ok ? root.theme.danger : root.theme.textDim
                font.family: root.theme.family
                font.pixelSize: root.theme.fsSmall
            }
            Row {
                spacing: 8
                DiskBtn { theme: root.theme; icon: "folder_open"; text: "Choose file"; on: !root.kb.uploading; onClicked: root.choose() }
            }
            KbLevel {
                visible: root.kind !== "image"
                theme: root.theme
                label: "Max frames"
                labelWidth: 78
                from: 0; to: 4
                readonly property var opts: [15, 30, 60, 120, 255]
                value: opts.indexOf(root.kb.cfg.maxFrames)
                onPicked: (i) => root.kb.save({ maxFrames: opts[i] })
                labels: opts
            }
            KbLevel {
                visible: root.kind === "video"
                theme: root.theme
                label: "Video fps"
                labelWidth: 78
                from: 0; to: 3
                readonly property var opts: [5, 10, 15, 25]
                value: opts.indexOf(root.kb.cfg.fps)
                onPicked: (i) => root.kb.save({ fps: opts[i] })
                labels: opts
            }
        }
    }
    KbLevel {
        theme: root.theme
        label: "Screen slot"
        from: 1; to: 5
        value: root.kb.cfg.screenSlot
        onPicked: (v) => root.kb.save({ screenSlot: v })
    }

    // progress
    Column {
        visible: root.kb.uploading
        width: root.width
        spacing: 4
        Rectangle {
            width: root.width; height: 6; radius: 3
            color: root.theme.track
            Rectangle {
                height: parent.height; radius: 3
                color: root.theme.accent
                width: root.kb.uploadTotal > 0 ? parent.width * root.kb.uploadSent / root.kb.uploadTotal : 0
                Behavior on width { NumberAnimation { duration: 200 } }
            }
        }
        Text {
            text: root.kb.uploadPhase === "convert" ? "Converting to 128 × 128…"
                : root.kb.uploadTotal > 0 ? (root.kb.uploadSent + " / " + root.kb.uploadTotal + " packets"
                    + (root.kb.uploadEta >= 0 ? " · " + root.fmtTime(root.kb.uploadEta) + " left" : ""))
                : "Starting the transfer…"
            color: root.theme.textDim
            font.family: root.theme.mono
            font.pixelSize: root.theme.fsSmall
        }
    }
    Row {
        spacing: 8
        DiskBtn {
            theme: root.theme
            primary: true
            icon: "send"
            text: "Send to screen"
            visible: !root.kb.uploading
            on: root.kb.connected && root.kb.usb && root.file !== "" && !!root.info && !!root.info.ok
                && !root.kb.rainbowOn && (root.kb.ffmpeg || root.kind === "gif")
            onClicked: root.kb.uploadScreen(root.file)
        }
        DiskBtn {
            theme: root.theme
            icon: "close"
            text: "Cancel"
            visible: root.kb.uploading
            onClicked: root.kb.cancelUpload()
        }
        Text {
            anchors.verticalCenter: parent.verticalCenter
            visible: root.kb.connected && !root.kb.usb
            text: "Plug the cable in — the screen can't be written over 2.4 GHz."
            color: root.theme.danger
            font.family: root.theme.family
            font.pixelSize: root.theme.fsSmall
        }
        Text {
            anchors.verticalCenter: parent.verticalCenter
            visible: !root.kb.ffmpeg && root.kb.checked && root.file !== "" && root.kind !== "gif"
            text: "Install ffmpeg to send images and videos (GIFs work without it)."
            color: root.theme.danger
            font.family: root.theme.family
            font.pixelSize: root.theme.fsSmall
        }
    }

    Rectangle { width: root.width; height: 1; color: root.theme.divider }

    KbHeading { theme: root.theme; text: "Clock"; note: "Switch the screen between clock and animation on the keyboard itself; the driver can only set the time." }
    Row {
        spacing: 10
        DiskBtn {
            theme: root.theme
            icon: "schedule"
            text: "Set clock now"
            on: root.kb.connected
            onClicked: root.kb.syncClock(false)
        }
        PillToggle {
            anchors.verticalCenter: parent.verticalCenter
            theme: root.theme
            checked: !!root.kb.cfg.autoClock
            onToggled: (v) => root.kb.save({ autoClock: v })
        }
        Text {
            anchors.verticalCenter: parent.verticalCenter
            text: "Set it automatically whenever the keyboard connects"
            color: root.theme.text
            font.family: root.theme.family
            font.pixelSize: root.theme.fsSmall
        }
    }
    KbLevel {
        theme: root.theme
        label: "Clock slot"
        from: 1; to: 5
        value: root.kb.cfg.clockSlot
        onPicked: (v) => root.kb.save({ clockSlot: v })
    }
}
