pragma ComponentBehavior: Bound
// KbRemap.qml — Settings → Keyboard → Remap: the base and Fn layers. Click a key
// on the board, then choose what it sends: another key (with modifiers; press it
// to capture), a mouse button/wheel, a media key, a macro (once / N times /
// toggle / hold / click), up to three keys at once, nothing, or a raw aulactl
// action. Stored as aulactl action strings in settings.aula.keymaps[layer];
// Send replaces the whole layer (unlisted keys get their default back).
import QtQuick
import "aulalayout.js" as L

Column {
    id: root
    required property var theme
    required property var kb
    spacing: 12

    property string keyLayer: "base"
    property string sel: ""
    readonly property var map: kb.cfg.keymaps[root.keyLayer] || {}
    readonly property string action: root.sel !== "" ? (root.map[root.sel] || "") : ""
    readonly property var parsed: root.parse(root.action)
    readonly property int count: Object.keys(root.map).length

    // ---- action string ⇄ editor model ----
    function parse(a) {
        if (!a) return { type: "default" };
        if (a === "disabled") return { type: "disabled" };
        if (a.indexOf("mouse:") === 0) return { type: "mouse", name: a.slice(6) };
        if (a.indexOf("media:") === 0) return { type: "media", name: a.slice(6) };
        if (a.indexOf("multi:") === 0) return { type: "multi", keys: a.slice(6) };
        if (a.indexOf("consumer:") === 0) return { type: "raw", raw: a };
        if (a.indexOf("macro:") === 0) {
            var p = a.slice(6).split(":");
            return { type: "macro", index: parseInt(p[0]) || 0, mode: p[1] || "once" };
        }
        var parts = a.split("+");
        var key = parts.pop();
        return { type: "key", mods: parts, key: key };
    }
    function build(m) {
        switch (m.type) {
        case "default": return "";
        case "disabled": return "disabled";
        case "mouse": return "mouse:" + (m.name || "left");
        case "media": return "media:" + (m.name || "play");
        case "multi": return m.keys ? "multi:" + m.keys : "multi:";
        case "raw": return m.raw || "";
        case "macro": return "macro:" + (m.index || 0) + (m.mode && m.mode !== "once" ? ":" + m.mode : "");
        case "key": return (m.mods || []).concat([m.key || ""]).join("+");
        }
        return "";
    }
    function setAction(a) {
        if (root.sel === "") return;
        var layerMap = Object.assign({}, root.map);
        if (a === "") delete layerMap[root.sel]; else layerMap[root.sel] = a;
        var km = Object.assign({}, root.kb.cfg.keymaps);
        km[root.keyLayer] = layerMap;
        root.kb.save({ keymaps: km });
    }
    function patch(p) { root.setAction(root.build(Object.assign({}, root.parsed, p))); }
    function short(a) {
        return a.replace(/^mouse:/, "🖱").replace(/^media:/, "♪").replace(/^macro:/, "M")
                .replace(/^multi:/, "").replace(/^consumer:/, "").replace("disabled", "✕")
                .replace(/ctrl\+/g, "^").replace(/shift\+/g, "⇧").replace(/alt\+/g, "⌥").replace(/win\+/g, "◆");
    }
    readonly property var marks: {
        var m = {};
        for (var k in root.map) m[k] = root.short(root.map[k]);
        return m;
    }

    // ---- layer switch ----
    Row {
        spacing: 6
        KbChip { theme: root.theme; text: "Base layer"; on: root.keyLayer === "base"; onClicked: root.keyLayer = "base" }
        KbChip { theme: root.theme; text: "Fn layer"; on: root.keyLayer === "fn"; onClicked: root.keyLayer = "fn" }
        Item { width: 10; height: 1 }
        Text {
            anchors.verticalCenter: parent.verticalCenter
            text: root.count === 0 ? "all keys default" : root.count + " key" + (root.count === 1 ? "" : "s") + " remapped"
            color: root.theme.textDim
            font.family: root.theme.mono
            font.pixelSize: root.theme.fsSmall
        }
    }

    KbBoard {
        width: root.width
        theme: root.theme
        marks: root.marks
        selected: { var s = {}; if (root.sel !== "") s[root.sel] = true; return s; }
        onKeyHit: (name) => root.sel = (root.sel === name ? "" : name)
    }

    // ---- editor for the selected key ----
    Text {
        visible: root.sel === ""
        width: root.width
        wrapMode: Text.WordWrap
        text: "Pick a key on the board to remap it" + (root.keyLayer === "fn" ? " while Fn is held." : ".")
        color: root.theme.textDim
        font.family: root.theme.family
        font.pixelSize: root.theme.fsSmall
    }
    Column {
        visible: root.sel !== ""
        width: root.width
        spacing: 10

        Row {
            spacing: 8
            Text {
                anchors.verticalCenter: parent.verticalCenter
                text: (root.keyLayer === "fn" ? "Fn + " : "") + ((L.byName(root.sel) || {}).l || root.sel) + "  →"
                color: root.theme.text
                font.family: root.theme.mono
                font.pixelSize: root.theme.fsNormal
            }
            Text {
                anchors.verticalCenter: parent.verticalCenter
                text: root.action === "" ? "default" : root.action
                color: root.action === "" ? root.theme.textDim : root.theme.accent
                font.family: root.theme.mono
                font.pixelSize: root.theme.fsSmall
            }
        }
        Flow {
            width: root.width
            spacing: 6
            Repeater {
                model: [
                    { t: "default", l: "Default", i: "undo" },
                    { t: "key", l: "Key", i: "keyboard" },
                    { t: "mouse", l: "Mouse", i: "mouse" },
                    { t: "media", l: "Media", i: "music_note" },
                    { t: "macro", l: "Macro", i: "playlist_play" },
                    { t: "multi", l: "Multi-key", i: "join" },
                    { t: "disabled", l: "Disabled", i: "block" },
                    { t: "raw", l: "Raw", i: "code" }
                ]
                delegate: KbChip {
                    required property var modelData
                    theme: root.theme
                    text: modelData.l
                    icon: modelData.i
                    on: root.parsed.type === modelData.t
                    onClicked: {
                        var t = modelData.t;
                        if (t === root.parsed.type) return;
                        var m = { type: t };
                        if (t === "key") { m.mods = []; m.key = root.sel; }
                        if (t === "raw") m.raw = root.action;
                        if (t === "multi") m.keys = root.sel;
                        root.setAction(root.build(m));
                    }
                }
            }
        }

        // key + modifiers
        Column {
            visible: root.parsed.type === "key"
            spacing: 8
            Flow {
                width: root.width
                spacing: 6
                Repeater {
                    model: L.MODS
                    delegate: KbChip {
                        required property string modelData
                        theme: root.theme
                        mono: true
                        text: modelData
                        on: (root.parsed.mods || []).indexOf(modelData) >= 0
                        onClicked: {
                            var mods = (root.parsed.mods || []).slice();
                            var i = mods.indexOf(modelData);
                            if (i >= 0) mods.splice(i, 1); else mods.push(modelData);
                            root.patch({ mods: mods });
                        }
                    }
                }
            }
            Row {
                spacing: 8
                KbCapture {
                    theme: root.theme
                    onCaptured: (key, mods) => root.patch({ key: key, mods: mods.length ? mods : (root.parsed.mods || []) })
                }
                KbField {
                    width: 160
                    theme: root.theme
                    value: root.parsed.key || ""
                    placeholder: "key name or 0x68"
                    onCommitted: (t) => { if (t.trim() !== (root.parsed.key || "")) root.patch({ key: t.trim().toLowerCase() }); }
                }
            }
        }
        // mouse
        Flow {
            visible: root.parsed.type === "mouse"
            width: root.width
            spacing: 6
            Repeater {
                model: L.MOUSE
                delegate: KbChip {
                    required property string modelData
                    theme: root.theme
                    text: modelData
                    on: root.parsed.name === modelData
                    onClicked: root.patch({ name: modelData })
                }
            }
        }
        // media
        Flow {
            visible: root.parsed.type === "media"
            width: root.width
            spacing: 6
            Repeater {
                model: L.MEDIA
                delegate: KbChip {
                    required property string modelData
                    theme: root.theme
                    text: modelData
                    on: root.parsed.name === modelData
                    onClicked: root.patch({ name: modelData })
                }
            }
        }
        // macro
        Column {
            visible: root.parsed.type === "macro"
            spacing: 8
            KbLevel {
                theme: root.theme
                label: "Macro"
                from: 0
                to: Math.max(0, Math.min(15, root.kb.cfg.macros.length - 1))
                value: root.parsed.index || 0
                onPicked: (v) => root.patch({ index: v })
            }
            Row {
                spacing: 6
                Text {
                    width: 96
                    anchors.verticalCenter: parent.verticalCenter
                    text: "Plays"
                    color: root.theme.text
                    font.family: root.theme.family
                    font.pixelSize: root.theme.fsSmall
                }
                Repeater {
                    model: [{ m: "once", l: "once" }, { m: "x", l: "N times" }, { m: "toggle", l: "until pressed again" },
                            { m: "hold", l: "while held" }, { m: "click", l: "click" }]
                    delegate: KbChip {
                        required property var modelData
                        readonly property string cur: root.parsed.mode || "once"
                        theme: root.theme
                        text: modelData.l
                        on: modelData.m === "x" ? /^x\d+$/.test(cur) : cur === modelData.m
                        onClicked: root.patch({ mode: modelData.m === "x" ? "x3" : modelData.m })
                    }
                }
            }
            Row {
                visible: /^x\d+$/.test(root.parsed.mode || "")
                spacing: 6
                Text {
                    width: 96
                    anchors.verticalCenter: parent.verticalCenter
                    text: "Times (1–255)"
                    color: root.theme.text
                    font.family: root.theme.family
                    font.pixelSize: root.theme.fsSmall
                }
                KbField {
                    width: 70
                    theme: root.theme
                    value: (root.parsed.mode || "x3").slice(1)
                    onCommitted: (t) => { var n = parseInt(t); if (n >= 1 && n <= 255) root.patch({ mode: "x" + n }); }
                }
            }
            Text {
                visible: root.kb.cfg.macros.length === 0
                text: "No macros yet — write one on the Macros tab first."
                color: root.theme.danger
                font.family: root.theme.family
                font.pixelSize: root.theme.fsSmall
            }
        }
        // multi-key / raw
        Row {
            visible: root.parsed.type === "multi" || root.parsed.type === "raw"
            spacing: 8
            KbField {
                width: 260
                theme: root.theme
                value: root.parsed.type === "multi" ? (root.parsed.keys || "") : (root.parsed.raw || "")
                placeholder: root.parsed.type === "multi" ? "a+b+c (up to 3 keys)" : "e.g. consumer:0x224 or ctrl+0x46"
                onCommitted: (t) => root.patch(root.parsed.type === "multi" ? { keys: t.trim() } : { raw: t.trim() })
            }
            Text {
                anchors.verticalCenter: parent.verticalCenter
                text: root.parsed.type === "multi" ? "pressed together" : "any aulactl action"
                color: root.theme.textDim
                font.family: root.theme.family
                font.pixelSize: root.theme.fsSmall
            }
        }
    }

    Rectangle { width: root.width; height: 1; color: root.theme.divider }
    Row {
        spacing: 8
        DiskBtn {
            theme: root.theme
            primary: true
            icon: "send"
            text: "Send " + (root.keyLayer === "fn" ? "Fn" : "base") + " layer"
            on: root.kb.connected
            onClicked: root.kb.sendRemap(root.keyLayer, root.map)
        }
        DiskBtn {
            theme: root.theme
            icon: "restart_alt"
            text: "Reset layer"
            on: root.count > 0
            onClicked: {
                var km = Object.assign({}, root.kb.cfg.keymaps);
                km[root.keyLayer] = {};
                root.kb.save({ keymaps: km });
                root.sel = "";
            }
        }
    }
    Text {
        width: root.width
        wrapMode: Text.WordWrap
        text: "Sending replaces the whole layer: keys not remapped here go back to their default."
        color: root.theme.textDim
        font.family: root.theme.family
        font.pixelSize: root.theme.fsSmall
    }
}
