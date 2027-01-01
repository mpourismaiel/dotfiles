pragma ComponentBehavior: Bound
// SettingsMenu.qml — the pill's Settings page (opened from the gear right of the
// games button on the expanded dashboard; menu 13 in init.qml). A "Settings"
// title, a left sidebar of page links, and a content pane on the right. Pages:
//   • Appearance       — retheme the pill: preset grid + per-colour editor with
//                        import/export (embedded AppearanceSettings). Default page.
//   • Online Accounts — the calendar account manager (embedded AccountsMenu).
//   • Org Agenda       — enable + pick the .org directory; off by default. When on,
//                        the calendar + agenda popup show org items (see OrgAgenda).
//   • Finance          — enable + pick the hledger repo; off by default. When on,
//                        the finance menu / nag / calendar finance signals turn on.
//   • Keyboard         — the AULA F75 Max via aulactl (KeyboardSettings): lighting,
//                        key colours, remap, macros, screen GIF + clock, firmware.
// Feature enablement + paths persist in the launcher settings JSON, and theme
// edits persist in theme.json (both wired in init.qml), so a fresh checkout works
// with both features off and nothing is hard-coded.
import QtQuick
import QtQuick.Layouts

Item {
    id: root
    required property var theme
    property var acc                       // AccountsState (Online Accounts page)
    property var settings                  // JsonAdapter (feature flags + dirs)
    property var themeSettings             // JsonAdapter (theme colour overrides)
    property var picker: null              // root.pickFolder(cb) — native folder picker
    property var filePicker: null          // root.pickFile(cb) — native file picker (Keyboard screen)
    property var kb: null                  // KeyboardState (Keyboard page)
    signal closeRequested()

    property int page: 0                   // 0 appearance · 1 accounts · 2 org agenda · 3 finance · 4 productivity · 5 habits · 6 updates · 7 keyboard
    property var notifs
    signal togglePrivacy()
    readonly property bool advanced: page >= 2 && page <= 6
    readonly property var advancedPages: [
        { page: 2, label: "Org Agenda" },
        { page: 3, label: "Finance" },
        { page: 5, label: "Habit Tracker" },
        { page: 6, label: "Updates" }
    ]

    OrbitHeader {
        id: header
        width: parent.width
        height: root.theme.orbitControl
        theme: root.theme
        title: "Settings"
        onClose: root.closeRequested()
    }
    RowLayout {
        id: tabs
        anchors.top: header.bottom
        anchors.topMargin: root.theme.orbitGapWide
        width: parent.width
        spacing: root.theme.orbitGap
        Repeater {
            model: [{ page: 0, label: "Appearance" }, { page: 8, label: "Notifications" },
                { page: 7, label: "Keyboard" }, { page: 1, label: "Accounts" }, { page: 2, label: "More" }]
            OrbitButton {
                required property var modelData
                Layout.fillWidth: true
                theme: root.theme
                label: modelData.label
                checked: root.page === modelData.page || (modelData.page === 2 && root.advanced)
                tab: true
                onTriggered: root.page = modelData.page
            }
        }
    }
    RowLayout {
        id: advancedTabs
        anchors.top: tabs.bottom
        anchors.topMargin: root.advanced ? root.theme.orbitGap : 0
        width: parent.width
        height: root.advanced ? implicitHeight : 0
        visible: root.advanced
        spacing: root.theme.orbitGap
        Repeater {
            model: root.advancedPages
            OrbitButton {
                required property var modelData
                Layout.fillWidth: true
                theme: root.theme
                label: modelData.label
                checked: root.page === modelData.page
                onTriggered: root.page = modelData.page
            }
        }
    }
    Item {
        id: content
        anchors.top: advancedTabs.bottom
        anchors.topMargin: root.theme.orbitGapWide
        anchors.bottom: parent.bottom
        width: parent.width

        Column {
            visible: root.page === 8
            width: parent.width
            spacing: root.theme.orbitGapWide
            Row {
                width: parent.width
                spacing: root.theme.orbitGap
                OrbitButton { theme: root.theme; label: "Quiet"; icon: "moon"; checked: root.notifs?.dnd ?? false; onTriggered: if (root.notifs) root.notifs.dnd = !checked }
                OrbitButton { theme: root.theme; label: "Privacy"; icon: "lock"; checked: root.notifs?.privateMode ?? false; onTriggered: root.togglePrivacy() }
            }
            Text {
                width: parent.width
                wrapMode: Text.WordWrap
                text: "Quiet silences popups. Privacy hides notification details, window titles, clipboard and agenda. Both turn on during a screen share. Inbox lets you change each for that share."
                color: root.theme.textDim
                font.family: root.theme.orbitSans
                font.pixelSize: root.theme.orbitText
            }
        }
        // Appearance — theme editor (preset grid + per-colour rows)
        AppearanceSettings {
            anchors.fill: parent
            visible: root.page === 0
            theme: root.theme
            themeSettings: root.themeSettings
            settings: root.settings
            embedded: true
        }

        // Online Accounts — the existing account manager, embedded
        AccountsMenu {
            anchors.fill: parent
            visible: root.page === 1
            theme: root.theme
            acc: root.acc
            settings: root.settings
            embedded: true
        }

        // Org Agenda config
        FeaturePage {
            anchors.fill: parent
            visible: root.page === 2
            theme: root.theme
            title: "Org Agenda"
            blurb: "Show your Org agenda — scheduled items and deadlines — in the "
                 + "calendar pane and the agenda popup. Needs a running Emacs daemon."
            enableLabel: "Enable Org agenda"
            pathLabel: "Org files directory"
            pathPlaceholder: "e.g. ~/org"
            featureOn: root.settings ? root.settings.orgAgendaEnabled : false
            path: root.settings ? root.settings.orgAgendaDir : ""
            onFeatureToggled: (v) => { if (root.settings) root.settings.orgAgendaEnabled = v; }
            onPathEdited: (v) => { if (root.settings) root.settings.orgAgendaDir = v; }
        }

        // Finance config
        FeaturePage {
            anchors.fill: parent
            visible: root.page === 3
            theme: root.theme
            title: "Finance"
            blurb: "Track spending with hledger: the finance menu, calendar money "
                 + "signals and the evening “nothing logged today” nag. "
                 + "Point it at your finance repo (the folder holding main.journal)."
            enableLabel: "Enable Finance"
            pathLabel: "Finance repository"
            pathPlaceholder: "e.g. ~/Documents/finance"
            featureOn: root.settings ? root.settings.financeEnabled : false
            path: root.settings ? root.settings.financeDir : ""
            onFeatureToggled: (v) => { if (root.settings) root.settings.financeEnabled = v; }
            onPathEdited: (v) => { if (root.settings) root.settings.financeDir = v; }
        }

        // Productivity — Done page config (project dirs + author emails)
        ProductivitySettings {
            anchors.fill: parent
            visible: root.page === 4
            theme: root.theme
            settings: root.settings
            picker: root.picker
        }

        // Habit Tracker config (habiq journal dir; menu 19, the jungle)
        FeaturePage {
            anchors.fill: parent
            visible: root.page === 5
            theme: root.theme
            title: "Habit Tracker"
            blurb: "Track habits with habiq: plain-text journals rendered as a growing "
                 + "jungle — one tree per habit per week. Needs the habiq CLI on PATH; "
                 + "point it at your journal directory (the folder holding habits.journal)."
            enableLabel: "Enable Habit Tracker"
            pathLabel: "Journal directory"
            pathPlaceholder: "e.g. ~/Documents/habits"
            featureOn: root.settings ? root.settings.habitsEnabled : false
            path: root.settings ? root.settings.habitsDir : ""
            extraLabel: "Find habits in how I use this computer"
            extraBlurb: "Keeps a local record of which app is in front and for how long, "
                 + "which pill pages and controls you use, and when tasks are added or finished. "
                 + "Never titles, text, links or amounts, and nothing leaves this computer. "
                 + "After four days of use a card suggests habits; you choose which ones to track."
            extraOn: root.settings ? root.settings.usageRecord === true : false
            onExtraToggled: (v) => { if (root.settings) root.settings.usageRecord = v; }
            onFeatureToggled: (v) => { if (root.settings) root.settings.habitsEnabled = v; }
            onPathEdited: (v) => { if (root.settings) root.settings.habitsDir = v; }
        }

        // System updates (UpdateState / UpdatesMenu, menu 20): on by default.
        FeaturePage {
            anchors.fill: parent
            visible: root.page === 6
            theme: root.theme
            title: "Updates"
            blurb: "Checks for system updates twice a day without a password (pacman, "
                 + "flatpak, AUR, firmware) and shows the verdict as a hairline on the "
                 + "resting pill. Updating asks for your password through the system "
                 + "dialog; every run keeps its plain-text logs in the folder below. "
                 + "Which sources the Update button installs is set on the Updates page."
            enableLabel: "Check for updates"
            pathLabel: "Log folder"
            pathPlaceholder: "~/.local/state/pill/updates"
            featureOn: root.settings ? root.settings.updatesEnabled : false
            path: root.settings ? root.settings.updatesDir : ""
            onFeatureToggled: (v) => { if (root.settings) root.settings.updatesEnabled = v; }
            onPathEdited: (v) => { if (root.settings) root.settings.updatesDir = v; }
        }

        // AULA F75 Max (KeyboardState / aulabridge.py → aulactl)
        Loader {
            anchors.fill: parent
            active: root.page === 7
            visible: active
            sourceComponent: KeyboardSettings {
                theme: root.theme
                kb: root.kb
                filePicker: root.filePicker
            }
        }
    }
}
