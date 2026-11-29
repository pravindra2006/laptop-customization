import QtQuick
import QtQuick.Layouts
import Quickshell
import Quickshell.Io
import qs.Commons
import qs.Ui
import "../pravindra.liquid-glass" as Glass

BarWidget {
  id: root
  moduleName: "pravindra.resources"

  property int cpuUsage: 0
  property real prevCpuTotal: 0
  property real prevCpuIdle: 0
  property string cpuModel: ""
  property bool cpuPopupOpened: false

  property var tempCoreMap: ({})
  property var coreUsages: []
  property var prevCores: ({})

  property real memTotalKb: 0
  property real memAvailableKb: 0
  property real swapTotalKb: 0
  property real swapFreeKb: 0

  readonly property real memUsedKb: Math.max(0, memTotalKb - memAvailableKb)
  readonly property real memUsedGb: (memUsedKb / 1048576)
  readonly property real memTotalGb: (memTotalKb / 1048576)
  readonly property int memPercent: memTotalKb > 0 ? Math.round((memUsedKb / memTotalKb) * 100) : 0

  readonly property real swapUsedKb: Math.max(0, swapTotalKb - swapFreeKb)
  readonly property real swapUsedGb: (swapUsedKb / 1048576)
  readonly property real swapTotalGb: (swapTotalKb / 1048576)
  readonly property int swapPercent: swapTotalKb > 0 ? Math.round((swapUsedKb / swapTotalKb) * 100) : 0

  readonly property string cpuText: " CPU " + cpuUsage + "%"
  readonly property string ramText: "󰘚 RAM " + memPercent + "%"

  function refresh() {
    if (!statProc.running) {
      statProc.running = true
    }
  }

  function open() {
    root.cpuPopupOpened = true
    root.refresh()
  }

  function close() {
    root.cpuPopupOpened = false
  }

  function toggle() {
    if (root.cpuPopupOpened) {
      root.close()
    } else {
      root.open()
    }
  }

  IpcHandler {
    target: "pravindra.resources"
    function open() { root.open() }
    function close() { root.close() }
    function toggle() { root.toggle() }
    function refresh() { root.refresh() }
  }

  implicitWidth: contentContainer.implicitWidth
  implicitHeight: contentContainer.implicitHeight

  Process {
    id: statProc
    command: ["bash", "-c", "grep -E '^(cpu|cpu[0-9]+) ' /proc/stat; grep -E '^(MemTotal|MemAvailable|SwapTotal|SwapFree):' /proc/meminfo; grep -m1 'model name' /proc/cpuinfo"]
    stdout: SplitParser {
      onRead: function(line) {
        var str = line.trim()
        if (str.indexOf("cpu ") === 0) {
          var parts = str.split(/\s+/)
          var user = parseInt(parts[1], 10) || 0
          var nice = parseInt(parts[2], 10) || 0
          var system = parseInt(parts[3], 10) || 0
          var idle = parseInt(parts[4], 10) || 0
          var iowait = parseInt(parts[5], 10) || 0
          var irq = parseInt(parts[6], 10) || 0
          var softirq = parseInt(parts[7], 10) || 0
          var steal = parseInt(parts[8], 10) || 0

          var total = user + nice + system + idle + iowait + irq + softirq + steal
          var idleAll = idle + iowait

          if (root.prevCpuTotal > 0 && total > root.prevCpuTotal) {
            var deltaTotal = total - root.prevCpuTotal
            var deltaIdle = idleAll - root.prevCpuIdle
            if (deltaTotal > 0) {
              var usage = Math.round(100 * (1 - (deltaIdle / deltaTotal)))
              root.cpuUsage = Math.max(0, Math.min(100, usage))
            }
          } else if (root.prevCpuTotal === 0) {
            initTimer.start()
          }

          root.prevCpuTotal = total
          root.prevCpuIdle = idleAll
        } else {
          var coreMatch = str.match(/^cpu(\d+)\s+(\d+)\s+(\d+)\s+(\d+)\s+(\d+)\s+(\d+)\s+(\d+)\s+(\d+)\s+(\d+)/)
          if (coreMatch) {
            var coreIdx = parseInt(coreMatch[1], 10)
            var cUser = parseInt(coreMatch[2], 10) || 0
            var cNice = parseInt(coreMatch[3], 10) || 0
            var cSystem = parseInt(coreMatch[4], 10) || 0
            var cIdle = parseInt(coreMatch[5], 10) || 0
            var cIowait = parseInt(coreMatch[6], 10) || 0
            var cIrq = parseInt(coreMatch[7], 10) || 0
            var cSoftirq = parseInt(coreMatch[8], 10) || 0
            var cSteal = parseInt(coreMatch[9], 10) || 0

            var cTotal = cUser + cNice + cSystem + cIdle + cIowait + cIrq + cSoftirq + cSteal
            var cIdleAll = cIdle + cIowait

            var prev = root.prevCores[coreIdx]
            var cUsage = 0
            if (prev && cTotal > prev.total) {
              var cDeltaTotal = cTotal - prev.total
              var cDeltaIdle = cIdleAll - prev.idleAll
              if (cDeltaTotal > 0) {
                cUsage = Math.max(0, Math.min(100, Math.round(100 * (1 - (cDeltaIdle / cDeltaTotal)))))
              }
            }

            root.tempCoreMap[coreIdx] = {
              core: coreIdx,
              usage: cUsage,
              total: cTotal,
              idleAll: cIdleAll
            }
          } else if (str.indexOf("MemTotal:") === 0) {
            var partsMem = str.split(/\s+/)
            root.memTotalKb = parseInt(partsMem[1], 10) || 0
          } else if (str.indexOf("MemAvailable:") === 0) {
            var partsAvail = str.split(/\s+/)
            root.memAvailableKb = parseInt(partsAvail[1], 10) || 0
          } else if (str.indexOf("SwapTotal:") === 0) {
            var partsSwap = str.split(/\s+/)
            root.swapTotalKb = parseInt(partsSwap[1], 10) || 0
          } else if (str.indexOf("SwapFree:") === 0) {
            var partsFree = str.split(/\s+/)
            root.swapFreeKb = parseInt(partsFree[1], 10) || 0
          } else if (str.indexOf("model name") === 0) {
            var colonIdx = str.indexOf(":")
            if (colonIdx !== -1) {
              root.cpuModel = str.substring(colonIdx + 1).trim()
            }
          }
        }
      }
    }
    onExited: function() {
      var cores = []
      var newPrev = {}
      var keys = Object.keys(root.tempCoreMap).map(Number).sort(function(a, b) { return a - b })
      for (var i = 0; i < keys.length; i++) {
        var k = keys[i]
        var item = root.tempCoreMap[k]
        cores.push({ core: item.core, label: "Core " + item.core, usage: item.usage })
        newPrev[item.core] = { total: item.total, idleAll: item.idleAll }
      }
      root.coreUsages = cores
      root.prevCores = newPrev
    }
  }

  Timer {
    id: initTimer
    interval: 300
    repeat: false
    running: false
    onTriggered: root.refresh()
  }

  Timer {
    interval: root.cpuPopupOpened ? 1000 : Number(setting("updateInterval", 2000))
    running: true
    repeat: true
    triggeredOnStart: true
    onTriggered: root.refresh()
  }

  Item {
    id: contentContainer
    implicitWidth: root.vertical ? verticalColumn.implicitWidth : horizontalRow.implicitWidth
    implicitHeight: root.vertical ? verticalColumn.implicitHeight : horizontalRow.implicitHeight

    Row {
      id: horizontalRow
      visible: !root.vertical
      spacing: Style.space(4)
      anchors.verticalCenter: parent.verticalCenter

      WidgetButton {
        id: cpuButton
        bar: root.bar
        text: root.cpuText
        labelVisible: true
        hasVisualContent: true
        horizontalMargin: 7
        verticalPadding: 6
        tooltipText: "CPU Usage: " + root.cpuUsage + "%\nClick to view per-core breakdown"
        active: root.cpuUsage > 90 || root.cpuPopupOpened
        useActiveColor: root.cpuUsage > 90

        Glass.GlassSurface {
          anchors.fill: parent
          anchors.topMargin: Style.space(3)
          anchors.bottomMargin: Style.space(3)
          z: -1
          shapeType: "pill"
          material: root.cpuUsage > 90 ? "tinted" : "clear"
          tint: root.cpuUsage > 90 ? "#ef4444" : "#38bdf8"
          showShadow: false
          chromaticAberration: 0.22
          rimIntensity: 0.55
        }

        onPressed: function(b) {
          if (b === Qt.LeftButton) {
            root.toggle()
          } else {
            root.refresh()
          }
        }
      }

      WidgetButton {
        id: ramButton
        bar: root.bar
        text: root.ramText
        labelVisible: true
        hasVisualContent: true
        horizontalMargin: 7
        verticalPadding: 6
        tooltipText: "RAM: " + root.memUsedGb.toFixed(2) + " GB / " + root.memTotalGb.toFixed(2) + " GB (" + root.memPercent + "%)\n"
          + (root.swapTotalGb > 0 ? "Swap: " + root.swapUsedGb.toFixed(2) + " GB / " + root.swapTotalGb.toFixed(2) + " GB (" + root.swapPercent + "%)\n" : "")
          + "Click to view system breakdown"
        active: root.memPercent > 90 || root.cpuPopupOpened
        useActiveColor: root.memPercent > 90

        Glass.GlassSurface {
          anchors.fill: parent
          anchors.topMargin: Style.space(3)
          anchors.bottomMargin: Style.space(3)
          z: -1
          shapeType: "pill"
          material: root.memPercent > 90 ? "tinted" : "clear"
          tint: root.memPercent > 90 ? "#ef4444" : "#34d399"
          showShadow: false
          chromaticAberration: 0.22
          rimIntensity: 0.55
        }

        onPressed: function(b) {
          if (b === Qt.LeftButton) {
            root.toggle()
          } else {
            root.refresh()
          }
        }
      }
    }

    Column {
      id: verticalColumn
      visible: root.vertical
      spacing: Style.space(2)
      anchors.horizontalCenter: parent.horizontalCenter

      WidgetButton {
        bar: root.bar
        text: " " + root.cpuUsage + "%"
        horizontalMargin: 4
        verticalPadding: 4
        tooltipText: "CPU Usage: " + root.cpuUsage + "%\nClick to view per-core breakdown"
        onPressed: function(b) {
          if (b === Qt.LeftButton) root.toggle()
          else root.refresh()
        }
      }

      WidgetButton {
        bar: root.bar
        text: "󰘚 " + root.memPercent + "%"
        horizontalMargin: 4
        verticalPadding: 4
        tooltipText: "RAM Usage: " + root.memPercent + "%\nClick to view system breakdown"
        onPressed: function(b) {
          if (b === Qt.LeftButton) root.toggle()
          else root.refresh()
        }
      }
    }
  }

  KeyboardPanel {
    id: cpuPopup
    anchorItem: cpuButton
    owner: root
    bar: root.bar
    open: root.cpuPopupOpened
    contentWidth: cpuPopup.fittedContentWidth(Style.space(380))
    contentHeight: cpuPopup.fittedContentHeight(popupLayout.implicitHeight)

    Column {
      id: popupLayout
      anchors.fill: parent
      spacing: Style.space(12)

      // Section 1: CPU Hardware Card
      Rectangle {
        width: parent.width
        implicitHeight: cpuCardCol.implicitHeight + Style.space(20)
        radius: Style.cornerRadius
        color: Qt.rgba(1.0, 1.0, 1.0, 0.04)
        border.width: 1
        border.color: Qt.rgba(1.0, 1.0, 1.0, 0.10)

        Column {
          id: cpuCardCol
          anchors.fill: parent
          anchors.margins: Style.space(10)
          spacing: Style.space(8)

          Item {
            width: parent.width
            implicitHeight: Math.max(cpuHeaderInfo.implicitHeight, cpuUsageText.implicitHeight)

            Row {
              id: cpuHeaderInfo
              spacing: Style.space(8)
              anchors.left: parent.left
              anchors.verticalCenter: parent.verticalCenter

              Text {
                text: ""
                color: "#38bdf8"
                font.family: Style.font.family
                font.pixelSize: Style.font.title
                anchors.verticalCenter: parent.verticalCenter
              }

              Column {
                spacing: 1
                Text {
                  text: "PROCESSOR"
                  color: Qt.rgba(Color.foreground.r, Color.foreground.g, Color.foreground.b, 0.55)
                  font.family: Style.font.family
                  font.pixelSize: Style.font.caption
                  font.bold: true
                  font.letterSpacing: 1.1
                }
                Text {
                  textFormat: Text.PlainText
                  text: root.cpuModel !== "" ? root.cpuModel : "CPU Core"
                  color: Color.foreground
                  font.family: Style.font.family
                  font.pixelSize: Style.font.bodySmall
                  font.bold: true
                  elide: Text.ElideRight
                  width: Style.space(220)
                }
              }
            }

            Text {
              id: cpuUsageText
              text: root.cpuUsage + "%"
              color: root.cpuUsage > 85 ? "#f87171" : (root.cpuUsage > 55 ? "#fbbf24" : "#38bdf8")
              font.family: Style.font.family
              font.pixelSize: Style.font.title
              font.bold: true
              anchors.verticalCenter: parent.verticalCenter
              anchors.right: parent.right
            }
          }

          // CPU Progress Bar
          Rectangle {
            width: parent.width
            height: Style.space(6)
            radius: height / 2
            color: Qt.rgba(1.0, 1.0, 1.0, 0.08)

            Rectangle {
              height: parent.height
              radius: height / 2
              width: Math.max(height, parent.width * (root.cpuUsage / 100))
              gradient: Gradient {
                orientation: Gradient.Horizontal
                GradientStop { position: 0.0; color: root.cpuUsage > 85 ? "#ef4444" : (root.cpuUsage > 55 ? "#f59e0b" : "#0284c7") }
                GradientStop { position: 1.0; color: root.cpuUsage > 85 ? "#f87171" : (root.cpuUsage > 55 ? "#fbbf24" : "#38bdf8") }
              }
              Behavior on width { NumberAnimation { duration: Style.duration(240); easing.type: Easing.OutCubic } }
            }
          }
        }
      }

      // Section 2: Memory (RAM) Hardware Card
      Rectangle {
        width: parent.width
        implicitHeight: ramCardCol.implicitHeight + Style.space(20)
        radius: Style.cornerRadius
        color: Qt.rgba(1.0, 1.0, 1.0, 0.04)
        border.width: 1
        border.color: Qt.rgba(1.0, 1.0, 1.0, 0.10)

        Column {
          id: ramCardCol
          anchors.fill: parent
          anchors.margins: Style.space(10)
          spacing: Style.space(8)

          Item {
            width: parent.width
            implicitHeight: Math.max(ramHeaderInfo.implicitHeight, ramPercentText.implicitHeight)

            Row {
              id: ramHeaderInfo
              spacing: Style.space(8)
              anchors.left: parent.left
              anchors.verticalCenter: parent.verticalCenter

              Text {
                text: "󰘚"
                color: "#34d399"
                font.family: Style.font.family
                font.pixelSize: Style.font.title
                anchors.verticalCenter: parent.verticalCenter
              }

              Column {
                spacing: 1
                Text {
                  text: "SYSTEM MEMORY"
                  color: Qt.rgba(Color.foreground.r, Color.foreground.g, Color.foreground.b, 0.55)
                  font.family: Style.font.family
                  font.pixelSize: Style.font.caption
                  font.bold: true
                  font.letterSpacing: 1.1
                }
                Text {
                  text: root.memUsedGb.toFixed(1) + " GB / " + root.memTotalGb.toFixed(1) + " GB"
                  color: Color.foreground
                  font.family: Style.font.family
                  font.pixelSize: Style.font.bodySmall
                  font.bold: true
                }
              }
            }

            Text {
              id: ramPercentText
              text: root.memPercent + "%"
              color: root.memPercent > 85 ? "#f87171" : (root.memPercent > 70 ? "#fbbf24" : "#34d399")
              font.family: Style.font.family
              font.pixelSize: Style.font.title
              font.bold: true
              anchors.verticalCenter: parent.verticalCenter
              anchors.right: parent.right
            }
          }

          // RAM Progress Bar
          Rectangle {
            width: parent.width
            height: Style.space(6)
            radius: height / 2
            color: Qt.rgba(1.0, 1.0, 1.0, 0.08)

            Rectangle {
              height: parent.height
              radius: height / 2
              width: Math.max(height, parent.width * (root.memPercent / 100))
              gradient: Gradient {
                orientation: Gradient.Horizontal
                GradientStop { position: 0.0; color: root.memPercent > 85 ? "#ef4444" : (root.memPercent > 70 ? "#f59e0b" : "#059669") }
                GradientStop { position: 1.0; color: root.memPercent > 85 ? "#f87171" : (root.memPercent > 70 ? "#fbbf24" : "#34d399") }
              }
              Behavior on width { NumberAnimation { duration: Style.duration(240); easing.type: Easing.OutCubic } }
            }
          }

          // Swap sub-row if swap exists
          Row {
            visible: root.swapTotalGb > 0
            width: parent.width
            spacing: Style.space(8)

            Text {
              text: "Swap:"
              color: Qt.rgba(Color.foreground.r, Color.foreground.g, Color.foreground.b, 0.55)
              font.family: Style.font.family
              font.pixelSize: Style.font.caption
            }
            Text {
              text: root.swapUsedGb.toFixed(1) + " GB / " + root.swapTotalGb.toFixed(1) + " GB (" + root.swapPercent + "%)"
              color: Color.foreground
              font.family: Style.font.family
              font.pixelSize: Style.font.caption
            }
          }
        }
      }

      // Section 3: Core Breakdown Header
      PanelSectionHeader {
        text: "CORE ACTIVITY (" + root.coreUsages.length + " THREADS)"
        foreground: Color.foreground
      }

      Flickable {
        width: parent.width
        implicitHeight: Math.min(Style.space(220), coreGrid.implicitHeight)
        contentWidth: width
        contentHeight: coreGrid.implicitHeight
        clip: true
        boundsBehavior: Flickable.StopAtBounds

        Grid {
          id: coreGrid
          width: parent.width
          columns: 2
          spacing: Style.space(6)

          Repeater {
            model: root.coreUsages

            Item {
              required property var modelData
              width: (coreGrid.width - Style.space(6)) / 2
              height: Style.space(28)

              Rectangle {
                anchors.fill: parent
                radius: 6
                color: Qt.rgba(1.0, 1.0, 1.0, 0.04)
                border.width: 1
                border.color: Qt.rgba(1.0, 1.0, 1.0, 0.08)
                clip: true

                Rectangle {
                  anchors.left: parent.left
                  anchors.top: parent.top
                  anchors.bottom: parent.bottom
                  width: Math.max(0, parent.width * (Math.min(100, modelData.usage) / 100))
                  radius: 5
                  color: modelData.usage > 85 ? Qt.rgba(0.94, 0.27, 0.27, 0.35) : (modelData.usage > 50 ? Qt.rgba(0.98, 0.75, 0.14, 0.28) : Qt.rgba(0.22, 0.74, 0.97, 0.22))

                  Behavior on width {
                    NumberAnimation { duration: Style.duration(180); easing.type: Easing.OutCubic }
                  }
                }

                Item {
                  anchors.fill: parent
                  anchors.leftMargin: Style.space(8)
                  anchors.rightMargin: Style.space(8)

                  Text {
                    text: "Core " + modelData.core
                    color: Color.foreground
                    font.family: Style.font.family
                    font.pixelSize: Style.font.caption
                    font.bold: true
                    anchors.left: parent.left
                    anchors.verticalCenter: parent.verticalCenter
                    opacity: 0.85
                  }

                  Text {
                    text: modelData.usage + "%"
                    color: modelData.usage > 85 ? "#f87171" : (modelData.usage > 50 ? "#fbbf24" : Color.foreground)
                    font.family: Style.font.family
                    font.pixelSize: Style.font.caption
                    font.bold: true
                    anchors.right: parent.right
                    anchors.verticalCenter: parent.verticalCenter
                  }
                }
              }
            }
          }
        }
      }

      PanelSeparator {
        foreground: Color.foreground
      }

      Glass.GlassButton {
        width: parent.width
        text: "Open System Monitor (btop)"
        iconText: "󰢩"
        effect: "shimmer"
        onClicked: {
          root.close()
          if (root.bar) {
            root.bar.run("omarchy-launch-or-focus-tui btop")
          }
        }
      }
    }
  }
}
