pragma ComponentBehavior: Bound
// UsageState.qml — the usage record and the habits found in it (usagebridge.py).
// Instantiated once in init.qml and shared with WebPill, HabitMenu and the card.
//
// Off unless Settings → Habit Tracker → "Find habits" is on; then, and only then, the
// bridge runs. This object tells it which app is in front, whether someone is at the
// computer, and which pages and controls of the pill are used. usage.js strips every value
// first. The bridge writes the rows, looks for habits once a day and says when a card is
// due. init.qml shows that card and HabitMenu lists what was found. Nothing here writes to
// habiq: only the Create button of AddHabitDialog does.
import QtQuick
import Quickshell
import Quickshell.Io
import Quickshell.Services.Pipewire
import Quickshell.Wayland
import "usage.js" as Usage

Scope {
    id: root
    property bool enabled: false
    property string app: ""                // the app in front, "" when none is
    property var habits: null              // HabitState: a habit that exists is not suggested
    property bool blocked: true            // private, quiet, a meeting, …: no card now
    property bool privateMode: false       // no controls are written and no hints shown

    property var hints: []                 // [{id, name, why}]
    property bool here: false              // someone is there: WebPill.qml may ask about a suggestion
    signal card(var what)                  // {title, text}: show it until it is answered
    signal drop()                          // take it down again

    // DEMO=true is for recordings with made-up data, so nothing is written.
    readonly property bool on: enabled && !Quickshell.env("DEMO")
    readonly property bool calling: on && (Pipewire.nodes ? Pipewire.nodes.values : []).some(n => Usage.isCall(n.properties))
    readonly property var names: {         // null until habiq has answered: the card waits for it
        if (!habits || !habits.known || !habits.report || habits.error) return null;
        const out = [];
        for (const h of habits.habits) out.push(h.name || h.id, h.id);
        return out;
    }

    function say(line) { if (bridge.running) bridge.write(JSON.stringify(line) + "\n"); }
    function page(name, bar) { say({ page: name, from: bar }); }
    function action(name, value, control) {
        const row = privateMode ? null : Usage.action(name, value, control);
        if (row) say(row);
    }
    // Tasks and meetings of the web pages: only what was done and how far from its day.
    function entries(before, after) {
        if (!on) return;
        for (const row of Usage.changes(before, after, Qt.formatDate(new Date(), "yyyy-MM-dd"))) say(row);
    }
    function shown() { say({ shown: true }); }
    function answered() { say({ answered: true }); }
    function dismiss(id) {
        hints = hints.filter(h => h.id !== id);
        say({ dismiss: id });
    }

    onAppChanged: say({ app: app })
    onCallingChanged: say({ mic: calling })
    onNamesChanged: say({ names: names })
    onBlockedChanged: say({ blocked: blocked })
    onOnChanged: if (!on) { hints = []; drop(); }

    // KWin tells when nothing was touched for this long. 300 is AWAY in usagebridge.py. A
    // video that keeps the screen on is not use, so its wish to do so does not count here.
    IdleMonitor {
        id: idle
        enabled: root.on
        timeout: 300
        respectInhibitors: false
        onIsIdleChanged: root.say({ idle: isIdle })
    }
    IdleMonitor {
        id: away
        enabled: root.on
        timeout: 60
        respectInhibitors: false
        onIsIdleChanged: root.say({ away: isIdle })
    }

    Process {
        id: bridge
        running: root.on
        command: ["python3", Quickshell.shellPath("usagebridge.py"), Quickshell.stateDir + "/usage"]
        stdinEnabled: true
        onStarted: {
            root.say({ app: root.app, idle: idle.isIdle, mic: root.calling });
            root.say({ away: away.isIdle, names: root.names, blocked: root.blocked });
        }
        stdout: SplitParser {
            onRead: line => {
                let said;
                try { said = JSON.parse(line); } catch (e) { return; }
                if (said.hints) root.hints = said.hints;
                if (said.card) root.card(said.card);
                if (said.drop) root.drop();
                if ("here" in said) root.here = said.here === true;
            }
        }
        stderr: SplitParser { onRead: line => console.info(line) }
        onExited: { root.here = false; if (root.on) again.restart(); }
    }
    // It ended by itself, and the binding of `running` does not start it again.
    Timer { id: again; interval: 60000; onTriggered: bridge.running = Qt.binding(() => root.on) }
}
