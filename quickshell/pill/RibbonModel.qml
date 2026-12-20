// RibbonModel.qml — shared, arrival-ordered system feedback for every screen.
// A closing slot stays in the model through its animation so a quick repeat
// can reverse the exit without creating another copy of the control.
pragma ComponentBehavior: Bound
import QtQuick

ListModel {
    id: root
    required property var theme

    readonly property Timer expiry: Timer {
        onTriggered: {
            const now = Date.now();
            for (let i = root.count - 1; i >= 0; --i) {
                const entry = root.get(i);
                if (entry.until > now) continue;
                if (entry.closing) root.remove(i);
                else root.retire(i, now);
            }
            root.schedule();
        }
    }

    function schedule() {
        if (!count) {
            expiry.stop();
            return;
        }
        let next = get(0).until;
        for (let i = 1; i < count; ++i) next = Math.min(next, get(i).until);
        expiry.interval = Math.max(1, next - Date.now());
        expiry.restart();
    }

    function retire(index, now) {
        if (theme.orbitFeedbackExit === 0) remove(index);
        else set(index, { closing: true, until: now + theme.orbitFeedbackExit });
    }

    function show(kind, icon, label, options) {
        const now = Date.now();
        const data = {
            kind: kind, icon: icon, label: label, previous: options?.previous ?? "",
            percent: options?.percent ?? -1, muted: options?.muted ?? false,
            desktopCount: options?.desktopCount ?? 0, desktopIndex: options?.desktopIndex ?? -1,
            closing: false, until: now + theme.orbitFeedbackHold
        };
        let match = -1, oldest = -1, live = 0;
        for (let i = 0; i < count; ++i) {
            const entry = get(i);
            if (entry.kind === kind) match = i;
            if (entry.closing) continue;
            ++live;
            if (oldest < 0 || entry.until < get(oldest).until) oldest = i;
        }
        // Refreshing a held control never moves it ahead of its neighbours.
        // At capacity retire the least recently updated one, even if a
        // previously closing control comes back before its animation ends.
        const adding = match < 0 || get(match).closing;
        if (match < 0) append(data);
        else set(match, data);
        if (adding && live >= theme.orbitFeedbackLimit) retire(oldest, now);
        schedule();
    }
}
