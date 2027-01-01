pragma ComponentBehavior: Bound
// ----------------------------------------------------------------------------
// init.qml — morphing "pill" overlay for KDE Plasma 6 / KWin / Wayland.
//
// Stages: collapsed (hh:mm) -> focused (click to reveal the dashboard, two balanced
// rows; attaches flush to the top edge, "rounded out", and holds until a click
// elsewhere) -> clicked (control panel). See qs-pill-docs.org for the full notes.
//
// Run with:  qs -p quickshell/init.qml
// ----------------------------------------------------------------------------
import QtQuick
import QtQuick.Window
import Quickshell
import Quickshell.Wayland
import Quickshell.Io
import Quickshell.Widgets
import Quickshell.Services.SystemTray
import Quickshell.Services.Pipewire
import Quickshell.Services.UPower
import "ids.js" as Ids
import "usage.js" as Usage

ShellRoot {
    id: root
    property var desktops: []
    property string currentDesktop: ""
    property var windows: []          // [{id, uuid, title, icon, cls, dfile, seq}]
    property string _winJson: ""      // last windows payload, to skip no-op rebuilds
    property string activeWindow: ""  // active window uuid "{...}"
    property string activeScreen: ""  // output name of the focused window's monitor
    property bool activeFullscreen: false  // is the focused window fullscreen?
    // last *real* focused window. Opening a keyboard-grabbing pane makes KWin
    // clear the active window (our layer surface takes the keyboard), so we keep
    // the last non-empty value and re-activate it when the pane closes —
    // restoreFocus() below. (KWin does NOT hand focus back on its own when a
    // layer surface drops an OnDemand keyboard grab.)
    property string lastActiveWindow: ""
    onActiveWindowChanged: if (activeWindow !== "") lastActiveWindow = activeWindow

    // requested via the Meta+D global shortcut (KWin script -> winbridge -> here)
    signal launcherShortcut(string screen)
    // requested via IPC (`qs ipc call pill clipboard`) — bind a KDE custom shortcut to
    // that command (e.g. Super+V) to open the clipboard-history menu. Empty screen ->
    // every pill responds (right for a single monitor); a name targets one monitor.
    signal clipboardShortcut(string screen)
    signal emojiShortcut(string screen)
    // requested via IPC (`qs ipc call pill notifications`) — opens the notification
    // history pane (menu 4) for keyboard-driven triage. Same empty-screen / named-screen
    // rule as the clipboard shortcut.
    signal notifShortcut(string screen)
    // requested via IPC (`qs ipc call pill expand`) — opens the expanded dashboard
    // (like clicking the collapsed pill) in keyboard-nav mode: arrows move the focus
    // square between the dashboard items, Enter clicks, f/c/n/w/v/b jump to a menu,
    // Escape steps back (menu -> dashboard -> closed). Same screen rule as above.
    signal expandShortcut(string screen)
    // open the Updates page (menu 20) — from IPC (`qs ipc call pill updates`), a
    // system-update notification card, or the resting pill's "update needs you"
    // notice. `entry` selects a logbook entry (a run id; "" = newest). Never toggles
    // shut: these are all "show me" requests. Same screen rule as above.
    signal updatesShortcut(string screen, string entry)
    // the habit tracker, from the card about found habits
    signal habitsShortcut(string screen)
    property string updatesEntry: ""
    // a restart asked for from an update notification → the pill's full-screen
    // power confirmation on the active monitor (nothing restarts without the "yes").
    signal updateRestartShortcut(string screen, string level)
    signal orbitShortcut(string key)
    IpcHandler {
        target: "pill"
        function windows(): void { root.orbitShortcut("windows"); }
        function clock(): void { root.orbitShortcut("clock"); }
        function inbox(): void { root.notifShortcut(""); }
        function later(): void { root.orbitShortcut("later"); }
        function tray(): void { root.orbitShortcut("tray"); }
        function tools(): void { root.orbitShortcut("tools"); }
        function openSettings(): void { root.orbitShortcut("settings"); }
        function launcher(): void { root.launcherShortcut(""); }
        function clockOnly(): void { root.orbitShortcut("mini"); }
        function labels(): void { settings.orbitLabels = !settings.orbitLabels; }
        function quiet(): void { notifs.dnd = !notifs.dnd; }
        function privacy(): void { finance.togglePrivacy(); }
        function clipboard(): void { root.clipboardShortcut(""); }
        function clipboardOn(screen: string): void { root.clipboardShortcut(screen); }
        // open (or toggle shut) the emoji picker (menu 16) — bind to a KDE custom
        // shortcut to summon it from the keyboard (search, arrows to move, Enter to
        // copy the highlighted emoji, right-click to favourite — see EmojiMenu.qml).
        function emoji(): void { root.emojiShortcut(""); }
        function emojiOn(screen: string): void { root.emojiShortcut(screen); }
        // open (or toggle shut) the notification history pane — bind to a KDE custom
        // shortcut to review/triage notifications from the keyboard (arrows to move,
        // Enter to open, i to reply, x/Delete to dismiss — see NotificationHistory.qml).
        function notifications(): void { root.notifShortcut(""); }
        // open the system Updates page (menu 20); `updatesCheck` asks for a check now.
        function updates(): void { root.updatesShortcut("", ""); }
        // (via root: inside this handler `updates` is the function above, not the state id)
        function updatesCheck(): void { root.updateCheckNow(); }
        // open the Disk manager window (a normal window: it stays until you close
        // it); `diskScan` also starts a fresh scan.
        function disk(): void { root.openDisk(""); }
        function diskScan(): void { root.openDisk(""); diskState.scan(""); }
        function notificationsOn(screen: string): void { root.notifShortcut(screen); }
        // open (or toggle shut) the expanded dashboard in keyboard-nav mode — bind to
        // a KDE custom shortcut to drive the whole pill from the keyboard (arrows /
        // Enter / f c n w v b / Escape — see the per-monitor overlay notes).
        function expand(): void { root.expandShortcut(""); }
        function expandOn(screen: string): void { root.expandShortcut(screen); }
        // ---- capture (screenshot + screen-record) ----
        // screenshot: grab the current monitor, then region-select + annotate in the
        // full-screen overlay with Sidecar. record: transparent
        // overlay to pick a region + sources, then record via gpu-screen-recorder;
        // recordStop finalizes. Bind these to KDE custom shortcuts.
        function whiteboard(): void { root.toggleBoard(root.activeScreen); }
        function screenshot(): void { capture.beginScreenshot(); }
        // like screenshot, but REUSES the last selected crop (draws one if none yet).
        function screenshotRegion(): void { capture.beginScreenshotRegion(); }
        function record(): void { capture.beginRecord(); }
        function recordStop(): void { capRec.stop(); }
        function captureCancel(): void { if (capture.mode !== "recording") capture.cancel(); }
        // dismiss every popup currently on screen but KEEP them in history — the "I'm
        // busy, not now" one-key sweep (mirrors the deck's "Dismiss all"). Bind to a KDE
        // custom shortcut. Unlike clearNotifications this does NOT touch history, so the
        // unread strip / badge stays and they're still reviewable in the pane later.
        // (`notifs` is an id, not a property of root — `root.notifs` is undefined.)
        function dismissNotifications(): void { notifs.dismissAll(); }
        // clear every notification from history at once (no menu needed) — bind to a
        // KDE custom shortcut for a one-key "clear all". Mirrors the pane's "Clear all";
        // this DOES wipe history (the harder sweep vs dismissNotifications above).
        function clearNotifications(): void { notifs.clearAll(); }
        // Brightness shortcuts step the focused window's monitor. The OSD follows
        // PowerDevil's brightness-changed signal.
        function brightnessUp(): void   { root.brightnessStep(root.activeScreen, 1); }
        function brightnessDown(): void { root.brightnessStep(root.activeScreen, -1); }
        // target a named monitor explicitly (skip the active-window lookup)
        function brightnessUpOn(screen: string): void   { root.brightnessStep(screen, 1); }
        function brightnessDownOn(screen: string): void { root.brightnessStep(screen, -1); }
        // step the *active speaker* (the default sink — the one checked in the volume
        // menu) up/down by ~5%, or toggle its mute. PipeWire updates Ribbon. Bind
        // these to KDE custom-command shortcuts on the volume keys (free the keys from
        // Plasma's own volume actions first, so only Ribbon shows).
        function volumeUp(): void   { root.volumeStep(1); }
        function volumeDown(): void { root.volumeStep(-1); }
        function volumeMute(): void { root.volumeToggleMute(); }
        // voice-to-text (see § init.qml — voice recording). Both start a take when
        // idle; the one that STOPS it picks the route: voiceToggle -> raw transcript
        // to the clipboard, voicePolishToggle -> Claude-polished text. Bind to KDE
        // custom-command shortcuts (setup-transcribe.sh registers Meta+X / Meta+Shift+X).
        // voiceToggle: quick raw note — start immediately when idle, stop when recording.
        function voiceToggle(): void {
            if (root.voiceState === "recording") root.voiceStop();
            else if (root.voiceState === "idle") root.voiceStartQuick();
        }
        // voicePolishToggle: opens the memo config menu when idle (type + polish/org
        // switches, then Start); stops the take when recording.
        function voicePolishToggle(): void {
            if (root.voiceState === "recording") root.voiceStop();
            else if (root.voiceState === "idle") root.voiceMemoRequested();
        }
    }

    // ---- the shared web pill (run-pill.sh --web), see WebPill.qml ----
    // Off unless asked for, and then only the first monitor's bar is replaced. When it
    // cannot run, `web` stays there with `failed` set and every binding below falls
    // back to the native bar.
    readonly property bool webWanted: Quickshell.env("PILL_UI") === "web"
    readonly property var web: webLoader.item
    LazyLoader {
        id: webLoader
        active: root.webWanted
        WebPill {
            shell: root
            theme: theme
            settings: settings
            notifs: notifs
            finance: finance
            calEvents: calEvents
            orgAgenda: orgAgenda
            doneState: doneState
            clipboard: clipboard
            brightness: brightness
            net: netState
            usage: usageState
            sharing: root.screenRecording
            camera: root.cameraInUse
            waits: root.cardsWait
        }
    }
    // A habit card and the card of a suggestion stay away now.
    readonly property bool cardsWait: finance.privacy || notifs.dnd || root.privacyActive || root.activeFullscreen || root.voiceActive
        || capture.editing || capture.mode === "recording" || Usage.meetingOn(calEvents.events, sysclock.date.getTime())

    function volumeStep(sign) {
        const audio = Pipewire.defaultAudioSink?.audio;
        if (audio) audio.volume = Math.max(0, Math.min(1, audio.volume + sign * 0.05));
    }

    function volumeToggleMute() {
        const audio = Pipewire.defaultAudioSink?.audio;
        if (audio) audio.muted = !audio.muted;
    }

    function brightnessStep(screen, sign) {
        brightness.stepActive(screen, sign);
    }

    Connections {
        target: Pipewire.defaultAudioSink?.audio ?? null
        function onVolumeChanged() {
            feedbackModel.show("volume", target.muted ? "speakerMuted" : "speaker", "Volume",
                { percent: Math.round(target.volume * 100), muted: target.muted });
        }
        function onMutedChanged() {
            feedbackModel.show("volume", target.muted ? "speakerMuted" : "speaker",
                target.muted ? "Speakers muted" : "Speakers on", { muted: target.muted });
        }
    }
    Connections {
        target: Pipewire.defaultAudioSource?.audio ?? null
        function onMutedChanged() {
            feedbackModel.show("microphone", target.muted ? "mute" : "mic",
                target.muted ? "Mic muted" : "Mic on", { muted: target.muted });
        }
    }

    Theme { id: theme; overrides: themeAdapter.colors; clockStyle: themeAdapter.clockStyle; orbitReduceMotion: settings.orbitReduceMotion }
    // keep the default sink bound so the dashboard volume icon reflects mute live
    PwObjectTracker { objects: Pipewire.defaultAudioSink ? [Pipewire.defaultAudioSink] : [] }
    
    // ---- privacy indicators (resting pill) ----
    // camera + screen-capture in use show an icon next to the collapsed clock and make
    // the resting pill opaque (drops the idle translucency) so it can't be missed. A
    // hot mic is deliberately ignored (see privacyActive below).
    //   camera — poll for any process holding a /dev/video* node open (fuser).
    //   screen — a live screencast: xdg-desktop-portal / KWin exposes the captured
    //            frames as a "Stream/Output/Video" PipeWire node while the screen is
    //            shared or recorded (cameras are "Video/Source" and consumers are
    //            "Stream/Input/Video", so a video *output* stream uniquely means the
    //            screen itself is being captured). Shown as a pulsing red dot.
    property bool cameraInUse: false
    // keep every PipeWire node bound so a screencast node's media.class is readable
    // the moment it appears (and disappears) — this drives screenRecording below.
    PwObjectTracker { objects: Pipewire.nodes ? Pipewire.nodes.values : [] }
    readonly property bool screenRecording: {
        const ns = Pipewire.nodes ? Pipewire.nodes.values : [];
        for (let i = 0; i < ns.length; i++) {
            const p = ns[i].properties;
            if (p && p["media.class"] === "Stream/Output/Video") return true;
        }
        return false;
    }
    // only a live camera or an active screencast count as privacy indicators — a hot
    // mic is deliberately ignored (an unmuted mic is a routine resting state, and
    // flagging it was more noise than signal). These drive the indicator glyphs, the
    // solid resting surface (privacyRest), and staying visible over a fullscreen
    // window (fsHide).
    readonly property bool privacyActive: cameraInUse || screenRecording

    // ---- resting-pill notification indicator footprint ----
    // At rest the collapsed pill shows one app icon per app that has un-cleared
    // notifications (deduped via notifs.grouped), so a glance reveals *which* apps
    // are waiting. Capped at `notifAppIconsMax` with a "+N" overflow chip. In
    // do-not-disturb (which a live screencast auto-enters) the app icons are hidden
    // and a single generic unread dot stands in — so during a sensitive share the
    // pill doesn't reveal notification sources, while dropping DND brings the icons
    // back for showcasing. The width this footprint (and the clock, and the privacy
    // glyphs) needs is no longer computed here: the collapsed pill sizes to its own
    // `implicitWidth`/`implicitHeight` (see the resting width/height bindings below),
    // so every clock design — and any icon/notif combination — fits automatically.
    readonly property int notifAppIconsMax: 4

    // ---- microphone state for the "on-air" equalizer (OnAirWave) ----
    // Only meaningful while a camera or screencast is live. `micUnmuted` decides the
    // wavy-vs-flat line; `micPeak.peak` is the live input level driving the amplitude.
    // Bind the default source into a tracker so its `audio` (hence `muted`) populates,
    // and only run the peak monitor while on-air + unmuted so it isn't metering for
    // nothing.
    readonly property bool micUnmuted: (Pipewire.defaultAudioSource && Pipewire.defaultAudioSource.audio)
                                       ? !Pipewire.defaultAudioSource.audio.muted : false
    PwObjectTracker { objects: Pipewire.defaultAudioSource ? [Pipewire.defaultAudioSource] : [] }
    PwNodePeakMonitor {
        id: micPeak
        node: Pipewire.defaultAudioSource
        // meters while on-air (the OnAirWave equalizer) OR while a voice note is
        // recording (the VoiceRecorderPill waveform) — off otherwise.
        enabled: (root.privacyActive && root.micUnmuted) || root.voiceState === "recording"
    }
    
    Process {
        id: cameraProc
        command: ["sh", "-c", "fuser /dev/video* >/dev/null 2>&1 && echo busy || echo idle"]
        stdout: StdioCollector { onStreamFinished: root.cameraInUse = (this.text.indexOf("busy") !== -1) }
    }
    Timer { interval: 2000; running: true; repeat: true; triggeredOnStart: true
            onTriggered: cameraProc.running = true }
    // ---- notifications (freedesktop server + popup/history state) ----
    // Owns org.freedesktop.Notifications; requires Plasma's own notifications to
    // be disabled first (System Tray Settings -> Notifications -> Disabled), since
    // plasmashell registers the name without ALLOW_REPLACEMENT. Shared with every
    // monitor's pill (the morph + floating cards) and the history menu.
    Notifications {
        id: notifs
        settings: settings
        privateMode: finance.privacy
    
        theme: theme
        // auto-enter DND while a screencast is live; on stop it restores the prior DND
        // state and posts a "you missed N" summary (see Notifications.qml).
        screenShare: root.screenRecording
    }
    // ---- clipboard history (cliphist watchers + shared state) ----
    Clipboard { id: clipboard }
    // permanent voice-memo store (~/Documents/memos), shown in the clipboard menu's
    // Memos tab; shares the settings adapter for the re-polish model ids.
    Memos { id: memos; settings: settings }
    // in-pill transcription setup (cloud keys + local-model download) for the
    // Transcribe tab — replaces setup-transcribe.sh's key prompt / model pull.
    VoiceSetup { id: voiceSetup; settings: settings }
    Process {
        running: true
        command: ["python", Quickshell.shellPath("clipbridge.py"), "watch"]
    }
    // ---- native folder picker (Settings folder fields) ----
    // A kdialog/zenity dialog is a normal window and thus opens BENEATH the pill's
    // Overlay-layer surface; while it is up every pill goes click-through + hidden
    // (root.picking) so the dialog is visible and interactive, then reappears with
    // its pane intact. pickFolder(cb) hands the chosen path to `cb`.
    property bool picking: false
    property var _pickCb: null
    function pickFolder(cb) {
        root._pickCb = cb || null;
        root.picking = true;
        folderPickProc.command = ["sh", "-c",
            "kdialog --getexistingdirectory \"$HOME\" 2>/dev/null || "
            + "zenity --file-selection --directory 2>/dev/null"];
        if (!folderPickProc.running) folderPickProc.running = true;
    }
    // pickFile(cb, filter) — same dance for a single file (Settings → Keyboard → Screen)
    function pickFile(cb, filter) {
        root._pickCb = cb || null;
        root.picking = true;
        var f = filter || "Images and videos (*.gif *.png *.jpg *.jpeg *.webp *.bmp *.mp4 *.webm *.mkv *.mov)";
        folderPickProc.command = ["sh", "-c",
            "kdialog --getopenfilename \"$HOME\" \"$1\" 2>/dev/null || "
            + "zenity --file-selection 2>/dev/null", "pick", f];
        if (!folderPickProc.running) folderPickProc.running = true;
    }
    Process {
        id: folderPickProc
        stdout: StdioCollector {
            onStreamFinished: {
                var p = ("" + this.text).trim();
                var cb = root._pickCb;
                root._pickCb = null;
                root.picking = false;
                if (p && cb) cb(p);
            }
        }
        onRunningChanged: if (!running) root.picking = false;
    }
    // ---- org agenda state (Emacs daemon via orgbridge.py), shared with the calendar ----
    // Gated by the Settings page: off → no orgbridge calls, no dots/deadlines; the
    // configured dir overrides Emacs's org-agenda-files so it's not tied to one setup.
    OrgAgenda {
        id: orgAgenda
        enabled: settings.orgAgendaEnabled
        agendaDir: settings.orgAgendaDir
    }
    // ---- Google Calendar events (KDE accounts + signond via gcalbridge.py), shared ----
    CalendarEvents {
        id: calEvents
        hiddenCalendars: settings.orbitHiddenCalendars
    }
    // ---- calendar account manager (KDE + pill Google/Proton accounts), shared with the
    //      launcher's settings page; refetches calEvents whenever accounts change ----
    AccountsState {
        id: accounts
        cal: calEvents
    }
    // ---- finance state (hledger via hledgerbridge.py), shared with the menus,
    //      launcher privacy toggle and the status-icon nag ----
    FinanceState {
        id: finance
        settings: settings
        enabled: settings.financeEnabled
        financeDir: settings.financeDir
        screenShare: root.screenRecording
        now: sysclock.date
    }
    // ---- habit tracker state (habiq via habiqbridge.py), shared with the habit
    //      menu (jungle) + the calendar/finance header buttons ----
    HabitState {
        id: habitState
        enabled: settings.habitsEnabled
        habitsDir: settings.habitsDir
    }
    // ---- usage record + the habits found in it (usagebridge.py), off by default ----
    UsageState {
        id: usageState
        enabled: settings.habitsEnabled && settings.usageRecord
        habits: habitState
        privateMode: finance.privacy
        // The name comes from the desktop file or the window class, never from the title.
        app: {
            const g = root.activeWindow === "" ? null : root.appGroups.find(g => g.wins.some(w => w.uuid === root.activeWindow));
            return g ? Usage.appName(g.entry ? g.entry.name : "", g.wins[0].cls) : "";
        }
        blocked: root.cardsWait || (root.web ? root.web.asking : false) // one of these cards at a time
        // One card in the pill's own deck. It stays until someone opens or closes it.
        onCard: c => notifs.postLocal({
            appName: "Habits", appIcon: "view-calendar-tasks", tag: "habits", keep: true, summary: c.title, body: c.text,
            onClick: root.showHabits, actions: [{ text: "View", invoke: root.showHabits }],
            whenShown: () => usageState.shown(), whenClosed: () => usageState.answered()
        })
        onDrop: notifs.dropLocal("habits")
    }
    function showHabits() {
        usageState.answered();
        root.habitsShortcut(root.activeScreen);
    }
    // ---- Done / work-history state (git via gitbridge.py + org closures via
    //      orgbridge.py + attended meetings from calEvents), shared with DoneMenu ----
    DoneState {
        id: doneState
        settings: settings
        cal: calEvents
        now: sysclock.date
    }
    // ---- system updates (updatebridge.py: twice-daily check, verdict, the
    //      update run + its logs), shared with the lip line, the status icon and
    //      UpdatesMenu. Its one-shot `notify` cues become in-pill cards below. ----
    // ---- AULA F75 Max (aulabridge.py → aulactl); its view is Settings → Keyboard ----
    KeyboardState {
        id: keyboardState
        settings: settings
    }
    UpdateState {
        id: updates
        enabled: settings.updatesEnabled
        sources: settings.updateSources
        dir: settings.updatesDir
        onNotify: (e) => root.updateNotify(e)
        // the question was answered / the run moved on → withdraw its card
        onAskingChanged: if (!updates.asking) notifs.dropLocal("update-ask")
    }
    function updateCheckNow() { updates.checkNow(); }
    // ---- disk manager (diskbridge.py): a real window, not a pane. DiskState holds
    //      the scan + cleanup plan; DiskWindow only exists while it is open. ----
    DiskState {
        id: diskState
        settings: settings
    }
    DiskWindow {
        theme: theme
        disk: diskState
    }
    function openDisk(page) { diskState.open(page); }
    // Turn a bridge notify cue into a card in the pill's own notification deck
    // (same NotificationView as any app's): click the card → the Updates page on
    // that entry, the round ✕ dismisses it. Dismissing only removes the card — the
    // lip line stays until the situation changes. Each cue fires once (the bridge
    // remembers), nothing pops under do-not-disturb / while screen-sharing, and
    // "not worth it yet" never notifies at all.
    function updateNotify(e) {
        if (notifs.dnd) return;
        const view = function() { root.updatesShortcut(root.activeScreen, e.run || ""); };
        const o = { appName: "Updates", appIcon: "system-software-update", onClick: view,
                    tag: "update-" + e.kind, actions: [] };
        if (e.kind === "recommended") {
            o.summary = e.count + (e.count === 1 ? " update is" : " updates are") + " worth installing";
            o.body = (e.names && e.names.length ? e.names.join(", ") + (e.count > e.names.length ? " and more. " : ". ") : "")
                + (e.restart === "reboot" ? "Needs one reboot." : e.restart === "relogin" ? "Needs a re-login." : "");
            o.actions = [{ text: "View", invoke: view }];
        } else if (e.kind === "required") {
            o.critical = true;
            o.summary = e.count + (e.count === 1 ? " security update" : " security updates");
            o.body = (e.names || []).join(", ") + (e.count === 1 ? " has" : " have") + " a published fix. Updating today is advised.";
            o.actions = [{ text: "View", invoke: view },
                         { text: "Update", invoke: function() { updates.start(); view(); } }];
        } else if (e.kind === "hold") {
            o.critical = true;
            o.summary = "Read before updating";
            o.body = "Arch news: " + e.title;
            o.actions = [{ text: "Read note", invoke: function() { Qt.openUrlExternally(e.link); } },
                         { text: "View", invoke: view }];
        } else if (e.kind === "ask") {
            o.critical = true;
            o.summary = "Update is waiting for you";
            o.body = e.prompt.raw + "  Nothing has been changed yet.";
            // only plain yes/no questions are answerable from the card; removals and
            // key imports must be read in full first
            if (e.prompt.simple)
                o.actions = e.prompt.options.map(function(op) {
                    return { text: op.label, invoke: function() { updates.answer(op.id); } };
                });
            else
                o.actions = [{ text: "View", invoke: view }];
        } else if (e.kind === "done") {
            o.summary = e.updated + (e.updated === 1 ? " package updated" : " packages updated");
            o.body = "Finished in " + updates.fmtDuration(e.seconds) + "."
                + (e.restart === "reboot" ? " Reboot to finish." : e.restart === "relogin" ? " Log out and back in to finish."
                   : e.restart === "pill" ? " The pill needs a restart." : " No restart needed.");
            o.critical = e.restart === "reboot" || e.restart === "relogin";
            o.actions = [{ text: "View log", invoke: view }];
            if (e.restart === "reboot" || e.restart === "relogin")
                o.actions.push({ text: e.restart === "reboot" ? "Reboot" : "Log out",
                                 invoke: function() { root.updateRestartShortcut(root.activeScreen, e.restart); } });
        } else if (e.kind === "failed") {
            o.critical = true;
            o.summary = e.pkgIndex > 0 ? ("Update stopped at " + e.pkgIndex + " of " + e.pkgTotal) : "Update did not install";
            o.body = ("" + (e.error || "See the log for details.")).split("\n")[0];
            o.actions = [{ text: "Open log", invoke: function() { updates.openLog(e.run); } },
                         { text: "View", invoke: view }];
        } else {
            return;
        }
        notifs.postLocal(o);
    }
    // ---- network state (Wi-Fi native + LAN/VPN via nmcli), shared ----
    NetState {
        id: netState
    }
    // ---- screen brightness (per-display, KDE ScreenBrightness / DDC), shared ----
    Brightness {
        id: brightness
        onLevelChanged: value => feedbackModel.show("brightness", "sun", "Brightness",
            { percent: Math.round(value * 100) })
    }

    // ---- capture (screenshot + screen-record), shared. The canvas lives in the
    // full-screen layer below. Sidecar shares the canvas keyboard surface while
    // the recording controls remain in the pill.
    function toggleBoard(name) {
        if (board.opened) board.dismiss();
        else if (!capture.editing) board.present(name);
    }
    // Keep the layer surface here with the other PanelWindows. Offscreen,
    // a component derived from PanelWindow also reports its type as unavailable.
    PanelWindow {
        id: boardWindow
        visible: board.opened && !capture.editing
        color: "transparent"
        exclusionMode: ExclusionMode.Ignore
        WlrLayershell.layer: WlrLayer.Overlay
        WlrLayershell.namespace: "pill-whiteboard"
        WlrLayershell.keyboardFocus: visible && !board.shutter ? WlrKeyboardFocus.OnDemand : WlrKeyboardFocus.None
        anchors { top: true; bottom: true; left: true; right: true }
        mask: Region { item: board.shutter ? null : board.frame }

        Whiteboard {
            id: board
            anchors.fill: parent
            theme: theme
            windowHost: boardWindow
        }
    }
    StudioJob {
        id: boardImport
        onFinished: result => {
            if (result.ok) board.present(root.activeScreen, result.path, result.width, result.height);
            else root.captureNotify("Cannot open screenshot", result.error);
        }
    }
    CaptureState {
        id: capture
        theme: theme
        onBoardReady: (path, monitor, w, h) => board.present(monitor, path, w, h)
        onGrabFailed: why => root.captureNotify("Screenshot failed", why)
        onCopied: reset()
        onSaved: path => reset()
        // no notify-send for screenshots — when the cropped PNG is on disk we raise an
        // in-pill card (same NotificationView + droplet as any notification) showing a
        // live thumbnail; clicking it opens the shot with the desktop opener.
        onShotReady: (p, copied) => notifs.postLocal({
            appName: "Screenshot", appIcon: "image",
            summary: "Screenshot ready", body: copied ? "Copied to clipboard — click to open" : "Saved to Pictures/Screenshots. Copy failed.",
            imagePath: "file://" + p, openPath: p,
            actions: [{text:"Draw on board", invoke: () => boardImport.run({op:"import", file:p})}]
        })
    }
    RecordController {
        id: capRec
        state: capture
        onFinished: (p) => root.captureNotify("Recording saved", p)
        // a gpsr run that dies immediately (portal denied / no encoder / stale
        // restore token) surfaces here instead of a phantom "saved" toast
        onFailed: (why) => root.captureNotify("Recording failed", why || "gpu-screen-recorder could not start")
    }
    // ---- which monitor a screenshot grab belongs to (the "primary" overlay) ----
    // The grabber (`spectacle -m`) captures ONLY the monitor under the cursor, but
    // there is one capWin overlay PER monitor (the Variants below). Painting that one
    // frozen grab on every overlay puts a STRETCHED copy of the wrong monitor on the
    // others AND races the export: all overlays answer exportRequested, each does its
    // own grabToImage → crops the SAME shared region coords → writes the SAME file, so
    // whichever shell finishes last wins and the crop can land in a totally different
    // area. It's intermittent, and a monitor hotplug reshuffles Quickshell.screens and
    // flips which overlay wins. Fix: exactly ONE overlay is primary — the output whose
    // physical pixel size matches the grabbed PNG (tie-broken by the focused window's
    // monitor). Only it shows the shot, draws the region, and exports. Record is
    // per-screen (transparent, no shared grab) so it is left untouched.
    readonly property string captureScreenName: {
        if (!capture.active || capture.isRecord) return "";
        const scr = Quickshell.screens;
        if (!scr || scr.length === 0) return "";
        if (scr.length === 1) return scr[0].name;
        // match each output's PHYSICAL size (logical width × dpr) to the grabbed PNG.
        if (capture.frozenW >= 1 && capture.frozenH >= 1) {
            let matches = [];
            for (let i = 0; i < scr.length; i++) {
                const s = scr[i];
                const dpr = s.devicePixelRatio || 1;
                if (Math.abs(Math.round(s.width * dpr) - capture.frozenW) <= 2
                    && Math.abs(Math.round(s.height * dpr) - capture.frozenH) <= 2)
                    matches.push(s.name);
            }
            if (matches.length === 1) return matches[0];
            if (matches.length > 1)   // same-res monitors: prefer the focused one
                return (root.activeScreen && matches.indexOf(root.activeScreen) >= 0)
                       ? root.activeScreen : matches[0];
            // nothing matched (fractional-scale rounding?) — fall through
        }
        // size unknown yet, or no match: fall back to the focused monitor so SOMETHING
        // shows and exactly one overlay is primary; else the first screen.
        for (let i = 0; i < scr.length; i++)
            if (scr[i].name === root.activeScreen) return root.activeScreen;
        return scr[0].name;
    }

    // The editor closes on confirmed output. Never schedule a reset over a new grab.
    // best-effort desktop note when a file lands (uses our own notification server)
    function captureNotify(summary, path) {
        captureNotifyProc.command = ["notify-send", "-a", "Capture", "-i", "camera-photo", summary, path];
        captureNotifyProc.running = true;
    }
    Process { id: captureNotifyProc }

    // ---- KWin virtual desktops over DBus (org.kde.KWin /VirtualDesktopManager) ----
    Process {
        id: fetchDesktops
        running: true
        command: ["gdbus", "call", "--session", "--dest", "org.kde.KWin",
            "--object-path", "/VirtualDesktopManager", "--method",
            "org.freedesktop.DBus.Properties.Get",
            "org.kde.KWin.VirtualDesktopManager", "desktops"]
        stdout: StdioCollector {
            onStreamFinished: {
                const out = [];
                const re = /\(\s*(?:uint32\s+)?\d+\s*,\s*'([^']*)'\s*,\s*'([^']*)'\s*\)/g;
                let m;
                while ((m = re.exec(this.text)) !== null) {
                    out.push({ id: m[1], name: m[2] });
                }
                root.desktops = out;
            }
        }
    }
    Process {
        running: true
        command: ["gdbus", "call", "--session", "--dest", "org.kde.KWin",
            "--object-path", "/VirtualDesktopManager", "--method",
            "org.freedesktop.DBus.Properties.Get",
            "org.kde.KWin.VirtualDesktopManager", "current"]
        stdout: StdioCollector {
            onStreamFinished: {
                const m = this.text.match(/'([^']*)'/);
                if (m) {
                    root.currentDesktop = m[1];
                }
            }
        }
    }
    Process {
        running: true
        command: ["gdbus", "monitor", "--session", "--dest", "org.kde.KWin",
            "--object-path", "/VirtualDesktopManager"]
        stdout: SplitParser {
            onRead: line => {
                if (line.indexOf("currentChanged") !== -1) {
                    const m = line.match(/'([^']*)'/); if (m) root.currentDesktop = m[1];
                } else if (line.indexOf("desktopCreated") !== -1 || line.indexOf("desktopRemoved") !== -1) {
                    fetchDesktops.running = true;
                }
            }
        }
    }
    function switchDesktop(id) {
        switchProc.command = ["gdbus", "call", "--session", "--dest", "org.kde.KWin",
            "--object-path", "/VirtualDesktopManager", "--method",
            "org.freedesktop.DBus.Properties.Set",
            "org.kde.KWin.VirtualDesktopManager", "current", "<'" + id + "'>"];
        switchProc.running = true;
    }
    Process { id: switchProc }
    
    // ---- keyboard layout (org.kde.keyboard /Layouts) for Ribbon ----
    // getLayoutsList -> a(sss) = (code, customLabel, longName); show the custom
    // label if the user set one in System Settings, else the uppercased code
    // (us -> US, ir -> IR). getLayout -> the current index into that list;
    // layoutChanged(u)/layoutListChanged() keep both live.
    property var kbLayouts: []        // short labels, one per layout index
    property int kbIndex: 0
    Process {
        id: fetchLayouts
        running: true
        command: ["gdbus", "call", "--session", "--dest", "org.kde.keyboard",
            "--object-path", "/Layouts", "--method",
            "org.kde.KeyboardLayouts.getLayoutsList"]
        stdout: StdioCollector {
            onStreamFinished: {
                const out = [];
                const re = /\(\s*'([^']*)'\s*,\s*'([^']*)'\s*,\s*'([^']*)'\s*\)/g;
                let m;
                while ((m = re.exec(this.text)) !== null)
                    out.push(m[2] !== "" ? m[2] : m[1].toUpperCase());
                root.kbLayouts = out;
            }
        }
    }
    Process {
        running: true
        command: ["gdbus", "call", "--session", "--dest", "org.kde.keyboard",
            "--object-path", "/Layouts", "--method",
            "org.kde.KeyboardLayouts.getLayout"]
        stdout: StdioCollector {
            // gdbus prints the index as "(uint32 N,)" — match the digits *after*
            // "uint32", else a bare /\d+/ grabs the "32" inside "uint32".
            // Also seed prevKbIndex: kbIndex defaults to 0, so if the fetched value
            // is also 0 the change handler never fires to consume the initial value
            // — without this the first *real* switch would be swallowed.
            onStreamFinished: {
                const m = this.text.match(/uint32\s+(\d+)/);
                if (m) { root.kbIndex = parseInt(m[1]); if (root.prevKbIndex === -1) root.prevKbIndex = root.kbIndex; }
            }
        }
    }
    Process {
        running: true
        command: ["gdbus", "monitor", "--session", "--dest", "org.kde.keyboard",
            "--object-path", "/Layouts"]
        stdout: SplitParser {
            onRead: line => {
                if (line.indexOf("layoutChanged") !== -1) {
                    // signal payload prints as "(uint32 N,)" — match after "uint32"
                    const m = line.match(/uint32\s+(\d+)/);
                    if (m) root.kbIndex = parseInt(m[1]);
                } else if (line.indexOf("layoutListChanged") !== -1) {
                    fetchLayouts.running = true;
                }
            }
        }
    }
    
    // One ordered set of readings, shared by all per-screen Ribbons.
    RibbonModel { id: feedbackModel; theme: theme }

    readonly property int deskActiveIdx: desktops.findIndex(d => d.id === currentDesktop)
    property string prevDesktop: ""
    property int prevKbIndex: -1
    onCurrentDesktopChanged: {
        if (focusTimer.destination === "restore") focusTimer.stop();
        if (currentDesktop === "" || currentDesktop === prevDesktop) return;
        const initialized = prevDesktop !== "";
        prevDesktop = currentDesktop;
        if (!initialized) return;
        const index = desktops.findIndex(d => d.id === currentDesktop);
        if (index < 0) return;
        feedbackModel.show("desktop", "win", desktops[index].name || ("Desktop " + (index + 1)), {
            desktopCount: desktops.length, desktopIndex: index
        });
    }
    onKbIndexChanged: {
        const previous = prevKbIndex;
        prevKbIndex = kbIndex;
        if (previous < 0 || previous === kbIndex) return;
        const label = kbLayouts[kbIndex] || ("Layout " + (kbIndex + 1));
        feedbackModel.show("keyboard", "key", label, { previous: kbLayouts[previous] });
    }

    // ---- voice recording -> whisper transcription (VoiceRecorderPill) ----
    // idle -> recording -> transcribing -> idle. Root-owned: one recording, one
    // pw-record, one bridge — every monitor's pill just renders it (voiceMorph).
    property string voiceState: "idle"     // "idle" | "recording" | "transcribing"
    readonly property bool voiceActive: voiceState !== "idle"
    // per-memo config, set before a take begins: voiceToggle -> a quick raw note;
    // voicePolishToggle -> the VoiceMemoMenu (type + polish/org switches) sets these.
    property string voiceMemoType: "note"  // meeting | task | prompt | note
    property bool voicePolishEnabled: false
    property bool voiceOrgEnabled: false
    property string voiceOrgCategory: "note" // todo | note (for the org-agenda entry)
    property string voiceWavPath: ""
    // requested by voicePolishToggle when idle — a window opens the config menu (7)
    signal voiceMemoRequested()
    property bool voiceDiscard: false      // cancel: exit handlers clean up, no chaining
    property bool voicePendingStart: false // waiting for the rnnoise node before pw-record
    property bool voiceBridgeReported: false // bridge printed its JSON (it notifies itself)
    property int  voiceSeconds: 0          // elapsed take time (VoiceRecorderPill's clock)
    readonly property Timer voiceTick: Timer {
        interval: 1000; repeat: true
        running: root.voiceState === "recording"
        onTriggered: root.voiceSeconds++
    }
    
    // rnnoise readiness: the filter-chain's virtual source appears on the graph as
    // node.name "rnnoise_source" (keep in lockstep with source-rnnoise.conf). Only
    // meaningful while voicePendingStart; the fallback timer gives up after 1.5s
    // and records the raw default source instead.
    readonly property bool voiceRnnoiseUp: {
        const ns = Pipewire.nodes ? Pipewire.nodes.values : [];
        for (let i = 0; i < ns.length; i++)
            if (ns[i].name === "rnnoise_source") return true;
        return false;
    }
    onVoiceRnnoiseUpChanged: if (voiceRnnoiseUp && voicePendingStart) startVoiceRec(true)
    readonly property Timer voiceRnnoiseFallback: Timer {
        interval: 1500
        onTriggered: if (root.voicePendingStart) root.startVoiceRec(false)
    }
    
    // voiceToggle (idle): a quick raw note — no menu, no polish, no org.
    function voiceStartQuick() {
        if (voiceState !== "idle") return;
        voiceMemoType = "note";
        voicePolishEnabled = false;
        voiceOrgEnabled = false;
        voiceOrgCategory = "note";
        voiceBeginRecord();
    }
    // voicePolishToggle (idle) opens the config menu; its Start commits here.
    function voiceStartConfigured(memoType, polish, org, orgCategory) {
        if (voiceState !== "idle") return;
        voiceMemoType = memoType;
        voicePolishEnabled = polish;
        voiceOrgEnabled = org;
        voiceOrgCategory = orgCategory;
        voiceBeginRecord();
    }
    function voiceBeginRecord() {
        voiceDiscard = false;
        voiceBridgeReported = false;
        voiceSeconds = 0;
        voiceWavPath = "/tmp/pill-voice-" + Date.now() + ".wav";
        voiceState = "recording";              // UI flips immediately
        if (settings.voiceNoiseSuppress) {
            voicePendingStart = true;
            voiceRnnoiseProc.running = true;   // pipewire -c source-rnnoise.conf
            voiceRnnoiseFallback.restart();
        } else {
            startVoiceRec(false);
        }
    }
    function startVoiceRec(useRnnoise) {
        voicePendingStart = false;
        voiceRnnoiseFallback.stop();
        const cmd = ["pw-record", "--rate", "16000", "--channels", "1", "--format", "s16"];
        if (useRnnoise) { cmd.push("--target"); cmd.push("rnnoise_source"); }
        cmd.push(voiceWavPath);
        voiceRecProc.command = cmd;
        voiceRecProc.running = true;
    }
    function voiceStop() {
        if (voiceState !== "recording") return;
        voiceState = "transcribing";
        // SIGTERM lets pw-record finalize the wav header; onExited chains the bridge.
        if (voiceRecProc.running) voiceRecProc.signal(15);
        else { voiceDiscard = true; voiceCleanup(); }   // stopped before pw-record spawned
    }
    function voiceCancel() {
        voiceDiscard = true;
        if (voiceRecProc.running) voiceRecProc.signal(15);
        else if (voiceTranscribeProc.running) voiceTranscribeProc.signal(15);
        else voiceCleanup();                            // pending-rnnoise edge
    }
    function voiceCleanup() {
        voicePendingStart = false;
        voiceRnnoiseFallback.stop();
        voiceRnnoiseProc.running = false;
        if (voiceDiscard && voiceWavPath !== "")
            Quickshell.execDetached(["rm", "-f", voiceWavPath]);
        voiceWavPath = "";
        voiceState = "idle";
    }
    
    Process {
        id: voiceRecProc
        onExited: {
            voiceRnnoiseProc.running = false;           // wav closed — suppression done
            if (root.voiceDiscard) { root.voiceCleanup(); return; }
            if (root.voiceState === "transcribing") {
                // stop requested: hand the wav to the bridge (venv python — the
                // system python has neither faster-whisper nor the anthropic SDK).
                voiceTranscribeProc.command = [
                    Quickshell.env("HOME") + "/.local/share/pill-transcribe/venv/bin/python",
                    Quickshell.shellPath("voicebridge.py"),
                    root.voiceWavPath, root.voicePolishEnabled ? "polish" : "raw",
                    settings.whisperModel, settings.whisperLanguage, settings.whisperDevice,
                    settings.voiceVad ? "vad" : "novad",
                    settings.claudeModel, settings.localModel,
                    root.voiceMemoType,
                    root.voiceOrgEnabled ? "org" : "noorg",
                    root.voiceOrgCategory];
                voiceTranscribeProc.running = true;
            } else {
                // pw-record died mid-take (unplugged mic, pipewire hiccup)
                Quickshell.execDetached(["notify-send", "-a", "Transcribe", "-u", "critical",
                    "-i", Quickshell.shellPath("transcribe.svg"),
                    "Recording failed", "pw-record exited unexpectedly"]);
                root.voiceDiscard = true;
                root.voiceCleanup();
            }
        }
    }
    // the RNNoise filter-chain — alive only while a suppressed take records
    Process {
        id: voiceRnnoiseProc
        command: ["pipewire", "-c", Quickshell.shellPath("source-rnnoise.conf")]
    }
    Process {
        id: voiceTranscribeProc
        stdout: StdioCollector {
            onStreamFinished: {
                if (root.voiceDiscard) return;          // cancelled mid-transcribe
                try {
                    const r = JSON.parse(this.text);
                    if (r && r.mode !== undefined) root.voiceBridgeReported = true;
                } catch (e) {}
            }
        }
        onExited: {
            // the bridge notifies for itself (success AND failure); only report here
            // when it died without printing its JSON — venv missing, python gone.
            if (!root.voiceDiscard && !root.voiceBridgeReported)
                Quickshell.execDetached(["notify-send", "-a", "Transcribe", "-u", "critical",
                    "-i", Quickshell.shellPath("transcribe.svg"),
                    "Transcription failed",
                    "voicebridge did not run — is the venv set up? (run setup-transcribe.sh)"]);
            root.voiceDiscard = true;                   // bridge already deleted the wav; rm -f is harmless
            root.voiceCleanup();
        }
    }
    
    // ---- open windows (taskbar) + active window via winbridge.py ----
    // (KRunner windows runner for the list + a tiny KWin script for the active
    //  window — see winbridge.py. Emits one JSON line per update.)
    Process {
        running: true
        command: ["python", Quickshell.shellPath("winbridge.py")]
        stdout: SplitParser {
            onRead: line => {
                try {
                    const d = JSON.parse(line);
                    if (d.event === "launcher") { root.launcherShortcut(d.screen || ""); return; }
                    // winbridge re-emits every second; only replace `windows` (which
                    // rebuilds the taskbar tiles) when it actually changed, so the
                    // shared hover square doesn't flicker while pointing at a tile.
                    const wj = JSON.stringify(d.windows);
                    if (wj !== root._winJson) { root._winJson = wj; root.windows = d.windows; }
                    root.activeWindow = d.active;
                    root.activeScreen = d.screen || "";
                    root.activeFullscreen = !!d.fullscreen;
                } catch (e) {}
            }
        }
    }
    function activateWindow(id) {
        runProc.command = ["gdbus", "call", "--session", "--dest", "org.kde.KWin",
            "--object-path", "/WindowsRunner", "--method", "org.kde.krunner1.Run", id, ""];
        runProc.running = true;
    }
    Process { id: runProc }
    Process { id: launchProc }
    function launch(execString) { launchProc.command = ["sh", "-c", execString]; launchProc.startDetached(); }
    // run a pre-split argv detached (no shell) — safe for paths/args with spaces.
    function launchArgs(argv) { launchProc.command = argv; launchProc.startDetached(); }
    
    // KWin window actions for the taskbar right-click menu. winbridge.py owns the
    // org.kde.pill service and turns this into a one-shot KWin script that finds the
    // windows in `uuids` by internalId and applies `verb`: minimize|maximize|above|
    // below|close toggle the aggregate state; desktop:<id> / desktop:all move them.
    // The menu passes either the whole group's uuids (whole-app actions) or one
    // window's uuid (a per-window submenu). No-op if KWin/winbridge is absent.
    Process { id: actionProc }
    function windowAction(uuids, verb) {
        if (!uuids || !uuids.length) return;
        actionProc.command = ["gdbus", "call", "--session", "--dest", "org.kde.pill",
            "--object-path", "/Active", "--method", "org.kde.pill.Action",
            JSON.stringify(uuids), verb];
        actionProc.running = true;
    }
    // Wait for the layer surface to commit keyboardFocus=None. A user selection
    // replaces any pending restore. Only ordinary dismissals restore a UUID.
    Timer {
        id: focusTimer
        property string destination: ""
        property string targetId: ""
        interval: theme.orbitFocusDelay
        function request(kind, id) {
            destination = kind;
            targetId = id;
            restart();
        }
        onTriggered: {
            if (destination === "window") root.activateWindow(targetId);
            else if (destination === "desktop") root.switchDesktop(targetId);
            else if (targetId === root.lastActiveWindow) root.windowAction([targetId], "activate");
        }
    }
    function switchTo(destination, id) { focusTimer.request(destination, id); }
    function keepFocus() { focusTimer.stop(); }     // a page of the web pill wants the keyboard now
    function restoreFocus() {
        if (root.lastActiveWindow && !(focusTimer.running && focusTimer.destination !== "restore"))
            focusTimer.request("restore", root.lastActiveWindow);
    }

    // best DesktopEntry for a window: try its desktopFileName, then resourceClass,
    // then the KRunner icon name (heuristicLookup is fuzzy). Used to group windows of
    // one app together and to resolve a real icon — the bare KRunner icon name often
    // isn't a themed icon, which is why some tiles fell back to the generic glyph.
    function winEntry(w) {
        const cands = [w.dfile, w.cls, w.icon];
        for (const c of cands) {
            if (!c || !c.length) continue;
            const e = DesktopEntries.heuristicLookup(String(c).replace(/\.desktop$/i, ""));
            if (e) return e;
        }
        return null;
    }
    // session-only (non-persisted) order for the *unpinned* taskbar tiles: a list of
    // their keys ("win:" + the key of the group, see appGroups). Dragging an open, unpinned app in the taskbar sets a
    // temporary order here; it resets on restart. Pinned order lives in settings.pinned.
    property var unpinnedOrder: []
    
    // the taskbar model: pinned apps first (in settings.pinned order, whether or not
    // they're running), then the remaining open apps (unpinned). Open windows are
    // grouped by app class; a pinned app that's also open merges its windows into its
    // pinned tile. Each tile: { key, icon, entry, wins, desks, onAll, pinned }. A
    // pinned-but-unopened tile has wins: [] (clicking it launches the app).
    readonly property var appGroups: {
        // ---- 1. group open windows by app, in open order ----
        // `windows` already arrives in open order (winbridge sorts by seq), so the
        // first-seen group order is open order — keep it.
        // An app is its desktop file: the one the window names, else the one its class
        // leads to. So two apps can share a class, and one app can have two classes.
        // Without a desktop file the class decides, and without a class the window is alone.
        // An icon or a title never makes a window part of an app or a pin, and never leads
        // to an app that could be started or pinned: those can be the same for two apps.
        const classOf = w => w.cls ? w.cls.toLowerCase() : "";
        const files = windows.map(w => root.winEntry({ dfile: w.dfile, cls: w.cls }));
        const appOfClass = Object.create(null);        // class → its one app, "" when several have it
        windows.forEach((w, i) => {
            const c = classOf(w), id = files[i] ? files[i].id : "";
            if (c && id) appOfClass[c] = appOfClass[c] === undefined || appOfClass[c] === id ? id : "";
        });
        const g = Object.create(null), order = [];
        windows.forEach((w, i) => {
            const c = classOf(w), id = files[i] ? files[i].id : c ? appOfClass[c] || "" : "";
            const key = id ? "app:" + id : c ? "class:" + c : w.uuid;
            if (!g[key]) {
                // entry is what can be started and pinned. `look` is only for the picture.
                const e = files[i] || (id && appList.find(a => a.id === id)) || null, look = e || root.winEntry(w);
                g[key] = {
                    classKey: key,
                    app: id,
                    icon: (look && look.icon) ? look.icon : (w.icon || w.cls || w.dfile || ""),
                    entry: e,
                    wins: []
                };
                order.push(key);
            }
            g[key].wins.push(w);
        });
        // per-group virtual-desktop occupancy (for the right-click Move-to-Desktop
        // marker): `desks` = the unique desktop ids the group's windows sit on,
        // `onAll` = any window is on all desktops. `desk` per window comes from
        // winbridge (the KWin script).
        const byEntryId = Object.create(null);
        for (const k of order) {
            const grp = g[k];
            const desks = [];
            let onAll = false;
            for (const w of grp.wins) {
                if (w.desk === "all") onAll = true;
                else if (w.desk && desks.indexOf(w.desk) < 0) desks.push(w.desk);
            }
            grp.desks = desks;
            grp.onAll = onAll;
            if (grp.app) byEntryId[grp.app] = grp;     // for pin merging
        }
        // ---- 2. pinned tiles first (settings.pinned order) ----
        const appById = Object.create(null);           // an id can be any word, also "constructor"
        for (const a of appList) appById[a.id] = a;
        const tiles = [], usedClass = {};
        for (const id of (settings.pinned || [])) {
            const entry = appById[id];
            if (!entry) continue;                          // pinned app no longer installed
            const og = byEntryId[id];                      // its open windows, if running
            if (og) usedClass[og.classKey] = true;         // don't list it again as unpinned
            tiles.push({
                key: "pin:" + id,
                appId: id,                                 // plain id → re-resolve to launch
                icon: entry.icon ? entry.icon : (og ? og.icon : ""),
                entry: entry,
                wins: og ? og.wins : [],
                desks: og ? og.desks : [],
                onAll: og ? og.onAll : false,
                pinned: true
            });
        }
        // ---- 3. remaining open apps (unpinned), in the temporary order else open order ----
        const unpinned = order.filter(k => !usedClass[k]).map(k => {
            const grp = g[k];
            return { key: "win:" + k, appId: (grp.entry && grp.entry.id) ? grp.entry.id : "",
                     icon: grp.icon, entry: grp.entry, wins: grp.wins,
                     desks: grp.desks, onAll: grp.onAll, pinned: false };
        });
        const ord = root.unpinnedOrder || [];
        unpinned.sort((a, b) => {                           // stable: unknown keys keep open order
            const ia = ord.indexOf(a.key), ib = ord.indexOf(b.key);
            if (ia < 0 && ib < 0) return 0;
            if (ia < 0) return 1;
            if (ib < 0) return -1;
            return ia - ib;
        });
        return tiles.concat(unpinned);
    }
    // (Taskbar computes per-group "active" itself from `activeWindow`.)
    function cycleGroup(grp) {
        const i = grp.wins.findIndex(w => w.uuid === root.activeWindow);
        root.activateWindow(grp.wins[i >= 0 ? (i + 1) % grp.wins.length : 0].id);
    }
    // left-click a taskbar tile: cycle its windows if running, else launch the app
    // (a pinned-but-unopened tile behaves like clicking the app in the launcher). We
    // re-resolve a *live* DesktopEntry from appList by id (the entry nested in the tile
    // object doesn't survive the model/signal round-trip, but the id string does), then
    // launch it by running its Exec line detached via the shell — DesktopEntry.execute()
    // proved unreliable from the dashboard, whereas root.launch (used by the context
    // menu's launcher actions) works. Field codes (%U/%F/%i/…) are stripped first.
    function taskbarActivate(grp) {
        if (grp.wins && grp.wins.length > 0) { root.cycleGroup(grp); return; }
        root.launchEntry(grp.appId ? root.appList.find(a => a.id === grp.appId) : null);
    }
    function launchEntry(e) {
        if (!e) return;
        // prefer the parsed argv (`command`, field codes already handled by Quickshell),
        // run detached without a shell; strip any stray "%x" field-code args just in case.
        if (e.command && e.command.length) {
            root.launchArgs(e.command.filter(a => a && a.charAt(0) !== "%"));
        } else if (e.execString) {
            root.launch(e.execString.replace(/%[a-zA-Z]/g, " ").replace(/\s+/g, " ").trim());
        } else if (e.execute) {
            e.execute();                        // last resort
        }
    }
    // commit a taskbar drag: `keys` is the new full tile order. Split it back into the
    // persisted pinned order (entry ids) and the temporary unpinned order (keys).
    function taskbarReorder(keys) {
        const byKey = {};
        for (const gr of root.appGroups) byKey[gr.key] = gr;
        const pins = [], unpins = [];
        for (const k of keys) {
            const gr = byKey[k];
            if (!gr) continue;
            if (gr.pinned && gr.entry) pins.push(gr.entry.id);
            else if (!gr.pinned) unpins.push(k);
        }
        settings.pinned = Ids.reorder(settings.pinned, pins);
        root.unpinnedOrder = unpins;
    }
    // taskbar pin state + toggle (pinning is only offered from the app menus).
    function isPinned(a) { return a ? (settings.pinned || []).indexOf(a.id) >= 0 : false; }
    function togglePin(a) {
        if (!a) return;
        settings.pinned = Ids.toggle(settings.pinned, a.id);
    }
    
    // ---- launcher app list ----
    // Built once here (the long-lived root) and shared with every monitor's
    // Launcher, so it survives open/close and is computed in the background at
    // startup rather than on first open. Reactive to DesktopEntries, so it
    // auto-updates when apps are installed or removed.
    readonly property var appList: {
        const src = DesktopEntries.applications ? DesktopEntries.applications.values : [];
        const a = src.filter(e => e && !e.noDisplay);
        a.sort((x, y) => x.name.localeCompare(y.name));
        return a;
    }
    
    // ---- persisted launcher settings (grid mode + favourite app ids) ----
    // Stored as JSON in the shell's state dir; survives restarts. The adapter is
    // shared with every monitor's Launcher, which mutates it directly; writes are
    // flushed automatically on any change (onAdapterUpdated -> writeAdapter).
    FileView {
        id: settingsFile
        path: Quickshell.stateDir + "/launcher.json"
        // At once, and one after the other. With writes in the background, some of a few edits
        // in one go were lost: the web pill sends them like that (tests/web/test_native.py).
        blockWrites: true
        watchChanges: true
        onFileChanged: reload()
        onAdapterUpdated: writeAdapter()
        onLoadFailed: err => { if (err === FileViewError.FileNotFound) writeAdapter(); }
        JsonAdapter {
            id: settings
            property bool grid: false
            property var favorites: []      // [DesktopEntry.id] — launcher favourites
            property var emojiFavorites: [] // [emoji char] — emoji-picker favourites (EmojiMenu)
            property var pinned: []         // [DesktopEntry.id] — taskbar pins, in order
            property var tetris: ({})        // saved Tetris game (board/piece/queue/score) — see TetrisMenu
            property var blockBlast: ({})    // saved Block Blast game (board/tray/score/combo) — see BlockBlastMenu
            property var brickBreaker: ({})  // saved Brick Breaker game (grid/round/balls/launchX/best) — see BrickBreakerMenu
            property var snake: ({})         // saved Snake game (body/dir/apple/score/best) — see SnakeMenu
            property var minesweeper: ({})   // Minesweeper best times per difficulty + selected level — see MinesweeperMenu
            property var invaders: ({})      // Chicken Invaders run (wave/score/hull/upgrades/best) — see InvadersMenu
            // ---- optional features (configured from the launcher's Settings page) ----
            // Both ship OFF so a fresh checkout works without an org/hledger setup;
            // enabling them in Settings persists here and points the bridges at a
            // user-chosen directory (nothing is hard-coded anymore).
            property bool orgAgendaEnabled: false      // show org agenda in calendar + agenda popup
            property string orgAgendaDir: ""           // dir of .org files (org-agenda-files override)
            property bool financeEnabled: false        // enable the hledger finance menu + nag
            property string financeDir: ""             // the hledger finance repo (BASE_DIR override)
            property bool habitsEnabled: false         // enable the habiq habit-tracker menu (jungle)
            property string habitsDir: ""              // habiq journal dir ("" → ~/Documents/habits)
            property bool usageRecord: false           // record app time and pill pages here, and find habits in it (UsageState)
            // ---- system updates (UpdateState / UpdatesMenu, menu 20) ----
            property bool updatesEnabled: true         // twice-daily check + lip line + Updates page
            property var updateSources: ["pacman", "flatpak"]   // what the Update button installs
            property string updatesDir: ""             // logs/state dir ("" → ~/.local/state/pill/updates)
            // ---- disk manager window (DiskState / DiskWindow) ----
            property var diskProjectDirs: []           // where projects live ([] → the usual places, see diskrules.py)
            property var diskGameDirs: []              // folders to treat as game libraries on top of the detected ones
            property int diskStaleDays: 180            // a project untouched this long counts as stale
            property bool diskDiscreet: true           // dot out file / game names until asked
            property var diskPlan: []                  // the cleanup plan (item ids), kept across restarts
            // ---- AULA F75 Max keyboard (KeyboardState, Settings → Keyboard) ----
            property var aula: ({})                    // draft config + what the keyboard last accepted (see KeyboardState.defaults)
            // ---- productivity / Done page (Settings → Productivity, see DoneState) ----
            property bool orbitLabels: true
            property bool orbitPinned: false
            property int orbitRestHeight: theme.orbitDefaultRestHeight
            property bool orbitMini: false
            property bool orbitReduceMotion: false
            property var orbitPositions: ({})
            property var orbitZones: []
            property var orbitLater: []
            property var orbitHiddenCalendars: []
            property var orbitLauncherLayouts: ({})
            property var productivityDirs: []          // project dirs scanned for git activity
            property var productivityEmails: []        // commit-author emails counted as yours
            // ---- finance (see FinanceState) ----
            property bool financePrivacy: false        // manual privacy choice (masks amounts)
            property string financeNagDismissedUntil: "" // ISO timestamp; "" = not dismissed
            property string financeNagNotifiedOn: ""   // "YYYY-MM-DD" the 23:00 one-shot fired
            // ---- voice transcription (the volume menu's Transcribe tab) ----
            property string whisperModel: "small"     // tiny/base/small/medium/large-v3-turbo
            property string whisperLanguage: "auto"   // auto | ISO code (en, fa, …)
            property string whisperDevice: "auto"     // auto | cuda | cpu
            property bool voiceNoiseSuppress: false   // record through the RNNoise filter chain
            property bool voiceVad: true              // whisper's built-in voice-activity filter
            property string claudeModel: "claude-opus-4-8"  // polish model: a claude-* id, or "local"
            property string localModel: "qwen2.5:3b"  // ollama model used when claudeModel === "local"
        }
    }

    // ---- persisted theme overrides (Settings → Appearance) -------------------
    // Lives in the LIVE pill config dir (~/.config/quickshell/pill/theme.json), NOT
    // in the repo — so `deploy.sh` (which only copies repo files) never clobbers it.
    // The path is resolved from XDG_CONFIG_HOME directly rather than shellPath() so
    // it always points at the installed pill dir, even when the config is loaded by
    // path during check.sh. No auto-create on FileNotFound: the file only appears
    // once the user actually customises a colour, so a headless check writes nothing.
    // `colors` is a { "<paletteKey>": "<css colour>" } map; Theme binds it as its
    // `overrides`, and the Appearance page rewrites it whole (reassign, not mutate,
    // so the JsonAdapter flushes and every Theme binding re-evaluates).
    FileView {
        id: themeFile
        path: (Quickshell.env("XDG_CONFIG_HOME") || (Quickshell.env("HOME") + "/.config"))
              + "/quickshell/pill/theme.json"
        watchChanges: true
        onFileChanged: reload()
        onAdapterUpdated: writeAdapter()
        JsonAdapter {
            id: themeAdapter
            property var colors: ({})   // paletteKey → css colour string (blank = default)
            property string clockStyle: "1a"  // collapsed-clock design (see Theme.clockStyles)
        }
    }
    // ---- one full-screen overlay window per monitor ----
    Variants {
        model: Quickshell.screens
    
        PanelWindow {
            id: win
    
            required property var modelData
            property bool open: false
            property bool launcher: false // app launcher (wider open state)
            property var ctxGroup: null // app group whose right-click menu is shown
            property var trayItem: null // SystemTrayItem whose DBus menu is shown in-pill
            // "ctx mode": an in-pill right-click menu is up (either the taskbar app
            // menu or a system-tray item menu). Both reuse the same pill machinery —
            // dashboard rows fade out, the pill sizes to the menu loader, the mask and
            // backdrop go full-screen — so mode/size/fade bindings key off this, while
            // each menu's own Loader keys off its specific state (ctxGroup / trayItem).
            readonly property bool ctxMode: ctxGroup !== null || trayItem !== null
            // "focus mode": clicking the collapsed pill reveals the dashboard and holds
            // it (no hover reveal); it stays until a click elsewhere (backdrop) moves
            // focus away. Set true by the collapsed-pill click, cleared by the backdrop.
            property bool focused: false
            // "keyboard-nav mode": entered via the `expand` IPC. The pill grabs the
            // keyboard for the whole stay: arrows move the dashboard focus square
            // (win.hoverItem — hover and keyboard share it, so mousing over anything
            // re-focuses it), Enter clicks, f/c/n/w/v/b jump straight to a menu, and
            // Escape steps back (menu -> dashboard -> closed). Menus opened while in
            // this mode run MenuKbNav; closing them returns to the dashboard instead
            // of dismissing the pill. Cleared automatically when the pill fully
            // closes (dash false), so mouse-opened pills keep the hands-off focus
            // policy.
            property bool kbNav: false
            // Right-clicking the clock opens the keyboard-accessible agenda.
            property bool deadlines: false
            // the org agenda / deadline signals hide under the finance privacy toggle
            // (the launcher eye), so the resting-pill under-line and the deadlines popup
            // go dark alongside the finance + calendar sections it already gates.
            readonly property bool orgHidden: finance.privacy
            onOrgHiddenChanged: if (orgHidden) deadlines = false
            // the resting pill's under-line is present when a deadline is due/overdue
            // OR a meeting is imminent — both suppressed under the privacy toggle.
            readonly property bool restUnderline: (!orgHidden
                && (orgAgenda.hasDue || calEvents.hasMeetingSoon)) || updates.asking
            property bool dash: open || launcher || focused || ctxMode
            // what is open here, for the usage record
            readonly property string usagePage: launcher ? "launcher" : deadlines ? "agenda" : open ? Usage.pane(menu) : "idle"
            onUsagePageChanged: usageState.page(usagePage, screen ? screen.name : "")
            // The Orbit bar and the existing menu host share a centred position.
            readonly property var orbitKeys: ["windows", "clock", "inbox", "later", "tray", "tools", "pin"]
            property int orbitFocus: 1
            property int orbitParent: -1
            property bool orbitParentSeen: false   // Back goes to a native pane that was open, not to its web page
            readonly property bool orbitSurface: open || launcher || ctxMode
            readonly property bool orbitDockShown: !capture.editing && !capShow && !picking && !fsHide && !webHere
            // The shared web pill is this monitor's bar. The native panes, cards and
            // controls stay here and open below it.
            readonly property bool webHere: !!root.web && !root.web.failed && root.web.screenName === (win.screen?.name || "")
            readonly property bool webHidden: capture.editing || capShow || picking || voiceMorph || confirmActive || fsHide && !webAsked
            property bool webAsked: false   // a shortcut asked for a page over a fullscreen window
            Binding { target: root.web; property: "hidden"; value: win.webHidden; when: win.webHere }
            Connections {
                target: win.webHere ? root.web : null
                function onOpened() { win.dismiss(); }
                function onPageChanged() { if (root.web.page === "idle") win.webAsked = false; }
                function onCaptureRequested() { captureDelay.start(); }
                function onNativeRequested(key) {
                    if (key === "accounts") win.openSettings();
                    else win.orbitPick(key === "trayIcons" ? "tray" : key);
                }
            }
            // the page folds away first, so it is not in the picture
            Timer { id: captureDelay; interval: 600; onTriggered: capture.beginScreenshot() }
            // A shortcut for this monitor: true when the web pill has a page for it.
            function webTakes(page) {
                if (!webHere || !root.web.ready) return false;
                webAsked = page !== "idle" && page !== root.web.page;
                if (webHidden) { webAsked = false; return false; }
                win.dismiss();
                root.web.toggle(page);
                return true;
            }
            // Back from a native pane that one of its pages opened: the page comes back.
            function webReturns(parentIndex) {
                const page = { 22: "clock", 24: "tray", 25: "menu" }[parentIndex];
                if (!page || !webHere || !root.web.ready || webHidden) return false;
                win.dismiss();
                root.web.show(page);
                return true;
            }
            // With the web pill a shortcut without a monitor goes to one bar, not to all.
            function notMine(screen) {
                if (Quickshell.screens.length < 2 || !win.screen) return false;
                if (screen === "" && root.web && !root.web.failed) screen = root.activeScreen || root.web.screenName;
                return screen !== "" && screen !== win.screen.name;
            }
            readonly property string orbitSelected: launcher ? "tools" : ctxGroup ? "windows"
                : trayItem ? "tray" : !open ? "" : orbitGroup(menu)
            readonly property bool orbitLayoutPanel: open && (menu >= 21 || menu === 6)
            readonly property real barBottom: webHere ? root.web.bottom : orbitDock.barBottom
            readonly property real orbitTop: barBottom + theme.orbitGapWide
            readonly property bool primarySurface: orbitSurface || capShow || voiceMorph
            readonly property real orbitSheetHeight: Math.max(0, height - orbitTop
                - theme.orbitFeedbackHeight - theme.orbitGap * 2)
            function orbitGroup(index) {
                switch (index) {
                case 21: return "windows";
                case 22: case 6: return "clock";
                case 4: return "inbox";
                case 23: return "later";
                case 0: case 1: case 2: case 3: case 24: return "tray";
                default: return "tools";
                }
            }
            function orbitOpen(index, parentIndex) {
                if (open && menu === index) { closeMenu(); return; }
                settings.orbitMini = false;
                launcher = false;
                ctxGroup = null;
                trayItem = null;
                orbitParentSeen = open && menu === parentIndex;
                orbitParent = parentIndex === undefined ? -1 : parentIndex;
                deadlines = false;
                menu = index;
                open = true;
            }
            function orbitCollapse() {
                dismissAndRestore();
                settings.orbitMini = true;
            }
            function orbitPick(key) {
                switch (key) {
                case "windows": orbitOpen(21); break;
                case "clock": orbitOpen(22); break;
                case "agenda":
                    if (orgHidden) { orbitOpen(22); break; }
                    dismiss();
                    deadlines = true;
                    break;
                case "inbox": orbitOpen(4); break;
                case "later": orbitOpen(23); break;
                case "tray": orbitOpen(24); break;
                case "tools": orbitOpen(25); break;
                case "pin":
                    settings.orbitPinned = !settings.orbitPinned;
                    if (!kbNav) focused = false;
                    break;
                case "network": orbitOpen(0, 24); break;
                case "audio": orbitOpen(1, 24); break;
                case "bluetooth": orbitOpen(2, 24); break;
                case "battery": orbitOpen(3, 24); break;
                case "clipboard": orbitOpen(5, 25); break;
                case "calendar": orbitOpen(6, menu === 22 ? 22 : 25); break;
                case "voice": orbitOpen(7, 25); break;
                case "finance": if (settings.financeEnabled) orbitOpen(8, 25); break;
                case "games": orbitOpen(11, 25); break;
                case "settings": orbitOpen(13, 25); break;
                case "emoji": orbitOpen(16, 25); break;
                case "habits": if (settings.habitsEnabled) orbitOpen(19, 25); break;
                case "updates": orbitParentSeen = open && menu === 25; win.openUpdates(""); orbitParent = 25; break;
                case "disk": dismissAndRestore(); root.openDisk(""); break;
                case "launcher": if (!webTakes("launcher")) toggleLauncher(); break;
                case "whiteboard": win.dismiss(); root.toggleBoard(win.screen?.name || ""); break;
                case "capture": dismissAndRestore(); capMenu = true; break;
                case "mini":
                    if (settings.orbitMini) settings.orbitMini = false;
                    else orbitCollapse();
                    break;
                }
            }
            function orbitClose() {
                if (orbitParent >= 0 && open) {
                    const parentIndex = orbitParent;
                    orbitParent = -1;
                    if (!orbitParentSeen && webReturns(parentIndex)) return;
                    orbitOpen(parentIndex);
                    return;
                }
                closeMenu();
            }
            function orbitSize(index) {
                switch (index) {
                case 21: return theme.taskMaxWidth;
                case 22: return theme.orbitClockWidth;
                case 6: return theme.orbitCalendarWidth;
                case 4: case 23: return theme.orbitInboxWidth;
                case 24: case 0: case 1: case 2: case 3: return theme.orbitDeviceWidth;
                case 25: case 5: case 16: return theme.orbitDefaultWidth;
                default: return 520;
                }
            }
            property int menu: 4 // 0 net, 1 vol, 2 bt, 3 batt, 5 clipboard, 6 calendar, 7 voice memo, 8 finance, 9 tetris, 10 block blast, 11 games, 12 brick breaker, 13 settings, 14 snake, 15 done, 16 emoji, 17 minesweeper, 18 chicken invaders, 19 habit tracker, 20 updates, 21 windows, 22 clock, 23 later, 24 tray, 25 tools, 4 inbox
            // a native folder picker (kdialog/zenity) is a normal window, so it opens
            // BENEATH this Overlay-layer surface. While one is up we make the whole
            // overlay click-through (empty mask) and hide the pill, so the dialog is
            // fully visible + interactive; the open pane's state is untouched and
            // reappears when the pick returns. State lives at root (the picker is a
            // root-level Process, shared by every monitor's pill) — see root.pickFolder.
            readonly property bool picking: root.picking
            // keyboard-focus gating. The pill grabs the compositor keyboard ONLY while
            // it actually needs it: the launcher, clipboard, or notification menu is up
            // (they auto-focus a field / drive arrow-key nav), or *some* editable field
            // inside the pill currently has focus (wifi password, notification reply). Otherwise it
            // stays hands-off (KeyboardFocus.None), so browsing menus/toggles never steals
            // focus from the active window — and there's nothing to "restore" on dismiss.
            // `kbProbe` (below) reports the window's current focus item; our editable
            // fields tag themselves with objectName "pillKbInput".
            readonly property bool kbInputFocused: {
                const it = kbProbe.focusItem;
                return !!it && it.objectName === "pillKbInput";
            }
            // The notification pane (menu 4) also grabs the keyboard: it drives its own
            // arrow/Enter/i/x navigation (see NotificationHistory.qml) and its inline-reply
            // field wants the keystrokes from the first press.
            readonly property bool grabsKeyboard: win.launcher || (win.open && (win.menu === 21 || win.menu === 23 || win.menu === 5 || win.menu === 4 || win.menu === 9 || win.menu === 12 || win.menu === 14 || win.menu === 16 || win.menu === 18)) || win.kbInputFocused || win.kbNav || win.deadlines
            onGrabsKeyboardChanged: if (grabsKeyboard) focusTimer.stop()
            // open-state pill geometry, in ONE place: the control panel and the
            // launcher both lay out to these, so resizing the open/launcher pill here
            // can't leave the launcher mis-sized (the bug from the last resize).
            readonly property int launcherWidth: theme.orbitWindowsWidth
            // launcher pill width
            // the calendar menu is wider than the other panes — it puts the month grid
            // next to a selected-day / Org-agenda detail column.
            readonly property int calWidth: 760
            // the Settings pane (menu 13) runs wide + tall: the Appearance page shows
            // a preset grid + a scrolling wall of per-colour rows next to a sidebar.
            readonly property int settingsWidth: 860
            readonly property int settingsHeight: 580
            readonly property int habitsWidth: 860     // habit tracker (menu 19): legend + jungle + cards
            readonly property int habitsHeight: 580
            // the Updates page (menu 20): a logbook column + the pending list / live
            // run beside it — the same roomy pane as Settings.
            readonly property int updatesWidth: 860
            readonly property int updatesHeight: 580
            // the Done work-history page (menu 15): wide enough for the headline
            // sentence + chip row. Its height tracks the DoneMenu content (clamped),
            // so switching timeframe resizes the pane — animated by the height
            // Behavior below (scoped to this pane).
            readonly property int doneWidth: 820
            readonly property int doneHeight: (win.open && win.menu === 15
                    && menuLoader.item && menuLoader.item.contentHeight)
                ? Math.max(220, Math.min(680, Math.round(menuLoader.item.contentHeight) + theme.pad * 2))
                : 560
            // the game panes (menu 9 Tetris, 10 Block Blast, 12 Brick Breaker) run
            // wider + taller than a normal menu so the board and its side column both
            // get room to breathe (Tetris' 10×24px well is 240px; the others fit too).
            readonly property int tetrisWidth: 480
            readonly property int tetrisHeight: 556
            // Brick Breaker (menu 12) has its own size — its 6×10 field is a square
            // 300×300 well, but the side column (stats + specials legend + rules +
            // buttons) is the taller element, so the pane is sized to fit that
            // (~side height + 64px chrome), and wider than tall (well + side column).
            readonly property int brickWidth: 576
            readonly property int brickHeight: 416
            // Snake (menu 14) reuses Brick Breaker's pane layout: a square 300×300
            // well beside a stats/rules/buttons column. The side column is shorter
            // (no specials legend), so the field is the tall element here.
            readonly property int snakeWidth: 560
            readonly property int snakeHeight: 400
            // Minesweeper (menu 17) reuses Snake's two-column layout: a fixed square
            // well (the cell scales with the chosen grid so the board never resizes)
            // beside a difficulty selector + stats + rules + button. Sized like Snake,
            // a touch taller for the extra difficulty row.
            readonly property int mineWidth: 560
            readonly property int mineHeight: 420
            // Chicken Invaders (menu 18) reuses the two-column game layout, but with
            // a much roomier 495×490 starfield well (the flock needs sweep + descent
            // room) beside a stats/loadout/rules column — the widest, tallest game
            // pane.
            readonly property int invadersWidth: 772
            readonly property int invadersHeight: 556
            // the Games picker (menu 11) lists one 66px card per game — it outgrew
            // the generic openHeight at six games, so it sizes to the card count.
            readonly property int gamesHeight: 524
            // the emoji picker (menu 16) runs a touch wider than a normal menu so a
            // roomy grid (≈12 columns) sits beside the search field + category tabs,
            // and taller so plenty of rows show before scrolling.
            readonly property int emojiWidth: 600
            readonly property int emojiHeight: 470
            // the game panes are draggable-to-park by the same machinery — only one is
            // ever open at a time, so they share the tetris* park state below.
            readonly property bool gamePane: win.open && (win.menu === 9 || win.menu === 10 || win.menu === 12 || win.menu === 14 || win.menu === 17 || win.menu === 18)
            readonly property int openHeight: 470
            // open + launcher pill height
            // the clipboard-history menu runs 200px taller than the other panes so more
            // history is visible; every other open menu (and the launcher) uses openHeight.
            readonly property int openPaneHeight: (open && menu === 5) ? openHeight + 200 : (open && menu === 7) ? 440 : (open && menu === 13) ? settingsHeight : (open && menu === 15) ? doneHeight : (open && menu === 11) ? gamesHeight : (open && menu === 12) ? brickHeight : (open && menu === 14) ? snakeHeight : (open && menu === 17) ? mineHeight : (open && menu === 18) ? invadersHeight : (open && menu === 19) ? habitsHeight : (open && menu === 20) ? updatesHeight : (open && (menu === 9 || menu === 10)) ? tetrisHeight : (open && menu === 16) ? emojiHeight : openHeight
            // hovered dashboard geometry (its own generous, HTML-scale size — distinct
            // from the open menu's 520 so the two rows can breathe).
            readonly property int hoverWidth: 640
            readonly property int hoverHeight: 150
            // NOTE: the pill no longer morphs into the notification card — that took
            // the pill over and made it inaccessible (no clock, no dashboard hover,
            // burst UI had to appear elsewhere). Instead, at rest a water droplet
            // drops out of the pill's bottom lip and the deck floats below (see
            // `notifRest` + the "resting notification" block). `notifMorph` is kept as
            // a hard-false so the many `!notifMorph` gates below (which keep the normal
            // resting/dashboard pill enabled) all read true; its old takeover branches
            // in the pill's width/height/y are now dead.
            property bool notifMorph: false
            // An incoming notification keeps the pill available over fullscreen.
            readonly property bool notifRest: notifs.current !== null && !open && !launcher && !ctxMode && !voiceMorph
            // hide the resting pill while a fullscreen window is focused (games,
            // video, etc.) — only at true rest: hovering, opening, or a morphing
            // notification all override it, so notifications still appear normally.
            // A live camera or an active screencast keeps it visible regardless
            // (privacy indicator); a hot mic is not treated as a privacy indicator.
            // A running voice take also wins — without this the mask would go
            // emptyRegion and the recorder would render unclickable over fullscreen.
            property bool fsHide: root.activeFullscreen && !dash && !notifRest && !root.privacyActive && !root.voiceActive
            // resting pill with a live camera/recording: solid (no idle translucency),
            // clock paired with the privacy icon(s).
            property bool privacyRest: root.privacyActive && !dash && !notifMorph && !root.voiceActive
            // ---- voice recorder owns the resting pill (all monitors) ----
            // While a voice take records/transcribes, the resting pill becomes the
            // VoiceRecorderPill (larger, 220x36). It remains visible in fullscreen
            // and yields to an open panel /
            // launcher / ctx menu — the take keeps running underneath; the recorder
            // face returns when the panel closes. Starting a take also clears
            // `focused` (Connections below) so the dashboard can't sit over it.
            // the capture chooser / recorder controls occupy a self-contained menu mode: it suppresses the
            // voice-recorder face too (the take keeps running underneath, like it
            // does for open/launcher/ctx) so nothing but the capture controls shows.
            readonly property bool voiceMorph: root.voiceActive && !dash && !capShow
            // Sidecar lives on the frozen overlay. Only the recorder uses the pill controls.
            readonly property bool capCtl: capture.mode === "recConfig"
            // the capture button opens a small chooser first (screenshot vs record,
            // or stop while recording) — like opening a status menu, not a direct fire.
            property bool capMenu: false
            // the pill shows capture UI (chooser OR controls); drives the morph gates.
            readonly property bool capShow: capCtl || capMenu

            // ---- movable capture pill (so the controls never block the shot) ----
            // The capture controls can leave their top-centre home two ways:
            //   • MANUAL drag (capManual): grab the pill and drop it. Near the top edge
            //     it re-attaches with wings at the drop x; elsewhere it floats fully
            //     rounded. Overrides auto-avoid for the rest of the session.
            //   • AUTO-avoid (capAutoAvoid): while a crop / record region is set, the
            //     pill slides to the first screen slot that doesn't cover it.
            // `capPositioned` = "not at the default top-centre"; `capAttached` = docked
            // to the top edge (wings) vs floating (no wings, fully rounded). Everything
            // resets when the capture ends.
            property bool capPositioned: false
            property bool capManual: false
            property bool capAttached: true
            property bool capDragging: false
            property real capPosX: 0
            property real capPosY: 0
            readonly property int capSnapY: 44        // drop within this of the top → dock
            // whether the pill is currently floating (rounded, no wings)
            readonly property bool capFloating: capDragging || (capShow && capPositioned && !capAttached)
            // the open game panes (menu 9 / 10) are draggable-to-park like the capture
            // pill — but only by the little grip beside the title (the pane body no
            // longer drags). Free-float, clamped on-screen, no snap; resets to centre
            // when the pane closes (see onOpenChanged). Only these props feed the pill
            // position while a game is the active menu. `_gameGrabOX/OY` hold the
            // pointer-to-pill offset captured when a grip-drag begins.
            property bool tetrisMoved: false
            property bool tetrisDragging: false
            property real tetrisPosX: 0
            property real tetrisPosY: 0
            property real _gameGrabOX: 0
            property real _gameGrabOY: 0

            // ---- movable idle pill ----
            // The resting pill can be dragged anywhere on screen (X and Y). This is a
            // convenience while working — park the pill wherever, still know where to
            // look. The spot is per-session only (never persisted; each launch starts
            // top-centre) and applies ONLY while the pill is idle/collapsed. Expanding
            // it (dashboard / menu / launcher / capture) snaps it back to the top-centre
            // home so panels always open from the same place; collapsing restores the
            // dragged spot. Attached elements (notifications, action burst, agenda
            // popup) all read pill.x/pill.y, so they follow the pill and drop below it.
            // Like the capture pill: dropped near the top edge it re-attaches (flush,
            // y=0, with wings at the dragged x); dropped lower it floats fully rounded.
            property bool idleMoved: false      // dragged off top-centre this session
            property bool idleDragging: false
            property bool idleAttached: true    // docked to the top edge (wings) vs floating
            property real idlePosX: 0
            property real idlePosY: 0
            property real idleCenterX: 0        // dragged spot as a CENTRE (drives pillCenterX)
            readonly property int idleSnapY: capSnapY   // drop within this of the top → dock

            // The pill's target horizontal CENTRE. Everything centres on screen except a
            // dragged idle pill (its parked centre) and a positioned capture pill (its
            // left + half width). pill.x = pillCenterX - pill.width/2, and it is THIS
            // that animates (not x): so expand grows the width symmetrically about the
            // centre while the centre glides to screen-middle — one fluid motion. Frozen
            // while either drag is live so the pill tracks the pointer 1:1.
            property real pillCenterX:
                capShow ? (capPositioned ? capPosX + pill.width / 2 : width / 2)
                : (tetrisMoved && gamePane) ? tetrisPosX + pill.width / 2
                : (idleMoved && !dash) ? idleCenterX
                : width / 2
            Behavior on pillCenterX {
                enabled: !capDragging && !idleDragging && !tetrisDragging
                NumberAnimation { duration: theme.anim; easing.type: Easing.OutCubic }
            }
            // send the pill back to its top-centre home (middle-click on the resting
            // pill). Clearing idleMoved re-points pillCenterX at screen-centre and y at
            // 0; both animate there via their Behaviors, and the wings grow back as
            // idleFloating drops — one smooth glide home.
            function idleReset() {
                win.idleMoved = false;
                win.idleAttached = true;
                win.idlePosX = 0; win.idlePosY = 0;
                win.idleCenterX = width / 2;
            }
            // idle pill floating (rounded, no wings): while dragging, or parked away
            // from the top edge. A shared `pillFloating` unions this with the capture
            // case so the surface morph reacts to either.
            readonly property bool idleFloating: idleDragging || (idleMoved && !dash && !capShow && !idleAttached)
            // a game pane (Tetris / Block Blast) parked off its top-centre home floats
            // fully rounded like the capture / idle pill — it never re-docks (no snap),
            // so any move rounds it; a fresh, un-moved pane stays edge-attached (wings).
            readonly property bool gameFloating: gamePane && tetrisMoved
            readonly property bool pillFloating: capFloating || idleFloating || gameFloating

            // Keep the controls near the selection but off it. If the default
            // top-centre home doesn't cover the selection, stay there. Otherwise hug
            // the selection: try just ABOVE it, then just BELOW (per the "go below if
            // above collides" rule), then to its right / left — each horizontally (or
            // vertically) centred on the selection and clamped on-screen. If nothing
            // clean fits (huge selection), take the least-overlapping clamped spot.
            // A manual drag or no region leaves it alone.
            function capAutoAvoid() {
                if (!win.capShow || win.capManual) return;
                const reg = capture.region;
                const hasReg = reg.width > 1 && reg.height > 1;
                const pw = pill.width, ph = pill.height;
                if (!hasReg || pw < 1 || ph < 1) {
                    win.capPositioned = false; win.capAttached = true; return;
                }
                // a full-screen selection (the fast-shot default) covers everything, so
                // there's no clear slot to dodge to — keep the top-centre home instead
                // of fleeing to the least-bad corner.
                if (reg.x <= 2 && reg.y <= 2 && reg.x + reg.width >= win.width - 2
                        && reg.y + reg.height >= win.height - 2) {
                    win.capPositioned = false; win.capAttached = true; return;
                }
                const W = win.width, H = win.height, m = 12, gap = 12;
                const rl = reg.x, rt = reg.y, rr = reg.x + reg.width, rb = reg.y + reg.height;
                const area = (x, y) => {
                    const ix = Math.min(x + pw, rr) - Math.max(x, rl);
                    const iy = Math.min(y + ph, rb) - Math.max(y, rt);
                    return Math.max(0, ix) * Math.max(0, iy);
                };
                const homeX = (W - pw) / 2;
                if (area(homeX, 0) === 0) {          // top-centre home is already clear
                    win.capPositioned = false; win.capAttached = true; return;
                }
                // hug the selection, centred on it, clamped on-screen
                const cxx = Math.max(m, Math.min(rl + reg.width / 2 - pw / 2, W - pw - m));
                const cyy = Math.max(m, Math.min(rt + reg.height / 2 - ph / 2, H - ph - m));
                const above = { x: cxx, y: rt - gap - ph };
                const below = { x: cxx, y: rb + gap };
                const right = { x: rr + gap, y: cyy };
                const left  = { x: rl - gap - pw, y: cyy };
                const fits = (c) => c.x >= m && c.y >= m && c.x + pw <= W - m
                                 && c.y + ph <= H - m && area(c.x, c.y) === 0;
                let best = null;
                for (const c of [above, below, right, left]) if (fits(c)) { best = c; break; }
                if (!best) {                          // nothing clean fits — least overlap, clamped
                    let bo = Infinity;
                    for (const c of [below, above, right, left, { x: homeX, y: 0 }]) {
                        const x = Math.max(m, Math.min(c.x, W - pw - m));
                        const y = Math.max(m, Math.min(c.y, H - ph - m));
                        const o = area(x, y);
                        if (o < bo) { bo = o; best = { x: x, y: y }; }
                    }
                }
                win.capPosX = best.x; win.capPosY = best.y;
                win.capAttached = best.y <= win.capSnapY;   // near the top edge → dock with wings
                win.capPositioned = true;
            }
            // re-evaluate auto-avoid when the region, the controls' size, or the capture
            // mode changes (cheap; only acts while capShow and not manually placed).
            Connections {
                target: capture
                function onRegionChanged() { win.capAutoAvoid(); }
                function onModeChanged() { win.capAutoAvoid(); }
            }
            onCapShowChanged: win.capAutoAvoid()

            // entering a capture collapses every other expanded state so the pill
            // shows ONLY the capture controls (never the dashboard/menu underneath);
            // leaving it resets the movable-pill position back to the top-centre home.
            //
            // BUT NOT during "grabbing": the screenshot must capture the pill in its
            // CURRENT state (expanded dashboard, an open menu, whatever), so we leave
            // it untouched while the grabber runs and only collapse once the grab has
            // landed and we move on to selecting/annotating (or straight to recConfig
            // for a record, which never grabs). Keyed on mode (not active) so the
            // grabbing → selecting transition is what triggers the collapse.
            Connections {
                target: capture
                function onModeChanged() {
                    if (!capture.active) {
                        win.capPositioned = false; win.capManual = false;
                        win.capAttached = true; win.capDragging = false;
                        win.capPosX = 0; win.capPosY = 0;
                        return;
                    }
                    if (capture.mode === "grabbing") return;   // keep the pill as-is for the grab
                    win.open = false; win.launcher = false; win.focused = false;
                    win.kbNav = false; win.deadlines = false;
                    win.ctxGroup = null; win.trayItem = null; win.capMenu = false;
                }
            }
            // ---- shared hover indicator ----
            // One rounded faded square (drawn once, below the rows) jumps to whatever
            // dashboard item — app tile, launcher, status icon, tray icon — the pointer
            // is over, instead of every item drawing its own highlight. Items report
            // themselves via hoverEnter on enter only; the square *stays* on the last
            // item once the pointer leaves it (it does not snap back), and only resets
            // to the launcher icon (the default target, when `hoverItem` is null) when
            // the dashboard collapses.
            property var hoverItem: null
            // ---- full-screen power confirmation ----
            // shutdown / reboot / logout route through here instead of firing at
            // once: a full-screen page takes over until the user answers. Nothing
            // runs unless `confirm()` (the "yes" button) is pressed.
            property string confirmAction: ""
            // "shutdown"/"reboot"/"logout"; "" hidden
            property var confirmCmd: null
            property string confirmMsg: ""
            // which design the current confirmation renders ("1a".."1d"); resolved in
            // requestConfirm from theme.confirmation, so "random" re-rolls per open.
            property string confirmVariant: "1a"
            readonly property bool confirmActive: confirmAction !== ""
    
            function hoverEnter(it) {
                win.hoverItem = it;
            }
    
            function requestConfirm(action, cmd) {
                const msgs = ["Really?", "Are you serious?", "No kidding?", "No shit!", "Dayum?"];
                win.confirmMsg = msgs[Math.floor(Math.random() * msgs.length)];
                const variants = ["1a", "1b", "1c", "1d"];
                win.confirmVariant = theme.confirmation === "random" ? variants[Math.floor(Math.random() * variants.length)] : theme.confirmation;
                win.confirmCmd = cmd;
                win.confirmAction = action;
            }
    
            function confirm() {
                if (win.confirmCmd) {
                    confirmProc.command = win.confirmCmd;
                    confirmProc.startDetached();
                }
                win.confirmAction = "";
                win.confirmCmd = null;
            }
    
            function cancelConfirm() {
                win.confirmAction = "";
                win.confirmCmd = null;
            }
    
            // toggle the launcher (used by the Meta+D global shortcut). Closing it
            // drops the keyboard grab and hands focus back to the previously-active
            // window (unless in kb-nav mode, where the pill stays on the dashboard
            // still grabbing).
            function toggleLauncher() {
                if (win.launcher) {
                    win.launcher = false;
                    if (!win.kbNav)
                        root.restoreFocus();
                } else {
                    win.open = false;
                    win.ctxGroup = null;
                    win.trayItem = null;
                    win.menu = 4;
                    win.launcher = true;
                }
            }
    
            // open (or toggle shut) the clipboard-history menu — bound to the IPC
            // clipboard shortcut. Mirrors toggleLauncher: re-firing while it's already
            // showing closes it (KWin returns the keyboard to the previous window).
            function openClipboard() {
                if (win.open && win.menu === 5) {
                    win.closeMenu();
                } else {
                    win.launcher = false;
                    win.ctxGroup = null;
                    win.trayItem = null;
                    win.menu = 5;
                    win.open = true;
                }
            }
    
            // open (or toggle shut) the notification history pane (menu 4) — bound to the
            // IPC notifications shortcut. Mirrors openClipboard: re-firing while it's up
            // closes it and restores focus. The pane grabs the keyboard (see grabsKeyboard)
            // so its arrow/Enter/i/x navigation works from the first keystroke.
            function openNotifications() {
                if (win.open && win.menu === 4) {
                    win.closeMenu();
                } else {
                    win.launcher = false;
                    win.ctxGroup = null;
                    win.trayItem = null;
                    win.menu = 4;
                    win.open = true;
                }
            }
    
            // open the voice-memo config panel (menu 7) — fired by voicePolishToggle
            // when idle. Re-firing while it's showing closes it (the shortcut also
            // stops a running take, handled in the IPC handler).
            function openVoiceMemo() {
                if (win.open && win.menu === 7) {
                    win.closeMenu();
                } else {
                    win.launcher = false;
                    win.ctxGroup = null;
                    win.trayItem = null;
                    win.menu = 7;
                    win.open = true;
                }
            }
    
            // open (or toggle shut) the expanded dashboard in keyboard-nav mode —
            // bound to the IPC expand shortcut. Re-firing while any keyboard-nav pill
            // is up closes everything (Escape does the same, stage by stage); firing
            // over a mouse-opened dashboard upgrades it to keyboard-nav in place.
            function openExpanded() {
                if (win.kbNav) {
                    win.dismissAndRestore(); // dash drops -> kbNav auto-clears
                } else {
                    win.open = false;
                    win.launcher = false;
                    win.ctxGroup = null;
                    win.trayItem = null;
                    win.kbNav = true;
                    win.focused = true;
                    settings.orbitMini = false;
                    win.orbitFocus = 1;
                }
            }
            // dismiss every open surface at once. Bare close, no focus change — used
            // by the close-on-blur handler, where the user already moved focus to
            // another window on purpose (restoring would yank it back).
            function dismiss() {
                orbitParent = -1;
                win.open = false;
                win.launcher = false;
                win.ctxGroup = null;
                win.trayItem = null;
                win.focused = false;
                win.deadlines = false;
            }
            // close the current menu on a DELIBERATE dismiss (a toggle re-fire, or a
            // menu's own back/Escape/pick). If the pane held the keyboard, hand focus
            // back to the app that had it before the grab. In keyboard-nav mode the
            // pill stays up on the dashboard (still grabbing), so keep the keyboard.
            function closeMenu() {
                const wasGrabbing = win.grabsKeyboard;
                win.orbitParent = -1;
                win.open = false;
                if (win.kbNav)
                    return ;
                if (wasGrabbing)
                    root.restoreFocus();
            }
            // full dismiss (outside click / Escape) that also restores focus when the
            // pill was grabbing — the pointer/keyboard counterpart of closeMenu.
            function dismissAndRestore() {
                const wasGrabbing = win.grabsKeyboard;
                win.dismiss();
                if (wasGrabbing)
                    root.restoreFocus();
            }

            function switchTo(destination, id) {
                win.dismiss();
                focusTimer.request(destination, id);
            }
    
            // open (or toggle shut) the calendar pane — fired by clicking the dashboard
            // date/time. Mirrors openClipboard: re-firing while it's showing closes it.
            function openCalendar() {
                if (win.open && win.menu === 6) {
                    win.closeMenu();
                } else {
                    win.launcher = false;
                    win.ctxGroup = null;
                    win.trayItem = null;
                    win.menu = 6;
                    win.open = true;
                }
            }

            // open (or toggle shut) the Tetris pane — fired by the tiny tetromino
            // button beside the expanded-pill clock. Mirrors openCalendar.
            function openTetris() {
                if (win.open && win.menu === 9) {
                    win.closeMenu();
                } else {
                    win.launcher = false;
                    win.ctxGroup = null;
                    win.trayItem = null;
                    win.menu = 9;
                    win.open = true;
                }
            }

            // open (or toggle shut) the Block Blast pane (menu 10) — fired by the tiny
            // plus/T button below the Tetris button. Mirrors openTetris.
            function openBlockBlast() {
                if (win.open && win.menu === 10) {
                    win.closeMenu();
                } else {
                    win.launcher = false;
                    win.ctxGroup = null;
                    win.trayItem = null;
                    win.menu = 10;
                    win.open = true;
                }
            }

            // open (or toggle shut) the games menu (menu 11) — the little arcade
            // list, fired by the game-controller button right of the desktop dots.
            // Picking a game there routes to openTetris / openBlockBlast (see the
            // menuLoader Connections). Mirrors openBlockBlast.
            function openGames() {
                if (win.open && win.menu === 11) {
                    win.closeMenu();
                } else {
                    win.launcher = false;
                    win.ctxGroup = null;
                    win.trayItem = null;
                    win.menu = 11;
                    win.open = true;
                }
            }

            // open (or toggle shut) the emoji picker (menu 16) — the smiley button
            // between the games and Done buttons. Search + category tabs + a grid of
            // every emoji; Enter/click copies to the clipboard. Mirrors openGames.
            function openEmoji() {
                if (win.open && win.menu === 16) {
                    win.closeMenu();
                } else {
                    win.launcher = false;
                    win.ctxGroup = null;
                    win.trayItem = null;
                    win.menu = 16;
                    win.open = true;
                }
            }

            // open (or toggle shut) the Settings pane (menu 13) — the gear right of
            // the games button on the expanded dashboard. Default page is Appearance
            // (theme editor); also hosts Online Accounts / Org Agenda / Finance.
            // Refresh the calendar accounts on open (the Online Accounts page needs
            // them), mirroring the old launcher-overlay behaviour.
            function openSettings() {
                if (win.open && win.menu === 13) {
                    win.closeMenu();
                } else {
                    win.launcher = false;
                    win.ctxGroup = null;
                    win.trayItem = null;
                    win.menu = 13;
                    win.open = true;
                    if (accounts)
                        accounts.load();
                }
            }

            // open (or toggle shut) the Done work-history page (menu 15) — the git
            // glyph between the games and settings buttons. Reloads on open so the
            // numbers reflect the latest commits/closures for the current period.
            function openDone() {
                if (win.open && win.menu === 15) {
                    win.closeMenu();
                } else {
                    win.launcher = false;
                    win.ctxGroup = null;
                    win.trayItem = null;
                    win.menu = 15;
                    win.open = true;
                    doneState.reload();
                }
            }

            // open the Updates page (menu 20). From the status icon it toggles like any
            // other pane (StatusIcons → menuRequested); this entry point is for the
            // "show me" callers (notification card, IPC, the resting notice), so it
            // only ever opens. `entry` picks the logbook row (a run id; "" = newest).
            function openUpdates(entry) {
                root.updatesEntry = entry || "";
                win.launcher = false;
                win.ctxGroup = null;
                win.trayItem = null;
                if (win.open && win.menu === 20)
                    win.open = false;        // reload the pane so `entry` takes effect
                win.menu = 20;
                win.open = true;
            }
            // reboot / log out to finish an update — through the same full-screen
            // confirmation as the launcher's power row (nothing fires without "yes").
            function requestUpdateRestart(level) {
                const m = level === "reboot" ? "logoutAndReboot" : "logout";
                win.requestConfirm(level === "reboot" ? "reboot" : "logout",
                    ["gdbus", "call", "--session", "--dest", "org.kde.Shutdown", "--object-path",
                     "/Shutdown", "--method", "org.kde.Shutdown." + m]);
            }

            // open (or toggle shut) the Brick Breaker pane (menu 12) — routed from the
            // games list (see the menuLoader Connections). Mirrors openBlockBlast.
            function openBrickBreaker() {
                if (win.open && win.menu === 12) {
                    win.closeMenu();
                } else {
                    win.launcher = false;
                    win.ctxGroup = null;
                    win.trayItem = null;
                    win.menu = 12;
                    win.open = true;
                }
            }

            // open (or toggle shut) the Snake pane (menu 14) — routed from the games
            // list (see the menuLoader Connections). Mirrors openBrickBreaker.
            function openSnake() {
                if (win.open && win.menu === 14) {
                    win.closeMenu();
                } else {
                    win.launcher = false;
                    win.ctxGroup = null;
                    win.trayItem = null;
                    win.menu = 14;
                    win.open = true;
                }
            }

            // open (or toggle shut) the Minesweeper pane (menu 17) — routed from the
            // games list (see the menuLoader Connections). Mouse-only (no keyboard
            // grab). Mirrors openSnake.
            function openMinesweeper() {
                if (win.open && win.menu === 17) {
                    win.closeMenu();
                } else {
                    win.launcher = false;
                    win.ctxGroup = null;
                    win.trayItem = null;
                    win.menu = 17;
                    win.open = true;
                }
            }

            // open (or toggle shut) the Chicken Invaders pane (menu 18) — routed
            // from the games list (see the menuLoader Connections). Mirrors openSnake.
            function openInvaders() {
                if (win.open && win.menu === 18) {
                    win.closeMenu();
                } else {
                    win.launcher = false;
                    win.ctxGroup = null;
                    win.trayItem = null;
                    win.menu = 18;
                    win.open = true;
                }
            }

            onOrbitSurfaceChanged: if (orbitSurface) {
                settings.orbitMini = false;
                if (webHere) root.web.close(true);
            }
            onDashChanged: {
                if (!win.dash) {
                    win.hoverItem = null;
                    win.kbNav = false;
                }
            }
            // a closed (or non-game) pane forgets the dragged park position, so
            // reopening a game starts centred again.
            onOpenChanged: if (!win.open) win.tetrisMoved = false;
            onMenuChanged: if (win.menu !== 9 && win.menu !== 10 && win.menu !== 12 && win.menu !== 14 && win.menu !== 17 && win.menu !== 18) win.tetrisMoved = false;
            screen: modelData
            WlrLayershell.layer: WlrLayer.Overlay
            // take the keyboard only when the pill genuinely needs it (see
            // `grabsKeyboard`): the launcher/clipboard is up, or an editable field has
            // focus. Everything else — collapsed/hovered pill, an appearing notification,
            // a menu you're only clicking toggles in — stays KeyboardFocus.None and never
            // touches the active window's focus.
            //
            // *OnDemand*, NOT Exclusive: OnDemand lets KWin manage focus normally and,
            // crucially, lets us OBSERVE losing it (Window.active below) so the pill
            // can close-on-blur when you switch to another window. KWin still does NOT
            // hand focus back to the previous window when we drop the grab, so the
            // deliberate closers re-activate it via restoreFocus() (a KWin-script
            // activate — see the `activate` verb in winbridge.py). Exclusive gave us
            // neither: no blur signal, and the same no-restore behaviour but harder to
            // recover from.
            WlrLayershell.keyboardFocus: win.grabsKeyboard ? WlrKeyboardFocus.OnDemand : WlrKeyboardFocus.None
            exclusionMode: ExclusionMode.Ignore
            color: "transparent"
            // capShow deliberately falls through to pillRegion (NOT fullRegion): the
            // pill captures input only over its controls, so clicks elsewhere reach
            // the fullscreen capture canvas below (region draw / annotation).
            mask: win.picking || capture.editing ? emptyRegion : ((win.open || win.launcher || win.ctxMode || win.confirmActive || win.focused || win.deadlines) ? fullRegion : (win.fsHide ? emptyRegion : pillRegion))
    
            Process {
                id: confirmProc
            }
    
            Connections {
                function onOrbitShortcut(key) {
                    if (root.activeScreen && Quickshell.screens.length > 1 && win.screen?.name !== root.activeScreen) return;
                    const page = { windows: "windows", clock: "clock", later: "inbox", tray: "tray", tools: "menu", mini: "idle" }[key];
                    if (page && win.webTakes(page)) return;
                    win.orbitPick(key);
                }
                function onLauncherShortcut(screen) {
                    // with one monitor, ignore the screen hint (names may not match);
                    // with several, only the pill on the active screen responds
                    if (win.notMine(screen))
                        return ;
    
                    if (!win.webTakes("launcher")) win.toggleLauncher();
                }
    
                // same active-screen rule as the launcher shortcut
                function onClipboardShortcut(screen) {
                    if (win.notMine(screen))
                        return ;
    
                    if (!win.webTakes("clipboard")) win.openClipboard();
                }
    
                // same active-screen rule; opens the emoji picker (menu 16)
                function onEmojiShortcut(screen) {
                    if (win.notMine(screen))
                        return ;

                    win.openEmoji();
                }

                // same active-screen rule; opens the notification history pane (menu 4)
                function onNotifShortcut(screen) {
                    if (win.notMine(screen))
                        return ;
    
                    if (!win.webTakes("inbox")) win.openNotifications();
                }
    
                // same active-screen rule; opens the Updates page (menu 20) on an entry
                function onUpdatesShortcut(screen, entry) {
                    if (win.notMine(screen))
                        return ;

                    win.openUpdates(entry);
                }
                function onHabitsShortcut(screen) {
                    if (win.notMine(screen) || !settings.habitsEnabled || win.open && win.menu === 19)
                        return ;

                    win.orbitOpen(19);
                }
                function onUpdateRestartShortcut(screen, level) {
                    if (win.notMine(screen))
                        return ;

                    win.requestUpdateRestart(level);
                }

                // same active-screen rule; opens the expanded dashboard in kb-nav mode
                function onExpandShortcut(screen) {
                    if (win.notMine(screen))
                        return ;
    
                    if (!win.webTakes("home")) win.openExpanded();
                }
    
                // voicePolishToggle (idle) opens the config panel on every pill (like
                // the clipboard shortcut); Start closes them all via onVoiceStateChanged.
                function onVoiceMemoRequested() {
                    win.openVoiceMemo();
                }
    
                // a starting voice take drops focus mode so the dashboard can't sit
                // over the recorder (voiceMorph is gated on !dash), and closes the
                // config panel on every monitor. Open non-voice panels / the launcher
                // are left alone — the recorder just waits them out.
                function onVoiceStateChanged() {
                    if (root.voiceState === "recording") {
                        win.focused = false;
                        if (win.open && win.menu === 7)
                            win.open = false;
                    }
                }
    
                target: root
            }
    
            anchors {
                top: true
                bottom: true
                left: true
                right: true
            }
    
            // reports the window's current active-focus item (reactive via
            // Window.activeFocusItemChanged) so `kbInputFocused` can tell whether one of
            // our editable fields (objectName "pillKbInput") holds focus.
            Item {
                id: kbProbe

                readonly property var focusItem: Window.activeFocusItem
                // close-on-blur: whether OUR surface currently holds the keyboard.
                // With OnDemand focus KWin flips this off the moment you activate
                // another window (Alt+Tab, click into an app). When that happens
                // while a grabbing pane is up, dismiss the pill so it can't sit there
                // still owning the keyboard. Skip while a child dialog (the folder
                // picker) legitimately holds focus — that pane must survive to receive
                // its result and reappears when the dialog returns.
                readonly property bool winActive: Window.active
                onWinActiveChanged: {
                    if (!winActive && win.grabsKeyboard && !win.picking)
                        win.dismiss();
                }
            }

            // keyboard-nav mode: the expanded dashboard's key sink. Focused only while
            // the dashboard itself shows — an open menu runs MenuKbNav (or, for the
            // notification/clipboard panes and the launcher, its own key handling).
            // Focus is win.hoverItem, so the roving hover square doubles as the focus
            // square and mousing over any item re-focuses it. Zones per the layout:
            // clock/date (default) | taskbar tiles (Row 1) | launcher icon (Row 2
            // left) | tray + status icons as one strip (Row 2 right).
            Item {
                id: dashKb
    
                focus: win.kbNav && !win.open && !win.launcher && !win.ctxMode && !win.confirmActive
                Keys.onPressed: (event) => {
                    const shortcuts = {
                        [Qt.Key_F]: "launcher", [Qt.Key_C]: "clipboard", [Qt.Key_N]: "inbox",
                        [Qt.Key_W]: "network", [Qt.Key_V]: "audio", [Qt.Key_B]: "bluetooth",
                        [Qt.Key_A]: "clock", [Qt.Key_L]: "later", [Qt.Key_S]: "tray",
                        [Qt.Key_T]: "tools", [Qt.Key_M]: "mini"
                    };
                    if (event.key === Qt.Key_Left || event.key === Qt.Key_Up)
                        win.orbitFocus = (win.orbitFocus + win.orbitKeys.length - 1) % win.orbitKeys.length;
                    else if ([Qt.Key_Right, Qt.Key_Down, Qt.Key_Tab].includes(event.key))
                        win.orbitFocus = (win.orbitFocus + 1) % win.orbitKeys.length;
                    else if (event.key === Qt.Key_Return || event.key === Qt.Key_Enter)
                        win.orbitPick(win.orbitKeys[win.orbitFocus]);
                    else if (event.key === Qt.Key_Escape) win.dismissAndRestore();
                    else if (shortcuts[event.key]) win.orbitPick(shortcuts[event.key]);
                    else return;
                    event.accepted = true;
                }
            }
    
            Region {
                id: pillRegion
    
                item: win.primarySurface ? pill : null
                Region { item: orbitDock.restRegion }
                Region { item: orbitDock.barRegion }
                Region { item: orbitDock.clockRegion }
                Region { item: orbitDock.sharingRegion }
                // union in the floating voice-cancel X (child regions combine by
                // default); when its Loader is inactive it is 0x0 and adds nothing.
                Region {
                    item: voiceCancelLoader
                }
                Region { item: arrivalDeck.visible ? arrivalDeck : null }
            }

            Region {
                id: fullRegion
    
                item: backdrop
            }
            // no items -> whole window is click-through
    
            Region {
                id: emptyRegion
            }
    
            MouseArea {
                id: backdrop
    
                anchors.fill: parent
                enabled: win.open || win.launcher || win.ctxMode || win.focused || win.deadlines
                // click outside the pill -> dismiss everything and, if it was
                // grabbing, hand the keyboard back to the previously-active window.
                // (deadlines is cleared here too as a safety net — its own popup
                // backdrop normally handles the outside click first.)
                onClicked: win.dismissAndRestore()
            }
    
            OrbitDock {
                id: orbitDock
                anchors.fill: parent
                z: 740
                theme: theme
                settings: settings
                screenKey: win.screen?.name || ""
                clock: root.clockShort
                clockCaption: !finance.privacy && calEvents.hasMeetingSoon ? "In " + calEvents.nextMeetingMins + "m"
                    : !finance.privacy && orgAgenda.hasDue ? (orgAgenda.lateCount + orgAgenda.todayCount) + " due" : "Clock"
                meetingMinutes: finance.privacy ? -1 : calEvents.nextMeetingMins
                sources: notifs.inboxIcons
                unread: notifs.newCount
                saved: notifs.savedCount
                privateMode: finance.privacy
                quiet: notifs.dnd
                sharing: root.screenRecording
                camera: root.cameraInUse
                microphone: root.micUnmuted
                shown: win.orbitDockShown
                pinned: win.focused || win.orbitSurface || win.deadlines
                onRevealRequested: win.focused = true
                selected: win.orbitSelected
                keyboardTarget: win.kbNav && !win.orbitSurface ? win.orbitKeys[win.orbitFocus] : ""
                onPicked: key => win.orbitPick(key)
                onCollapseRequested: win.orbitCollapse()
                onVolumeRequested: direction => root.volumeStep(direction)
                onMuteRequested: {
                    const audio = Pipewire.defaultAudioSource?.audio;
                    if (audio) audio.muted = !audio.muted;
                }
            }

            Item {
                id: pill
    
                // x is DERIVED from the target centre (win.pillCenterX) minus half the
                // current width, with NO Behavior of its own — so as the pill's width
                // animates on expand/collapse it grows symmetrically about the centre,
                // and the centre itself animates (see win.pillCenterX) so the grow and
                // the move happen together instead of grow-from-the-left-then-slide.
                // (Binding x directly to an animating width made its Behavior chase a
                // moving target and lag a full duration behind.)
                x: win.pillCenterX - width / 2
                // Panels track the lower edge of the animated Orbit controls.
                y: win.capShow ? (win.capPositioned ? win.capPosY : 0)
                   : (win.tetrisMoved && win.gamePane) ? win.tetrisPosY
                   : win.orbitTop

                // drag the capture pill by its body (buttons still click — the handler
                // only steals the grab once you drag past threshold). Drop near the top
                // → dock with wings at that x; drop lower → float rounded. Sets capManual
                // so auto-avoid yields to the hand-placed spot until the capture ends.
                DragHandler {
                    id: capDrag
                    enabled: win.capShow
                    target: null
                    property real _ox: 0
                    property real _oy: 0
                    onActiveChanged: {
                        if (capDrag.active) {
                            capDrag._ox = capDrag.centroid.position.x;
                            capDrag._oy = capDrag.centroid.position.y;
                            win.capPosX = pill.x; win.capPosY = pill.y;   // seed → no jump
                            win.capManual = true; win.capPositioned = true; win.capDragging = true;
                        } else {
                            win.capDragging = false;
                            win.capAttached = win.capPosY <= win.capSnapY;
                            if (win.capAttached) win.capPosY = 0;
                        }
                    }
                    onCentroidChanged: {
                        if (!capDrag.active) return;
                        const sp = capDrag.centroid.scenePosition;
                        win.capPosX = Math.max(0, Math.min(sp.x - capDrag._ox, win.width - pill.width));
                        win.capPosY = Math.max(0, Math.min(sp.y - capDrag._oy, win.height - pill.height));
                    }
                }

                // drag the resting pill anywhere by its body (clicks still open the
                // dashboard / deadlines — the handler only steals the grab past the drag
                // threshold). Enabled only while idle: expanding, the launcher/menus, a
                // capture, or a voice take own the pill and place it themselves. Free
                // move, clamped on-screen; no snap and no persistence (idleMoved just
                // parks it for this session — expand recentres, collapse restores).
                DragHandler {
                    id: idleDrag
                    enabled: !win.capShow && !win.dash && !win.voiceMorph
                    target: null
                    property real _ox: 0
                    property real _oy: 0
                    onActiveChanged: {
                        if (idleDrag.active) {
                            idleDrag._ox = idleDrag.centroid.position.x;
                            idleDrag._oy = idleDrag.centroid.position.y;
                            win.idlePosX = pill.x; win.idlePosY = pill.y;   // seed → no jump
                            win.idleCenterX = pill.x + pill.width / 2;
                            win.idleMoved = true; win.idleDragging = true;
                        } else {
                            win.idleDragging = false;
                            // dropped near the top edge → dock flush with wings; lower → float
                            win.idleAttached = win.idlePosY <= win.idleSnapY;
                            if (win.idleAttached) win.idlePosY = 0;
                        }
                    }
                    onCentroidChanged: {
                        if (!idleDrag.active) return;
                        const sp = idleDrag.centroid.scenePosition;
                        win.idlePosX = Math.max(0, Math.min(sp.x - idleDrag._ox, win.width - pill.width));
                        win.idlePosY = Math.max(0, Math.min(sp.y - idleDrag._oy, win.height - pill.height));
                        win.idleCenterX = win.idlePosX + pill.width / 2;
                    }
                }

                // NOTE: the game panes (Tetris / Block Blast) are NOT dragged by their
                // body — a stray drag while playing Block Blast would fight the block
                // drag-and-drop. Instead each game's header carries a little grip that
                // emits parkDrag* signals; the menuLoader Connections block (below)
                // translates those into the tetris* park position, driving pill.x/y
                // exactly as the old body handler did.
                // the voice recorder leads the chains: a larger resting pill (220x36,
                // iPhone-memo style) — voiceMorph already yields to open/launcher/ctx.
                width: win.orbitLayoutPanel || (win.open && [0, 1, 2, 3, 4, 5, 16].includes(win.menu)) ? Math.min(win.width - theme.orbitPad * 2, win.orbitSize(win.menu)) : win.capShow ? (captureLoader.item ? captureLoader.item.implicitWidth + theme.pad * 2 : 520) : win.voiceMorph ? 220 : win.launcher ? win.launcherWidth : win.ctxMode ? 520 : (win.notifMorph ? (morphStack.item ? morphStack.item.implicitWidth : 420) : (win.open ? (win.menu === 13 ? (menuLoader.item?.page === 7 ? win.settingsWidth : theme.orbitDefaultWidth) : win.menu === 15 ? win.doneWidth : win.menu === 16 ? win.emojiWidth : win.menu === 8 ? win.calWidth : win.menu === 12 ? win.brickWidth : win.menu === 14 ? win.snakeWidth : win.menu === 17 ? win.mineWidth : win.menu === 18 ? win.invadersWidth : win.menu === 19 ? win.habitsWidth : win.menu === 20 ? win.updatesWidth : (win.menu === 9 || win.menu === 10) ? win.tetrisWidth : 520) : (win.dash ? win.hoverWidth : Math.max(56, collapsedPill.implicitWidth + 23))))
                // in ctx mode the pill sizes to whichever menu loader is active (app
                // context menu or tray menu).
                height: win.orbitLayoutPanel || (win.open && win.menu === 4) ? Math.min(win.orbitSheetHeight, Math.max(theme.orbitControl * 2, (menuLoader.item?.implicitHeight || win.openHeight) + theme.orbitPad * 2)) : win.capShow ? (captureLoader.item ? captureLoader.item.implicitHeight + theme.pad * 2 : 120) : win.voiceMorph ? 36 : (win.open || win.launcher) ? Math.min(win.orbitSheetHeight, win.openPaneHeight) : win.ctxMode ? Math.min(win.orbitSheetHeight, win.openHeight, ((ctxLoader.item || trayLoader.item) ? (ctxLoader.item || trayLoader.item).implicitHeight + theme.pad * 2 : 300)) : (win.notifMorph ? morphStack.implicitHeight : (win.dash ? win.hoverHeight : Math.max(win.restUnderline ? 48 : 28, collapsedPill.implicitHeight + 7)))
                // resting (collapsed, un-hovered) pill is dimmed; full opacity once
                // hovered / open / a notification is morphing it (or a camera/recording
                // is live, or a voice take is recording, or the agenda popup is up);
                // fully hidden while a fullscreen window is focused (fsHide)
                clip: !win.capShow && win.orbitSurface
                opacity: !win.picking && (win.capShow || win.orbitSurface || win.voiceMorph) ? 1 : 0
                visible: opacity > 0
                Behavior on opacity { NumberAnimation { duration: theme.orbitAnimation } }
                Behavior on width { NumberAnimation { duration: theme.orbitAnimation; easing.type: Easing.OutCubic } }
                scale: opacity > 0 ? 1 : 0.96
                transformOrigin: Item.Top
                Behavior on scale { NumberAnimation { duration: theme.orbitAnimation; easing.type: Easing.OutCubic } }

                HoverHandler {
                    id: hover
                }
    
                // scroll anywhere over the pill — the resting clock pill OR the
                // hovered dashboard — to nudge the active speaker's volume up/down.
                // Gated OUT of the open control panel / menus, the launcher, a ctx
                // menu, the notification morph, and the voice-recorder
                // takes (those either scroll their own content or shouldn't hijack the
                // wheel). Forced topmost (z) so it sees the wheel before the Row 2
                // status icons / the resting clock; acceptedButtons NoButton so clicks
                // + hover fall straight through to the body (reveal dashboard / open
                // launcher) and the icons underneath — this only claims the wheel.
                MouseArea {
                    anchors.fill: parent
                    z: 100
                    enabled: !win.open && !win.launcher && !win.ctxMode && !win.notifMorph && !win.voiceMorph && !win.capShow
                    acceptedButtons: Qt.NoButton
                    onWheel: (wheel) => {
                        const sink = Pipewire.defaultAudioSink;
                        if (!sink || !sink.audio)
                            return ;
    
                        // angleDelta is in eighths of a degree; a full mouse notch is
                        // 120, but hi-res / free-spinning wheels report many smaller
                        // ticks — so scale the step by the actual amount (120 = 5%)
                        // instead of stepping a fixed 5% per event. Some devices
                        // report on x, so fall back to it.
                        const dy = wheel.angleDelta.y !== 0 ? wheel.angleDelta.y : wheel.angleDelta.x;
                        if (dy === 0)
                            return ;
    
                        const v = Math.max(0, Math.min(1, sink.audio.volume + (dy / 120) * 0.05));
                        sink.audio.volume = v;
                    }
                }
    
                // background: attached to the top edge in every non-notification stage
                // (resting clock pill AND the expanded dashboard / panel), borderless,
                // with convex free (bottom) corners and concave "wing" top corners that
                // melt into the edge. The wings flare OUTWARD via negative horizontal
                // margins — the surface is 2*wing wider than the pill — so the content
                // keeps its full width and never spills over the wings. Transparent
                // (hidden) only while the notification morph owns the pill.
                PillSurface {
                    id: surface
    
                    // small flare on the narrow resting pill, a big one on the wide
                    // dashboard so the "rounded out" reads at 640px. A floating pill —
                    // capture OR idle, dragged or dropped away from the top edge — drops
                    // its wings entirely and becomes a plain fully-rounded rectangle.
                    readonly property int wingW: !win.capShow || win.pillFloating ? 0 : (win.dash ? 34 : 12)
    
                    anchors.fill: parent
                    anchors.leftMargin: -wingW
                    anchors.rightMargin: -wingW
                    theme: theme
                    radius: !win.capShow ? theme.orbitPanel : (win.dash || win.pillFloating) ? theme.radiusPanel : Math.min(theme.radiusPanel, height / 2)
                    wing: wingW
                    // detached capture / idle pill → uniformly rounded (top corners = bottom)
                    rounded: !win.capShow || win.pillFloating
                    fillColor: (win.capShow || win.dash || win.privacyRest || win.voiceMorph || win.deadlines) ? theme.bg : theme.bgTranslucent
                    visible: !win.notifMorph && !(win.open && win.menu === 21)
                    opacity: visible ? 1 : 0
    
                    Behavior on opacity {
                        NumberAnimation {
                            duration: theme.animFast
                        }
    
                    }
    
                    Behavior on anchors.leftMargin {
                        NumberAnimation {
                            duration: theme.anim
                            easing.type: Easing.OutCubic
                        }
    
                    }
    
                    Behavior on anchors.rightMargin {
                        NumberAnimation {
                            duration: theme.anim
                            easing.type: Easing.OutCubic
                        }
    
                    }
    
                }
    
                // ---- system-update lip: a hairline tracing the resting pill's bottom
                // edge, wall to wall. The ONLY update signal at rest (no icon, no text):
                // colour = verdict, and during an update it fills as the progress bar.
                // Same geometry as the surface (so it hugs both bottom corners); shown
                // on the resting clock pill only — the dashboard has its status icon.
                UpdateLip {
                    anchors.fill: surface
                    theme: theme
                    radius: surface.radius
                    wing: surface.wingW
                    mood: updates.mood
                    progress: updates.mood === "failed" && updates.lastRun && updates.lastRun.pkgTotal > 0
                              ? updates.lastRun.pkgIndex / updates.lastRun.pkgTotal : updates.progress
                    opacity: (!win.dash && !win.notifMorph && !win.voiceMorph && !win.capShow
                              && !win.pillFloating && !win.fsHide) ? 1 : 0
                }

                // clicking the hovered pill body (empty area) opens the launcher;
                // the Row-2 status icons / app icons handle their own clicks above
                MouseArea {
                    anchors.fill: parent
                    enabled: win.dash && !win.open && !win.launcher && !win.notifMorph && !win.ctxMode
                    onClicked: {
                        win.launcher = true;
                    }
                }
    
                MouseArea {
                    anchors.fill: parent
                    enabled: win.open || win.launcher
                    onClicked: {
                    }
                }
    
                // ---- on-air equalizer: a wavy (mic open) / flat (muted) line across the
                // vertical middle of the collapsed pill while a camera / screencast is
                // live. Drawn BEFORE the clock (below it in the stack) and filling the pill
                // edge-to-edge (its amplitude tapers to the centre-line at both ends, which
                // sits at the pill's widest point, so it reaches the edges without spilling
                // past the rounded corners / wings). The time stays legible through it.
                OnAirWave {
                    anchors.fill: parent
                    theme: theme
                    active: !win.dash && !win.notifMorph && !win.voiceMorph && !win.capShow && root.privacyActive
                    micOn: root.micUnmuted
                    level: micPeak.peak
                }
    
                // ---- collapsed: clock (hh:mm) + privacy icons (camera / screen) ----
                CollapsedPill {
                    id: collapsedPill
                    anchors.centerIn: parent
                    // lifted above the resting focus MouseArea below so the deadline
                    // under-line's own MouseArea intercepts its clicks (the clock /
                    // glyphs don't accept mouse, so those still fall through to focus).
                    z: 1
                    visible: !win.dash && !win.notifMorph && !win.voiceMorph && !win.capShow
                    theme: theme
                    clock: root.clockShort
                    solid: win.privacyRest
                    cameraOn: root.cameraInUse
                    recordingOn: root.screenRecording
                    hasUnread: notifs.unreadCount > 0
                    // do-not-disturb (auto-on during a screencast) hides the app-icon
                    // strip and shows the generic unread dot instead
                    dnd: notifs.dnd
                    // one entry per app with un-cleared notifications (deduped,
                    // newest-app-first) → an app-icon glance strip before the privacy icons
                    notifGroups: notifs.grouped
                    iconsMax: root.notifAppIconsMax
                    // org-deadline under-line (overdue / due-today counts); zeroed
                    // under the finance privacy toggle so the under-line disappears
                    lateCount: win.orgHidden ? 0 : orgAgenda.lateCount
                    todayCount: win.orgHidden ? 0 : orgAgenda.todayCount
                    // imminent-meeting notice in the same under-line (also privacy-gated)
                    meetingMins: win.orgHidden ? -1 : calEvents.nextMeetingMins
                    onDeadlinesActivated: win.deadlines = true
                    // an update paused on a pacman question: the gold "update needs
                    // you" notice (click → the Updates page on that run)
                    updateAsk: updates.asking
                    onUpdateActivated: win.openUpdates(updates.run ? updates.run.id : "")
                }
    
                // focus mode: click the collapsed pill to reveal + hold the dashboard.
                // Disabled once expanded / morphing so the dashboard's own icons, the
                // notification cards keep their clicks — and while the
                // voice recorder owns the pill (its clicks stop the take, not expand).
                MouseArea {
                    anchors.fill: parent
                    enabled: !win.dash && !win.notifMorph && !win.voiceMorph && !win.capShow
                    cursorShape: Qt.PointingHandCursor
                    acceptedButtons: Qt.LeftButton | Qt.RightButton | Qt.MiddleButton
                    // left-click reveals the dashboard; right-click anywhere on the
                    // resting pill opens the org-deadlines list (available even when
                    // nothing is due — it then shows the "nothing due" empty state);
                    // middle-click sends a dragged pill back to its top-centre home.
                    onClicked: (mouse) => {
                        if (mouse.button === Qt.RightButton) {
                            // org deadlines hide under the finance privacy toggle
                            if (!win.orgHidden)
                                win.deadlines = true;
                        } else if (mouse.button === Qt.MiddleButton) {
                            win.idleReset();
                        } else {
                            // reveal the dashboard AND grab the keyboard, so arrows
                            // navigate, first-level letters jump to a menu, Escape
                            // closes, and any pane opened from here (e.g. Tetris) keeps
                            // the keyboard. Mirrors the `expand` IPC (openExpanded).
                            win.focused = true;
                            win.kbNav = true;
                            win.hoverItem = dateTimeBlock;
                        }
                    }
                }
    
                // ---- notification morph: the collapsed pill becomes a stack ----
                // The active-notification deck (NotificationStack) is the pill
                // body; pill.height tracks its implicit height, which grows when
                // hovered and the deck drops into a full list. The pill's own
                // background is hidden here so the cards are the only surface.
                Item {
                    anchors.fill: parent
                    clip: true
    
                    Loader {
                        id: morphStack
    
                        anchors.horizontalCenter: parent.horizontalCenter
                        y: 0
                        active: win.notifMorph
                        sourceComponent: cStack
                        opacity: win.notifMorph ? 1 : 0
                        visible: opacity > 0
    
                        Behavior on opacity {
                            NumberAnimation {
                                duration: theme.animFast
                            }
    
                        }
    
                    }
    
                }
    
                // ---- voice recorder: the resting pill becomes an iPhone-style memo
                // recorder while a take records / transcribes (see § init.qml — voice
                // recording). Clicks stop the take; the floating X beside the pill
                // (a sibling of `pill`, below) cancels it.
                Loader {
                    id: voiceLoader
    
                    // fill the whole pill — VoiceRecorderPill self-insets its content
                    // by the stadium's corner radius so the busy stripe / waveform
                    // fill the straight section edge-to-edge.
                    anchors.fill: parent
                    active: win.voiceMorph
                    opacity: win.voiceMorph ? 1 : 0
                    visible: opacity > 0
    
                    sourceComponent: VoiceRecorderPill {
                        theme: theme
                        mode: root.voiceState === "transcribing" ? "transcribing" : "recording"
                        level: micPeak.peak
                        seconds: root.voiceSeconds
                        // the in-pill stop affordance == the raw route (voiceToggle)
                        onStopRequested: root.voiceStop()
                    }
    
                    Behavior on opacity {
                        NumberAnimation {
                            duration: theme.animFast
                        }

                    }

                }

                // The chooser and recording controls share this loader.
                Loader {
                    id: captureLoader
                    z: 50
                    anchors.centerIn: parent
                    active: win.capShow
                    opacity: win.capShow ? 1 : 0
                    visible: opacity > 0
                    sourceComponent: win.capMenu ? cCaptureMenu
                                   : cRecordControls
                    Behavior on opacity { NumberAnimation { duration: theme.animFast } }
                }
                Component {
                    id: cCaptureMenu
                    CaptureMenu {
                        theme: theme
                        recording: capture.mode === "recording"
                        onScreenshot: { win.capMenu = false; capture.beginScreenshot(); }
                        onScreenshotRegion: { win.capMenu = false; capture.beginScreenshotRegion(); }
                        onRecord: { win.capMenu = false; capture.beginRecord(); }
                        onStop: { win.capMenu = false; capRec.stop(); }
                        onDismiss: win.capMenu = false
                    }
                }
                Component {
                    id: cRecordControls
                    RecordControls { state: capture; theme: theme; rc: capRec }
                }

                // ---- shared hover indicator (one square that jumps between items) ----
                // Declared before the rows so it sits *behind* their icons. Its target
                // is the hovered item (win.hoverItem) or, when none, the launcher icon;
                // geometry is mapped from that item into `pill`'s coordinate space and
                // animated, so the square slides from item to item. Re-maps on stage /
                // pill-size changes too, so it stays glued through morphs.
                Rectangle {
                    id: hoverInd
    
                    // the roving square appears over app tiles / tray / status icons,
                    // the date/time block and the launcher icon. Most report a plain
                    // faded-gray square; the launcher asks for the accent-soft launcher
                    // colour via `hoverColor`, so the same square recolours as it lands.
                    readonly property var target: win.hoverItem
                    readonly property point pos: {
                        const _dep = [win.dash, win.open, win.launcher, pill.width, pill.height];
                        return hoverInd.target ? pill.mapFromItem(hoverInd.target, 0, 0) : Qt.point(0, 0);
                    }
                    // items may ask for extra padding around themselves (the app tiles
                    // do, since their icons are larger) so the square grows a little
                    // when it sits behind them; everything else gets a snug fit.
                    readonly property int pad: (target && target.hoverPad) ? target.hoverPad : 0
                    // some targets (the clock) want a snugger vertical fit than
                    // their horizontal padding gives — they expose `hoverPadY`;
                    // everything else just reuses `pad` in both directions.
                    readonly property int padY: (target && target.hoverPadY !== undefined) ? target.hoverPadY : pad
                    // some targets (the clock) sit a hair high inside their box, so
                    // they can nudge the square down a few px via `hoverOffsetY`.
                    readonly property int offY: (target && target.hoverOffsetY !== undefined) ? target.hoverOffsetY : 0
    
                    radius: theme.radiusSmall
                    // per-target tint: the launcher exposes `hoverColor` (accent-soft);
                    // everything else falls back to the shared faded-gray hover.
                    color: (target && target.hoverColor) ? target.hoverColor : theme.bgHover
                    opacity: (win.dash && !win.open && !win.launcher && !win.notifMorph && !win.ctxMode && target) ? 1 : 0
                    visible: opacity > 0
                    x: pos.x - pad
                    y: pos.y - padY + offY
                    width: target ? target.width + pad * 2 : 0
                    height: target ? target.height + padY * 2 : 0
    
                    Behavior on color {
                        ColorAnimation {
                            duration: theme.animFast
                        }
    
                    }
    
                    Behavior on x {
                        NumberAnimation {
                            duration: theme.animFast
                            easing.type: Easing.OutCubic
                        }
    
                    }
    
                    Behavior on y {
                        NumberAnimation {
                            duration: theme.animFast
                            easing.type: Easing.OutCubic
                        }
    
                    }
    
                    Behavior on width {
                        NumberAnimation {
                            duration: theme.animFast
                            easing.type: Easing.OutCubic
                        }
    
                    }
    
                    Behavior on height {
                        NumberAnimation {
                            duration: theme.animFast
                            easing.type: Easing.OutCubic
                        }
    
                    }
    
                    Behavior on opacity {
                        NumberAnimation {
                            duration: theme.animFast
                        }
    
                    }
    
                }
    
                // ========= Row 1: datetime + virtual desktops (left) | apps (right) =========
                Item {
                    x: theme.pad + 8
                    y: 20
                    width: pill.width - (theme.pad + 8) * 2
                    height: 36
                    opacity: (win.dash && !win.open && !win.launcher && !win.notifMorph && !win.ctxMode) ? 1 : 0
                    visible: opacity > 0
    
                    // date/time with the virtual-desktop dots stacked beneath it
                    // (top-anchored so the dots spill into the gap above Row 2).
                    Column {
                        anchors.left: parent.left
                        anchors.top: parent.top
                        // DM Serif Display carries ~10px of empty ascent above the
                        // digits, so the clock's line-box top sits well below the
                        // taskbar icon tops (which are top-anchored). Pull the whole
                        // block up by that gap so the clock's cap-top lines up with
                        // the taskbar top (tune this one number if it over/undershoots).
                        anchors.topMargin: -10
                        spacing: 9
    
                        // the clock block. Held at ≥56px tall (its old height, back when
                        // the two game buttons sat stacked to its right) so the desktop
                        // dots / hairline baseline below it stays exactly where it was
                        // after the game buttons moved down next to the dots — the row
                        // heights below (dots at y≈86, Row 2 at y:100) are hard-coded to
                        // that baseline.
                        Item {
                            id: dtRow
                            implicitWidth: dateTimeBlock.implicitWidth
                            implicitHeight: Math.max(dateTimeBlock.implicitHeight, 56)
                            width: implicitWidth
                            height: implicitHeight

                        // time over date — clicking it opens the calendar pane, and the
                        // shared hover square jumps here (a plain faded-gray square, so
                        // no `hoverColor`). Wrapped in an Item so the MouseArea overlays
                        // the text instead of taking a slot in the Column.
                        Item {
                            id: dateTimeBlock

                            anchors.left: parent.left
                            anchors.top: parent.top

                            // grow the roving square a touch past the tight text box
                            // horizontally, but keep it snugger vertically — the
                            // clock's line boxes already carry leading, so the full
                            // `hoverPad` on top/bottom makes the square look too tall.
                            readonly property int hoverPad: 6
                            readonly property int hoverPadY: 0
                            readonly property int hoverOffsetY: 2
    
                            // keyboard nav: Enter = click (open the calendar pane)
                            function keyClick() { win.openCalendar(); }
    
                            implicitWidth: dtCol.implicitWidth
                            implicitHeight: dtCol.implicitHeight
                            width: implicitWidth
                            height: implicitHeight
    
                            Column {
                                id: dtCol
    
                                spacing: 1
    
                                // big time, prominent — set in the serif display face
                                Text {
                                    id: clockTime
                                    text: root.clockShort
                                    color: theme.text
                                    font.family: theme.serif
                                    font.pixelSize: 34
                                    lineHeight: 0.9
                                }
    
                                // date, dim underneath — uppercase mono label
                                Text {
                                    text: root.clockDate
                                    color: theme.textDim
                                    font.family: theme.mono
                                    font.pixelSize: theme.fsSmall
                                    font.letterSpacing: theme.labelSpacing
                                    font.capitalization: Font.AllUppercase
                                    lineHeight: 0.95
                                }
    
                            }
    
                            MouseArea {
                                anchors.fill: parent
                                hoverEnabled: true
                                cursorShape: Qt.PointingHandCursor
                                onContainsMouseChanged: {
                                    if (containsMouse)
                                        win.hoverEnter(dateTimeBlock);
    
                                }
                                onClicked: win.openCalendar()
                            }

                        }

                        }

                        // the virtual-desktop dots + the games button, on one baseline.
                        // The dots hide when there's only a single virtual desktop (nothing
                        // to switch between); the games button then slides left into their
                        // place and the hairline rule below follows (its x keys off
                        // deskRow.width). The row keeps the dots' 9px height so the button —
                        // taller — just overhangs it, centred, leaving the dots exactly on
                        // their original baseline.
                        Item {
                            id: deskRow
                            implicitWidth: settingsMenuBtn.x + settingsMenuBtn.width
                            implicitHeight: deskDots.implicitHeight
                            width: implicitWidth
                            height: implicitHeight

                            // hollow dots (click to switch) + one filled dot that slides
                            // to the active desktop — the same move as the desktop burst.
                            // Hidden (and taking no width — Row/anchors skip it) when only
                            // one desktop exists.
                            DesktopDots {
                                id: deskDots

                                anchors.left: parent.left
                                anchors.verticalCenter: parent.verticalCenter
                                visible: root.desktops.length > 1
                                theme: theme
                                desktops: root.desktops
                                activeIdx: root.deskActiveIdx
                                interactive: true
                                onSwitchRequested: (id) => {
                                    return root.switchDesktop(id);
                                }
                            }

                            // games button — a game-controller glyph that opens the games
                            // menu (menu 11: Tetris, Block Blast, …). Sits right of the
                            // dots, or at the row's left edge when the dots are hidden.
                            Rectangle {
                                id: gameMenuBtn

                                anchors.left: deskDots.visible ? deskDots.right : parent.left
                                anchors.leftMargin: deskDots.visible ? 12 : 0
                                anchors.verticalCenter: parent.verticalCenter
                                width: 22
                                height: 22
                                radius: theme.radiusSmall
                                color: (gameMa.containsMouse || (win.open && win.menu === 11)) ? theme.accentSoft : "transparent"

                                MSym {
                                    anchors.centerIn: parent
                                    icon: "sports_esports"
                                    size: 16
                                    fill: (win.open && win.menu === 11) ? 1 : 0
                                    color: (gameMa.containsMouse || (win.open && win.menu === 11)) ? theme.text : theme.accent
                                }

                                MouseArea {
                                    id: gameMa
                                    anchors.fill: parent
                                    hoverEnabled: true
                                    cursorShape: Qt.PointingHandCursor
                                    onClicked: win.openGames()
                                }

                                Behavior on color {
                                    ColorAnimation {
                                        duration: theme.animFast
                                    }

                                }

                            }

                            // emoji button — a smiley glyph that opens the emoji
                            // picker (menu 16: search + category tabs + a grid of every
                            // emoji). Sits between the games and Done buttons.
                            Rectangle {
                                id: emojiMenuBtn

                                anchors.left: gameMenuBtn.right
                                anchors.leftMargin: 8
                                anchors.verticalCenter: parent.verticalCenter
                                width: 22
                                height: 22
                                radius: theme.radiusSmall
                                color: (emojiMa.containsMouse || (win.open && win.menu === 16)) ? theme.accentSoft : "transparent"

                                MSym {
                                    anchors.centerIn: parent
                                    icon: "mood"
                                    size: 16
                                    fill: (win.open && win.menu === 16) ? 1 : 0
                                    color: (emojiMa.containsMouse || (win.open && win.menu === 16)) ? theme.text : theme.accent
                                }

                                MouseArea {
                                    id: emojiMa
                                    anchors.fill: parent
                                    hoverEnabled: true
                                    cursorShape: Qt.PointingHandCursor
                                    onClicked: win.openEmoji()
                                }

                                Behavior on color {
                                    ColorAnimation {
                                        duration: theme.animFast
                                    }

                                }

                            }

                            // done button — a git/commit glyph that opens the Done
                            // work-history page (menu 15: CODE + AGENDA chapters). Sits
                            // between the emoji button and the settings gear.
                            Rectangle {
                                id: doneMenuBtn

                                anchors.left: emojiMenuBtn.right
                                anchors.leftMargin: 8
                                anchors.verticalCenter: parent.verticalCenter
                                width: 22
                                height: 22
                                radius: theme.radiusSmall
                                color: (doneMa.containsMouse || (win.open && win.menu === 15)) ? theme.accentSoft : "transparent"

                                MSym {
                                    anchors.centerIn: parent
                                    icon: "commit"
                                    size: 16
                                    fill: (win.open && win.menu === 15) ? 1 : 0
                                    color: (doneMa.containsMouse || (win.open && win.menu === 15)) ? theme.text : theme.accent
                                }

                                MouseArea {
                                    id: doneMa
                                    anchors.fill: parent
                                    hoverEnabled: true
                                    cursorShape: Qt.PointingHandCursor
                                    onClicked: win.openDone()
                                }

                                Behavior on color {
                                    ColorAnimation {
                                        duration: theme.animFast
                                    }

                                }

                            }

                            // settings button — a gear glyph that opens the Settings
                            // pane (menu 13: Appearance / Online Accounts / Org Agenda /
                            // Finance / Productivity). Sits right of the done button; the
                            // Settings page used to open from the launcher's gear.
                            Rectangle {
                                id: settingsMenuBtn

                                anchors.left: doneMenuBtn.right
                                anchors.leftMargin: 8
                                anchors.verticalCenter: parent.verticalCenter
                                width: 22
                                height: 22
                                radius: theme.radiusSmall
                                color: (setMa.containsMouse || (win.open && win.menu === 13)) ? theme.accentSoft : "transparent"

                                MSym {
                                    anchors.centerIn: parent
                                    icon: "settings"
                                    size: 16
                                    fill: (win.open && win.menu === 13) ? 1 : 0
                                    color: (setMa.containsMouse || (win.open && win.menu === 13)) ? theme.text : theme.accent
                                }

                                MouseArea {
                                    id: setMa
                                    anchors.fill: parent
                                    hoverEnabled: true
                                    cursorShape: Qt.PointingHandCursor
                                    onClicked: win.openSettings()
                                }

                                Behavior on color {
                                    ColorAnimation {
                                        duration: theme.animFast
                                    }

                                }

                            }

                            // disk button — opens the Disk manager, which is a real
                            // window (DiskWindow), not a pane: the pill folds away and
                            // the window stays until it is closed. Sits right of the
                            // settings gear; lit while the window is open.
                            Rectangle {
                                id: diskMenuBtn

                                anchors.left: settingsMenuBtn.right
                                anchors.leftMargin: 8
                                anchors.verticalCenter: parent.verticalCenter
                                width: 22
                                height: 22
                                radius: theme.radiusSmall
                                color: (diskMa.containsMouse || diskState.shown) ? theme.accentSoft : "transparent"

                                MSym {
                                    anchors.centerIn: parent
                                    icon: "hard_drive"
                                    size: 16
                                    fill: diskState.shown ? 1 : 0
                                    color: (diskMa.containsMouse || diskState.shown) ? theme.text : theme.accent
                                }

                                MouseArea {
                                    id: diskMa
                                    anchors.fill: parent
                                    hoverEnabled: true
                                    cursorShape: Qt.PointingHandCursor
                                    onClicked: {
                                        root.openDisk("");
                                        win.dismiss();
                                    }
                                }

                                Behavior on color {
                                    ColorAnimation {
                                        duration: theme.animFast
                                    }

                                }

                            }

                        }

                    }

                    // grouped app icons (taskbar)
                    Taskbar {
                        id: taskbar
    
                        anchors.right: parent.right
                        anchors.verticalCenter: parent.verticalCenter
                        theme: theme
                        // The old dashboard and Orbit Windows share appGroups.
                        // A hidden ListView still instantiates cached delegates,
                        // so keep this row empty until it is actually shown.
                        groups: visible ? root.appGroups : []
                        activeWindow: root.activeWindow
                        onActivated: (grp) => {
                            return root.taskbarActivate(grp);
                        }
                        onContextRequested: (grp) => {
                            return win.ctxGroup = grp;
                        }
                        onReordered: (keys) => {
                            return root.taskbarReorder(keys);
                        }
                        onItemEntered: (it) => {
                            return win.hoverEnter(it);
                        }
                    }
    
                    Behavior on opacity {
                        NumberAnimation {
                            duration: theme.animFast
                        }
    
                    }
    
                }
    
                // hairline rule separating the two dashboard rows (hover state only).
                // Starts just to the right of the desktop-dots + games-button row
                // (deskRow) — which shrinks to just the button when the dots hide, so
                // the rule automatically extends left to fill that space — and runs to
                // the pill's right edge.
                Rectangle {
                    x: theme.pad + 8 + deskRow.width + 16
                    y: 86
                    width: pill.width - (theme.pad + 8) - x
                    height: 1
                    color: theme.divider
                    opacity: (win.dash && !win.open && !win.launcher && !win.notifMorph && !win.ctxMode) ? 1 : 0
                    visible: opacity > 0
    
                    Behavior on opacity {
                        NumberAnimation {
                            duration: theme.animFast
                        }
    
                    }
    
                }
    
                // ============ Row 2: launcher icon (left) | tray + status (right) ============
                Item {
                    x: theme.pad + 8
                    y: 100
                    width: pill.width - (theme.pad + 8) * 2
                    height: 42
                    opacity: (win.dash && !win.open && !win.launcher && !win.notifMorph && !win.ctxMode) ? 1 : 0
                    visible: opacity > 0
    
                    // open the app launcher — an accent grid glyph. It now shares the
                    // roving hover square like the other dashboard items, but exposes
                    // `hoverColor` so the square recolours to the accent-soft launcher
                    // tint (instead of the faded gray) as it lands here. Transparent at
                    // rest, so it doesn't read as permanently highlighted.
                    Rectangle {
                        id: launcherIcon
    
                        // the roving square asks for this tint when it sits behind us
                        readonly property color hoverColor: theme.accentSoft
    
                        // keyboard nav: Enter = click (open the launcher)
                        function keyClick() {
                            win.open = false;
                            win.launcher = true;
                        }
    
                        anchors.left: parent.left
                        anchors.verticalCenter: parent.verticalCenter
                        width: 42
                        height: 42
                        radius: 12
                        color: "transparent"
    
                        MSym {
                            anchors.centerIn: parent
                            icon: "grid_view"
                            size: 22
                            fill: 1
                            weight: 500
                            color: theme.accent
                        }
    
                        MouseArea {
                            id: launchMa
    
                            anchors.fill: parent
                            hoverEnabled: true
                            cursorShape: Qt.PointingHandCursor
                            onContainsMouseChanged: {
                                if (launchMa.containsMouse)
                                    win.hoverEnter(launcherIcon);
    
                            }
                            onClicked: {
                                win.open = false;
                                win.launcher = true;
                            }
                        }
    
                    }
    
                    // system tray (left of the menu icons) + status/menu icons (right)
                    Row {
                        anchors.right: parent.right
                        anchors.verticalCenter: parent.verticalCenter
                        spacing: theme.iconSpacing + 4
    
                        // system tray — sits to the LEFT of the menu icons
                        Repeater {
                            id: trayRep
    
                            model: SystemTray.items
    
                            delegate: Item {
                                id: trayItem
    
                                required property SystemTrayItem modelData
    
                                // keyboard nav: Enter = left-click (activate, or open
                                // the menu for menu-only items)
                                function keyClick() {
                                    const it = trayItem.modelData;
                                    if (it.onlyMenu && it.hasMenu)
                                        win.trayItem = it;
                                    else
                                        it.activate();
                                }
    
                                width: theme.iconCell + 4
                                height: theme.iconCell + 4
    
                                Image {
                                    anchors.centerIn: parent
                                    width: 20
                                    height: 20
                                    source: trayItem.modelData.icon
                                    fillMode: Image.PreserveAspectFit
                                }
    
                                MouseArea {
                                    anchors.fill: parent
                                    hoverEnabled: true
                                    acceptedButtons: Qt.LeftButton | Qt.RightButton
                                    onContainsMouseChanged: {
                                        if (containsMouse)
                                            win.hoverEnter(trayItem);
    
                                    }
                                    // left-click activates (or opens the menu for
                                    // menu-only items); right-click opens the item's
                                    // DBus menu *inside the pill* (TrayMenu), matching
                                    // the taskbar app menus rather than a native popup.
                                    onClicked: (mouse) => {
                                        const it = trayItem.modelData;
                                        if (mouse.button === Qt.LeftButton) {
                                            if (it.onlyMenu && it.hasMenu)
                                                win.trayItem = it;
                                            else
                                                it.activate();
                                        } else if (it.hasMenu) {
                                            win.launcher = false;
                                            win.open = false;
                                            win.trayItem = it;
                                        } else {
                                            it.secondaryActivate();
                                        }
                                    }
                                }
    
                            }
    
                        }
    
                        // capture button (left of the status icons / network glyph):
                        // left-click = screenshot, right-click = screen record, and
                        // while recording = stop & save. (A dropdown menu of these is
                        // the next refinement; the actions + IPC verbs work now.)
                        Rectangle {
                            id: captureBtn
                            readonly property bool recording: capture.mode === "recording"
                            // "active" tint EXCEPT while grabbing — a screenshot taken with
                            // this dashboard open would otherwise catch the button lit up.
                            readonly property bool capActive: capture.active && capture.mode !== "grabbing"
                            width: theme.iconCell + 4; height: theme.iconCell + 4
                            radius: theme.radiusBtn
                            color: (captureBtn.capActive || captureMa.containsMouse) ? theme.accentDim : "transparent"
                            Behavior on color { ColorAnimation { duration: theme.animFast } }
                            MSym {
                                anchors.centerIn: parent
                                icon: captureBtn.recording ? "stop_circle" : "screenshot_monitor"
                                size: 21
                                fill: captureBtn.recording ? 1 : 0
                                color: captureBtn.capActive ? theme.accent : theme.textDim
                            }
                            MouseArea {
                                id: captureMa
                                anchors.fill: parent
                                hoverEnabled: true
                                cursorShape: Qt.PointingHandCursor
                                acceptedButtons: Qt.LeftButton
                                onContainsMouseChanged: if (containsMouse) win.hoverEnter(captureBtn)
                                // open the chooser (screenshot / record / stop) — like
                                // opening a status menu, not a direct fire. Collapse the
                                // dashboard so only the menu shows.
                                onClicked: {
                                    win.open = false; win.launcher = false; win.focused = false;
                                    win.capMenu = true;
                                }
                            }
                        }

                        // status icons -> open panel to that menu (active one highlighted)
                        StatusIcons {
                            id: statusIcons
    
                            theme: theme
                            notifs: notifs
                            netState: netState
                            fin: finance
                            upd: updates
                            open: win.open
                            menu: win.menu
                            // close the launcher too, else both panes stack on top of each other
                            onMenuRequested: (m) => {
                                win.launcher = false;
                                win.menu = m;
                                win.open = true;
                            }
                            onItemEntered: (it) => {
                                return win.hoverEnter(it);
                            }
                        }
    
                    }
    
                    Behavior on opacity {
                        NumberAnimation {
                            duration: theme.animFast
                        }
    
                    }
    
                }
    
                // ===================== control panel (open) =====================
                // The two dashboard rows fade out when a panel opens, so the menu
                // fills the pill from the top. Full-width — no icon rail; each menu
                // carries its own back chevron + title via MenuHeader (the chevron
                // collapses the panel back to the dashboard).
                Item {
                    readonly property int inset: win.orbitLayoutPanel || win.menu === 4 ? theme.orbitPad : theme.pad
                    x: inset
                    y: inset
                    width: Math.max(0, pill.width - inset * 2)
                    height: Math.max(0, pill.height - inset * 2)
                    opacity: win.open ? 1 : 0
                    visible: opacity > 0

                    Loader {
                        id: menuLoader
    
                        anchors.fill: parent
                        active: win.open
                        sourceComponent: finance.privacy && (win.menu === 5 || win.menu === 6) ? privacySheet : win.menu === 0 ? cNet : win.menu === 1 ? cVol : win.menu === 2 ? cBt : win.menu === 3 ? cBatt : win.menu === 5 ? cClip : win.menu === 6 ? cCal : win.menu === 7 ? cVoice : win.menu === 8 ? cFin : win.menu === 9 ? cTetris : win.menu === 10 ? cBlockBlast : win.menu === 11 ? cGames : win.menu === 12 ? cBrickBreaker : win.menu === 13 ? cSettings : win.menu === 14 ? cSnake : win.menu === 15 ? cDone : win.menu === 16 ? cEmoji : win.menu === 17 ? cMine : win.menu === 18 ? cInvaders : win.menu === 19 ? cHabits : win.menu === 20 ? cUpdates : win.menu === 21 ? orbitWindows : win.menu === 22 ? orbitClock : win.menu === 24 ? orbitTray : win.menu === 25 ? orbitTools : win.menu === 23 ? orbitLater : cNotif
                    }
                    // chevron back -> collapse panel
    
                    Connections {
                        function onCloseRequested() {
                            // a menu closed itself (back chevron / Escape / a pick like
                            // copying an emoji or clipboard entry): close the pane and,
                            // if it was grabbing, hand focus back to the app. In kb-nav
                            // mode the pill stays on the dashboard (still grabbing).
                            if (win.menu === 6) win.closeMenu();
                            else win.orbitClose();
                        }
    
                        // VoiceMemoMenu (menu 7) Start: commit the config + begin a take
                        // (onVoiceStateChanged then closes the panel on every monitor).
                        function onStartRequested(memoType, polish, org, orgCategory) {
                            root.voiceStartConfigured(memoType, polish, org, orgCategory);
                        }
    
                        // calendar wallet button ⇄ finance calendar button (menus 6/8)
                        function onFinanceRequested() {
                            win.menu = 8;
                        }
                        function onCalendarRequested() {
                            if (win.menu === 22) win.orbitOpen(6, 22);
                            else win.menu = 6;
                        }
                        // plant buttons (calendar + finance headers) → habit tracker (19)
                        function onHabitsRequested() {
                            win.menu = 19;
                        }
                        // UpdatesMenu (menu 20): a source toggle persists to settings
                        // (UpdateState restarts its watcher with the new set); a
                        // restart goes through the full-screen power confirmation.
                        function onSourceToggled(key, on) {
                            const cur = (settings.updateSources || []).filter(k => k !== key);
                            if (on) cur.push(key);
                            settings.updateSources = cur;
                        }
                        function onRestartRequested(level) {
                            win.requestUpdateRestart(level);
                        }

                        // GamesMenu (menu 11) row picked → hand off to that game's own
                        // pane (Tetris 9 / Block Blast 10 / Brick Breaker 12 / Snake 14 /
                        // Minesweeper 17 / Chicken Invaders 18).
                        function onPlayRequested(gameMenu) {
                            if (gameMenu === 9)
                                win.openTetris();
                            else if (gameMenu === 10)
                                win.openBlockBlast();
                            else if (gameMenu === 12)
                                win.openBrickBreaker();
                            else if (gameMenu === 14)
                                win.openSnake();
                            else if (gameMenu === 17)
                                win.openMinesweeper();
                            else if (gameMenu === 18)
                                win.openInvaders();
                        }

                        // game park-drag (Tetris / Block Blast header grip): translate the
                        // grip's scene-space drag into the shared tetris* park position, so
                        // pill.x/y follow it exactly as the old body DragHandler did.
                        function onParkDragStart(sx, sy) {
                            win.tetrisPosX = pill.x; win.tetrisPosY = pill.y;   // seed → no jump
                            win._gameGrabOX = sx - pill.x;
                            win._gameGrabOY = sy - pill.y;
                            win.tetrisMoved = true; win.tetrisDragging = true;
                        }
                        function onParkDragMove(sx, sy) {
                            win.tetrisPosX = Math.max(0, Math.min(sx - win._gameGrabOX, win.width - pill.width));
                            win.tetrisPosY = Math.max(0, Math.min(sy - win._gameGrabOY, win.height - pill.height));
                        }
                        function onParkDragEnd() {
                            win.tetrisDragging = false;
                        }

                        target: menuLoader.item
                        ignoreUnknownSignals: true
                    }
    
                    // keyboard-nav mode: generic arrows/Enter focus for the menus. The
                    // notification (4) and clipboard (5) panes run their own keyboard
                    // handling, so they're excluded; the calendar menu (6) also gets
                    // the f/c/n/w/v/b first-level jumps (its grid stays mouse-only).
                    MenuKbNav {
                        anchors.fill: parent
                        // below the menu loader: the floating highlight square draws
                        // BEHIND the menu content (opaque rows self-style instead)
                        z: -1
                        theme: theme
                        target: menuLoader.item
                        active: win.kbNav && win.open && win.menu !== 21 && win.menu !== 23 && win.menu !== 4 && win.menu !== 5 && win.menu !== 9 && win.menu !== 10 && win.menu !== 12 && win.menu !== 13 && win.menu !== 15 && win.menu !== 16 && win.menu !== 17 && win.menu !== 18 && win.menu !== 19
                        shortcuts: win.menu === 6
                        onEscaped: win.open = false // back to the expanded dashboard
                        onShortcutRequested: (m) => {
                            if (m === 8 && !settings.financeEnabled)
                                return; // finance feature is off
                            if (m === 19 && !settings.habitsEnabled)
                                return; // habit tracker is off
                            win.menu = m;
                        }
                    }
    
                    Behavior on opacity {
                        NumberAnimation {
                            duration: theme.anim
                        }
    
                    }
    
                }
    
                // ===================== launcher (wider open state) =====================
                // Like the control panel: the two dashboard rows fade out, so the
                // launcher fills the pill from the top.
                Item {
                    x: theme.pad
                    y: theme.pad
                    width: pill.width - theme.pad * 2
                    height: pill.height - theme.pad * 2
                    clip: true
                    opacity: win.launcher ? 1 : 0
                    visible: opacity > 0
    
                    // Keep the controller for keyboard focus and the app menu.
                    // Only the visible launcher view populates its delegates.
                    Launcher {
                        id: launcherItem
    
                        y: 0
                        width: win.launcherWidth - theme.pad * 2
                        // sized to the fixed open dimensions (not the animating pill)
                        // so the ListView always has room; the container clips.
                        height: win.openHeight - theme.pad * 2
                        theme: theme
                        apps: root.appList
                        settings: settings
                        notifs: notifs
                        fin: finance
                        onLaunched: {
                            win.launcher = false;
                            // keyboard-nav mode holds the grab on the dashboard — drop
                            // the whole pill so the launched app can take the keyboard.
                            if (win.kbNav)
                                win.focused = false;

                        }
                        onCloseRequested: {
                            win.launcher = false;
                            // Escape/back on the launcher: hand focus back to the app,
                            // except in kb-nav mode where it returns to the dashboard
                            // (still grabbing the keyboard).
                            if (!win.kbNav)
                                root.restoreFocus();
                        }
                        // right-click on an app: show the floating AppMenu at the click.
                        // The point arrives in the Launcher's coordinates; map it into
                        // the full-screen menu overlay so it can drop out of the pill.
                        onAppMenuRequested: (app, fav, pinned, x, y) => {
                            const p = launcherItem.mapToItem(launcherMenu, x, y);
                            launcherMenu.openFor(app, p.x, p.y, {
                                "fav": fav,
                                "showFav": true,
                                "pinned": pinned,
                                "showPin": true
                            });
                        }
                        onConfirmPower: (action, cmd) => {
                            return win.requestConfirm(action, cmd);
                        }
                    }
    
                    // focus the search field on open; release it on close so the
                    // pill drops the keyboard grab and the active window gets it back
                    Connections {
                        function onLauncherChanged() {
                            if (win.launcher) {
                                launcherItem.open();
                            } else {
                                launcherItem.close();
                                launcherMenu.close(); // a right-click menu never outlives the launcher
                            }
                        }
    
                        target: win
                    }
    
                    Behavior on opacity {
                        NumberAnimation {
                            duration: theme.anim
                        }
    
                    }
    
                }
    
                // ================= app right-click (context) menu =================
                // Rendered INSIDE the pill like the control panel (not a floating
                // popup): the dashboard rows fade out and the AppContextMenu fills the
                // pill from the top. The pill's ctx-mode height binds to this menu's
                // implicitHeight (see the `width`/`height` bindings above). Acting on a
                // row (launcher action / window action) also clears win.ctxGroup so the
                // menu closes, matching Plasma.
                Item {
                    x: theme.pad
                    y: theme.pad
                    width: pill.width - theme.pad * 2
                    height: pill.height - theme.pad * 2
                    opacity: win.ctxGroup !== null ? 1 : 0
                    visible: opacity > 0
    
                    Loader {
                        id: ctxLoader
    
                        anchors.fill: parent
                        active: win.ctxGroup !== null
    
                        sourceComponent: AppContextMenu {
                            theme: theme
                            group: win.ctxGroup
                            desktops: root.desktops
                            isPinned: win.ctxGroup ? root.isPinned(win.ctxGroup.entry) : false
                            onLaunchRequested: (s) => {
                                root.launch(s);
                                win.ctxGroup = null;
                            }
                            onActivateRequested: id => win.switchTo("window", id)
                            onWindowAction: (verb, uuids) => {
                                root.windowAction(uuids, verb);
                                win.ctxGroup = null;
                            }
                            onPinToggled: (e) => {
                                if (e)
                                    root.togglePin(e);
    
                                win.ctxGroup = null;
                            }
                            onCloseRequested: win.ctxGroup = null
                        }
    
                    }
    
                    Behavior on opacity {
                        NumberAnimation {
                            duration: theme.anim
                        }
    
                    }
    
                }
    
                // ================= system-tray item (context) menu =================
                // The right-clicked tray item's DBus menu, rendered INSIDE the pill the
                // same way as the app context menu above (TrayMenu walks the menu via
                // QsMenuOpener). Shares the ctx-mode pill sizing/fade; triggering a leaf
                // clears win.trayItem so the menu closes.
                Item {
                    x: theme.pad
                    y: theme.pad
                    width: pill.width - theme.pad * 2
                    height: pill.height - theme.pad * 2
                    opacity: win.trayItem !== null ? 1 : 0
                    visible: opacity > 0
    
                    Loader {
                        id: trayLoader
    
                        anchors.fill: parent
                        active: win.trayItem !== null
    
                        sourceComponent: TrayMenu {
                            theme: theme
                            trayItem: win.trayItem
                            onCloseRequested: win.trayItem = null
                        }
    
                    }
    
                    Behavior on opacity {
                        NumberAnimation {
                            duration: theme.anim
                        }
    
                    }
    
                }
    
                Behavior on y {
                    enabled: !win.capDragging && !win.tetrisDragging
                    NumberAnimation { duration: theme.orbitAnimation; easing.type: Easing.OutCubic }
                }
                Behavior on height {
                    enabled: !win.capShow
                    NumberAnimation { duration: theme.orbitAnimation; easing.type: Easing.OutCubic }
                }
            }

            // ==================== voice cancel: floating X beside the pill ====================
            // A circular X that floats NEXT TO the recorder pill (a sibling of `pill`,
            // like the floating deck, so the pill's own clip/margins can't eat it) for
            // the whole take — recording AND transcribing, so a slow transcription can
            // still be bailed out of. Clicking any monitor's X cancels the one root
            // recording and discards the wav. Offset past the PillSurface's 12px
            // resting wing so it doesn't collide with the flare; its input rectangle
            // is unioned into pillRegion (child Region below), and an inactive Loader
            // is 0x0, so no mask conditionals are needed.
            Loader {
                id: voiceCancelLoader

                // hidden while the capture morph owns the pill (a self-contained menu
                // mode) — the take keeps running underneath and its X returns after
                active: root.voiceActive && !win.capShow
                x: pill.x + pill.width + 22
                y: pill.y + (pill.height - 26) / 2
                width: active ? 26 : 0
                height: active ? 26 : 0
    
                sourceComponent: Rectangle {
                    radius: 13
                    color: cancelMa.containsMouse ? theme.bgHover : theme.bg
                    border.width: 1
                    border.color: theme.borderStrong
    
                    MSym {
                        anchors.centerIn: parent
                        icon: "close"
                        size: 14
                        color: cancelMa.containsMouse ? theme.text : theme.textDim
                    }
    
                    MouseArea {
                        id: cancelMa
    
                        anchors.fill: parent
                        hoverEnabled: true
                        cursorShape: Qt.PointingHandCursor
                        onClicked: root.voiceCancel()
                    }
    
                }
    
            }
    
            // ================= launcher app right-click menu (floating) =================
            // The launcher's per-app context menu (AppMenu), hosted here at the
            // full-screen `win` level — NOT inside the launcher's clipped body — so it
            // renders above the pill and can drop out of it without being clipped. The
            // Launcher emits appMenuRequested with the point in its own coordinates;
            // launcherItem.onAppMenuRequested maps that into this overlay and opens the
            // menu. Favourites are toggled back into the launcher's settings; the menu
            // closes with the launcher (see the launcher Connections above). z keeps it
            // above the pill and the floating notifications.
            AppMenu {
                id: launcherMenu
    
                anchors.fill: parent
                z: 1000
                theme: theme
                onFavouriteToggled: (e) => {
                    return launcherItem.toggleFav(e);
                }
                onPinToggled: (e) => {
                    return launcherItem.togglePin(e);
                }
                onLaunched: {
                    win.launcher = false;
                    if (win.kbNav)
                        win.focused = false;
    
                }
            }
    
            // ===================== org deadlines list (floating) =====================
            // The floating agenda follows the dock. Its backdrop dismisses
            // the sheet, while opening an Org item hands focus to Emacs.
            AgendaMenu {
                id: deadlinesMenu
                anchors.fill: parent
                z: 1000
                theme: theme
                org: orgAgenda
                cal: calEvents
                open: win.deadlines
                px: (win.width - theme.orbitClockWidth) / 2
                py: win.orbitTop
                onOpenedTask: win.dismiss()
                onDismissed: {
                    win.deadlines = false;
                    root.restoreFocus();
                }
            }

            // Both surfaces follow the visible controls or sheet. Keep the deck
            // and its input region on the same animation frame as Ribbon.
            Item {
                id: transients
                readonly property real surfaceBottom: Math.max(win.barBottom, deadlinesMenu.panelBottom,
                    pill.visible ? pill.y + pill.height * pill.scale : 0)
                readonly property real center: win.primarySurface ? pill.x + pill.width / 2 : orbitDock.feedbackCenter
                readonly property real margin: theme.orbitGap
                x: Math.max(margin, Math.min(win.width - width - margin, center - width / 2))
                y: surfaceBottom + margin
                width: Math.max(feedback.implicitWidth, arrivalDeck.visible ? arrivalDeck.width : 0)
                height: arrivalDeck.visible ? arrivalDeck.y + arrivalDeck.height : feedback.height
                z: 900
                visible: !win.picking

                ActionBurstPill {
                    id: feedback
                    anchors.horizontalCenter: parent.horizontalCenter
                    theme: theme
                    model: feedbackModel
                    maximumWidth: win.width - transients.margin * 2
                }
                NotificationStack {
                    id: arrivalDeck
                    anchors.horizontalCenter: parent.horizontalCenter
                    y: feedback.height + transients.margin * feedback.reveal
                    theme: theme
                    notifs: notifs
                    width: Math.min(implicitWidth, win.width - theme.orbitGap * 2)
                    maximumHeight: Math.max(0, Math.min(theme.orbitClockBody, win.height - transients.y - y - transients.margin))
                    visible: !!newest && (!orbitDock.minimal || win.primarySurface || win.webHere)
                        && maximumHeight >= topCardHeight
                }
            }

            Component {
                id: privacySheet
                Column {
                    id: protectedDetails
                    spacing: theme.orbitGapWide
                    signal closeRequested()
                    OrbitHeader { width: parent.width; theme: theme; title: "Privacy on"; onClose: protectedDetails.closeRequested() }
                    Text { text: "Details hidden"; color: theme.textDim; font.family: theme.orbitSans; font.pixelSize: theme.orbitText }
                    OrbitButton { theme: theme; label: "Open inbox"; icon: "inbox"; onTriggered: win.orbitOpen(4) }
                }
            }
            Component {
                id: orbitWindows
                OrbitWindows {
                    theme: theme
                    groups: root.appGroups
                    desktops: root.desktops
                    currentDesktop: root.currentDesktop
                    onDesktopRequested: id => win.switchTo("desktop", id)
                    onReorderRequested: keys => root.taskbarReorder(keys)
                    onPinRequested: group => root.togglePin(group.entry)
                    onQuitRequested: uuid => root.windowAction([uuid], "close")
                    activeWindow: root.activeWindow
                    privateMode: finance.privacy
                    onCloseRequested: win.closeMenu()
                    onLauncherRequested: win.orbitPick("launcher")
                    onActivateRequested: id => win.switchTo("window", id)
                    onLaunchRequested: group => { win.dismiss(); root.taskbarActivate(group); }
                    onNewRequested: group => {
                        const entry = root.appList.find(app => app.id === group.appId);
                        win.dismiss();
                        if (entry?.command?.length) root.launchArgs(entry.command.filter(a => a && a.charAt(0) !== "%"));
                        else if (entry) entry.execute();
                    }
                    onContextRequested: group => { win.open = false; win.ctxGroup = group; }
                }
            }
            Component {
                id: cCal
                CalendarMenu {
                    theme: theme
                    org: orgAgenda
                    fin: finance
                    cal: calEvents
                    habits: habitState
                    canGoBack: win.orbitParent >= 0
                    onBackRequested: win.orbitClose()
                }
            }
            Component {
                id: orbitClock
                OrbitClock {
                    theme: theme
                    settings: settings
                    org: orgAgenda
                    calendars: calEvents
                    now: sysclock.date
                    privateMode: finance.privacy
                    onOpenedTask: win.dismiss()
                }
            }
            Component {
                id: orbitTray
                OrbitTray {
                    theme: theme
                    settings: settings
                    notifs: notifs
                    network: netState
                    brightness: brightness
                    screenName: win.screen?.name || ""
                    onCloseRequested: win.closeMenu()
                    onClockOnlyRequested: win.orbitCollapse()
                    onPicked: key => win.orbitPick(key)
                    onTrayRequested: item => { win.open = false; win.trayItem = item; }
                }
            }
            Component {
                id: orbitTools
                OrbitTools {
                    theme: theme
                    onCloseRequested: win.closeMenu()
                    financeEnabled: settings.financeEnabled
                    habitsEnabled: settings.habitsEnabled
                    updatesEnabled: settings.updatesEnabled
                    onPicked: key => win.orbitPick(key)
                }
            }
            Component {
                id: orbitLater
                NotificationHistory {
                    theme: theme
                    notifs: notifs
                    later: true
                    onTogglePrivacy: finance.togglePrivacy()
                    onSectionRequested: keep => win.orbitOpen(keep ? 23 : 4)
                }
            }

            // ===================== power confirmation (full-screen) =====================
            // Full-screen shutdown / reboot / logout confirmation — four interchangeable
            // designs, selected per-open by theme.confirmation (see PowerConfirm.qml).
            // Nothing runs unless confirmed; Escape / "no" backs out, Enter confirms.
            PowerConfirm {
                anchors.fill: parent
                z: 1000
                theme: theme
                active: win.confirmActive
                action: win.confirmAction
                msg: win.confirmMsg
                variant: win.confirmVariant
                clock: root.clockShort
                onConfirmed: win.confirm()
                onCancelled: win.cancelConfirm()
            }
    
        }
    
    }
    
    // ---- menu components ----
    Component { id: cNet;  NetworkMenu   { theme: theme; netState: netState } }
    Component { id: cVol;  VolumeMenu    { theme: theme; settings: settings; setup: voiceSetup } }
    Component { id: cBt;   BluetoothMenu { theme: theme } }
    Component { id: cBatt; BatteryMenu   { theme: theme; brightness: brightness } }
    Component { id: cClip; ClipboardMenu { theme: theme; clip: clipboard; memos: memos } }
    Component { id: cFin;  FinanceMenu   { theme: theme; fin: finance; habits: habitState } }
    Component { id: cHabits; HabitMenu   { theme: theme; habits: habitState; usage: usageState } }
    Component { id: cTetris; TetrisMenu   { theme: theme; settings: settings } }
    Component { id: cBlockBlast; BlockBlastMenu { theme: theme; settings: settings } }
    Component { id: cGames; GamesMenu { theme: theme; settings: settings } }
    Component { id: cBrickBreaker; BrickBreakerMenu { theme: theme; settings: settings } }
    Component { id: cSnake; SnakeMenu { theme: theme; settings: settings } }
    Component { id: cMine; MinesweeperMenu { theme: theme; settings: settings } }
    Component { id: cInvaders; InvadersMenu { theme: theme; settings: settings } }
    Component { id: cSettings; SettingsMenu { theme: theme; acc: accounts; settings: settings; themeSettings: themeAdapter; picker: root.pickFolder; filePicker: root.pickFile; kb: keyboardState; notifs: notifs; onTogglePrivacy: finance.togglePrivacy() } }
    Component { id: cDone; DoneMenu { theme: theme; done: doneState } }
    Component { id: cUpdates; UpdatesMenu { theme: theme; upd: updates; initialId: root.updatesEntry } }
    Component { id: cEmoji; EmojiMenu { theme: theme; settings: settings } }
    Component { id: cVoice; VoiceMemoMenu { theme: theme; settings: settings; setup: voiceSetup } }
    Component { id: cNotif; NotificationHistory {
        theme: theme
        notifs: notifs
        onTogglePrivacy: finance.togglePrivacy()
        onSectionRequested: keep => root.orbitShortcut(keep ? "later" : "inbox")
    } }
    // the active-notification deck, reused for the pill morph and the floating stack
    Component { id: cStack; NotificationStack { theme: theme; notifs: notifs } }
    
    // ---- clock ----
    SystemClock { id: sysclock; precision: SystemClock.Minutes }
    readonly property string clockShort: Qt.formatDateTime(sysclock.date, "hh:mm")
    readonly property string clockDate:  Qt.formatDateTime(sysclock.date, "ddd, d MMM")

    // ==================== capture canvas (screenshot + record) ==============
    // The FULL-SCREEN part only — frozen grab + region select + annotations
    // (screenshot) plus Sidecar, or transparent region + webcam (record). Only
    // recording uses separate pill controls.
    Variants {
        model: Quickshell.screens

        PanelWindow {
            id: capWin
            required property var modelData
            screen: modelData

            // this overlay is the one that owns the screenshot: for a screenshot only
            // the monitor matching the grab is primary (see root.captureScreenName —
            // the others would show a stretched wrong-monitor copy and race the
            // export); record stays per-screen (transparent, no shared grab).
            readonly property bool capPrimary: capture.isRecord
                                               || modelData.name === root.captureScreenName

            // hidden while "grabbing" so the grabber captures the real desktop, not
            // our own overlay; hidden while "recording" the pill collapses but the
            // canvas stays for the webcam — mask makes all-but-webcam click-through.
            // Non-primary screenshot overlays stay hidden (only the grabbed monitor).
            visible: capture.active && capture.mode !== "grabbing" && capPrimary
            color: "transparent"
            // Screenshots own both the editor and controls. Recording keeps controls above its canvas.
            WlrLayershell.layer: capture.isRecord ? WlrLayer.Top : WlrLayer.Overlay
            WlrLayershell.namespace: "pill-capture"
            exclusionMode: ExclusionMode.Ignore
            // keyboard for screenshot editing + record config (Escape, Ctrl+C/S), but
            // NOT while recording (the user is working in real apps).
            WlrLayershell.keyboardFocus: (capWin.visible && capture.mode !== "recording")
                                         ? WlrKeyboardFocus.Exclusive : WlrKeyboardFocus.None
            anchors { top: true; bottom: true; left: true; right: true }

            // while recording the canvas only carries the (non-interactive) webcam,
            // so make the whole thing click-through; otherwise it's fully interactive.
            mask: capture.mode === "recording" ? capEmptyRegion : null
            Region { id: capEmptyRegion }        // no items -> click-through

            CaptureOverlay {
                id: capOv
                anchors.fill: parent
                visible: !capture.isRecord
                focus: !capture.isRecord
                // only the grabbed monitor's overlay applies the full-screen default
                // and exports — the guard that stops the multi-monitor crop race.
                primary: capWin.capPrimary
                state: capture
                theme: theme
            }
            RecordCanvas {
                id: capRecCv
                anchors.fill: parent
                visible: capture.isRecord
                focus: capture.isRecord && capture.mode === "recConfig"
                state: capture
                theme: theme
                rc: capRec
            }
        }
    }
}
