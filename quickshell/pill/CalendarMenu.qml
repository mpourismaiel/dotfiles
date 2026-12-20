// CalendarMenu.qml — Gregorian and Shamsi month grid with the selected day's
// events, Org tasks, finance entries and forecast actions.
pragma ComponentBehavior: Bound
import QtQuick
import QtQuick.Layouts

Item {
    id: root
    required property var theme
    property var org                          // OrgAgenda state (may be null)
    property var fin                          // FinanceState (may be null)
    property var cal                          // CalendarEvents state (may be null)
    property var habits                       // HabitState (may be null)
    property bool canGoBack: false
    signal backRequested()
    signal closeRequested()
    signal financeRequested()                 // header wallet button → finance menu
    signal habitsRequested()                  // header plant button → habit tracker

    // ---- view state ----
    property string primary: "greg"           // "greg" | "shamsi" — which calendar drives the grid
    property int gY: 2026                      // Gregorian view year / month (1-12)
    property int gM: 1
    property int jY: 1405                      // Jalaali view year / month (1-12)
    property int jM: 1
    property string selKey: ""                 // selected day, "YYYY-MM-DD" (Gregorian)
    property string todayKey: ""
    property double nowMs: Date.now()           // wall-clock for the imminent-event banner (ticked below)

    implicitHeight: theme.orbitCalendarHeight - theme.orbitPad * 2
    readonly property real gap: theme.orbitGapWide
    readonly property bool narrow: width < theme.orbitDayWidth * 2 - theme.orbitControl
    readonly property real gridTop: theme.orbitControl + gap
    readonly property real gridHeight: Math.max(0, height - gridTop)
    readonly property real cellWidth: Math.max(0, (grid.width - theme.orbitWeekWidth) / 7)
    readonly property real cellHeight: Math.max(0, (grid.height - theme.orbitControl) / 6)

    // ---- calendar labels ----
    readonly property var gMonths: ["January","February","March","April","May","June","July","August","September","October","November","December"]
    readonly property var gWeekdays: ["Sunday","Monday","Tuesday","Wednesday","Thursday","Friday","Saturday"]
    readonly property var jMonths: ["Farvardin","Ordibehesht","Khordad","Tir","Mordad","Shahrivar","Mehr","Aban","Azar","Dey","Bahman","Esfand"]
    readonly property var jWeekdays: ["Yekshanbeh","Doshanbeh","Seshanbeh","Chaharshanbeh","Panjshanbeh","Jomeh","Shanbeh"]
    // weekday column headers, ordered per the primary calendar's week start
    readonly property var weekLabels: root.primary === "shamsi"
        ? ["Sat","Sun","Mon","Tue","Wed","Thu","Fri"]
        : ["Sun","Mon","Tue","Wed","Thu","Fri","Sat"]

    // ================= Jalaali conversion (compact jalaali-js) =================
    function _div(a, b) { return ~~(a / b); }
    function _mod(a, b) { return a - ~~(a / b) * b; }
    function g2d(gy, gm, gd) {
        var d = _div((gy + _div(gm - 8, 6) + 100100) * 1461, 4)
              + _div(153 * _mod(gm + 9, 12) + 2, 5) + gd - 34840408;
        d = d - _div(_div(gy + 100100 + _div(gm - 8, 6), 100) * 3, 4) + 752;
        return d;
    }
    function d2g(jdn) {
        var j = 4 * jdn + 139361631;
        j = j + _div(_div(4 * jdn + 183187720, 146097) * 3, 4) * 4 - 3908;
        var i = _div(_mod(j, 1461), 4) * 5 + 308;
        var gd = _div(_mod(i, 153), 5) + 1;
        var gm = _mod(_div(i, 153), 12) + 1;
        var gy = _div(j, 1461) - 100100 + _div(8 - gm, 6);
        return { gy: gy, gm: gm, gd: gd };
    }
    function jalCal(jy) {
        var breaks = [-61,9,38,199,426,686,756,818,1111,1181,1210,1635,2060,2097,2192,2262,2324,2394,2456,3178];
        var bl = breaks.length, gy = jy + 621, leapJ = -14, jp = breaks[0];
        var jm = 0, jump = 0, leap, leapG, march, n, i;
        for (i = 1; i < bl; i += 1) {
            jm = breaks[i];
            jump = jm - jp;
            if (jy < jm) break;
            leapJ = leapJ + _div(jump, 33) * 8 + _div(_mod(jump, 33), 4);
            jp = jm;
        }
        n = jy - jp;
        leapJ = leapJ + _div(n, 33) * 8 + _div(_mod(n, 33) + 3, 4);
        if (_mod(jump, 33) === 4 && jump - n === 4) leapJ += 1;
        leapG = _div(gy, 4) - _div((_div(gy, 100) + 1) * 3, 4) - 150;
        march = 20 + leapJ - leapG;
        if (jump - n < 6) n = n - jump + _div(jump + 4, 33) * 33;
        leap = _mod(_mod(n + 1, 33) - 1, 4);
        if (leap === -1) leap = 4;
        return { leap: leap, gy: gy, march: march };
    }
    function jIsLeap(jy) { return jalCal(jy).leap === 0; }
    function jMonthLen(jy, jm) { return jm <= 6 ? 31 : (jm <= 11 ? 30 : (jIsLeap(jy) ? 30 : 29)); }
    function toJalaali(gy, gm, gd) {
        var jdn = g2d(gy, gm, gd);
        var gyy = d2g(jdn).gy, jy = gyy - 621, r = jalCal(jy);
        var jdn1f = g2d(gyy, 3, r.march), jd, jm, k = jdn - jdn1f;
        if (k >= 0) {
            if (k <= 185) return { jy: jy, jm: 1 + _div(k, 31), jd: _mod(k, 31) + 1 };
            k -= 186;
        } else {
            jy -= 1; k += 179;
            if (r.leap === 1) k += 1;
        }
        jm = 7 + _div(k, 30);
        jd = _mod(k, 30) + 1;
        return { jy: jy, jm: jm, jd: jd };
    }
    function toGregorian(jy, jm, jd) {
        var r = jalCal(jy);
        var jdn = g2d(r.gy, 3, r.march) + (jm - 1) * 31 - _div(jm, 7) * (jm - 7) + jd - 1;
        return d2g(jdn);
    }

    // ================= helpers =================
    function pad2(n) { return n < 10 ? "0" + n : "" + n; }
    function dateKey(y, m, d) { return y + "-" + pad2(m) + "-" + pad2(d); }
    function isoWeek(y, m, d) {
        var t = new Date(Date.UTC(y, m - 1, d));
        var day = (t.getUTCDay() + 6) % 7;             // Mon=0
        t.setUTCDate(t.getUTCDate() - day + 3);        // to this week's Thursday
        var firstThu = new Date(Date.UTC(t.getUTCFullYear(), 0, 4));
        var fday = (firstThu.getUTCDay() + 6) % 7;
        firstThu.setUTCDate(firstThu.getUTCDate() - fday + 3);
        return 1 + Math.round((t - firstThu) / (7 * 86400000));
    }
    function shamsiWeek(jy, jm, jd) {
        var doy = jd;
        for (var m = 1; m < jm; m++) doy += jMonthLen(jy, m);
        return Math.floor((doy - 1) / 7) + 1;
    }

    // ---- build the 42-cell grid + 6 week numbers for the current view ----
    readonly property var view: {
        var isSh = root.primary === "shamsi";
        var first;                                     // first day of the shown month, as a JS Date
        if (isSh) {
            var g = root.toGregorian(root.jY, root.jM, 1);
            first = new Date(g.gy, g.gm - 1, g.gd);
        } else {
            first = new Date(root.gY, root.gM - 1, 1);
        }
        var wd = first.getDay();                       // 0 Sun .. 6 Sat
        var offset = isSh ? (wd + 1) % 7 : wd;         // Shamsi weeks start Saturday
        var start = new Date(first);
        start.setDate(start.getDate() - offset);
        var cells = [];
        for (var i = 0; i < 42; i++) {
            var dt = new Date(start);
            dt.setDate(dt.getDate() + i);
            var gy = dt.getFullYear(), gm = dt.getMonth() + 1, gd = dt.getDate();
            var j = root.toJalaali(gy, gm, gd);
            var inMonth = isSh ? (j.jm === root.jM && j.jy === root.jY) : (gm === root.gM && gy === root.gY);
            cells.push({
                gy: gy, gm: gm, gd: gd, jy: j.jy, jm: j.jm, jd: j.jd,
                key: root.dateKey(gy, gm, gd), inMonth: inMonth,
                primaryDay: isSh ? j.jd : gd, subDay: isSh ? gd : j.jd
            });
        }
        var weekNos = [];
        for (var r = 0; r < 6; r++) {
            var c = cells[r * 7 + 1];                  // the row's Monday / second cell
            weekNos.push(isSh ? root.shamsiWeek(c.jy, c.jm, c.jd) : root.isoWeek(c.gy, c.gm, c.gd));
        }
        return { cells: cells, weekNos: weekNos };
    }

    readonly property string title: root.primary === "shamsi"
        ? (root.jMonths[root.jM - 1] + " " + root.jY)
        : (root.gMonths[root.gM - 1] + " " + root.gY)

    // index of a "YYYY-MM-DD" key within the current 42 cells, or -1
    function idxOf(key) {
        var c = root.view.cells;
        for (var i = 0; i < c.length; i++) if (c[i].key === key) return i;
        return -1;
    }
    readonly property int selIdx: root.idxOf(root.selKey)
    readonly property int todayIdx: root.idxOf(root.todayKey)

    // selected day, broken out for the detail panel
    readonly property var sel: {
        var p = root.selKey.split("-");
        var y = +p[0], m = +p[1], d = +p[2];
        var dt = new Date(y, m - 1, d);
        var j = root.toJalaali(y, m, d);
        return { y: y, m: m, d: d, dow: dt.getDay(), jy: j.jy, jm: j.jm, jd: j.jd };
    }

    // ================= actions =================
    function select(key) {
        root.selKey = key;
        agenda.contentY = 0;
        if (root.org) root.org.loadDay(key);
        if (root.fin) root.fin.loadDay(key);
    }
    // the selected day's forecast occurrences (from the range already loaded for
    // the dots, so the list always matches them). Empty under privacy.
    readonly property var selForecast: (root.showFin && root.selKey)
        ? root.fin.forecastForDay(root.selKey) : []
    // hand a forecast occurrence to the finance menu's add form, prefilled, so
    // the user can confirm/adjust it into a real transaction.
    function confirmForecast(item) {
        if (!root.fin) return;
        root.fin.pendingPrefill = {
            date: root.selKey,
            description: item.description,
            amount: item.amount,
            currency: item.currency,
            kind: item.kind === "income" ? "income" : "expense",
            account: item.account || "",
            asset: item.asset || "assets:cash"
        };
        root.financeRequested();
    }
    // select a grid cell; if it's a leading/trailing day of an adjacent month,
    // page to that month (with the slide animation) so the selection stays framed
    function pickCell(c) {
        root.select(c.key);
        if (c.inMonth) return;
        var delta = root.primary === "shamsi"
            ? ((c.jy * 12 + c.jm) < (root.jY * 12 + root.jM) ? -1 : 1)
            : ((c.gy * 12 + c.gm) < (root.gY * 12 + root.gM) ? -1 : 1);
        root.shiftMonth(delta);
    }
    function shiftMonth(delta) {
        if (root.primary === "shamsi") {
            var m = root.jM + delta, y = root.jY;
            if (m > 12) { m = 1; y += 1; } else if (m < 1) { m = 12; y -= 1; }
            root.jM = m; root.jY = y;
        } else {
            var gm = root.gM + delta, gy = root.gY;
            if (gm > 12) { gm = 1; gy += 1; } else if (gm < 1) { gm = 12; gy -= 1; }
            root.gM = gm; root.gY = gy;
        }
        slideT.x = delta * root.theme.orbitControl;
        gridWrap.opacity = 0;
        slideAnim.restart();
        root.loadRange();
    }
    function goToday() {
        var t = new Date();
        root.gY = t.getFullYear(); root.gM = t.getMonth() + 1;
        var j = root.toJalaali(root.gY, root.gM, t.getDate());
        root.jY = j.jy; root.jM = j.jm;
        root.todayKey = root.dateKey(root.gY, root.gM, t.getDate());
        root.select(root.todayKey);
        root.loadRange();
    }
    function toggleCalendar() {
        // keep the currently-selected day framed after the swap
        if (root.primary === "greg") {
            root.jY = root.sel.jy; root.jM = root.sel.jm;
            root.primary = "shamsi";
        } else {
            root.gY = root.sel.y; root.gM = root.sel.m;
            root.primary = "greg";
        }
        root.loadRange();
    }
    // ask Org (and finance) for the set of days-with-entries across the grid
    function loadRange() {
        var c = root.view.cells;
        if (root.org) root.org.loadRange(c[0].key, c[41].key);
        if (root.fin) {
            root.fin.loadRange(c[0].key, c[41].key);
            root.fin.loadForecastRange(c[0].key, c[41].key);
        }
        // Google Calendar events are cached in a window; only refetch when the
        // shown grid falls outside it (the hourly Timer keeps it fresh otherwise).
        if (root.cal) root.cal.ensureCovers(c[0].key, c[41].key);
    }
    // the selected day's Google Calendar events (client-side filter of the cache)
    readonly property var calEvents: (root.cal && root.selKey)
        ? root.cal.dayEvents(root.selKey) : []
    // hide every calendar signal (events + grid dots) while finance privacy / DND is
    // on — reusing the same effective privacy state the finance section respects.
    readonly property bool showCal: !!root.cal && !(root.fin && root.fin.privacy)
    // the org agenda hides under the same finance privacy / DND toggle (the eye),
    // so nothing personal shows while it's on — matching the finance + Google sections.
    // Also gated by the Org Agenda feature toggle (Settings): off → no org section.
    readonly property bool showOrg: !!root.org && root.org.enabled && !(root.fin && root.fin.privacy)
    // the finance section/dots need the Finance feature enabled (Settings) and
    // privacy off — the wallet header button and every finance signal key off this.
    readonly property bool showFin: !!root.fin && root.fin.enabled && !root.fin.privacy

    Component.onCompleted: goToday()
    Timer {
        interval: 20000
        running: true
        repeat: true
        onTriggered: {
            root.nowMs = Date.now();
            root.todayKey = Qt.formatDate(new Date(root.nowMs), "yyyy-MM-dd");
        }
    }

    // Dated entries lead, then active and completed undated items. Priority
    // breaks ties after completion status within each group.
    readonly property var dayTasks: {
        const items = root.showOrg ? (root.org.dayItems || []).slice() : [];
        const priority = { A: 3, B: 2, C: 1 };
        items.sort((a, b) => Number(!!b.dated) - Number(!!a.dated)
            || Number(!!a.done) - Number(!!b.done)
            || (priority[b.priority] || 0) - (priority[a.priority] || 0));
        return items;
    }
    readonly property string gregorian: sel.d + " " + gMonths[sel.m - 1] + " " + sel.y
    readonly property string shamsi: sel.jd + " " + jMonths[sel.jm - 1] + " " + sel.jy
    readonly property bool shamsiFirst: primary === "shamsi"

    OrbitHeader {
        id: header
        width: parent.width
        theme: root.theme
        title: root.title
        canGoBack: root.canGoBack
        onBack: root.backRequested()
        onClose: root.closeRequested()
        OrbitButton { theme: root.theme; icon: "left"; accessibleName: "Previous month"; onTriggered: root.shiftMonth(-1) }
        OrbitButton { theme: root.theme; label: "Today"; onTriggered: root.goToday() }
        OrbitButton { theme: root.theme; icon: "right"; accessibleName: "Next month"; onTriggered: root.shiftMonth(1) }
        Rectangle {
            visible: !root.narrow
            color: root.theme.row
            height: root.theme.orbitControl
            width: modes.implicitWidth
            radius: height / 2
            Row {
                id: modes
                OrbitButton {
                    theme: root.theme
                    label: "Gregorian"
                    quiet: true
                    tab: true
                    checked: !root.shamsiFirst
                    onTriggered: if (!checked) root.toggleCalendar()
                }
                OrbitButton {
                    theme: root.theme
                    label: "Shamsi"
                    quiet: true
                    tab: true
                    checked: root.shamsiFirst
                    onTriggered: if (!checked) root.toggleCalendar()
                }
            }
        }
        OrbitButton {
            visible: root.narrow
            theme: root.theme
            icon: "agenda"
            accessibleName: root.shamsiFirst ? "Switch to Gregorian" : "Switch to Shamsi"
            onTriggered: root.toggleCalendar()
        }
        OrbitButton { visible: !!root.habits?.enabled; theme: root.theme; icon: "plant"; accessibleName: "Habit tracker"; onTriggered: root.habitsRequested() }
        OrbitButton { visible: !!root.fin?.enabled; theme: root.theme; icon: "wallet"; accessibleName: "Finance"; onTriggered: root.financeRequested() }
    }

    Item {
        id: grid
        y: root.gridTop
        width: Math.max(0, root.width - detail.width - root.theme.orbitPad)
        height: root.gridHeight
        clip: true
        Row {
            x: root.theme.orbitWeekWidth
            Repeater {
                model: root.weekLabels
                Text {
                    required property string modelData
                    width: root.cellWidth
                    height: root.theme.orbitControl
                    text: modelData
                    color: root.theme.textDim
                    horizontalAlignment: Text.AlignHCenter
                    verticalAlignment: Text.AlignVCenter
                    font.family: root.theme.orbitSans
                    font.pixelSize: root.theme.orbitCaption
                    font.weight: Font.Medium
                }
            }
        }
        Item {
            id: gridWrap
            y: root.theme.orbitControl
            width: parent.width
            height: Math.max(0, parent.height - y)
            transform: Translate { id: slideT }
            ParallelAnimation {
                id: slideAnim
                NumberAnimation { target: slideT; property: "x"; to: 0; duration: root.theme.orbitAnimation; easing.type: Easing.OutCubic }
                NumberAnimation { target: gridWrap; property: "opacity"; to: 1; duration: root.theme.orbitHover }
            }
            Repeater {
                model: root.view.weekNos
                Text {
                    required property int index
                    required property int modelData
                    y: index * root.cellHeight
                    width: root.theme.orbitWeekWidth
                    height: root.cellHeight
                    text: modelData
                    color: root.theme.faint
                    font.family: root.theme.orbitSans
                    font.pixelSize: root.theme.orbitDateSmall
                    verticalAlignment: Text.AlignVCenter
                    horizontalAlignment: Text.AlignHCenter
                }
            }

            // Move one selection surface across the grid. The alternate date,
            // source dots and today's ring stay attached to their own cells.
            Rectangle {
                visible: root.selIdx >= 0
                x: root.theme.orbitWeekWidth + (root.selIdx % 7) * root.cellWidth + root.theme.orbitCalendarInset
                y: Math.floor(root.selIdx / 7) * root.cellHeight + root.theme.orbitCalendarInset
                width: Math.max(0, root.cellWidth - root.theme.orbitCalendarInset * 2)
                height: Math.max(0, root.cellHeight - root.theme.orbitCalendarInset * 2)
                radius: root.theme.orbitCard
                color: root.theme.accent
                Behavior on x { NumberAnimation { duration: root.theme.orbitHover; easing.type: Easing.OutCubic } }
                Behavior on y { NumberAnimation { duration: root.theme.orbitHover; easing.type: Easing.OutCubic } }
            }
            Repeater {
                model: root.view.cells
                Item {
                    id: cell
                    required property int index
                    required property var modelData
                    readonly property bool chosen: root.selIdx === index
                    readonly property bool today: root.todayIdx === index
                    readonly property bool tight: height < root.theme.orbitRowHeight + root.theme.orbitInset
                    x: root.theme.orbitWeekWidth + (index % 7) * root.cellWidth
                    y: Math.floor(index / 7) * root.cellHeight
                    width: root.cellWidth
                    height: root.cellHeight
                    opacity: modelData.inMonth || chosen || over.hovered ? 1 : 0.45
                    Accessible.role: Accessible.Button
                    Accessible.name: modelData.key
                    Accessible.onPressAction: root.pickCell(modelData)
                    Rectangle {
                        anchors.fill: parent
                        anchors.margins: root.theme.orbitCalendarInset
                        color: over.hovered && !cell.chosen ? root.theme.rowHi : "transparent"
                        radius: root.theme.orbitCard
                        border.width: cell.today && !cell.chosen ? 1 : 0
                        border.color: root.theme.accent
                        Behavior on color { ColorAnimation { duration: root.theme.orbitHover } }
                    }
                    Column {
                        anchors.centerIn: parent
                        anchors.verticalCenterOffset: -root.theme.orbitCalendarInset
                        Text {
                            anchors.horizontalCenter: parent.horizontalCenter
                            text: cell.modelData.primaryDay
                            color: cell.chosen ? root.theme.orbitLightInk : cell.today ? root.theme.accent : root.theme.text
                            font.family: root.theme.orbitSans
                            font.pixelSize: cell.tight ? root.theme.orbitText : root.theme.orbitDateSize
                            font.weight: Font.DemiBold
                        }
                        Text {
                            visible: !cell.tight
                            anchors.horizontalCenter: parent.horizontalCenter
                            text: cell.modelData.subDay
                            color: cell.chosen ? root.theme.orbitLightInk : root.theme.textDim
                            font.family: root.theme.orbitSans
                            font.pixelSize: root.theme.orbitDateSmall
                        }
                    }
                    component Marker: Rectangle {
                        required property color tint
                        property bool ring: false
                        width: root.theme.orbitDateDot
                        height: width
                        radius: width / 2
                        color: ring ? "transparent" : border.color
                        border.color: cell.chosen ? root.theme.orbitLightInk : tint
                        border.width: ring ? 1 : 0
                    }
                    Row {
                        anchors.horizontalCenter: parent.horizontalCenter
                        anchors.bottom: parent.bottom
                        anchors.bottomMargin: root.theme.orbitGap
                        spacing: root.theme.orbitCalendarInset
                        Marker {
                            visible: root.showOrg && root.org.hasItems(cell.modelData.key)
                            tint: root.showOrg && root.org.allDone(cell.modelData.key) ? root.theme.success : root.theme.accent
                        }
                        Marker { visible: root.showCal && root.cal.hasEvents(cell.modelData.key); tint: root.theme.event }
                        Marker { visible: root.showFin && root.fin.hasItems(cell.modelData.key); tint: root.theme.money }
                        Marker { visible: root.showFin && root.fin.hasForecast(cell.modelData.key); tint: root.theme.money; ring: true }
                    }
                    HoverHandler { id: over; cursorShape: Qt.PointingHandCursor }
                    TapHandler { onTapped: root.pickCell(cell.modelData) }
                }
            }
        }
    }

    Item {
        id: detail
        width: Math.min(root.theme.orbitDayWidth, root.width * 0.46)
        anchors.right: parent.right
        y: root.gridTop
        height: root.gridHeight
        OrbitDaylight {
            id: dateCard
            theme: root.theme
            width: parent.width
            height: root.theme.orbitDayHeight
            Column {
                x: root.theme.orbitButtonPad
                width: parent.width - x * 2
                anchors.verticalCenter: parent.verticalCenter
                spacing: root.theme.orbitCalendarInset
                Text {
                    text: root.shamsiFirst ? root.jWeekdays[root.sel.dow] : root.gWeekdays[root.sel.dow]
                    color: root.theme.orbitPaper
                    font.family: root.theme.orbitSans
                    font.pixelSize: root.theme.orbitCaption
                }
                Text {
                    width: parent.width
                    text: root.shamsiFirst ? root.shamsi : root.gregorian
                    elide: Text.ElideRight
                    color: root.theme.orbitPaper
                    font.family: root.theme.orbitSerif
                    font.pixelSize: root.theme.orbitCityTime
                }
                Text {
                    text: root.shamsiFirst ? root.gregorian : root.shamsi
                    color: root.theme.orbitPaper
                    font.family: root.theme.orbitSans
                    font.pixelSize: root.theme.orbitCaption
                }
            }
        }
        Flickable {
            id: agenda
            anchors.top: dateCard.bottom
            anchors.topMargin: root.theme.orbitGap
            anchors.bottom: parent.bottom
            width: parent.width
            contentHeight: entries.implicitHeight
            boundsBehavior: Flickable.StopAtBounds
            clip: true
            Column {
                id: entries
                width: agenda.width
                spacing: root.theme.orbitGap
                AgendaSection {
                    visible: root.showCal
                    theme: root.theme
                    width: parent.width
                    title: "Events"
                    count: root.calEvents.length
                    OrbitButton {
                        theme: root.theme
                        icon: "refresh"
                        quiet: true
                        accessibleName: "Refresh events"
                        enabled: !root.cal?.loading
                        onTriggered: root.cal.fetch(root.view.cells[0].key, root.view.cells[41].key)
                        RotationAnimation on rotation {
                            running: !!root.cal?.loading && !root.theme.orbitReduceMotion
                            loops: Animation.Infinite
                            from: 0
                            to: 360
                            duration: root.theme.orbitMotion * 3
                        }
                        onEnabledChanged: if (enabled) rotation = 0
                    }
                }
                Text {
                    visible: root.showCal && (!!root.cal?.lastError || !root.calEvents.length)
                    width: parent.width
                    text: root.cal?.lastError || (root.cal?.loading ? "Refreshing events…" : "No events scheduled.")
                    textFormat: Text.PlainText
                    color: root.cal?.lastError ? root.theme.danger : root.theme.textDim
                    wrapMode: Text.Wrap
                    font.family: root.theme.orbitSans
                    font.pixelSize: root.theme.orbitText
                }
                Repeater {
                    model: root.showCal ? root.calEvents : []
                    EventCard {
                        theme: root.theme
                        width: entries.width
                        nowMs: root.nowMs
                        showAccount: (root.cal?.accounts?.length || 0) > 1
                    }
                }
                AgendaSection {
                    visible: root.showOrg
                    width: parent.width
                    theme: root.theme
                    title: "Org agenda"
                    count: root.dayTasks.length
                    OrbitButton {
                        theme: root.theme
                        quiet: true
                        icon: "leave"
                        accessibleName: "Open day in Emacs"
                        onTriggered: root.org.openAgenda(root.selKey)
                    }
                }
                Repeater {
                    model: root.dayTasks
                    AgendaTask {
                        required property var modelData
                        entry: modelData
                        theme: root.theme
                        width: entries.width
                        onOpen: root.org.gotoItem(entry.file, entry.pos)
                        onToggle: root.org.toggleDone(entry.file, entry.pos)
                    }
                }
                Text {
                    visible: root.showOrg && !root.dayTasks.length
                    text: "No agenda entries."
                    color: root.theme.textDim
                    font.family: root.theme.orbitSans
                    font.pixelSize: root.theme.orbitText
                }
                AgendaSection {
                    visible: root.showFin && (!!root.fin.dayItems.length || !!root.selForecast.length)
                    width: parent.width
                    theme: root.theme
                    title: "Finance"
                    OrbitButton {
                        theme: root.theme
                        label: root.fin?.currencyLabel || "As-is"
                        checked: !!root.fin && root.fin.displayCurrency !== "native"
                        onTriggered: root.fin.cycleCurrency()
                    }
                }
                Repeater {
                    model: root.showFin ? root.fin.dayItems : []
                    Transaction {}
                }
                AgendaSection {
                    visible: root.selForecast.length > 0
                    width: parent.width
                    theme: root.theme
                    title: "Upcoming"
                }
                Repeater {
                    model: root.selForecast
                    Transaction { forecast: true }
                }
            }
        }
    }

    component Transaction: RowLayout {
        id: transaction
        required property var modelData
        property bool forecast: false
        width: entries.width
        spacing: root.theme.orbitGap
        OrbitButton {
            visible: transaction.forecast
            theme: root.theme
            icon: "check"
            accessibleName: "Confirm " + transaction.modelData.description
            onTriggered: root.confirmForecast(transaction.modelData)
        }
        ColumnLayout {
            Layout.fillWidth: true
            Layout.minimumWidth: 0
            spacing: root.theme.orbitCalendarInset
            Text {
                Layout.fillWidth: true
                text: transaction.modelData.description || ""
                textFormat: Text.PlainText
                wrapMode: Text.Wrap
                color: root.theme.text
                font.family: root.theme.orbitSans
                font.pixelSize: root.theme.orbitText
            }
            Text {
                visible: transaction.forecast && !!transaction.modelData.account
                Layout.fillWidth: true
                text: transaction.modelData.account || ""
                elide: Text.ElideLeft
                color: root.theme.textDim
                font.family: root.theme.orbitSans
                font.pixelSize: root.theme.orbitCaption
            }
        }
        Text {
            readonly property string kind: transaction.modelData.kind || ""
            text: (kind === "expense" ? "−" : kind === "income" ? "+" : "")
                + root.fin.fmtAmount(transaction.modelData.amount, transaction.modelData.currency)
            color: transaction.forecast ? root.theme.money : kind === "expense" ? root.theme.danger
                : kind === "income" ? root.theme.good : root.theme.textDim
            font.family: root.theme.orbitSans
            font.pixelSize: root.theme.orbitText
            font.weight: Font.DemiBold
        }
    }
}
