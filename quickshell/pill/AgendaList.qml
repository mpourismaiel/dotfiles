// AgendaList.qml — the same daily events, deadlines and look-ahead in Clock and Agenda.
pragma ComponentBehavior: Bound
import QtQuick

Column {
    id: root
    required property var theme
    required property var org
    required property var cal
    required property date now
    property bool keyboardMode: false
    property int selected: 0
    signal opened()
    signal revealItem(Item row)
    spacing: theme.orbitGap

    readonly property string today: Qt.formatDate(now, "yyyy-MM-dd")
    readonly property string tomorrow: {
        const date = new Date(now.getTime());
        date.setDate(date.getDate() + 1);
        return Qt.formatDate(date, "yyyy-MM-dd");
    }
    readonly property var overdue: org?.lateItems || []
    readonly property var due: org?.todayItems || []
    readonly property var upcoming: org?.aheadItems || []
    readonly property var priority: upcoming.filter(task => task.priority === "A")
    readonly property var nextDay: upcoming.filter(task => task.delta === 1 && task.priority !== "A")
    readonly property var tasks: overdue.concat(due, priority, nextDay)
    readonly property var events: cal?.dayEvents(today) || []
    readonly property var tomorrowEvents: cal?.dayEvents(tomorrow) || []
    readonly property bool empty: !tasks.length && !events.length && !tomorrowEvents.length

    onTasksChanged: selected = Math.min(selected, Math.max(0, tasks.length - 1))
    function toggle(task) {
        if (task?.file) org.toggleDone(task.file, task.pos);
    }
    function openTask(task) {
        if (!task?.file) return;
        org.gotoItem(task.file, task.pos);
        opened();
    }
    component Task: AgendaTask {
        id: task
        required property int index
        required property var modelData
        required property int offset
        width: root.width
        theme: root.theme
        entry: modelData
        selected: root.keyboardMode && root.selected === offset + index
        onSelectedChanged: if (selected) root.revealItem(task)
        onToggle: root.toggle(entry)
        onOpen: root.openTask(entry)
        HoverHandler {
            onHoveredChanged: if (hovered && root.keyboardMode) root.selected = task.offset + task.index
        }
    }
    component Event: EventCard {
        theme: root.theme
        width: root.width
        nowMs: root.now.getTime()
        showAccount: (root.cal?.accounts?.length || 0) > 1
    }
    component Heading: AgendaSection {
        theme: root.theme
        width: root.width
        visible: count > 0
    }

    Heading { title: "Overdue"; count: root.overdue.length; ink: root.theme.orbitLive }
    Repeater {
        model: root.overdue
        Task { offset: 0 }
    }
    Heading { title: "Today"; count: root.events.length + root.due.length }
    Repeater { model: root.events; Event {} }
    Repeater {
        model: root.due
        Task { offset: root.overdue.length }
    }
    Heading { title: "Upcoming priorities"; count: root.priority.length }
    Repeater {
        model: root.priority
        Task { offset: root.overdue.length + root.due.length }
    }
    Heading { title: "Tomorrow"; count: root.tomorrowEvents.length + root.nextDay.length }
    Repeater { model: root.tomorrowEvents; Event { dimmed: true } }
    Repeater {
        model: root.nextDay
        Task { offset: root.overdue.length + root.due.length + root.priority.length }
    }
    Text {
        visible: root.empty
        width: root.width
        topPadding: root.theme.orbitGapWide
        bottomPadding: topPadding
        horizontalAlignment: Text.AlignHCenter
        text: "Nothing scheduled for today or tomorrow."
        color: root.theme.textDim
        font.family: root.theme.orbitSans
        font.pixelSize: root.theme.orbitText
    }
}
