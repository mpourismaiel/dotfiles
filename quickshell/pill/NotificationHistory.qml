pragma ComponentBehavior: Bound
// NotificationHistory.qml — newest-first Inbox and Later, opened from the dock
// or the notifications IPC shortcut. Clear new leaves saved entries alone.
//
// Keyboard triage (the pane grabs the keyboard when open — see init.qml
// `grabsKeyboard`): the pane keeps ONE flat selection across all groups (`sel`,
// -1 = nothing focused). Up/Down move the selection; Left/Right focus the selected
// card's action buttons (`actionSel`, -1 = none, the default); Enter triggers the
// focused action, or — with no action focused — opens the notification (its
// `default` action, exactly like clicking the card); `i` focuses the inline-reply
// field (Telegram &c.); `x`/Delete forget the selected card. Escape steps back one
// level: an focused action/reply first returns focus to the card, then a second
// Escape (card or nothing focused) closes the pane. While the reply field holds
// focus the letter/Delete keys type into it (they never reach this handler).
import QtQuick
import QtQuick.Layouts

Item {
    id: root
    required property var theme
    required property var notifs
    property bool later: false
    signal closeRequested()
    signal sectionRequested(bool keep)
    signal togglePrivacy()
    implicitHeight: Math.min(theme.orbitClockBody, headings.height + groupsCol.implicitHeight + theme.orbitGap)
    onLaterChanged: sel = -1

    // The server updates history even while this pane is closed.
    Component.onCompleted: keyHandler.forceActiveFocus()

    // ---- keyboard navigation state ------------------------------------------
    // A single index walks the visible section in display order.
    readonly property var flat: notifs.privateMode ? [] : later ? notifs.saved : notifs.inbox
    property int sel: -1                    // index into `flat`; -1 = nothing focused
    property int actionSel: -1              // index into selActions; -1 = none (default)
    property bool replyFocused: false       // the selected card's reply field has focus
    readonly property var selNotif: (root.sel >= 0 && root.sel < root.flat.length) ? root.flat[root.sel] : null
    onSelNotifChanged: {
        root.actionSel = -1;
        if (root.replyFocused) {
            root.replyFocused = false;
            keyHandler.forceActiveFocus();
        }
    }
    // the selected card's non-default actions (Left/Right walk these; Enter fires one)
    readonly property var selActions: {
        const n = root.selNotif;
        if (!n) return [];
        return (n.actions || []).filter(a => a && a.identifier !== "default");
    }

    // move the selection (d = ±1); a fresh move drops any focused action
    function moveSel(d) {
        const n = root.flat.length;
        if (n === 0) { root.sel = -1; return; }
        let i = root.sel < 0 ? 0 : Math.max(0, Math.min(n - 1, root.sel + d));
        root.sel = i;
        root.actionSel = -1;
    }
    // Enter uses the same invocation path as the card and its buttons.
    function activateSel() {
        const n = root.selNotif;
        if (!n) return;
        if (root.actionSel >= 0) {
            root.notifs.invoke(n, root.selActions[root.actionSel]);
            return;
        }
        for (const a of (n.actions || []))
            if (a && a.identifier === "default") { root.notifs.invoke(n, a); return; }
    }
    // x / Delete: forget the selected card; keep the selection on the same slot
    // (now the next card) so repeated presses clear down the list.
    function deleteSel() {
        const n = root.selNotif;
        if (!n) return;
        const at = root.sel;
        root.actionSel = -1;
        root.notifs.forget(n);              // rebuilds `grouped` synchronously
        root.sel = root.flat.length === 0 ? -1 : Math.min(at, root.flat.length - 1);
    }
    // keep the selected card scrolled into view inside the Flickable
    function ensureVisible(item) {
        if (!item) return;
        const p = item.mapToItem(groupsCol, 0, 0);
        const top = p.y;
        const bot = top + item.height;
        if (top < flick.contentY)
            flick.contentY = top;
        else if (bot > flick.contentY + flick.height)
            flick.contentY = Math.max(0, bot - flick.height);
    }

    // the always-focused key sink for the pane (a plain Item is transparent to the
    // mouse, so the cards' own click handlers still work). Focus returns here when a
    // reply field is escaped. Letter/Delete keys only reach here while no reply field
    // holds focus — so they can't clobber a reply mid-typing.
    Item {
        id: keyHandler
        anchors.fill: parent
        focus: true
        Keys.onPressed: (event) => {
            if (event.key === Qt.Key_Escape) {
                if (root.actionSel >= 0) root.actionSel = -1;   // action -> card
                else root.closeRequested();                     // card/none -> close
                event.accepted = true;
            } else if (event.key === Qt.Key_Down) {
                root.moveSel(1); event.accepted = true;
            } else if (event.key === Qt.Key_Up) {
                root.moveSel(-1); event.accepted = true;
            } else if (event.key === Qt.Key_Left) {
                if (root.selNotif) { root.actionSel = Math.max(-1, root.actionSel - 1); event.accepted = true; }
            } else if (event.key === Qt.Key_Right) {
                const c = root.selActions.length;
                if (root.selNotif && c > 0) { root.actionSel = Math.min(c - 1, root.actionSel + 1); event.accepted = true; }
            } else if (event.key === Qt.Key_Return || event.key === Qt.Key_Enter) {
                root.activateSel(); event.accepted = true;
            } else if (event.key === Qt.Key_I) {
                if (root.selNotif && root.selNotif.hasInlineReply) { root.replyFocused = true; event.accepted = true; }
            } else if (event.key === Qt.Key_S && root.selNotif) {
                root.notifs.toggleSaved(root.selNotif);
                event.accepted = true;
            } else if (event.key === Qt.Key_Tab) {
                root.sectionRequested(!root.later);
                event.accepted = true;
            } else if (event.key === Qt.Key_X || event.key === Qt.Key_Delete) {
                root.deleteSel(); event.accepted = true;
            }
        }
    }

    ColumnLayout {
        id: headings
        width: parent.width
        spacing: root.theme.orbitGapWide
        OrbitHeader {
            Layout.fillWidth: true
            theme: root.theme
            title: root.later ? "Later" : "Notifications"
            onClose: root.closeRequested()
        }
        RowLayout {
            visible: !root.later
            Layout.fillWidth: true
            spacing: root.theme.orbitGap
            OrbitButton {
                Layout.fillWidth: true
                theme: root.theme
                label: "Quiet"
                icon: "moon"
                checked: root.notifs.dnd
                onTriggered: root.notifs.dnd = !root.notifs.dnd
            }
            OrbitButton {
                Layout.fillWidth: true
                theme: root.theme
                label: "Privacy"
                icon: "lock"
                checked: root.notifs.privateMode
                onTriggered: root.togglePrivacy()
            }
        }
        Text {
            visible: !root.later && root.notifs.screenShare
            text: "For this share only · " + (root.notifs.dnd ? "Popups silenced" : "Popups allowed")
                  + " · " + (root.notifs.privateMode ? "Details hidden" : "Details visible")
            font.family: root.theme.orbitSans
            font.pixelSize: root.theme.orbitSmall
            color: root.theme.textDim
        }
        RowLayout {
            Layout.fillWidth: true
            spacing: root.theme.orbitGap
            OrbitButton { theme: root.theme; label: "New · " + root.notifs.newCount; checked: !root.later; onTriggered: if (root.later) root.sectionRequested(false) }
            OrbitButton { theme: root.theme; label: "Later · " + root.notifs.savedCount; icon: "bookmark"; checked: root.later; onTriggered: if (!root.later) root.sectionRequested(true) }
            Item { Layout.fillWidth: true }
            OrbitButton { visible: !root.later && root.notifs.newCount > 0; theme: root.theme; label: "Clear new"; quiet: true; onTriggered: { root.sel = -1; root.notifs.clearNew(); } }
        }
    }

    Flickable {
        id: flick
        anchors.top: headings.bottom
        anchors.topMargin: root.theme.orbitGap
        anchors.bottom: parent.bottom
        width: parent.width
        contentHeight: groupsCol.implicitHeight
        clip: true
        boundsBehavior: Flickable.StopAtBounds
        Column {
            id: groupsCol
            width: parent.width
            spacing: root.theme.orbitGap
            Repeater {
                // Never pass a list of borrowed QObject pointers to Repeater.
                // Qt reads each metaobject before any delegate guard can run.
                model: root.flat.length
                NotificationView {
                    id: card
                    required property int index
                    width: groupsCol.width
                    theme: root.theme
                    notifs: root.notifs
                    notification: root.flat[index] ?? null
                    visible: !!notification
                    inHistory: true
                    selected: root.sel === index && !!notification
                    focusedAction: selected ? root.actionSel : -1
                    replyActive: selected && root.replyFocused
                    onReplyEscaped: {
                        root.replyFocused = false;
                        keyHandler.forceActiveFocus();
                    }
                    onCardClicked: root.sel = index
                    onSelectedChanged: if (selected) root.ensureVisible(card)
                }
            }
            Rectangle {
                visible: !root.flat.length
                width: parent.width
                height: emptyMessage.implicitHeight + root.theme.orbitPad * 2
                radius: root.theme.orbitCard
                color: root.theme.row
                Column {
                    id: emptyMessage
                    width: parent.width
                    anchors.centerIn: parent
                    spacing: root.theme.orbitGapWide
                    OrbitIcon {
                        theme: root.theme
                        name: root.notifs.privateMode ? "lock" : root.later ? "bookmark" : "inbox"
                        color: root.theme.accent
                        size: root.theme.orbitToolIcon
                        anchors.horizontalCenter: parent.horizontalCenter
                    }
                    Text {
                        width: parent.width
                        text: root.notifs.privateMode ? "Details hidden" : root.later ? "Nothing saved yet" : "All caught up"
                        color: root.theme.text
                        font.family: root.theme.orbitSans
                        font.pixelSize: root.theme.orbitText
                        font.weight: Font.DemiBold
                        horizontalAlignment: Text.AlignHCenter
                    }
                }
            }
        }
    }
}
