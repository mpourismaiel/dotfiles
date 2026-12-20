pragma ComponentBehavior: Bound
// Theme.qml — one place for all colours, metrics and timings. Change here to
// restyle the whole pill. Instantiated once in init.qml as `Theme { id: theme }`
// and passed into every menu component as `theme`.
//
// Colours are now user-customisable at runtime (Settings → Appearance). Each
// colour reads from the `overrides` map (a { key: "<css colour>" } object, bound
// in init.qml to the persisted theme.json JsonAdapter); a missing/blank entry
// falls back to the built-in default in `defaults`. So the shipped palette lives
// in `defaults`, the user's edits live in theme.json, and every widget just reads
// `theme.<key>` as before. `palette` describes the editable list (order + labels
// + groups) that the Appearance page renders, and `presets` are the one-click
// starting points.
import QtQuick

QtObject {
    id: theme


    // Orbit + Cove. Values match the approved desktop layout.
    readonly property int orbitIcon: 18
    readonly property int orbitPad: 18
    readonly property int orbitTop: 9
    readonly property int orbitBarHeight: 41
    readonly property var orbitRestHeights: [18, 24, 28]
    readonly property int orbitDefaultRestHeight: 24
    readonly property int orbitRestText: 14
    readonly property int orbitRestGap: 4
    function resolveOrbitRestHeight(value) {
        // Keep the user's choice of small, default or large across the resize.
        const previousIndex = [12, 16, 20].indexOf(value);
        if (previousIndex >= 0) return orbitRestHeights[previousIndex];
        return orbitRestHeights.includes(value) ? value : orbitDefaultRestHeight;
    }

    readonly property int orbitRevealDelay: 115
    readonly property int orbitHideDelay: 170
    readonly property color orbitRestClock: "#19191b"
    readonly property color orbitRestMeeting: "#413124"
    readonly property color orbitRestNotice: "#303137"
    readonly property color orbitRestAmber: "#ffd09b"
    // Ribbon. Level readings share a fixed track and a fixed number column.
    readonly property int orbitFeedbackHeight: 38
    readonly property int orbitFeedbackHold: 1650
    readonly property int orbitFeedbackEnter: orbitReduceMotion ? 0 : 300
    readonly property int orbitFeedbackExit: orbitReduceMotion ? 0 : 220
    readonly property int orbitFeedbackChange: orbitReduceMotion ? 0 : 165
    readonly property int orbitFeedbackLimit: 3
    readonly property int orbitFeedbackDotsLimit: 8
    readonly property int orbitFeedbackDot: 5
    readonly property int orbitFeedbackDotGap: 3
    readonly property int orbitFeedbackText: 14
    readonly property int orbitFeedbackIcon: 19
    readonly property int orbitFeedbackLevelWidth: 184
    readonly property int orbitFeedbackSpeakerWidth: 154
    readonly property int orbitFeedbackMicWidth: 121
    readonly property int orbitFeedbackLayoutWidth: 132
    readonly property int orbitFeedbackDesktopWidth: 133
    readonly property int orbitFeedbackMaxWidth: 242
    readonly property int orbitFeedbackTrack: 88
    readonly property int orbitFeedbackPercentWidth: 36
    readonly property int orbitFeedbackTicks: 18
    readonly property int orbitFeedbackCompactTicks: 10
    readonly property int orbitFeedbackTickGap: 2
    readonly property int orbitFeedbackTallTick: 17
    readonly property int orbitFeedbackTick: 14
    readonly property color orbitFeedbackRule: "#494847"
    readonly property int orbitInset: 4
    readonly property int orbitGap: 6
    readonly property int orbitGapWide: 10
    readonly property int orbitControl: 31
    readonly property int orbitButtonPad: 12
    readonly property int orbitCompactPad: 9
    readonly property int orbitMiniPad: 16
    readonly property int orbitMiniHeight: 36
    readonly property int orbitCard: 16
    readonly property int orbitTile: 12
    readonly property int orbitPanel: 24
    readonly property int orbitText: 13
    readonly property int orbitSmall: 16
    readonly property int orbitHeading: 23
    readonly property int orbitClockSize: 19
    readonly property int orbitTimeSize: 43
    readonly property int orbitTimeCard: 120
    readonly property int orbitCityHeight: 84
    readonly property int orbitCityTime: 22
    readonly property int orbitMaxClocks: 12
    readonly property int orbitClockBody: 525
    readonly property int orbitCalendarWidth: 848
    readonly property int orbitCalendarHeight: 514
    readonly property int orbitDayWidth: 358
    readonly property int orbitDayHeight: 78
    readonly property int orbitCaption: 12
    readonly property int orbitSectionTitle: 17
    readonly property int orbitDateSize: 18
    readonly property int orbitDateSmall: 11
    readonly property int orbitDateDot: 4
    readonly property int orbitCalendarInset: 2
    readonly property int orbitEventTimeWidth: 48
    readonly property int orbitWeekWidth: 30
    readonly property int orbitAgendaHeight: 460
    readonly property int orbitFocusDelay: 60
    readonly property int orbitToolHeight: 76
    readonly property int orbitToolIcon: 23
    readonly property int orbitAppWidth: 72
    readonly property int orbitAppHeight: 68
    readonly property int orbitAppIcon: 32
    readonly property int orbitBadge: 17
    readonly property int orbitSelection: 3
    readonly property int orbitRowHeight: 40
    readonly property int orbitListLimit: 250
    readonly property int orbitFast: 150
    readonly property int orbitMotion: 285
    readonly property int orbitConnection: 58
    readonly property int orbitDefaultWidth: 452
    // Taskbar, Sidecar and the floating drawing surface.
    readonly property int taskSlot: 48
    readonly property int taskFlyWidth: 414
    readonly property int taskHeight: 62
    readonly property int taskMaxWidth: 858
    readonly property int taskDelay: 185
    readonly property int taskBadgeText: 11
    readonly property int inkButton: 36
    readonly property int inkPanel: 20
    readonly property int inkStep: 32
    readonly property int inkTooltipDelay: 550
    readonly property real inkHighlightOpacity: 0.42
    readonly property int inkDefaultWidth: 4
    readonly property int inkTextSize: 22
    readonly property var shotPalette: ["#e6402e", "#f5a623", "#f8e71c", "#2ecc71", "#3aa0ff", "#b06bff", "#ffffff", "#1b1712"]
    readonly property int inkHeader: 52
    readonly property int boardWidth: 948
    readonly property int boardHeight: 584
    readonly property int boardRail: 150
    readonly property int boardMinWidth: 462
    readonly property int boardMinHeight: 370
    readonly property int boardDotPitch: 20
    readonly property real tracePhotoOpacity: 0.50
    readonly property int boardGrabDelay: 180
    readonly property color boardPaper: "#222526"
    readonly property color boardDot: "#28ddd5ba"
    readonly property var inkPalette: ["#ff816f", "#ffd566", "#74d8b4", "#82b5ff", "#f7f5ec", "#222932", "#b58aff", "#ed443b"]
    readonly property int orbitWindowsWidth: 624
    readonly property int orbitClockWidth: 446
    readonly property int orbitInboxWidth: 424
    readonly property int orbitDeviceWidth: 464
    readonly property int orbitNotificationPeek: 7
    readonly property int orbitArrivalHeight: 75
    readonly property int orbitNotificationStackSize: 3
    readonly property color orbitPaper: "#fbfbfa"
    readonly property color orbitInk: "#17191d"
    readonly property color orbitLightInk: "#212427"
    readonly property color orbitDarkHighlight: "#383a3f"
    readonly property color orbitActive: "#222323"
    readonly property color orbitLightHover: "#e9e8e5"
    readonly property color orbitLive: "#ff9083"
    readonly property color orbitDawnLeft: "#302d40"
    readonly property color orbitDawnRight: "#d5845a"
    readonly property color orbitSun: "#ffddb0"

    property bool orbitReduceMotion: false
    readonly property int orbitAnimation: orbitReduceMotion ? 0 : orbitMotion
    readonly property int orbitHover: orbitReduceMotion ? 0 : orbitFast
    readonly property string orbitSans: fontAvailable("Inter") ? "Inter" : family
    readonly property string orbitSerif: fontAvailable("DM Serif Display") ? "DM Serif Display" : serif
    readonly property string orbitClockFamily: effectiveClockStyle === "1a" ? orbitSerif
        : clockStyleDef(effectiveClockStyle).font || orbitSans
    readonly property var orbitIcons: ({
        "text": "M4 7V4h16v3m-8-3v16m-4 0h8",
        "laser": "m4 20 9-9m3-3 2-2m-7-1V2m8 11h3M6 6l-2-2m14 14 2 2",
        "crop": "M3 9V5q0-2 2-2h4m6 0h4q2 0 2 2v4m0 6v4q0 2-2 2h-4m-6 0H5q-2 0-2-2v-4M9 12h6m-3-3v6",
        "pen": "M4 16 16 4q2-2 4 0t0 4L8 20l-5 1zM14 6l4 4M4 16l4 4",
        "hand": "M8 13V5c0-2 3-2 3 0v6-8c0-2 3-2 3 0v8-6c0-2 3-2 3 0v7-4c0-2 3-2 3 0v7q0 7-7 7c-5 0-6-4-10-10q0-3 3-1l2 2",
        "board": "M3 4h18v15H3zM7 14q4-6 5-3t5-2M12 19v3",
        "erase": "m3 13 10-10 8 8-10 10H8l-5-5q-2-2 0-3M8 8l8 8M9 21h12",
        "undo": "M3 10h11c10 0 9 10 1 10h-3M8 5l-5 5 5 5",
        "redo": "M21 10H10C0 10 1 20 9 20h3M16 5l5 5-5 5",
        "rect": "M3 5H21V19H3Z",
        "line": "M4 20 20 4",
        "clear": "M3 6h18M9 6V3h6v3M5 6l1 15h12l1-15M10 10v7m4-7v7",
        "copy": "M8 8h12v13H8zM4 16H3V3h12v1",
        "mark": "m3 17 4 4 4-4-4-4zM7 13l10-10 5 5-10 10-5-5M2 21h6",
        "fit": "M3 8h5V3M16 3v5h5m0 8h-5v5M8 21v-5H3",
        "resize": "M5 20l15-15M12 20l8-8m-1 8 1-1",
        "fill": "M3 4h18v16H3zM4 8h16M4 12h16M4 16h16",
        "trace": "M4 9V4h5m6 0h5v5m0 6v5h-5m-6 0H4v-5M8 15q5-8 5-4t4-2",
        "cove": "M1 5h2c4 0 1 12 8 12h2c7 0 4-12 8-12h2 M9 11h6",
        "orbit": "M9 12a3 3 0 1 0 6 0 3 3 0 1 0-6 0M3 12a9 9 0 1 1 9 9M4 17a2 2 0 1 0 4 0 2 2 0 1 0-4 0",
        "margin": "M4 6a4 4 0 0 1 8 0v12a4 4 0 0 1-8 0zM17 5h3M17 12h3M17 19h3",
        "notes": "M5 2.7h12a2 2 0 0 1 2 2v16.6H6a2 2 0 0 1-2-2V4a1.3 1.3 0 0 1 1-1.3M4 18h15M8 7h7M8 11h5",
        "down": "m6 9 6 6 6-6",
        "up": "m6 15 6-6 6 6",
        "left": "m15 6-6 6 6 6",
        "right": "m9 6 6 6-6 6",
        "arrow": "M4 12h15m-6-6 6 6-6 6",
        "arrowup": "M12 20V4m-6 6 6-6 6 6",
        "leave": "M7 17 18 6M7 6h11v11",
        "full": "M3 9V3h6m6 0h6v6m0 6v6h-6m-6 0H3v-6",
        "win": "M8 7V5q0-2 2-2h9q2 0 2 2v8q0 2-2 2h-2M5 8h9q2 0 2 2v9q0 2-2 2H5q-2 0-2-2v-9q0-2 2-2Z",
        "close": "m6 6 12 12M6 18 18 6",
        "plus": "M5 12h14M12 5v14",
        "minus": "M5 12h14",
        "zoom": "M17 17l5 5M8 11h6m-3-3v6M3 11a8 8 0 1 1 16 0 8 8 0 0 1-16 0",
        "out": "M17 17l5 5M8 11h6M3 11a8 8 0 1 1 16 0 8 8 0 0 1-16 0",
        "search": "M17 17l5 5M3 11a8 8 0 1 1 16 0 8 8 0 0 1-16 0",
        "grid": "M3 3h7v7H3zM14 3h7v7h-7zM3 14h7v7H3zM14 14h7v7h-7z",
        "tiles": "M3 4h18v16H3zM12 4v16M12 12h9",
        "list": "M4 6h16M4 12h16M4 18h16",
        "photo": "M5 3h14q2 0 2 2v14q0 2-2 2H5q-2 0-2-2V5q0-2 2-2zM3 17l5-5 3 3 4-5 6 7M8 7a1 1 0 1 0 2 0 1 1 0 1 0-2 0",
        "folder": "M2 7V5a2 2 0 0 1 2-2h5l3 4h8a2 2 0 0 1 2 2v9a2 2 0 0 1-2 2H4q-2 0-2-2zM2 9h20",
        "lock": "M6 10h12q2 0 2 2v7q0 2-2 2H6q-2 0-2-2v-7q0-2 2-2M7 10V7a5 5 0 1 1 10 0v3M12 14v3",
        "home": "m3 10 9-7 9 7v10H3zM9 20v-7h6v7",
        "download": "M12 3v12m-5-5 5 5 5-5M3 16v5h18v-5",
        "bookmark": "M5 5q0-2 2-2h10q2 0 2 2v16l-7-5-7 5Z",
        "pin": "M9 3h6v6l3 4v2H6v-2l3-4zM12 15v6",
        "check": "m4 12 5 5L20 6",
        "build": "M3 12a9 9 0 1 1 18 0 9 9 0 1 1-18 0M8 12l3 3 5-6",
        "agenda": "M4 5h16q1 0 1 2v12q0 2-2 2H5q-2 0-2-2V7q0-2 1-2M7 3v4M17 3v4M3 10h18M8 14h3M14 14h2M8 17h3",
        "time": "M12 3a9 9 0 1 1 0 18 9 9 0 1 1 0-18M12 7v5l3 2",
        "bell": "M5 10a7 7 0 0 1 14 0v3l2 4H3l2-4zM10 20q2 2 4 0",
        "reply": "M9 5 3 11l6 6M3 11h11q7 0 7 8",
        "inbox": "M3 13 6 4h12l3 9v6H3zM3 13h5l2 3h4l2-3h5",
        "tray": "M3 7h4m5 0h9M3 17h9m5 0h4M7 7a2.5 2.5 0 1 0 5 0 2.5 2.5 0 1 0-5 0M12 17a2.5 2.5 0 1 0 5 0 2.5 2.5 0 1 0-5 0",
        "cast": "M7 18H4q-2 0-2-2V6q0-2 2-2h16q2 0 2 2v10q0 2-2 2h-3M8 12l4-4 4 4M12 8v13",
        "screen": "M2 4h20v14H2zM8 21h8M12 18v3",
        "mic": "M9 6a3 3 0 1 1 6 0v5a3 3 0 0 1-6 0zM5 10v1a7 7 0 0 0 14 0v-1M12 18v3M9 21h6",
        "mute": "M9 5a3 3 0 0 1 6 1v5m-6-2v2a3 3 0 0 0 4 3M5 10v1a7 7 0 0 0 12 5M19 12v-2M12 18v3M9 21h6M3 3l18 18",
        "video": "M4 6h10q1 0 1 2v9q0 1-1 1H4q-2 0-2-2V8q0-2 2-2zM15 10l7-4v12l-7-4",
        "wifi": "M2 8a16 16 0 0 1 20 0M5 12a11 11 0 0 1 14 0M8 16a6 6 0 0 1 8 0M12 20h.1",
        "battery": "M3 6h15q2 0 2 2v8q0 2-2 2H3q-1 0-1-1V7q0-1 1-1zM22 10v4M5 9v6m3-6v6m3-6v6m3-6v6",
        "bluetooth": "M5 6l13 11-6 5V2l6 5L5 18",
        "speaker": "M3 9h4l5-4v14l-5-4H3zM16 8q4 4 0 8M19 5q6 7 0 14",
        "speakerMuted": "M3 9h4l5-4v14l-5-4H3zM16 9l5 6M21 9l-5 6",
        "sun": "M7 12a5 5 0 1 0 10 0 5 5 0 1 0-10 0M12 2v2M12 20v2M2 12h2m16 0h2M5 5l1 1m12 12 1 1M5 19l1-1M18 6l1-1",
        "moon": "M21 14A9 9 0 0 1 10 3a9 9 0 1 0 11 11z",
        "phone": "M7 2h10q1 0 1 2v16q0 2-1 2H7q-1 0-1-2V4q0-2 1-2zM11 19h2",
        "cloud": "M6 18a4 4 0 1 1 0-8 6 6 0 0 1 12 0 4 4 0 1 1 0 8z",
        "vpn": "M12 2 3 6v5q1 7 9 11 8-4 9-11V6zM8 12l3 3 5-6",
        "clip": "M9 4H6q-2 0-2 2v13q0 2 2 2h12q2 0 2-2V6q0-2-2-2h-3M9 3h6v4H9z",
        "power": "M12 2v10M6 6a9 9 0 1 0 12 0",
        "play": "M6 4v16l13-8Z",
        "pause": "M7 5h3v14H7zM14 5h3v14h-3z",
        "next": "M5 6v12l10-6zM17 6h2v12h-2z",
        "prev": "M19 6v12L9 12zM7 6H5v12h2z",
        "shuffle": "M4 6h3c4 0 6 12 10 12h3m-3-3 3 3-3 3M4 18h3l3-4m4-5 2-3h4m-3-3 3 3-3 3",
        "heart": "M12 20 4 12C-2 5 7 0 12 7c5-7 14-2 8 5z",
        "adjust": "M9 3h6v3l2 1 3-1 2 5-3 2v2l1 3-4 3-3-2h-2l-3 2-4-3 1-3v-2l-3-2 2-5 3 1 2-1zM9 12a3 3 0 1 0 6 0 3 3 0 1 0-6 0",
        "cursor": "m3 2 17 11-7 1 3 6-3 1-3-6-5 5Z",
        "map": "m2 6 7-3 6 3 7-3v15l-7 3-6-3-7 3zM9 3v15M15 6v15",
        "code": "m7 7-5 5 5 5M17 7l5 5-5 5M14 4l-4 16",
        "back": "M4 12h16M10 6l-6 6 6 6",
        "refresh": "M2 9a10 10 0 1 1 2 9M2 3v6h6",
        "star": "M12 2l3 7 7 1-5 5 1 7-6-4-6 4 1-7-5-5 7-1z",
        "stack": "M12 3 2 8l10 5 10-5zM2 12l10 5 10-5M2 16l10 5 10-5",
        "drag": "M9 5h.1M15 5h.1M9 12h.1M15 12h.1M9 19h.1M15 19h.1",
        "dots": "M5 12h.1M12 12h.1M19 12h.1",
        "game": "M8 6h8c4 0 5 5 6 11 0 3-3 4-5 1l-2-3H9l-2 3c-2 3-5 2-5-1C3 11 4 6 8 6ZM6 10h4m-2-2v4m7-1h.1m2-2h.1",
        "smile": "M2 12a10 10 0 1 0 20 0 10 10 0 1 0-20 0M8 14q4 5 8 0M8.5 9h.1m6.8 0h.1",
        "disk": "M5 4h14l3 10v4q0 2-2 2H4q-2 0-2-2v-4zM2 14h20M6 17h.1m3 0h.1",
        "wallet": "M20 9V7H5a2 2 0 0 1 0-4h12v4M3 5v13q0 2 2 2h15V9m1 2h-6a2 2 0 0 0 0 5h6z",
        "plant": "M11 17Q5 17 4 7q5 1 7 5 3-7 10-9 1 13-9 14M12 20v-6l4-4",
        "key": "M2 5h20v14H2zM6 9h.1m3.9 0h.1m3.9 0h.1m3.9 0h.1M6 12h.1m3.9 0h.1m3.9 0h.1m3.9 0h.1M8 15h8",
        "capture": "M9 3H4v5M15 3h5v5M9 21H4v-5M15 21h5v-5M8 12a4 4 0 1 0 8 0 4 4 0 1 0-8 0",
        "save": "M4 4h16v16H4zM9 4v5h6V4M8 20v-6h8v6",
        "label": "M3 12V4h8l10 10-8 8zM7 8h.1",
        "eye": "M2 12Q12-3 22 12 12 27 2 12ZM9 12a3 3 0 1 0 6 0 3 3 0 1 0-6 0"
    })

    // ---- user overrides (bound to theme.json in init.qml) ----
    // { "<key>": "<css colour string>" }. Blank/absent → use defaults[key].
    property var overrides: ({})

    // ---- shipped palette (Terminal 79 — warm amber-phosphor analog deck) ----
    // Single source of truth for the built-in colours. Stored as CSS strings so
    // they round-trip through the same parseColor() the user's overrides use.
    readonly property var defaults: ({
        "desk":          "#0d0d0e",
        "bg":            "#191816",
        "bgElevated":    "#252422",
        "card":          "#2b2926",
        "row":           "#2b2926",
        "rowHi":         "#392f24",
        "bgHover":       "#403e39",
        "border":        "rgba(255, 255, 255, 0.09)",
        "borderStrong":  "rgba(255, 255, 255, 0.22)",
        "divider":       "rgba(255, 255, 255, 0.09)",
        "track":         "rgba(236, 228, 214, 0.14)",
        "text":          "#fafafa",
        "textDim":       "#bfbab1",
        "faint":         "#9e9991",
        "accent":        "#ffbb7c",
        "accentSoft":    "rgba(255, 187, 124, 0.14)",
        "accentDim":     "#392f24",
        "danger":        "#d95435",
        "good":          "#3ecf8e",
        "success":       "#a8d5a4",
        "money":         "#d9a441",
        "event":         "#6ea8d8",
        "plum":          "#b08ac9",
        "umber":         "#8b7a5c",
        "slate":         "#4b443a",
        "bgTranslucent": "rgba(25, 24, 22, 0.9)",
        "bgGradTop":     "rgba(42, 36, 27, 0.82)",
        "bgGradBottom":  "rgba(21, 17, 12, 0.66)"
    })

    // resolve one palette key to a live colour: user override if set, else default.
    function _col(key) {
        var o = overrides ? overrides[key] : undefined;
        return parseColor((o !== undefined && o !== null && o !== "") ? o : defaults[key]);
    }
    // the raw css string currently in effect for a key (override or default) — used
    // by the Appearance page to seed its inputs and to export the whole theme.
    function colorString(key) {
        var o = overrides ? overrides[key] : undefined;
        return (o !== undefined && o !== null && o !== "") ? o : defaults[key];
    }

    // ---- palette (all values below resolve through overrides → defaults) ----
    readonly property color desk:         _col("desk")          // deepest desktop wash
    readonly property color bg:           _col("bg")            // panel / pill base
    readonly property color bgElevated:   _col("bgElevated")    // cards / popups / menus
    readonly property color card:         _col("card")          // notification cards (was alias of bgElevated)
    readonly property color row:          _col("row")           // resting list rows / tiles
    readonly property color rowHi:        _col("rowHi")         // selected / active / hover-highlight rows
    readonly property color bgHover:      _col("bgHover")       // shared hover square + hovered surfaces
    readonly property color border:       _col("border")       // hairline (--line)
    readonly property color borderStrong: _col("borderStrong") // (--line-2)
    readonly property color divider:      _col("divider")      // (--line)
    readonly property color text:         _col("text")         // primary cream
    readonly property color textDim:      _col("textDim")      // secondary (--dim)
    readonly property color faint:        _col("faint")        // tertiary / idle glyphs (--faint)
    readonly property color accent:       _col("accent")       // vermillion
    readonly property color accentSoft:   _col("accentSoft")   // accent tint bg
    readonly property color accentDim:    _col("accentDim")    // selected / active background tint
    readonly property color danger:       _col("danger")       // destructive
    readonly property color good:         _col("good")         // green (privacy/live cue)
    readonly property color success:      _col("success")      // pastel green (all-done / completed cue)
    readonly property color money:        _col("money")        // gold (finance dots / figures)
    readonly property color event:        _col("event")        // soft blue (Google-calendar event dot / times)
    readonly property color plum:         _col("plum")         // Disk window: games
    readonly property color umber:        _col("umber")        // Disk window: caches
    readonly property color slate:        _col("slate")        // Disk window: system
    readonly property color track:        _col("track")        // toggle / slider track

    // resting (collapsed, un-hovered) pill: translucent + dimmed (see init.qml).
    // NOTE: this is alpha translucency only — true backdrop blur needs the KWin
    // blur protocol, which Quickshell does not expose.
    readonly property color bgTranslucent: _col("bgTranslucent")
    // resting-pill gradient (translucent, no border): warmer/lighter top fading to
    // a darker bottom, so the floating pill blends with whatever is behind it.
    readonly property color bgGradTop:     _col("bgGradTop")
    readonly property color bgGradBottom:  _col("bgGradBottom")
    readonly property real idleOpacity:    0.86

    // ---- Appearance page metadata --------------------------------------------
    // Ordered, grouped list of the editable colours above. The Appearance page
    // renders one ColorField per entry (a group header starts a new section).
    readonly property var palette: [
        // Ordered as you'd build a theme top-down: the backgrounds first, then the
        // text on them, then the accent, then the hairline details, the semantic
        // status colours, and finally the niche resting-pill (collapsed) colours.
        { "group": "Surfaces",     "key": "bg",            "label": "Pill / panel base" },
        { "group": "Surfaces",     "key": "bgElevated",    "label": "Menus / popups" },
        { "group": "Surfaces",     "key": "card",          "label": "Notification cards" },
        { "group": "Surfaces",     "key": "row",           "label": "List rows / tiles" },
        { "group": "Surfaces",     "key": "rowHi",         "label": "Active / hover row" },
        { "group": "Surfaces",     "key": "bgHover",       "label": "Hover square" },
        { "group": "Surfaces",     "key": "desk",          "label": "Desktop wash" },
        { "group": "Text",         "key": "text",          "label": "Primary text" },
        { "group": "Text",         "key": "textDim",       "label": "Secondary text" },
        { "group": "Text",         "key": "faint",         "label": "Faint / idle glyphs" },
        { "group": "Accent",       "key": "accent",        "label": "Accent" },
        { "group": "Accent",       "key": "accentSoft",    "label": "Accent tint" },
        { "group": "Accent",       "key": "accentDim",     "label": "Accent selected bg" },
        { "group": "Lines",        "key": "border",        "label": "Hairline border" },
        { "group": "Lines",        "key": "borderStrong",  "label": "Strong border" },
        { "group": "Lines",        "key": "divider",       "label": "Divider" },
        { "group": "Lines",        "key": "track",         "label": "Toggle / slider track" },
        { "group": "Status",       "key": "good",          "label": "Good / live cue" },
        { "group": "Status",       "key": "success",       "label": "Success / completed" },
        { "group": "Status",       "key": "danger",        "label": "Danger / destructive" },
        { "group": "Status",       "key": "money",         "label": "Money / finance" },
        { "group": "Status",       "key": "event",         "label": "Calendar event" },
        { "group": "Resting pill", "key": "bgTranslucent", "label": "Resting fill" },
        { "group": "Resting pill", "key": "bgGradTop",     "label": "Resting gradient top" },
        { "group": "Resting pill", "key": "bgGradBottom",  "label": "Resting gradient bottom" }
    ]

    // ---- pre-configured themes (Appearance page grid) ----
    // `colors` is an overrides map; the empty map means "everything at defaults",
    // so applying "Default" simply clears the user's edits.
    readonly property var presets: [
        { "name": "Default", "colors": ({}) },
        { "name": "Catppuccin Mocha", "colors": ({
            "desk": "#11111b", "bg": "#1e1e2e", "bgElevated": "#252539", "card": "#252539",
            "row": "#313244", "rowHi": "#3d3355", "bgHover": "#3d3355",
            "border": "rgba(205, 214, 244, 0.12)", "borderStrong": "rgba(205, 214, 244, 0.22)",
            "divider": "rgba(205, 214, 244, 0.12)", "track": "rgba(205, 214, 244, 0.14)",
            "text": "#cdd6f4", "textDim": "#a6adc8", "faint": "#7f849c",
            "accent": "#cba6f7", "accentSoft": "rgba(203, 166, 247, 0.15)", "accentDim": "#3d3355",
            "danger": "#f38ba8", "good": "#a6e3a1", "success": "#94e2d5", "money": "#f9e2af", "event": "#89b4fa",
            "bgTranslucent": "rgba(30, 30, 46, 0.72)", "bgGradTop": "rgba(45, 45, 61, 0.82)", "bgGradBottom": "rgba(11, 11, 21, 0.66)"
        }) },
        { "name": "Catppuccin Latte", "colors": ({
            "desk": "#dce0e8", "bg": "#eff1f5", "bgElevated": "#e6e9ef", "card": "#e6e9ef",
            "row": "#dce0e8", "rowHi": "#e5dcf7", "bgHover": "#e5dcf7",
            "border": "rgba(76, 79, 105, 0.12)", "borderStrong": "rgba(76, 79, 105, 0.22)",
            "divider": "rgba(76, 79, 105, 0.12)", "track": "rgba(76, 79, 105, 0.14)",
            "text": "#4c4f69", "textDim": "#6c6f85", "faint": "#8c8fa1",
            "accent": "#8839ef", "accentSoft": "rgba(136, 57, 239, 0.15)", "accentDim": "#e5dcf7",
            "danger": "#d20f39", "good": "#179299", "success": "#40a02b", "money": "#df8e1d", "event": "#1e66f5",
            "bgTranslucent": "rgba(239, 241, 245, 0.72)", "bgGradTop": "rgba(249, 251, 255, 0.82)", "bgGradBottom": "rgba(214, 218, 226, 0.66)"
        }) },
        { "name": "Nord", "colors": ({
            "desk": "#242933", "bg": "#2e3440", "bgElevated": "#3b4252", "card": "#3b4252",
            "row": "#434c5e", "rowHi": "#4c566a", "bgHover": "#4c566a",
            "border": "rgba(236, 239, 244, 0.12)", "borderStrong": "rgba(236, 239, 244, 0.22)",
            "divider": "rgba(236, 239, 244, 0.12)", "track": "rgba(236, 239, 244, 0.14)",
            "text": "#eceff4", "textDim": "#c4ccd9", "faint": "#7b8494",
            "accent": "#88c0d0", "accentSoft": "rgba(136, 192, 208, 0.15)", "accentDim": "#4c566a",
            "danger": "#bf616a", "good": "#8fbcbb", "success": "#a3be8c", "money": "#ebcb8b", "event": "#81a1c1",
            "bgTranslucent": "rgba(46, 52, 64, 0.72)", "bgGradTop": "rgba(61, 67, 79, 0.82)", "bgGradBottom": "rgba(30, 35, 45, 0.66)"
        }) },
        { "name": "Dracula", "colors": ({
            "desk": "#191a21", "bg": "#21222c", "bgElevated": "#282a36", "card": "#282a36",
            "row": "#343746", "rowHi": "#44475a", "bgHover": "#44475a",
            "border": "rgba(248, 248, 242, 0.12)", "borderStrong": "rgba(248, 248, 242, 0.22)",
            "divider": "rgba(248, 248, 242, 0.12)", "track": "rgba(248, 248, 242, 0.14)",
            "text": "#f8f8f2", "textDim": "#c0c2d1", "faint": "#6272a4",
            "accent": "#bd93f9", "accentSoft": "rgba(189, 147, 249, 0.15)", "accentDim": "#44475a",
            "danger": "#ff5555", "good": "#50fa7b", "success": "#69ff94", "money": "#f1fa8c", "event": "#8be9fd",
            "bgTranslucent": "rgba(33, 34, 44, 0.72)", "bgGradTop": "rgba(48, 49, 59, 0.82)", "bgGradBottom": "rgba(19, 20, 27, 0.66)"
        }) },
        { "name": "Everforest Dark", "colors": ({
            "desk": "#1e2326", "bg": "#272e33", "bgElevated": "#2e383c", "card": "#2e383c",
            "row": "#374145", "rowHi": "#4c3743", "bgHover": "#4c3743",
            "border": "rgba(211, 198, 170, 0.12)", "borderStrong": "rgba(211, 198, 170, 0.22)",
            "divider": "rgba(211, 198, 170, 0.12)", "track": "rgba(211, 198, 170, 0.14)",
            "text": "#d3c6aa", "textDim": "#9da9a0", "faint": "#7a8478",
            "accent": "#a7c080", "accentSoft": "rgba(167, 192, 128, 0.15)", "accentDim": "#4c3743",
            "danger": "#e67e80", "good": "#83c092", "success": "#a7c080", "money": "#dbbc7f", "event": "#7fbbb3",
            "bgTranslucent": "rgba(39, 46, 51, 0.72)", "bgGradTop": "rgba(54, 61, 66, 0.82)", "bgGradBottom": "rgba(24, 29, 32, 0.66)"
        }) },
        { "name": "Kanagawa Wave", "colors": ({
            "desk": "#16161d", "bg": "#1f1f28", "bgElevated": "#2a2a37", "card": "#2a2a37",
            "row": "#363646", "rowHi": "#43242b", "bgHover": "#43242b",
            "border": "rgba(220, 215, 186, 0.12)", "borderStrong": "rgba(220, 215, 186, 0.22)",
            "divider": "rgba(220, 215, 186, 0.12)", "track": "rgba(220, 215, 186, 0.14)",
            "text": "#dcd7ba", "textDim": "#c8c093", "faint": "#727169",
            "accent": "#7e9cd8", "accentSoft": "rgba(126, 156, 216, 0.15)", "accentDim": "#43242b",
            "danger": "#e46876", "good": "#98bb6c", "success": "#87a987", "money": "#e6c384", "event": "#7fb4ca",
            "bgTranslucent": "rgba(31, 31, 40, 0.72)", "bgGradTop": "rgba(46, 46, 55, 0.82)", "bgGradBottom": "rgba(16, 16, 23, 0.66)"
        }) }
    ]

    // ---- colour helpers -------------------------------------------------------
    // parseColor(): turn any CSS colour string into a Qt colour. Supports #rgb,
    // #rgba, #rrggbb, #rrggbbaa, rgb()/rgba(), hsl()/hsla() (comma-, space- or
    // slash-separated, with optional % units) and falls back to letting Qt coerce
    // named colours ("red") / anything else it understands.
    function parseColor(str) {
        if (str === undefined || str === null)
            return Qt.rgba(0, 0, 0, 0);
        if (typeof str !== "string")
            return str;
        var s = str.trim();
        if (s === "")
            return Qt.rgba(0, 0, 0, 0);
        var m;
        if (s.charAt(0) === "#") {
            var h = s.substring(1);
            var r, g, b, a = 1;
            if (h.length === 3 || h.length === 4) {
                r = parseInt(h.charAt(0) + h.charAt(0), 16);
                g = parseInt(h.charAt(1) + h.charAt(1), 16);
                b = parseInt(h.charAt(2) + h.charAt(2), 16);
                if (h.length === 4)
                    a = parseInt(h.charAt(3) + h.charAt(3), 16) / 255;
            } else if (h.length === 6 || h.length === 8) {
                r = parseInt(h.substring(0, 2), 16);
                g = parseInt(h.substring(2, 4), 16);
                b = parseInt(h.substring(4, 6), 16);
                if (h.length === 8)
                    a = parseInt(h.substring(6, 8), 16) / 255;
            } else {
                return Qt.rgba(0, 0, 0, 0);
            }
            if (isNaN(r) || isNaN(g) || isNaN(b))
                return Qt.rgba(0, 0, 0, 0);
            return Qt.rgba(r / 255, g / 255, b / 255, a);
        }
        m = s.match(/^rgba?\((.+)\)$/i);
        if (m) {
            var pr = theme._parts(m[1]);
            return Qt.rgba(theme._chan(pr[0]), theme._chan(pr[1]), theme._chan(pr[2]),
                           pr.length > 3 ? theme._alpha(pr[3]) : 1);
        }
        m = s.match(/^hsla?\((.+)\)$/i);
        if (m) {
            var ph = theme._parts(m[1]);
            var hue = parseFloat(ph[0]) / 360;
            return Qt.hsla(hue < 0 ? 0 : (hue > 1 ? hue % 1 : hue),
                           theme._pct(ph[1]), theme._pct(ph[2]),
                           ph.length > 3 ? theme._alpha(ph[3]) : 1);
        }
        // named colour / anything Qt can coerce
        return s;
    }
    // split "255, 0, 0 / .5" or "255 0 0" into tokens
    function _parts(body) {
        return body.replace(/\//g, " ").split(/[\s,]+/).filter(function (x) { return x !== ""; });
    }
    // one rgb channel token → 0..1 ("255" or "50%")
    function _chan(t) {
        if (t === undefined) return 0;
        var v = t.indexOf("%") >= 0 ? parseFloat(t) / 100 : parseFloat(t) / 255;
        return isNaN(v) ? 0 : Math.max(0, Math.min(1, v));
    }
    // an alpha token → 0..1 ("0.5" or "50%")
    function _alpha(t) {
        if (t === undefined) return 1;
        var v = t.indexOf("%") >= 0 ? parseFloat(t) / 100 : parseFloat(t);
        return isNaN(v) ? 1 : Math.max(0, Math.min(1, v));
    }
    // a saturation/lightness token → 0..1 ("50%" or "0.5")
    function _pct(t) {
        if (t === undefined) return 0;
        var v = t.indexOf("%") >= 0 ? parseFloat(t) / 100 : parseFloat(t);
        return isNaN(v) ? 0 : Math.max(0, Math.min(1, v));
    }

    // formatColor(): a Qt colour → a CSS string in the requested unit
    // ("hex" | "rgb" | "hsl"); alpha is only emitted when < 1.
    function formatColor(col, unit) {
        var c = Qt.color(col);
        var a = c.a;
        var withA = a < 0.999;
        if (unit === "rgb") {
            var r = Math.round(c.r * 255), g = Math.round(c.g * 255), b = Math.round(c.b * 255);
            return withA ? "rgba(" + r + ", " + g + ", " + b + ", " + theme._ad(a) + ")"
                         : "rgb(" + r + ", " + g + ", " + b + ")";
        }
        if (unit === "hsl") {
            var hh = c.hslHue < 0 ? 0 : Math.round(c.hslHue * 360);
            var ss = Math.round(c.hslSaturation * 100);
            var ll = Math.round(c.hslLightness * 100);
            return withA ? "hsla(" + hh + ", " + ss + "%, " + ll + "%, " + theme._ad(a) + ")"
                         : "hsl(" + hh + ", " + ss + "%, " + ll + "%)";
        }
        // hex (default)
        var hx = "#" + theme._hx(c.r * 255) + theme._hx(c.g * 255) + theme._hx(c.b * 255);
        if (withA)
            hx += theme._hx(a * 255);
        return hx;
    }
    function _hx(n) {
        var v = Math.max(0, Math.min(255, Math.round(n))).toString(16);
        return v.length < 2 ? "0" + v : v;
    }
    function _ad(a) { return Math.round(a * 100) / 100; }

    // ---- metrics (Broadsheet radius scale) ----
    readonly property int radius:        20         // open pill / panel (--r-panel)
    readonly property int radiusPanel:   20         // menus / launcher panel (--r-panel)
    readonly property int radiusCard:    18         // notification cards (--r-card)
    readonly property int radiusTile:    16         // launcher grid tiles (--r-tile)
    readonly property int radiusRow:     14         // list rows / search field (--r-row)
    readonly property int radiusBtn:     10         // buttons (--r-btn)
    readonly property int radiusSmall:   10         // generic small radius
    readonly property int pad:           14
    readonly property int gap:           10
    readonly property int railWidth:     44
    readonly property int rowHeight:     40
    // dashboard icon buttons (app-list tiles, launcher, status icons, tray) are
    // all this square size, laid out with this spacing, so the shared hover
    // indicator is one uniform square that jumps between them.
    readonly property int iconCell:      26
    readonly property int iconSpacing:    6
    // hovered-dashboard app tiles (taskbar) run larger than the menu/tray glyphs
    readonly property int appCell:       36
    readonly property int appIcon:       28

    // ---- update lip (UpdateLip.qml): the hairline on the resting pill's bottom
    // edge that carries the system-update state and doubles as its progress bar.
    readonly property real lipWidth:      2          // stroke
    readonly property real lipQuietAlpha: 0.13       // "not worth it yet" — text colour, barely there
    readonly property real lipSoftAlpha:  0.38       // "recommended" — faint accent, no glow
    readonly property real lipGlowAlpha:  0.22       // halo behind a glowing (required / asking) line

    // ---- fonts ----
    //   family = body (IBM Plex Sans) · serif = titles/clock/figures (DM Serif
    //   Display) · mono = uppercase spaced labels (IBM Plex Mono) · icon =
    //   Material Symbols Rounded (chrome glyphs; app/tray icons stay Qt-themed).
    readonly property string family:     "IBM Plex Sans"
    readonly property string serif:      "DM Serif Display"
    readonly property string mono:       "IBM Plex Mono"
    readonly property string icon:       "Material Symbols Rounded"
    // letter-spacing (px) for the uppercase mono labels
    readonly property real   labelSpacing: 1.4

    // ---- collapsed-clock designs (Settings → Appearance → Clock and Agenda) ----
    // The resting pill's clock + agenda (deadline / meeting) status line can be
    // re-skinned. `clockStyle` is the user's pick (persisted in theme.json,
    // bound in init.qml). Each entry in `clockStyles` fully describes one look:
    //   font   — the extra font family the look NEEDS (beyond the theme's own
    //            serif/mono). "" means it only uses fonts we already ship, so it
    //            is always available. The Appearance page greys out (and refuses)
    //            any style whose font is missing; effectiveClockStyle falls the
    //            live pill back to "1a" if a persisted pick's font disappears.
    //   clock  — { family, px, weight, italic, spacing, mode } for the numerals.
    //            mode: "plain" | "segment" (ghosted 88:88 LCD) | "colon"
    //            (blinking colon + block cursor) | "words" (spelled out).
    //   status — { family, weight, spacing, caps, muted, prefix } for the agenda
    //            line beneath the clock (caps=false renders sentence case; muted
    //            keeps the whole line unlit-grey; prefix prepends an accent glyph).
    // These are the seven Claude-designed variants 1a–1g (1h/"Hour LED" was left
    // out). 1a is the shipped default and needs no extra font.
    property string clockStyle: "1a"
    readonly property var clockStyles: [
        { "id": "1a", "name": "Serif Editorial", "font": "",
          "desc": "Quiet serif numerals over a mono caps status line — the pill's original look.",
          "clock":  { "family": serif, "px": fsLarge + 1, "weight": 400, "italic": false, "spacing": 0, "mode": "plain" },
          "status": { "family": mono, "weight": 400, "spacing": labelSpacing, "caps": true, "muted": false, "prefix": "" } },
        { "id": "1b", "name": "Bold Grotesk Slab", "font": "Archivo",
          "desc": "Heavy, tight numerals with the status line flush beneath in one hard column.",
          "clock":  { "family": "Archivo", "px": fsLarge + 3, "weight": 800, "italic": false, "spacing": -0.7, "mode": "plain" },
          "status": { "family": mono, "weight": 700, "spacing": 1.2, "caps": true, "muted": false, "prefix": "" } },
        { "id": "1c", "name": "Seven Segment LCD", "font": "ShureTechMono Nerd Font",
          "desc": "Skewed digits with a ghosted 88:88 behind them; the status line stays unlit-grey.",
          "clock":  { "family": "ShureTechMono Nerd Font", "px": fsLarge + 2, "weight": 700, "italic": false, "spacing": 0, "mode": "segment" },
          "status": { "family": "ShureTechMono Nerd Font", "weight": 400, "spacing": 1.2, "caps": true, "muted": true, "prefix": "" } },
        { "id": "1d", "name": "Casual Ubuntu", "font": "Ubuntu",
          "desc": "Distro-native voice with a sentence-case status line — the only look that isn't all-caps.",
          "clock":  { "family": "Ubuntu", "px": fsLarge + 1, "weight": 500, "italic": false, "spacing": 0, "mode": "plain" },
          "status": { "family": "Ubuntu", "weight": 400, "spacing": 0, "caps": false, "muted": false, "prefix": "" } },
        { "id": "1e", "name": "Terminal", "font": "JetBrains Mono",
          "desc": "Live blinking colon and a block cursor; the status line reads like shell output.",
          "clock":  { "family": "JetBrains Mono", "px": fsLarge + 1, "weight": 700, "italic": false, "spacing": 0, "mode": "colon" },
          "status": { "family": mono, "weight": 400, "spacing": 1.2, "caps": false, "muted": false, "prefix": ">" } },
        { "id": "1f", "name": "Dot Matrix Board", "font": "Doto",
          "desc": "Station-board digits so pending items feel scheduled. Needs the Doto font.",
          "clock":  { "family": "Doto", "px": fsLarge + 3, "weight": 400, "italic": false, "spacing": 0.6, "mode": "plain" },
          "status": { "family": "Doto", "weight": 700, "spacing": 1.6, "caps": false, "muted": false, "prefix": "" } },
        { "id": "1g", "name": "Spelled Out", "font": "Instrument Serif",
          "desc": "No numerals at rest — the time is spelled out in italic serif, so the agenda reads first.",
          "clock":  { "family": "Instrument Serif", "px": fsLarge + 2, "weight": 500, "italic": false, "spacing": 0, "mode": "words" },
          "status": { "family": mono, "weight": 400, "spacing": labelSpacing, "caps": false, "muted": false, "prefix": "" } }
    ]
    // installed font families, lower-cased once for cheap membership tests.
    readonly property var _fontList: {
        var l = Qt.fontFamilies(); var out = [];
        for (var i = 0; i < l.length; i++) out.push(("" + l[i]).toLowerCase());
        return out;
    }
    // is a required font family installed? ("" — no extra font needed — is always ok)
    function fontAvailable(fam) {
        if (!fam || fam === "") return true;
        return _fontList.indexOf(("" + fam).toLowerCase()) >= 0;
    }
    // the clock-style definition for an id (falls back to the first / 1a).
    function clockStyleDef(id) {
        for (var i = 0; i < clockStyles.length; i++)
            if (clockStyles[i].id === id) return clockStyles[i];
        return clockStyles[0];
    }
    // the pick actually in effect: the user's choice, or 1a when its font is gone.
    readonly property string effectiveClockStyle:
        fontAvailable(clockStyleDef(clockStyle).font) ? clockStyle : "1a"

    // ---- icons ----
    // Icons resolve through Qt's icon theme. run-pill.sh makes that follow KDE's
    // configured theme by default (QT_QPA_PLATFORMTHEME=kde). Set a name here to
    // force a specific theme instead (e.g. "Papirus", "breeze") — run-pill.sh
    // reads this value and applies it. "" = follow KDE.
    readonly property string iconTheme:   ""
    readonly property int fsSmall:       11
    readonly property int fsNormal:      13
    readonly property int fsLarge:       15

    // ---- animation ----
    readonly property int anim:          210
    readonly property int animFast:      130

    // ---- power confirmation design ----
    // Which full-screen shutdown/reboot/logout confirmation to show (see the
    // powerConfirm block in init.qml). One of the four Claude-designed variants,
    // or "random" to pick a fresh one on every open:
    //   "1a" Hush   — restrained italic serif on a dark wash
    //   "1b" Blaze  — full vermillion flood, brutalist
    //   "1c" Ledger — editorial, keyline frame
    //   "1d" Split  — decisive left (yes) / right (no) halves
    //   "random"    — one of the above, chosen per open
    // Needs the fonts: IBM Plex Mono, Newsreader, DM Serif Display, Instrument Serif.
    readonly property string confirmation: "1a"
}
