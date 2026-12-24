import QtQuick
import QtQuick.Controls
import QtQuick.Layouts
import Quickshell
import Quickshell.Io
import qs.Commons
import qs.Commons as Commons
import qs.Ui
import "../pravindra.liquid-glass" as Glass

Panel {
  id: root
  moduleName: "pravindra.screen-time"
  ipcTarget: "pravindra.screen-time"
  manageIpc: false

  readonly property string ctlScript: Quickshell.env("HOME") + "/.local/bin/screen-time"

  // UI state
  property int activeTab: 0 // 0 = Day View, 1 = History, 2 = All-Time
  property string selectedDay: ""
  property string monthFilter: "all"
  property int hoveredHour: -1
  property int hoveredChartIdx: -1
  property int hoveredWeekdayIdx: -1
  property int liveTickOffset: 0
  property bool syncing: false
  property bool loadingDay: false
  property bool hasData: false

  // Telemetry state
  property string todayKey: ""
  property string yesterdayKey: ""
  property bool daemonAlive: false
  property bool isTracking: false
  property bool isLocked: false
  property bool isIdle: false
  property bool dpmsOn: true

  property int currentSessionSec: 0
  property int todaySec: 0
  property int yesterdaySec: 0
  property int week7TotalSec: 0
  property int week7AvgSec: 0
  property int month30TotalSec: 0
  property int month30AvgSec: 0
  property int allTimeSec: 0
  property int totalDaysTracked: 0
  property int overallAvgSec: 0
  property string firstDayLabel: ""
  property int streakDays: 0
  property int longestStreakDays: 0
  property var peakDay: ({ date: "", label: "—", sec: 0 })
  property var chart30: []
  property var days: []
  property var months: []
  property var weekdayStats: []
  property var selectedDayDetail: ({
    date: "",
    label: "Today",
    fullLabel: "",
    isToday: true,
    totalSec: 0,
    sessionCount: 0,
    firstSeen: "—",
    lastSeen: "—",
    longestSessionSec: 0,
    hourlySec: [],
    sessions: []
  })

  readonly property bool activelyCounting: root.isTracking && !root.isLocked && !root.isIdle && root.dpmsOn
  readonly property int liveTodaySec: root.todaySec + (root.activelyCounting ? root.liveTickOffset : 0)
  readonly property int liveCurrentSessionSec: root.currentSessionSec + (root.activelyCounting && root.currentSessionSec > 0 ? root.liveTickOffset : 0)

  readonly property color fg: root.bar ? root.bar.foreground : Commons.Color.foreground
  readonly property string fontFam: root.bar ? root.bar.fontFamily : Style.font.family
  readonly property bool vertical: root.bar ? root.bar.vertical : false
  readonly property int barSize: root.bar ? root.bar.barSize : Style.bar.sizeHorizontal
  readonly property color dimFg: Qt.rgba(fg.r, fg.g, fg.b, 0.65)
  readonly property color faintFg: Qt.rgba(fg.r, fg.g, fg.b, 0.42)
  readonly property color liveColor: "#34d399"
  readonly property color warnColor: "#f59e0b"

  readonly property int selectedDayIndex: {
    var target = root.selectedDay || root.todayKey
    for (var i = 0; i < root.days.length; i++) {
      if (root.days[i].date === target) return i
    }
    return -1
  }
  readonly property bool canGoPrevDay: root.selectedDayIndex >= 0 && root.selectedDayIndex < root.days.length - 1
  readonly property bool canGoNextDay: root.selectedDayIndex > 0

  readonly property var filteredDays: {
    if (!root.days || root.days.length === 0) return []
    if (root.monthFilter === "all") return root.days
    var out = []
    for (var i = 0; i < root.days.length; i++) {
      if (root.days[i].monthKey === root.monthFilter) out.push(root.days[i])
    }
    return out
  }

  readonly property int filteredMaxSec: {
    var m = 3600
    var list = root.filteredDays
    for (var i = 0; i < list.length; i++) {
      if (list[i].sec > m) m = list[i].sec
    }
    return m
  }

  readonly property int chart30MaxSec: {
    var m = Math.max(3600, root.month30AvgSec)
    for (var i = 0; i < root.chart30.length; i++) {
      if (root.chart30[i].sec > m) m = root.chart30[i].sec
    }
    return m
  }

  readonly property int weekdayMaxAvgSec: {
    var m = 3600
    for (var i = 0; i < root.weekdayStats.length; i++) {
      if (root.weekdayStats[i].avgSec > m) m = root.weekdayStats[i].avgSec
    }
    return m
  }

  readonly property int monthMaxSec: {
    var m = 3600
    for (var i = 0; i < root.months.length; i++) {
      if (root.months[i].totalSec > m) m = root.months[i].totalSec
    }
    return m
  }

  readonly property string avgDeltaText: {
    if (root.week7AvgSec <= 0) return ""
    var pct = Math.round(((root.liveTodaySec - root.week7AvgSec) / root.week7AvgSec) * 100)
    if (pct === 0) return "On 7d avg"
    return (pct > 0 ? "+" : "") + pct + "% vs 7d avg"
  }

  readonly property bool viewingToday: !root.selectedDay || root.selectedDay === root.todayKey

  readonly property int displayedDayTotalSec: {
    if (root.selectedDayDetail && root.selectedDayDetail.isToday) {
      return Math.max(root.liveTodaySec, Number(root.selectedDayDetail.totalSec) || 0)
    }
    return Number(root.selectedDayDetail.totalSec) || 0
  }

  function sanitizeText(s) {
    return String(s === undefined || s === null ? "" : s).replace(/[<>]/g, "")
  }

  function formatDuration(sec, includeSeconds) {
    var s = Math.max(0, Math.floor(Number(sec) || 0))
    var h = Math.floor(s / 3600)
    var m = Math.floor((s % 3600) / 60)
    var rem = s % 60
    if (h > 0) return h + "h " + (m < 10 ? "0" : "") + m + "m"
    if (m > 0) return includeSeconds ? (m + "m " + (rem < 10 ? "0" : "") + rem + "s") : (m + "m")
    return includeSeconds || s > 0 ? (s + "s") : "0m"
  }

  function formatHoursCompact(sec) {
    var s = Math.max(0, Math.floor(Number(sec) || 0))
    var h = Math.floor(s / 3600)
    var m = Math.floor((s % 3600) / 60)
    if (h >= 100) return h + "h " + (m < 10 ? "0" : "") + m + "m"
    if (h > 0) return h + "h " + (m < 10 ? "0" : "") + m + "m"
    return m + "m"
  }

  function formatHourLabel(hr) {
    var h = Number(hr) || 0
    return (h < 10 ? "0" : "") + h + ":00"
  }

  function applyStatusJson(raw) {
    var txt = String(raw || "").trim()
    if (!txt || txt.charAt(0) !== "{") return
    try {
      var d = JSON.parse(txt)
      root.liveTickOffset = 0
      root.hasData = true
      root.loadingDay = false

      if (typeof d.todayKey === "string") root.todayKey = d.todayKey
      if (typeof d.yesterdayKey === "string") root.yesterdayKey = d.yesterdayKey
      if (!root.selectedDay && typeof d.selectedDay === "string") root.selectedDay = d.selectedDay
      if (typeof d.daemonAlive === "boolean") root.daemonAlive = d.daemonAlive
      if (typeof d.isTracking === "boolean") root.isTracking = d.isTracking
      if (typeof d.isLocked === "boolean") root.isLocked = d.isLocked
      if (typeof d.isIdle === "boolean") root.isIdle = d.isIdle
      if (typeof d.dpmsOn === "boolean") root.dpmsOn = d.dpmsOn

      if (typeof d.currentSessionSec === "number") root.currentSessionSec = d.currentSessionSec
      if (typeof d.todaySec === "number") root.todaySec = d.todaySec
      if (typeof d.yesterdaySec === "number") root.yesterdaySec = d.yesterdaySec
      if (typeof d.week7TotalSec === "number") root.week7TotalSec = d.week7TotalSec
      if (typeof d.week7AvgSec === "number") root.week7AvgSec = d.week7AvgSec
      if (typeof d.month30TotalSec === "number") root.month30TotalSec = d.month30TotalSec
      if (typeof d.month30AvgSec === "number") root.month30AvgSec = d.month30AvgSec
      if (typeof d.allTimeSec === "number") root.allTimeSec = d.allTimeSec
      if (typeof d.totalDaysTracked === "number") root.totalDaysTracked = d.totalDaysTracked
      if (typeof d.overallAvgSec === "number") root.overallAvgSec = d.overallAvgSec
      if (typeof d.firstDayLabel === "string") root.firstDayLabel = d.firstDayLabel
      if (typeof d.streakDays === "number") root.streakDays = d.streakDays
      if (typeof d.longestStreakDays === "number") root.longestStreakDays = d.longestStreakDays
      if (d.peakDay && typeof d.peakDay === "object") root.peakDay = d.peakDay
      if (Array.isArray(d.chart30)) root.chart30 = d.chart30
      if (Array.isArray(d.days)) root.days = d.days
      if (Array.isArray(d.months)) root.months = d.months
      if (Array.isArray(d.weekdayStats)) root.weekdayStats = d.weekdayStats
      if (d.selectedDayDetail && typeof d.selectedDayDetail === "object") {
        root.selectedDayDetail = d.selectedDayDetail
      }
    } catch (e) {}
  }

  function refresh() {
    if (statusProc.running) return
    var cmd = [root.ctlScript, "status"]
    if (root.selectedDay !== "") {
      cmd.push("--day")
      cmd.push(root.selectedDay)
    }
    statusProc.command = cmd
    statusProc.running = true
  }

  function syncHistory() {
    if (syncProc.running) return
    root.syncing = true
    syncProc.running = true
  }

  function selectDayAndOpen(dayKey) {
    if (!dayKey) return
    root.selectedDay = dayKey
    root.hoveredHour = -1
    root.loadingDay = true
    root.activeTab = 0
    if (statusProc.running) {
      pendingRefreshTimer.restart()
    } else {
      root.refresh()
    }
  }

  function stepDay(delta) {
    // delta = -1 means older day (next index in newest-first days), +1 means newer day
    var idx = root.selectedDayIndex
    if (idx < 0) return
    var nextIdx = idx - delta
    if (nextIdx >= 0 && nextIdx < root.days.length) {
      root.selectDayAndOpen(root.days[nextIdx].date)
    }
  }

  function filterMonthAndOpenHistory(monthKey) {
    root.monthFilter = monthKey || "all"
    root.activeTab = 1
  }

  ShellIpc {
    target: root.ipcTarget
    function open(): void { root.open() }
    function close(): void { root.close() }
    function show(): void { root.open() }
    function hide(): void { root.close() }
    function toggle(): void { root.toggle() }
    function refresh(): void { root.refresh() }
    function sync(): void { root.syncHistory() }
    function setTab(idx: int): void { root.activeTab = Math.max(0, Math.min(2, idx)) }
    function selectDay(dayKey: string): void { root.selectDayAndOpen(dayKey) }
  }

  Process {
    id: statusProc
    stdout: StdioCollector {
      waitForEnd: true
      onStreamFinished: root.applyStatusJson(text)
    }
    onExited: root.loadingDay = false
  }

  Process {
    id: syncProc
    command: [root.ctlScript, "sync"]
    onRunningChanged: if (!running) root.syncing = false
    onExited: {
      root.syncing = false
      root.refresh()
    }
  }

  Timer {
    id: pendingRefreshTimer
    interval: 80
    repeat: false
    onTriggered: root.refresh()
  }

  Timer {
    interval: root.opened ? 5000 : 15000
    running: true
    repeat: true
    triggeredOnStart: true
    onTriggered: root.refresh()
  }

  Timer {
    interval: 1000
    running: root.opened && root.activelyCounting
    repeat: true
    onTriggered: root.liveTickOffset++
  }

  onOpenedChanged: {
    if (opened) {
      root.hoveredHour = -1
      root.hoveredChartIdx = -1
      root.hoveredWeekdayIdx = -1
      root.refresh()
    }
  }

  implicitWidth: barButton.implicitWidth
  implicitHeight: root.barSize

  WidgetButton {
    id: barButton
    bar: root.bar
    anchors.verticalCenter: parent.verticalCenter
    horizontalMargin: 7
    verticalPadding: 6
    text: root.vertical
      ? "󰔟"
      : ("󰔟 " + (root.hasData ? root.formatDuration(root.liveTodaySec, false) : "…"))
    active: root.opened
    useActiveColor: false
    dimmed: !root.daemonAlive && root.hasData
    tooltipText: root.sanitizeText(
      "Screen Time · Today: " + root.formatDuration(root.liveTodaySec, false)
      + "\nYesterday: " + root.formatDuration(root.yesterdaySec, false)
      + " · 7d Avg: " + root.formatDuration(root.week7AvgSec, false)
      + "\nAll-Time: " + root.formatHoursCompact(root.allTimeSec)
      + " (" + root.totalDaysTracked + " days · " + root.streakDays + "d streak)"
      + "\n• Left-Click: Open Dashboard\n• Right-Click: Sync & Refresh"
    )

    Glass.GlassSurface {
      anchors.fill: parent
      anchors.topMargin: Style.space(3)
      anchors.bottomMargin: Style.space(3)
      z: -1
      shapeType: "pill"
      material: root.opened ? "tinted" : "clear"
      tint: Commons.Color.accent
      active: root.opened
      showShadow: false
      chromaticAberration: root.opened ? 0.34 : 0.18
      rimIntensity: root.opened ? 0.70 : 0.45
    }

    onPressed: function(btn) {
      if (btn === Qt.RightButton) {
        root.syncHistory()
      } else {
        root.toggle()
      }
    }
  }

  KeyboardPanel {
    id: panel
    anchorItem: barButton
    owner: root
    bar: root.bar
    open: root.opened
    focusTarget: panel.loadedContent
    contentWidth: panel.fittedContentWidth(Style.space(420))
    contentHeight: panel.fittedContentHeight(panel.loadedContentHeight, Style.space(710))

    content: PanelKeyCatcher {
      id: keyCatcher
      anchors.fill: parent
      implicitHeight: mainCol.implicitHeight
      onCloseRequested: root.close()
      onTabRequested: function(direction) { root.switchPanel(direction) }
      onMoveRequested: function(dx, dy) {
        if (dx !== 0 && root.activeTab === 0) {
          root.stepDay(dx)
        }
      }
      onTextKey: function(t, modifiers) {
        if (modifiers & (Qt.ControlModifier | Qt.AltModifier | Qt.MetaModifier)) return
        if (t === "1") root.activeTab = 0
        else if (t === "2") root.activeTab = 1
        else if (t === "3") root.activeTab = 2
        else if (t === "r") root.refresh()
        else if (t === "R") root.syncHistory()
      }

      ScrollView {
        id: scrollArea
        anchors.fill: parent
        clip: true
        ScrollBar.horizontal.policy: ScrollBar.AlwaysOff
        ScrollBar.vertical.policy: mainCol.implicitHeight > height ? ScrollBar.AsNeeded : ScrollBar.AlwaysOff

        Column {
          id: mainCol
          width: scrollArea.availableWidth > 0 ? scrollArea.availableWidth : keyCatcher.width
          spacing: Style.space(8)

          // -----------------------------------------------------------------
          // 1. Hero Header + Live Status + Today Hero Counter
          // -----------------------------------------------------------------
          Glass.GlassSurface {
            width: parent.width
            implicitHeight: heroCol.implicitHeight + Style.space(18)
            shapeType: "rounded"
            borderRadius: 16
            material: "tinted"
            tint: Commons.Color.accent
            tintOpacity: 0.18

            Column {
              id: heroCol
              anchors.fill: parent
              anchors.margins: Style.space(9)
              spacing: Style.space(6)

              RowLayout {
                width: parent.width
                spacing: Style.space(8)

                Text {
                  textFormat: Text.PlainText
                  text: "󰔟"
                  color: Commons.Color.accent
                  font.family: root.fontFam
                  font.pixelSize: Style.font.heading
                }

                Text {
                  textFormat: Text.PlainText
                  text: "Screen Time"
                  color: root.fg
                  font.family: root.fontFam
                  font.pixelSize: Style.font.title
                  font.bold: true
                }

                // Live tracking badge
                Rectangle {
                  implicitWidth: statusRow.implicitWidth + Style.space(10)
                  implicitHeight: statusRow.implicitHeight + Style.space(4)
                  radius: height / 2
                  color: root.activelyCounting
                    ? Qt.rgba(root.liveColor.r, root.liveColor.g, root.liveColor.b, 0.16)
                    : (root.daemonAlive
                      ? Qt.rgba(root.warnColor.r, root.warnColor.g, root.warnColor.b, 0.16)
                      : Qt.rgba(root.fg.r, root.fg.g, root.fg.b, 0.08))
                  border.width: 1
                  border.color: root.activelyCounting
                    ? Qt.rgba(root.liveColor.r, root.liveColor.g, root.liveColor.b, 0.45)
                    : (root.daemonAlive
                      ? Qt.rgba(root.warnColor.r, root.warnColor.g, root.warnColor.b, 0.45)
                      : Qt.rgba(root.fg.r, root.fg.g, root.fg.b, 0.16))

                  Row {
                    id: statusRow
                    anchors.centerIn: parent
                    spacing: Style.space(4)

                    Rectangle {
                      width: Style.space(6)
                      height: Style.space(6)
                      radius: width / 2
                      anchors.verticalCenter: parent.verticalCenter
                      color: root.activelyCounting
                        ? root.liveColor
                        : (root.daemonAlive ? root.warnColor : root.dimFg)
                    }

                    Text {
                      textFormat: Text.PlainText
                      text: root.activelyCounting
                        ? "LIVE"
                        : (root.daemonAlive ? (root.isLocked ? "LOCKED" : "IDLE") : "SYNCED")
                      color: root.activelyCounting
                        ? root.liveColor
                        : (root.daemonAlive ? root.warnColor : root.dimFg)
                      font.family: root.fontFam
                      font.pixelSize: 9
                      font.bold: true
                      font.letterSpacing: 0.8
                    }
                  }
                }

                Item { Layout.fillWidth: true }

                Glass.GlassButton {
                  text: root.syncing ? "Syncing…" : "Sync"
                  iconText: "󰑐"
                  size: "xs"
                  material: "clear"
                  effect: "glow"
                  disabled: root.syncing
                  tooltipText: "Re-sync today & all historical boot/session logs"
                  onClicked: root.syncHistory()
                }
              }

              RowLayout {
                width: parent.width
                spacing: Style.space(10)

                Column {
                  Layout.fillWidth: true
                  spacing: Style.space(2)

                  Text {
                    textFormat: Text.PlainText
                    text: root.formatDuration(root.liveTodaySec, false)
                    color: root.fg
                    font.family: root.fontFam
                    font.pixelSize: Style.font.displayLarge
                    font.bold: true
                  }

                  Text {
                    textFormat: Text.PlainText
                    text: root.liveCurrentSessionSec > 0
                      ? ("Today · Active session " + root.formatDuration(root.liveCurrentSessionSec, true))
                      : ("Today · Yesterday was " + root.formatDuration(root.yesterdaySec, false))
                    color: root.dimFg
                    font.family: root.fontFam
                    font.pixelSize: Style.font.caption
                    elide: Text.ElideRight
                    width: parent.width
                  }
                }

                Column {
                  Layout.alignment: Qt.AlignRight | Qt.AlignBottom
                  spacing: Style.space(3)

                  Rectangle {
                    visible: root.avgDeltaText !== ""
                    anchors.right: parent.right
                    implicitWidth: deltaLabel.implicitWidth + Style.space(10)
                    implicitHeight: deltaLabel.implicitHeight + Style.space(4)
                    radius: height / 2
                    color: Qt.rgba(Commons.Color.accent.r, Commons.Color.accent.g, Commons.Color.accent.b, 0.16)
                    border.width: 1
                    border.color: Qt.rgba(Commons.Color.accent.r, Commons.Color.accent.g, Commons.Color.accent.b, 0.35)

                    Text {
                      id: deltaLabel
                      anchors.centerIn: parent
                      textFormat: Text.PlainText
                      text: root.avgDeltaText
                      color: root.fg
                      font.family: root.fontFam
                      font.pixelSize: 10
                      font.bold: true
                    }
                  }

                  Text {
                    anchors.right: parent.right
                    textFormat: Text.PlainText
                    text: "Yest: " + root.formatDuration(root.yesterdaySec, false)
                    color: root.dimFg
                    font.family: root.fontFam
                    font.pixelSize: Style.font.caption
                  }
                }
              }
            }
          }

          // -----------------------------------------------------------------
          // 2. Quick 2x2 Summary Strip (7d Avg, 30d Avg, Peak Day, All-Time)
          // -----------------------------------------------------------------
          Grid {
            width: parent.width
            columns: 2
            spacing: Style.space(6)

            // 7-Day Avg
            SummaryCard {
              width: (mainCol.width - Style.space(6)) / 2
              title: "7-DAY AVG"
              value: root.formatDuration(root.week7AvgSec, false) + "/d"
              sub: "Total " + root.formatHoursCompact(root.week7TotalSec)
              accentColor: Commons.Color.accent
            }

            // 30-Day Avg
            SummaryCard {
              width: (mainCol.width - Style.space(6)) / 2
              title: "30-DAY AVG"
              value: root.formatDuration(root.month30AvgSec, false) + "/d"
              sub: "Total " + root.formatHoursCompact(root.month30TotalSec)
              accentColor: "#38bdf8"
            }

            // Peak Day (clickable!)
            SummaryCard {
              width: (mainCol.width - Style.space(6)) / 2
              title: "PEAK DAY"
              value: root.formatDuration(root.peakDay.sec || 0, false)
              sub: root.sanitizeText(root.peakDay.label || "—") + " · View ›"
              accentColor: "#f59e0b"
              clickable: !!(root.peakDay && root.peakDay.date)
              onClicked: if (root.peakDay && root.peakDay.date) root.selectDayAndOpen(root.peakDay.date)
            }

            // All-Time Total (clickable!)
            SummaryCard {
              width: (mainCol.width - Style.space(6)) / 2
              title: "ALL-TIME"
              value: root.formatHoursCompact(root.allTimeSec)
              sub: root.totalDaysTracked + " days · " + root.streakDays + "d streak"
              accentColor: "#34d399"
              clickable: true
              onClicked: root.activeTab = 2
            }
          }

          // -----------------------------------------------------------------
          // 3. View Switcher Tabs
          // -----------------------------------------------------------------
          Row {
            width: parent.width
            spacing: Style.space(6)

            Glass.GlassButton {
              width: (mainCol.width - Style.space(12)) / 3
              size: "sm"
              text: root.viewingToday ? "Today" : root.sanitizeText(root.selectedDayDetail.label || "Day")
              iconText: "󰃰"
              selected: root.activeTab === 0
              accent: Commons.Color.accent
              effect: "shimmer"
              onClicked: root.activeTab = 0
            }

            Glass.GlassButton {
              width: (mainCol.width - Style.space(12)) / 3
              size: "sm"
              text: "History (" + root.totalDaysTracked + ")"
              iconText: "󰋚"
              selected: root.activeTab === 1
              accent: Commons.Color.accent
              effect: "shimmer"
              onClicked: root.activeTab = 1
            }

            Glass.GlassButton {
              width: (mainCol.width - Style.space(12)) / 3
              size: "sm"
              text: "All-Time"
              iconText: "󰄨"
              selected: root.activeTab === 2
              accent: Commons.Color.accent
              effect: "shimmer"
              onClicked: root.activeTab = 2
            }
          }

          PanelSeparator { foreground: root.fg }

          // =================================================================
          // TAB 0: DAY VIEW (Today + Selected Historical Day Inspector)
          // =================================================================
          Column {
            visible: root.activeTab === 0
            width: parent.width
            spacing: Style.space(8)

            // Date Stepper Header
            RowLayout {
              width: parent.width
              spacing: Style.space(6)

              Glass.GlassButton {
                size: "xs"
                text: "‹ Prev"
                disabled: !root.canGoPrevDay
                tooltipText: "Previous tracked day"
                onClicked: root.stepDay(-1)
              }

              Column {
                Layout.fillWidth: true
                spacing: 1

                Text {
                  anchors.horizontalCenter: parent.horizontalCenter
                  textFormat: Text.PlainText
                  text: root.sanitizeText(root.selectedDayDetail.fullLabel || root.selectedDayDetail.label || "Today")
                  color: root.fg
                  font.family: root.fontFam
                  font.pixelSize: Style.font.bodySmall
                  font.bold: true
                }

                Text {
                  visible: !root.viewingToday
                  anchors.horizontalCenter: parent.horizontalCenter
                  textFormat: Text.PlainText
                  text: root.loadingDay ? "Loading day…" : "Viewing historical day"
                  color: Commons.Color.accent
                  font.family: root.fontFam
                  font.pixelSize: 10
                  font.bold: true
                }
              }

              Glass.GlassButton {
                visible: !root.viewingToday
                size: "xs"
                text: "Today"
                accent: Commons.Color.accent
                selected: true
                onClicked: root.selectDayAndOpen(root.todayKey)
              }

              Glass.GlassButton {
                size: "xs"
                text: "Next ›"
                disabled: !root.canGoNextDay
                tooltipText: "Next tracked day"
                onClicked: root.stepDay(1)
              }
            }

            // Day Metrics Card (Total, Sessions, First, Last)
            Glass.GlassSurface {
              width: parent.width
              implicitHeight: dayStatsRow.implicitHeight + Style.space(18)
              shapeType: "rounded"
              borderRadius: 14
              material: "regular"

              Row {
                id: dayStatsRow
                anchors.fill: parent
                anchors.margins: Style.space(9)

                MetricCell {
                  width: dayStatsRow.width / 4
                  label: "SCREEN TIME"
                  val: root.formatDuration(root.displayedDayTotalSec, false)
                  highlight: true
                }
                MetricCell {
                  width: dayStatsRow.width / 4
                  label: "SESSIONS"
                  val: String(root.selectedDayDetail.sessionCount || 0)
                }
                MetricCell {
                  width: dayStatsRow.width / 4
                  label: "FIRST SEEN"
                  val: root.sanitizeText(root.selectedDayDetail.firstSeen || "—")
                }
                MetricCell {
                  width: dayStatsRow.width / 4
                  label: "LAST ACTIVE"
                  val: root.sanitizeText(root.selectedDayDetail.lastSeen || "—")
                }
              }
            }

            // 24-Hour Activity Bar Chart
            Glass.GlassSurface {
              width: parent.width
              implicitHeight: hourlyCol.implicitHeight + Style.space(20)
              shapeType: "rounded"
              borderRadius: 14
              material: "regular"

              Column {
                id: hourlyCol
                anchors.fill: parent
                anchors.margins: Style.space(10)
                spacing: Style.space(8)

                RowLayout {
                  width: parent.width

                  PanelSectionHeader {
                    text: "24-HOUR ACTIVITY"
                    foreground: root.fg
                    fontFamily: root.fontFam
                  }

                  Item { Layout.fillWidth: true }

                  Text {
                    textFormat: Text.PlainText
                    text: {
                      var hArr = root.selectedDayDetail.hourlySec || []
                      if (root.hoveredHour >= 0 && root.hoveredHour < hArr.length) {
                        var hVal = Number(hArr[root.hoveredHour]) || 0
                        var nextH = (root.hoveredHour + 1) % 24
                        return root.formatHourLabel(root.hoveredHour) + "–" + root.formatHourLabel(nextH) + " · " + root.formatDuration(hVal, false)
                      }
                      var lSec = Number(root.selectedDayDetail.longestSessionSec) || 0
                      return lSec > 0 ? ("Longest " + root.formatDuration(lSec, false)) : "0m"
                    }
                    color: root.hoveredHour >= 0 ? Commons.Color.accent : root.dimFg
                    font.family: root.fontFam
                    font.pixelSize: Style.font.caption
                    font.bold: root.hoveredHour >= 0
                  }
                }

                Item {
                  id: hourPlot
                  width: parent.width
                  height: Style.space(66)

                  // Subtle 30m midline guide
                  Rectangle {
                    anchors.left: parent.left
                    anchors.right: parent.right
                    y: Math.round(parent.height * 0.5)
                    height: 1
                    color: Qt.rgba(root.fg.r, root.fg.g, root.fg.b, 0.08)
                  }

                  Row {
                    anchors.fill: parent
                    spacing: Style.space(2)

                    Repeater {
                      model: 24

                      delegate: Item {
                        id: hourBarItem
                        required property int index
                        readonly property int secVal: {
                          var arr = root.selectedDayDetail.hourlySec || []
                          return index < arr.length ? (Number(arr[index]) || 0) : 0
                        }
                        readonly property real frac: Math.max(0, Math.min(1, secVal / 3600))
                        readonly property bool isHot: root.hoveredHour === index

                        width: (hourPlot.width - Style.space(2) * 23) / 24
                        height: hourPlot.height

                        Rectangle {
                          anchors.left: parent.left
                          anchors.right: parent.right
                          anchors.bottom: parent.bottom
                          height: hourBarItem.secVal > 0
                            ? Math.max(Style.space(4), Math.round(parent.height * hourBarItem.frac))
                            : Style.space(2)
                          radius: Math.min(width / 2, Style.space(3))
                          color: hourBarItem.isHot
                            ? Commons.Color.accent
                            : (hourBarItem.secVal > 0
                              ? Qt.rgba(Commons.Color.accent.r, Commons.Color.accent.g, Commons.Color.accent.b, 0.35 + 0.55 * hourBarItem.frac)
                              : Qt.rgba(root.fg.r, root.fg.g, root.fg.b, 0.12))

                          Behavior on height {
                            NumberAnimation { duration: Style.duration(180); easing.type: Easing.OutCubic }
                          }
                        }

                        MouseArea {
                          anchors.fill: parent
                          hoverEnabled: true
                          onEntered: root.hoveredHour = hourBarItem.index
                          onExited: if (root.hoveredHour === hourBarItem.index) root.hoveredHour = -1
                        }
                      }
                    }
                  }
                }

                Item {
                  width: parent.width
                  implicitHeight: hLabel0.implicitHeight

                  Text { id: hLabel0; textFormat: Text.PlainText; text: "00h"; color: root.faintFg; font.family: root.fontFam; font.pixelSize: 9; anchors.left: parent.left }
                  Text { textFormat: Text.PlainText; text: "06h"; color: root.faintFg; font.family: root.fontFam; font.pixelSize: 9; x: Math.round(parent.width * 0.25 - width / 2) }
                  Text { textFormat: Text.PlainText; text: "12h"; color: root.faintFg; font.family: root.fontFam; font.pixelSize: 9; anchors.horizontalCenter: parent.horizontalCenter }
                  Text { textFormat: Text.PlainText; text: "18h"; color: root.faintFg; font.family: root.fontFam; font.pixelSize: 9; x: Math.round(parent.width * 0.75 - width / 2) }
                  Text { textFormat: Text.PlainText; text: "23h"; color: root.faintFg; font.family: root.fontFam; font.pixelSize: 9; anchors.right: parent.right }
                }
              }
            }

            // Sessions Timeline List
            Item {
              width: parent.width
              implicitHeight: sessHdr.implicitHeight

              PanelSectionHeader {
                id: sessHdr
                text: "SESSIONS (" + ((root.selectedDayDetail.sessions || []).length) + ")"
                foreground: root.fg
                fontFamily: root.fontFam
              }
            }

            Glass.GlassSurface {
              width: parent.width
              implicitHeight: Math.max(Style.space(48), sessListCol.implicitHeight + Style.space(16))
              shapeType: "rounded"
              borderRadius: 14
              material: "regular"

              Column {
                id: sessListCol
                anchors.left: parent.left
                anchors.right: parent.right
                anchors.top: parent.top
                anchors.margins: Style.space(8)
                spacing: Style.space(5)

                Text {
                  visible: !(root.selectedDayDetail.sessions && root.selectedDayDetail.sessions.length > 0)
                  width: parent.width
                  horizontalAlignment: Text.AlignHCenter
                  topPadding: Style.space(8)
                  bottomPadding: Style.space(8)
                  textFormat: Text.PlainText
                  text: "No screen time recorded on this date"
                  color: root.dimFg
                  font.family: root.fontFam
                  font.pixelSize: Style.font.caption
                }

                Repeater {
                  model: root.selectedDayDetail.sessions || []

                  delegate: Item {
                    required property var modelData
                    readonly property int sessSec: modelData.live
                      ? Math.max(Number(modelData.sec) || 0, root.liveCurrentSessionSec)
                      : (Number(modelData.sec) || 0)
                    readonly property real maxSess: Math.max(60, Number(root.selectedDayDetail.longestSessionSec) || sessSec)
                    readonly property real barRatio: Math.max(0.06, Math.min(1.0, sessSec / maxSess))

                    width: sessListCol.width
                    implicitHeight: Style.space(28)

                    Rectangle {
                      anchors.fill: parent
                      radius: 8
                      color: modelData.live
                        ? Qt.rgba(root.liveColor.r, root.liveColor.g, root.liveColor.b, 0.10)
                        : Qt.rgba(root.fg.r, root.fg.g, root.fg.b, 0.04)
                      border.width: 1
                      border.color: modelData.live
                        ? Qt.rgba(root.liveColor.r, root.liveColor.g, root.liveColor.b, 0.35)
                        : Qt.rgba(root.fg.r, root.fg.g, root.fg.b, 0.08)

                      RowLayout {
                        anchors.fill: parent
                        anchors.leftMargin: Style.space(9)
                        anchors.rightMargin: Style.space(9)
                        spacing: Style.space(8)

                        Rectangle {
                          width: Style.space(6)
                          height: Style.space(6)
                          radius: width / 2
                          color: modelData.live ? root.liveColor : Commons.Color.accent
                        }

                        Text {
                          textFormat: Text.PlainText
                          text: root.sanitizeText(modelData.start) + " → " + root.sanitizeText(modelData.end)
                          color: root.fg
                          font.family: root.fontFam
                          font.pixelSize: Style.font.caption
                          font.bold: modelData.live
                          Layout.preferredWidth: Style.space(102)
                        }

                        // Mini proportional bar
                        Item {
                          Layout.fillWidth: true
                          height: Style.space(5)

                          Rectangle {
                            anchors.fill: parent
                            radius: height / 2
                            color: Qt.rgba(root.fg.r, root.fg.g, root.fg.b, 0.08)
                          }
                          Rectangle {
                            width: Math.max(height, parent.width * barRatio)
                            height: parent.height
                            radius: height / 2
                            color: modelData.live ? root.liveColor : Commons.Color.accent
                            opacity: modelData.live ? 0.9 : 0.65
                          }
                        }

                        Text {
                          textFormat: Text.PlainText
                          text: root.formatDuration(sessSec, modelData.live)
                          color: modelData.live ? root.liveColor : root.fg
                          font.family: root.fontFam
                          font.pixelSize: Style.font.caption
                          font.bold: true
                          horizontalAlignment: Text.AlignRight
                          Layout.preferredWidth: Style.space(62)
                        }
                      }
                    }
                  }
                }
              }
            }
          }

          // =================================================================
          // TAB 1: HISTORY (30-Day Trend Chart + Month Filter + All Days)
          // =================================================================
          Column {
            visible: root.activeTab === 1
            width: parent.width
            spacing: Style.space(8)

            // 30-Day Trend Bar Chart
            Glass.GlassSurface {
              width: parent.width
              implicitHeight: chart30Col.implicitHeight + Style.space(20)
              shapeType: "rounded"
              borderRadius: 14
              material: "regular"

              Column {
                id: chart30Col
                anchors.fill: parent
                anchors.margins: Style.space(10)
                spacing: Style.space(8)

                RowLayout {
                  width: parent.width

                  PanelSectionHeader {
                    text: "LAST 30 DAYS"
                    foreground: root.fg
                    fontFamily: root.fontFam
                  }

                  Item { Layout.fillWidth: true }

                  Text {
                    textFormat: Text.PlainText
                    text: {
                      if (root.hoveredChartIdx >= 0 && root.hoveredChartIdx < root.chart30.length) {
                        var pt = root.chart30[root.hoveredChartIdx]
                        return root.sanitizeText(pt.label) + " · " + root.formatDuration(pt.sec, false)
                      }
                      return "Avg " + root.formatDuration(root.month30AvgSec, false) + "/d · Tap bar"
                    }
                    color: root.hoveredChartIdx >= 0 ? Commons.Color.accent : root.dimFg
                    font.family: root.fontFam
                    font.pixelSize: Style.font.caption
                    font.bold: root.hoveredChartIdx >= 0
                  }
                }

                Item {
                  id: trendPlot
                  width: parent.width
                  height: Style.space(88)

                  // 30-day average guide line
                  Rectangle {
                    visible: root.month30AvgSec > 0
                    anchors.left: parent.left
                    anchors.right: parent.right
                    y: Math.max(2, Math.min(parent.height - 2, Math.round(parent.height * (1 - root.month30AvgSec / root.chart30MaxSec))))
                    height: 1
                    color: Qt.rgba(root.fg.r, root.fg.g, root.fg.b, 0.22)
                  }

                  Row {
                    anchors.fill: parent
                    spacing: Style.space(2)

                    Repeater {
                      model: root.chart30

                      delegate: Item {
                        id: chartBarItem
                        required property var modelData
                        required property int index
                        readonly property int barSec: modelData.isToday ? root.liveTodaySec : (Number(modelData.sec) || 0)
                        readonly property real frac: Math.max(0, Math.min(1, barSec / root.chart30MaxSec))
                        readonly property bool isHot: root.hoveredChartIdx === index
                        readonly property bool isSelected: modelData.date === root.selectedDay

                        width: root.chart30.length > 0
                          ? (trendPlot.width - Style.space(2) * (root.chart30.length - 1)) / root.chart30.length
                          : 0
                        height: trendPlot.height

                        Rectangle {
                          anchors.left: parent.left
                          anchors.right: parent.right
                          anchors.bottom: parent.bottom
                          height: chartBarItem.barSec > 0
                            ? Math.max(Style.space(4), Math.round(parent.height * chartBarItem.frac))
                            : Style.space(2)
                          radius: Math.min(width / 2, Style.space(3))
                          color: (chartBarItem.isHot || chartBarItem.modelData.isToday || chartBarItem.isSelected)
                            ? Commons.Color.accent
                            : (chartBarItem.barSec > 0
                              ? Qt.rgba(Commons.Color.accent.r, Commons.Color.accent.g, Commons.Color.accent.b, 0.42 + 0.45 * chartBarItem.frac)
                              : Qt.rgba(root.fg.r, root.fg.g, root.fg.b, 0.10))
                          border.width: chartBarItem.isHot ? 1 : 0
                          border.color: root.fg

                          Behavior on height {
                            NumberAnimation { duration: Style.duration(180); easing.type: Easing.OutCubic }
                          }
                        }

                        MouseArea {
                          anchors.fill: parent
                          hoverEnabled: true
                          cursorShape: Qt.PointingHandCursor
                          onEntered: root.hoveredChartIdx = chartBarItem.index
                          onExited: if (root.hoveredChartIdx === chartBarItem.index) root.hoveredChartIdx = -1
                          onClicked: root.selectDayAndOpen(chartBarItem.modelData.date)
                        }
                      }
                    }
                  }
                }

                Item {
                  width: parent.width
                  implicitHeight: cLblStart.implicitHeight

                  Text {
                    id: cLblStart
                    textFormat: Text.PlainText
                    text: root.chart30.length > 0 ? root.sanitizeText(root.chart30[0].label) : ""
                    color: root.faintFg
                    font.family: root.fontFam
                    font.pixelSize: 9
                    anchors.left: parent.left
                  }
                  Text {
                    textFormat: Text.PlainText
                    text: root.chart30.length > 15 ? root.sanitizeText(root.chart30[15].label) : ""
                    color: root.faintFg
                    font.family: root.fontFam
                    font.pixelSize: 9
                    anchors.horizontalCenter: parent.horizontalCenter
                  }
                  Text {
                    textFormat: Text.PlainText
                    text: "Today"
                    color: Commons.Color.accent
                    font.family: root.fontFam
                    font.pixelSize: 9
                    font.bold: true
                    anchors.right: parent.right
                  }
                }
              }
            }

            // Month Filter Chips
            Flickable {
              width: parent.width
              height: filterRow.implicitHeight
              contentWidth: filterRow.implicitWidth
              contentHeight: filterRow.implicitHeight
              clip: true
              flickableDirection: Flickable.HorizontalFlick
              boundsBehavior: Flickable.StopAtBounds

              Row {
                id: filterRow
                spacing: Style.space(5)

                Glass.GlassButton {
                  size: "xs"
                  text: "All (" + root.totalDaysTracked + "d)"
                  selected: root.monthFilter === "all"
                  accent: Commons.Color.accent
                  onClicked: root.monthFilter = "all"
                }

                Repeater {
                  model: root.months

                  delegate: Glass.GlassButton {
                    required property var modelData
                    size: "xs"
                    text: root.sanitizeText(modelData.label)
                    selected: root.monthFilter === modelData.monthKey
                    accent: Commons.Color.accent
                    onClicked: root.monthFilter = modelData.monthKey
                  }
                }
              }
            }

            // All Historical Days Virtualized List
            Glass.GlassSurface {
              width: parent.width
              implicitHeight: Math.min(Style.space(250), Math.max(Style.space(64), daysListView.contentHeight + Style.space(12)))
              shapeType: "rounded"
              borderRadius: 14
              material: "regular"

              ListView {
                id: daysListView
                anchors.fill: parent
                anchors.margins: Style.space(6)
                clip: true
                spacing: Style.space(4)
                boundsBehavior: Flickable.StopAtBounds
                ScrollBar.vertical: ScrollBar {
                  policy: daysListView.contentHeight > daysListView.height ? ScrollBar.AsNeeded : ScrollBar.AlwaysOff
                }
                model: root.filteredDays

                delegate: Item {
                  id: dayRowDelegate
                  required property var modelData
                  readonly property bool isTodayRow: modelData.date === root.todayKey
                  readonly property int rowSec: isTodayRow ? root.liveTodaySec : (Number(modelData.sec) || 0)
                  readonly property real frac: Math.max(0.03, Math.min(1.0, rowSec / Math.max(1, root.filteredMaxSec)))
                  readonly property bool isHovered: dayMouse.containsMouse

                  width: daysListView.width
                  height: Style.space(36)

                  Rectangle {
                    anchors.fill: parent
                    radius: 9
                    color: dayRowDelegate.isHovered
                      ? Qt.rgba(Commons.Color.accent.r, Commons.Color.accent.g, Commons.Color.accent.b, 0.14)
                      : (dayRowDelegate.isTodayRow
                        ? Qt.rgba(Commons.Color.accent.r, Commons.Color.accent.g, Commons.Color.accent.b, 0.08)
                        : Qt.rgba(root.fg.r, root.fg.g, root.fg.b, 0.035))
                    border.width: 1
                    border.color: (dayRowDelegate.isHovered || dayRowDelegate.isTodayRow)
                      ? Qt.rgba(Commons.Color.accent.r, Commons.Color.accent.g, Commons.Color.accent.b, 0.32)
                      : Qt.rgba(root.fg.r, root.fg.g, root.fg.b, 0.07)

                    RowLayout {
                      anchors.fill: parent
                      anchors.leftMargin: Style.space(9)
                      anchors.rightMargin: Style.space(9)
                      spacing: Style.space(8)

                      Column {
                        Layout.preferredWidth: Style.space(104)
                        spacing: 0

                        Text {
                          textFormat: Text.PlainText
                          text: root.sanitizeText(dayRowDelegate.modelData.label) + " · " + root.sanitizeText(dayRowDelegate.modelData.weekday)
                          color: root.fg
                          font.family: root.fontFam
                          font.pixelSize: Style.font.caption
                          font.bold: dayRowDelegate.isTodayRow || dayRowDelegate.modelData.label === "Yesterday"
                          elide: Text.ElideRight
                          width: parent.width
                        }

                        Text {
                          textFormat: Text.PlainText
                          text: root.sanitizeText(dayRowDelegate.modelData.firstSeen) + "–" + root.sanitizeText(dayRowDelegate.modelData.lastSeen) + " · " + dayRowDelegate.modelData.sessionCount + "s"
                          color: root.faintFg
                          font.family: root.fontFam
                          font.pixelSize: 9
                          elide: Text.ElideRight
                          width: parent.width
                        }
                      }

                      // Proportional usage bar
                      Item {
                        Layout.fillWidth: true
                        height: Style.space(5)

                        Rectangle {
                          anchors.fill: parent
                          radius: height / 2
                          color: Qt.rgba(root.fg.r, root.fg.g, root.fg.b, 0.08)
                        }
                        Rectangle {
                          width: Math.max(height, parent.width * dayRowDelegate.frac)
                          height: parent.height
                          radius: height / 2
                          color: Commons.Color.accent
                          opacity: dayRowDelegate.isTodayRow ? 0.95 : 0.65
                        }
                      }

                      Text {
                        textFormat: Text.PlainText
                        text: root.formatDuration(dayRowDelegate.rowSec, false)
                        color: dayRowDelegate.isTodayRow ? Commons.Color.accent : root.fg
                        font.family: root.fontFam
                        font.pixelSize: Style.font.caption
                        font.bold: true
                        horizontalAlignment: Text.AlignRight
                        Layout.preferredWidth: Style.space(58)
                      }

                      Text {
                        textFormat: Text.PlainText
                        text: "›"
                        color: root.faintFg
                        font.family: root.fontFam
                        font.pixelSize: Style.font.body
                      }
                    }

                    MouseArea {
                      id: dayMouse
                      anchors.fill: parent
                      hoverEnabled: true
                      cursorShape: Qt.PointingHandCursor
                      onClicked: root.selectDayAndOpen(dayRowDelegate.modelData.date)
                    }
                  }
                }
              }
            }
          }

          // =================================================================
          // TAB 2: ALL-TIME (Milestones, Weekday Pattern, Monthly Archive)
          // =================================================================
          Column {
            visible: root.activeTab === 2
            width: parent.width
            spacing: Style.space(8)

            // All-time overview card
            Glass.GlassSurface {
              width: parent.width
              implicitHeight: allTimeGrid.implicitHeight + Style.space(18)
              shapeType: "rounded"
              borderRadius: 14
              material: "regular"

              Grid {
                id: allTimeGrid
                anchors.fill: parent
                anchors.margins: Style.space(9)
                columns: 3
                rowSpacing: Style.space(8)

                MetricCell {
                  width: allTimeGrid.width / 3
                  label: "TOTAL HOURS"
                  val: root.formatHoursCompact(root.allTimeSec)
                  highlight: true
                }
                MetricCell {
                  width: allTimeGrid.width / 3
                  label: "ACTIVE DAYS"
                  val: String(root.totalDaysTracked)
                }
                MetricCell {
                  width: allTimeGrid.width / 3
                  label: "DAILY AVG"
                  val: root.formatDuration(root.overallAvgSec, false)
                }
                MetricCell {
                  width: allTimeGrid.width / 3
                  label: "CURR STREAK"
                  val: root.streakDays + "d"
                }
                MetricCell {
                  width: allTimeGrid.width / 3
                  label: "BEST STREAK"
                  val: root.longestStreakDays + "d"
                }
                MetricCell {
                  width: allTimeGrid.width / 3
                  label: "SINCE"
                  val: root.sanitizeText(root.firstDayLabel || "—")
                }
              }
            }

            // Weekday Pattern Card (Mon..Sun)
            Glass.GlassSurface {
              width: parent.width
              implicitHeight: wdCol.implicitHeight + Style.space(20)
              shapeType: "rounded"
              borderRadius: 14
              material: "regular"

              Column {
                id: wdCol
                anchors.fill: parent
                anchors.margins: Style.space(10)
                spacing: Style.space(8)

                RowLayout {
                  width: parent.width

                  PanelSectionHeader {
                    text: "WEEKDAY AVERAGE"
                    foreground: root.fg
                    fontFamily: root.fontFam
                  }

                  Item { Layout.fillWidth: true }

                  Text {
                    textFormat: Text.PlainText
                    text: {
                      if (root.hoveredWeekdayIdx >= 0 && root.hoveredWeekdayIdx < root.weekdayStats.length) {
                        var wd = root.weekdayStats[root.hoveredWeekdayIdx]
                        return root.sanitizeText(wd.label) + " avg " + root.formatDuration(wd.avgSec, false) + " (" + wd.days + "d)"
                      }
                      return "All-time pattern"
                    }
                    color: root.hoveredWeekdayIdx >= 0 ? Commons.Color.accent : root.dimFg
                    font.family: root.fontFam
                    font.pixelSize: Style.font.caption
                  }
                }

                Row {
                  width: parent.width
                  spacing: Style.space(6)

                  Repeater {
                    model: root.weekdayStats

                    delegate: Column {
                      required property var modelData
                      required property int index
                      readonly property real frac: Math.max(0.06, Math.min(1, (Number(modelData.avgSec) || 0) / Math.max(1, root.weekdayMaxAvgSec)))
                      readonly property bool isHot: root.hoveredWeekdayIdx === index

                      width: (wdCol.width - Style.space(6) * 6) / 7
                      spacing: Style.space(4)

                      Item {
                        width: parent.width
                        height: Style.space(52)

                        Rectangle {
                          anchors.horizontalCenter: parent.horizontalCenter
                          anchors.bottom: parent.bottom
                          width: Math.min(parent.width * 0.65, Style.space(22))
                          height: Math.max(Style.space(4), Math.round(parent.height * frac))
                          radius: Style.space(4)
                          color: isHot
                            ? Commons.Color.accent
                            : Qt.rgba(Commons.Color.accent.r, Commons.Color.accent.g, Commons.Color.accent.b, 0.35 + 0.50 * frac)
                        }

                        MouseArea {
                          anchors.fill: parent
                          hoverEnabled: true
                          onEntered: root.hoveredWeekdayIdx = index
                          onExited: if (root.hoveredWeekdayIdx === index) root.hoveredWeekdayIdx = -1
                        }
                      }

                      Text {
                        anchors.horizontalCenter: parent.horizontalCenter
                        textFormat: Text.PlainText
                        text: root.sanitizeText(modelData.label)
                        color: isHot ? Commons.Color.accent : root.dimFg
                        font.family: root.fontFam
                        font.pixelSize: 10
                        font.bold: isHot
                      }
                    }
                  }
                }
              }
            }

            // Monthly Archive
            PanelSectionHeader {
              text: "MONTHLY ARCHIVE (" + root.months.length + ")"
              foreground: root.fg
              fontFamily: root.fontFam
            }

            Glass.GlassSurface {
              width: parent.width
              implicitHeight: Math.max(Style.space(44), monthsCol.implicitHeight + Style.space(16))
              shapeType: "rounded"
              borderRadius: 14
              material: "regular"

              Column {
                id: monthsCol
                anchors.left: parent.left
                anchors.right: parent.right
                anchors.top: parent.top
                anchors.margins: Style.space(8)
                spacing: Style.space(5)

                Repeater {
                  model: root.months

                  delegate: Item {
                    id: monthRowItem
                    required property var modelData
                    readonly property real frac: Math.max(0.04, Math.min(1, (Number(modelData.totalSec) || 0) / Math.max(1, root.monthMaxSec)))
                    readonly property bool isHovered: monthMouse.containsMouse

                    width: monthsCol.width
                    height: Style.space(38)

                    Rectangle {
                      anchors.fill: parent
                      radius: 9
                      color: monthRowItem.isHovered
                        ? Qt.rgba(Commons.Color.accent.r, Commons.Color.accent.g, Commons.Color.accent.b, 0.14)
                        : Qt.rgba(root.fg.r, root.fg.g, root.fg.b, 0.035)
                      border.width: 1
                      border.color: monthRowItem.isHovered
                        ? Qt.rgba(Commons.Color.accent.r, Commons.Color.accent.g, Commons.Color.accent.b, 0.35)
                        : Qt.rgba(root.fg.r, root.fg.g, root.fg.b, 0.07)

                      RowLayout {
                        anchors.fill: parent
                        anchors.leftMargin: Style.space(9)
                        anchors.rightMargin: Style.space(9)
                        spacing: Style.space(8)

                        Column {
                          Layout.preferredWidth: Style.space(116)
                          spacing: 0

                          Text {
                            textFormat: Text.PlainText
                            text: root.sanitizeText(monthRowItem.modelData.label)
                            color: root.fg
                            font.family: root.fontFam
                            font.pixelSize: Style.font.caption
                            font.bold: true
                          }

                          Text {
                            textFormat: Text.PlainText
                            text: monthRowItem.modelData.activeDays + "d · avg " + root.formatDuration(monthRowItem.modelData.avgSec, false) + "/d"
                            color: root.faintFg
                            font.family: root.fontFam
                            font.pixelSize: 9
                          }
                        }

                        Item {
                          Layout.fillWidth: true
                          height: Style.space(5)

                          Rectangle {
                            anchors.fill: parent
                            radius: height / 2
                            color: Qt.rgba(root.fg.r, root.fg.g, root.fg.b, 0.08)
                          }
                          Rectangle {
                            width: Math.max(height, parent.width * monthRowItem.frac)
                            height: parent.height
                            radius: height / 2
                            color: Commons.Color.accent
                            opacity: 0.78
                          }
                        }

                        Text {
                          textFormat: Text.PlainText
                          text: root.formatHoursCompact(monthRowItem.modelData.totalSec)
                          color: root.fg
                          font.family: root.fontFam
                          font.pixelSize: Style.font.caption
                          font.bold: true
                          horizontalAlignment: Text.AlignRight
                          Layout.preferredWidth: Style.space(66)
                        }

                        Text {
                          textFormat: Text.PlainText
                          text: "›"
                          color: root.faintFg
                          font.family: root.fontFam
                          font.pixelSize: Style.font.body
                        }
                      }

                      MouseArea {
                        id: monthMouse
                        anchors.fill: parent
                        hoverEnabled: true
                        cursorShape: Qt.PointingHandCursor
                        onClicked: root.filterMonthAndOpenHistory(monthRowItem.modelData.monthKey)
                      }
                    }
                  }
                }
              }
            }
          }
        }
      }
    }
  }

  component SummaryCard: Glass.GlassSurface {
    id: scard
    property string title: ""
    property string value: ""
    property string sub: ""
    property color accentColor: Commons.Color.accent
    property bool clickable: false

    signal clicked()

    implicitHeight: scardCol.implicitHeight + Style.space(16)
    shapeType: "rounded"
    borderRadius: 14
    material: "regular"
    hovered: scard.clickable && scardMouse.containsMouse

    Column {
      id: scardCol
      anchors.fill: parent
      anchors.margins: Style.space(8)
      spacing: Style.space(2)

      Text {
        textFormat: Text.PlainText
        text: scard.title
        color: scard.accentColor
        font.family: root.fontFam
        font.pixelSize: 9
        font.bold: true
        font.letterSpacing: 0.9
      }

      Text {
        textFormat: Text.PlainText
        text: scard.value
        color: root.fg
        font.family: root.fontFam
        font.pixelSize: Style.font.subtitle
        font.bold: true
        elide: Text.ElideRight
        width: parent.width
      }

      Text {
        textFormat: Text.PlainText
        text: scard.sub
        color: root.dimFg
        font.family: root.fontFam
        font.pixelSize: 10
        elide: Text.ElideRight
        width: parent.width
      }
    }

    MouseArea {
      id: scardMouse
      anchors.fill: parent
      enabled: scard.clickable
      hoverEnabled: scard.clickable
      cursorShape: scard.clickable ? Qt.PointingHandCursor : Qt.ArrowCursor
      onClicked: scard.clicked()
    }
  }

  component MetricCell: Column {
    property string label: ""
    property string val: ""
    property bool highlight: false

    spacing: Style.space(1)

    Text {
      anchors.horizontalCenter: parent.horizontalCenter
      textFormat: Text.PlainText
      text: label
      color: root.faintFg
      font.family: root.fontFam
      font.pixelSize: 9
      font.bold: true
      font.letterSpacing: 0.7
    }

    Text {
      anchors.horizontalCenter: parent.horizontalCenter
      textFormat: Text.PlainText
      text: val
      color: highlight ? Commons.Color.accent : root.fg
      font.family: root.fontFam
      font.pixelSize: Style.font.bodySmall
      font.bold: true
    }
  }
}
