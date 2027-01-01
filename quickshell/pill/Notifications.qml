pragma ComponentBehavior: Bound
// Notifications.qml — the freedesktop notification server + popup/history state.
// Instantiated once in init.qml as `Notifications { id: notifs; theme: theme }`
// and shared with every monitor's views (no singletons). It:
//   * owns a NotificationServer advertising body/markup/images/actions/action-
//     icons/inline-reply/persistence, so apps send us the rich payload;
//   * keeps every notification `tracked` so it survives as *history*
//     (server.trackedNotifications), grouped by app in the history view;
//   * maintains an `active` stack (newest first) of un-closed popups that drive
//     the collapsed-pill morph; each notification has its own countdown (kept in
//     `remaining`, keyed by id), and `held` (set while a deck is hovered) pauses
//     and resets them all. Closing a popup or letting it time out only removes it
//     from `active` and keeps the (tracked) history copy — we never call
//     Notification.dismiss()/expire(), which would *destroy* it. When the server
//     removes a notification (including after an action), retire it from all views.
//
// The spec carries no timestamp, so we stamp arrival time ourselves (`stamps`);
// on a Quickshell reload restored notifications are re-stamped to "now".
import QtQuick
import QtQml
import Quickshell
import Quickshell.Io
import Quickshell.Services.Notifications

QtObject {
    id: root
    required property var theme
    property var settings
    property bool privateMode: false
    readonly property var savedKeys: settings?.orbitLater || []
    readonly property var history: {
        const items = [];
        for (const group of grouped)
            for (const notification of group.items)
                if (notification) items.push(notification);
        return items.sort((a, b) => (stamps[b.id] || 0) - (stamps[a.id] || 0));
    }
    readonly property var saved: history.filter(n => savedKeys.includes(keyFor(n)))
    readonly property var inbox: history.filter(n => !savedKeys.includes(keyFor(n)))
    readonly property int newCount: inbox.length
    readonly property int savedCount: saved.length
    readonly property var inboxIcons: {
        const seen = new Set();
        const result = [];
        for (const n of inbox) {
            if (seen.has(n.appName)) continue;
            seen.add(n.appName);
            result.push((n.appIcon || "dialog-information").replace(/\.desktop$/, ""));
        }
        return result;
    }

    // Cache replay keeps ids. Include content so a later fresh daemon cannot
    // mistake an unrelated notification that reused an id for a saved message.
    function keyFor(n) {
        return n.id + ":" + Qt.md5(JSON.stringify([n.appName, n.summary, n.body]));
    }
    function isSaved(n) {
        return !!n && savedKeys.includes(keyFor(n));
    }
    function toggleSaved(n) {
        if (!settings || !n) return;
        const key = keyFor(n);
        const next = savedKeys.filter(k => k !== key && !k.startsWith(n.id + ":"));
        if (!isSaved(n)) {
            next.push(key);
            drop(n);
        }
        settings.orbitLater = next;
    }
    function clearNew() {
        forgetMany(inbox);
    }


    // ---- the server: the capabilities we advertise to apps ----
    readonly property NotificationServer server: NotificationServer {
        keepOnReload: true
        persistenceSupported: true
        bodySupported: true
        bodyMarkupSupported: true
        bodyImagesSupported: true
        imageSupported: true
        actionsSupported: true
        actionIconsSupported: true
        inlineReplySupported: true
        onNotification: n => root.onArrived(n)
    }

    // ---- arrival timestamps (id -> ms since epoch); the spec carries none ----
    property var stamps: ({})

    // ---- active popup stack (newest first) drives the pill morph ----
    // Per-notification countdowns live here, keyed by id, so they follow the
    // notification as its position changes. Hovering pauses and resets them.
    property var active: []
    readonly property var current: active.length ? active[0] : null   // newest
    property bool held: false
    // do-not-disturb: when on, arrivals are still kept for history but never
    // popped (no morph, no floating card). Toggled from the launcher's toggle row.
    property bool dnd: false

    // ---- screen-share auto-DND -----------------------------------------------
    // While a screencast is live (init binds `screenShare` to root.screenRecording)
    // the pill auto-enters DND so notifications don't pop over whatever is being
    // shared. It counts what it silenced and — when sharing ends — restores the DND
    // state from before the share and posts a single "you missed N" summary. The
    // prior state is remembered so a manually-set DND survives a share untouched.
    // (Agent-shell turns live on emaqs, not here, so nothing important is swallowed.)
    property bool screenShare: false
    property int  missedDuringShare: 0
    property bool dndBeforeShare: false
    onScreenShareChanged: {
        if (root.screenShare) {
            root.dndBeforeShare = root.dnd;
            root.missedDuringShare = 0;
            root.dnd = true;
            root.dismissAll(true);
        } else {
            const n = root.missedDuringShare;
            root.missedDuringShare = 0;
            root.dnd = root.dndBeforeShare;
            if (n > 0) root.postMissedSummary(n);
        }
    }
    // post a single freedesktop notification summarising what was silenced during a
    // share. Routed through notify-send to our OWN server (we own the name), so it
    // arrives via onArrived like any other app's — and pops now that DND is lifted.
    readonly property Process missedProc: Process { }
    function postMissedSummary(n) {
        const body = (n === 1)
            ? "You missed 1 notification while sharing your screen."
            : ("You missed " + n + " notifications while sharing your screen.");
        root.missedProc.command = ["notify-send", "-a", "Screen Share",
            "-i", "notifications", "Screen sharing ended", body];
        root.missedProc.running = true;
    }

    property var remaining: ({})              // id -> ms left
    property int tick: 0                       // bumped each step to refresh progress bindings
    readonly property bool anyReply: {
        for (const n of active) if (n && n.hasInlineReply) return true;
        return false;
    }

    function progressFor(n) {
        root.tick;                            // dependency: re-eval each countdown step
        if (!n) return 0;
        const t = root.timeoutFor(n);
        if (t <= 0) return 0;
        const r = root.remaining[n.id];
        return r === undefined ? 1 : Math.max(0, Math.min(1, r / t));
    }

    readonly property Timer ticker: Timer {
        interval: 50; repeat: true
        running: root.active.length > 0 && !root.held
        onTriggered: {
            const dead = [];
            for (const n of root.active) {
                const t = root.timeoutFor(n);
                if (t <= 0) continue;          // no countdown (critical stays until dismissed)
                let r = root.remaining[n.id];
                r = (r === undefined ? t : r) - interval;
                root.remaining[n.id] = r;
                if (r <= 0) dead.push(n);
            }
            root.tick++;                       // refresh progress bars
            for (const n of dead) root.expireOne(n);
        }
    }

    // a 1-second clock so "x min ago" stays fresh in the cards / history
    readonly property var clock: SystemClock { precision: SystemClock.Seconds }
    readonly property double nowMs: clock.date.getTime()

    function onArrived(n) {
        if (!root.stamps[n.id])
            root.stamps[n.id] = (new Date()).getTime();
        n.tracked = true;                     // keep it for history
        // rebuild the grouped history now, splicing in `n` explicitly: setting
        // tracked=true neither fires trackedNotificationsChanged nor lands `n` in
        // the server's `values` on this tick, so a plain rebuild would omit it and
        // the resting app-icon strip / bell badge / history wouldn't update until
        // something later forced another rebuild (e.g. opening the history pane).
        root.rebuild(n);
        if (n.lastGeneration)                 // restored on reload: history only, don't re-pop
            return;
        if (root.dnd) {                       // do-not-disturb: history only, no popup
            if (root.screenShare) root.missedDuringShare++;   // tally for the end-of-share summary
            return;
        }
        // de-dupe (apps reuse ids to replace): drop any copy, push to the front
        const a = root.active.filter(x => x && x.id !== n.id);
        a.unshift(n);
        root.active = a;
        root.remaining[n.id] = root.timeoutFor(n);   // start (or restart) its countdown
        root.tick++;
        root.popped(n);                               // a real popup was pushed → cue the drop
    }

    // emitted when a notification is pushed onto the active popup stack (a genuine
    // popup, not a DND/history-only or reload-restore arrival). The resting pill
    // listens to trigger the water-droplet drop-out (see NotificationDroplet.qml).
    signal popped(var n)

    // ---- locally-authored popups (NOT freedesktop) ---------------------------
    // A synthetic card pushed straight onto the active stack so the pill renders it
    // with the SAME NotificationView + droplet as any app's — used for the
    // "screenshot ready" card (thumbnail via the image-path hint, click-to-open via
    // a synthetic `default` action) and the system-update cards (see init.qml
    // updateNotify). It never enters the server / history (there is no real
    // Notification to track); it just pops, counts down, and dismisses like the
    // others. `opts`: { summary, body, appName, appIcon, imagePath, openPath,
    //   onClick   — function: the body-click "default" action (instead of openPath)
    //   actions   — [{ text, invoke }]: extra buttons, in order
    //   critical  — true: never auto-expires (stays until dismissed / acted on)
    //   keep      — true: the same, without the look of an alarm
    //   whenShown — function: called once, when the card was drawn (only with keep)
    //   whenClosed — function: a person closed the card. Not for dropLocal or a click
    //   (not named on…: that is how QML reaches the signals of a real notification)
    //   tag       — a card with the same tag replaces the previous one }
    // Returns the card id. dropLocal(tag) withdraws a tagged card.
    property int _localSeq: 0
    readonly property Process openProc: Process { }
    function postLocal(opts) {
        root._localSeq += 1;
        const id = "local-" + root._localSeq;
        const self = root;
        const open = opts.openPath || "";
        const acts = [];
        if (opts.onClick)
            acts.push({ identifier: "default", text: "Open", invoke: opts.onClick });
        else if (open)
            // body-click "default" action → open the file with the desktop opener
            acts.push({
                identifier: "default", text: "Open",
                invoke: function() { self.openProc.command = ["xdg-open", open]; self.openProc.running = true; }
            });
        const extra = opts.actions || [];
        for (let i = 0; i < extra.length; i++)
            acts.push({ identifier: "local-" + i, text: extra[i].text, invoke: extra[i].invoke });
        const n = {
            id: id,
            tag: opts.tag || "",
            summary: opts.summary || "",
            body: opts.body || "",
            appName: opts.appName || "",
            appIcon: opts.appIcon || "",
            urgency: opts.critical ? 2 : 1,     // Critical never counts down; Normal does
            keep: opts.keep === true,
            whenShown: opts.whenShown || null,
            whenClosed: opts.whenClosed || null,
            expireTimeout: opts.timeout || -1,  // default cap (5s) via timeoutFor
            image: "",
            hints: opts.imagePath ? { "image-path": opts.imagePath } : ({}),
            hasInlineReply: false,
            inlineReplyPlaceholder: "",
            tracked: false,
            actions: acts
        };
        root.stamps[id] = (new Date()).getTime();
        const a = root.active.filter(x => !(n.tag !== "" && x.tag === n.tag));
        a.unshift(n); root.active = a;
        root.remaining[id] = root.timeoutFor(n);
        root.tick++;
        root.popped(n);
        return id;
    }
    // NotificationStack saw the front card go to the screen.
    property var _shown: ({})
    function drawn(n) {
        if (!n || !n.whenShown || root._shown[n.id]) return;
        root._shown[n.id] = true;
        n.whenShown();
    }
    function dropLocal(tag) {
        if (!tag) return;
        for (const n of root.active.slice())
            if (n.tag === tag) root.drop(n);
    }

    readonly property int defaultTimeoutMs: 5000   // hard ceiling for non-critical popups
    function timeoutFor(n) {
        if (!n) return 0;
        // Critical popups never auto-expire (freedesktop: critical notifications
        // "should not automatically expire") — they stay until dismissed. The
        // 23:00 finance nag relies on this. 0 = no countdown: the ticker skips
        // t <= 0 entries and progressFor shows no bar.
        if (n.urgency === NotificationUrgency.Critical || n.keep) return 0;
        // Everything else is capped at 5s — including an app's "persistent" (0)
        // / "default" (-1) request: honour a *shorter* app-requested timeout,
        // but ignore anything longer or indefinite, so nothing lingers past
        // defaultTimeoutMs. (Transcribe cards get the copy button for when 5s
        // isn't enough — the transcript is on the clipboard.)
        const want = n.expireTimeout;
        return (want > 0 && want < root.defaultTimeoutMs) ? want : root.defaultTimeoutMs;
    }

    // remove from the active stack only (the history copy is untouched)
    function drop(n) {
        if (!n || !root.active.includes(n)) return;
        root.active = root.active.filter(x => x && x !== n);
        delete root.remaining[n.id];
        // deck just emptied — clear any stuck hover-hold. The morph deck's
        // HoverHandler is destroyed when the last popup goes (notifMorph turns
        // false); if it was hovered at that moment it never fires hovered=false,
        // leaving `held` true and freezing every *future* popup's countdown.
        if (root.active.length === 0)
            root.held = false;
    }
    // Closing a popup locally, even with X, keeps it in history.
    // We deliberately do NOT call Notification.dismiss()/expire() here — in
    // Quickshell those *destroy* the notification (untracking it), which would wipe
    // the history copy too; the trade-off is the sending app isn't told it closed.
    function closePopup(n) {
        if (!n) return;
        root.drop(n);   // remove from the popup stack; the tracked history copy stays
        if (n.whenClosed) n.whenClosed();
    }
    function dismiss(n)   { root.closePopup(n); }   // X on a popup
    function expireOne(n) { root.closePopup(n); }   // a countdown elapsed
    // dismiss the whole active popup deck at once (history is kept, like the X)
    // `byShare`: a screen share hides them, nobody closed them.
    function dismissAll(byShare) {
        const closed = root.active;
        root.active = [];
        root.remaining = {};
        root.held = false;
        if (!byShare)
            for (const n of closed) if (n && n.whenClosed) n.whenClosed();
    }
    function hold(v) {                                // hover: pause + reset every countdown
        root.held = v;
        if (v) {
            for (const n of root.active) root.remaining[n.id] = root.timeoutFor(n);
            root.tick++;
        }
    }

    // Drop the popup before invoking. A non-resident action can synchronously
    // remove the notification and its delegate. Resident actions keep their row.
    function invoke(n, action) {
        if (!n || !action) return;
        root.drop(n);
        action.invoke();
    }

    function forget(n) {
        if (n) n.tracked = false;
    }
    function clearAll() {
        root.dismissAll();
        forgetMany(root.server.trackedNotifications.values);
        if (settings) settings.orbitLater = [];
    }
    function clearGroup(g) {
        if (g && g.items) forgetMany(g.items);
    }
    // Reconcile a bulk clear once, before control returns to the event loop.
    property var batchRemoved: null
    function forgetMany(items) {
        const removed = new Set();
        batchRemoved = removed;
        try {
            for (const n of items.slice()) forget(n);
        } finally {
            batchRemoved = null;
            if (removed.size) retire(removed);
        }
    }
    function retire(ids) {
        root.rebuild();
        if (!settings || !savedKeys.length) return;
        const keep = savedKeys.filter(key => !ids.has(key.split(":", 1)[0]));
        if (keep.length !== savedKeys.length) settings.orbitLater = keep;
    }

    // trackedNotificationsChanged only observes replacement of the model.
    // Watch removals on the model itself, while the departing object is still
    // valid. A closed notification cannot be kept as a live QObject in history.
    readonly property Connections removals: Connections {
        target: root.server.trackedNotifications
        function onObjectRemovedPost(n, index) {
            root.drop(n);
            delete root.stamps[n.id];
            const id = String(n.id);
            if (root.batchRemoved) root.batchRemoved.add(id);
            else root.retire(new Set([id]));
        }
    }

    // ---- grouped history: by app, newest-first within a group, group ordered by
    //      its newest item, so a fresh notification floats its app to the top ----
    property var grouped: []
    // `extra` is an optional just-arrived notification: setting `tracked=true` adds
    // it to the server model *without* emitting trackedNotificationsChanged AND its
    // `values` list may not include it yet on the same tick, so a plain rebuild at
    // arrival would omit it and the resting strip / badge / history would go stale
    // until something later forced another rebuild (e.g. opening the history pane).
    // Splicing `extra` in makes the arrival reflect immediately and deterministically
    // (deduped by id; a later rebuild from a settled `values` yields the same set).
    function rebuild(extra) {
        const vals = root.server.trackedNotifications ? root.server.trackedNotifications.values : [];
        const list = vals.slice();
        if (extra && extra.tracked && !list.some(x => x && x.id === extra.id))
            list.push(extra);
        const ts = id => root.stamps[id] || 0;
        const by = {}, order = [];
        for (const n of list) {
            // a just-forgotten notification can still appear in `values` for one
            // cycle (emptied of content) while it is being destroyed — skip it so
            // history never shows a contentless card.
            if (!n || !n.tracked) continue;
            const k = n.appName || "Unknown";
            if (!by[k]) { by[k] = { app: k, items: [] }; order.push(k); }
            by[k].items.push(n);
        }
        for (const k of order) by[k].items.sort((x, y) => ts(y.id) - ts(x.id));
        const gs = order.map(k => by[k]);
        gs.sort((g1, g2) => ts(g2.items[0].id) - ts(g1.items[0].id));
        root.grouped = gs;
    }
    // total un-cleared notifications in history (sum across app groups); drives the
    // collapsed-pill unread dot and the status-switcher notifications badge.
    readonly property int unreadCount: {
        let c = 0;
        for (const g of root.grouped) c += g.items.length;
        return c;
    }
    readonly property Connections rebuilder: Connections {
        target: root.server
        function onTrackedNotificationsChanged() { root.rebuild(); }
    }
    Component.onCompleted: root.rebuild()

    function relTime(id) {
        const t = root.stamps[id]; if (!t) return "";
        let s = Math.floor((root.nowMs - t) / 1000); if (s < 0) s = 0;
        if (s < 60) return "now";
        const m = Math.floor(s / 60); if (m < 60) return m + "m ago";
        const h = Math.floor(m / 60); if (h < 24) return h + "h ago";
        return Math.floor(h / 24) + "d ago";
    }
}
