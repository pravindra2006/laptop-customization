import QtQuick
import QtQuick.Layouts
import Quickshell
import Quickshell.Io
import qs.Commons
import qs.Ui
import "../pravindra.liquid-glass" as Glass

BarWidget {
  id: root
  moduleName: "pravindra.extra-tools"

  // ---------------------------------------------------------------------------
  // Hardware State Properties
  // ---------------------------------------------------------------------------

  // Fan & Thermals
  property int cpuFan: 0
  property int gpuFan: 0
  property int highestFan: Math.max(cpuFan, gpuFan)
  property int cpuTemp: 0
  property int gpuTemp: 0
  property string fanModeId: "chill"
  property string fanDisplayName: "Silent"
  property string fanStatusLabel: "Quiet Mode"
  property string fanColor: "#94a3b8"
  property bool boostActive: false
  property int boostRemaining: 0
  property bool acPower: true

  // Maximum Fan Speed (120s)
  property bool maxFanActive: false
  property int maxFanRemaining: 0
  property string maxFanCountdown: "02:00"
  property bool maxFanSupported: true
  property string maxFanError: ""
  property bool inlineExpanded: false

  // GPU Mode (ASUS supergfxd)
  property string gpuState: "OFF"
  property string gpuMode: "Integrated"
  property bool gpuSwitching: false

  // Keyboard Backlight
  property int kbdPct: 0
  property bool kbdOn: false

  // Display Refresh Rate
  property string refreshRate: "144"

  // UI State
  property bool popupOpened: false
  readonly property bool opened: popupOpened

  IpcHandler {
    target: "pravindra.extra-tools"
    function toggle() { root.toggle() }
    function open() { root.open() }
    function close() { root.close() }
    function toggleInline() { root.inlineExpanded = !root.inlineExpanded }
    function startMaxFan() { root.startMaxFan() }
    function stopMaxFan() { root.stopMaxFan() }
  }

  // ---------------------------------------------------------------------------
  // Action Helpers
  // ---------------------------------------------------------------------------

  function open() {
    root.popupOpened = true
    root.refreshAll()
  }

  function close() {
    root.popupOpened = false
  }

  function toggle() {
    if (root.popupOpened) {
      root.close()
    } else {
      root.open()
    }
  }

  function refreshAll() {
    fanProc.running = true
    gpuProc.running = true
    kbdProc.running = true
    hzProc.running = true
  }

  function startMaxFan() {
    fanActionProc.command = ["/home/pravindra/.local/bin/omarchy-fan-control", "max-fan", "120"]
    fanActionProc.running = true
  }

  function stopMaxFan() {
    fanActionProc.command = ["/home/pravindra/.local/bin/omarchy-fan-control", "stop-max-fan"]
    fanActionProc.running = true
  }

  function toggleMaxFan() {
    if (root.maxFanActive) {
      root.stopMaxFan()
    } else {
      root.startMaxFan()
    }
  }

  Timer {
    id: countdownTicker
    interval: 1000
    repeat: true
    running: root.maxFanActive && root.maxFanRemaining > 0
    onTriggered: {
      if (root.maxFanRemaining > 0) {
        root.maxFanRemaining--
        var m = Math.floor(root.maxFanRemaining / 60)
        var s = root.maxFanRemaining % 60
        root.maxFanCountdown = (m < 10 ? "0" + m : m) + ":" + (s < 10 ? "0" + s : s)
        if (root.maxFanRemaining === 0) {
          root.stopMaxFan()
        }
      }
    }
  }

  function setFanProfile(profile) {
    fanActionProc.command = ["/home/pravindra/.local/bin/omarchy-fan-control", "set", profile]
    fanActionProc.running = true
  }

  function cycleFanProfile() {
    fanActionProc.command = ["/home/pravindra/.local/bin/omarchy-fan-control", "cycle"]
    fanActionProc.running = true
  }

  function toggleGpu() {
    if (root.gpuSwitching) return
    root.gpuSwitching = true
    gpuToggleProc.running = true
  }

  function setGpuMode(targetMode) {
    if (targetMode === "eco" && root.gpuState !== "OFF") {
      root.toggleGpu()
    } else if (targetMode === "dgpu" && root.gpuState !== "ON") {
      root.toggleGpu()
    }
  }

  function cycleKbdBrightness() {
    kbdActionProc.command = ["/home/pravindra/.local/bin/omarchy-keyboard-backlight", "cycle"]
    kbdActionProc.running = true
  }

  function toggleHz() {
    hzToggleProc.running = true
  }

  function formatRpm(rpm) {
    return rpm > 0 ? (rpm + " RPM") : "Silent"
  }

  // ---------------------------------------------------------------------------
  // Background Probes & Polling
  // ---------------------------------------------------------------------------

  Process {
    id: fanProc
    command: ["/home/pravindra/.local/bin/omarchy-fan-control", "--json"]
    stdout: SplitParser {
      onRead: function(line) {
        var str = line.trim()
        if (!str.startsWith("{")) return
        try {
          var data = JSON.parse(str)
          root.cpuFan = data.cpu_fan || data.cpu_fan_rpm || 0
          root.gpuFan = data.gpu_fan || data.gpu_fan_rpm || 0
          root.cpuTemp = data.cpu_temp || 0
          root.gpuTemp = data.gpu_temp || 0
          root.fanModeId = data.mode_id || "chill"
          root.fanDisplayName = data.display_name || "Silent"
          root.fanStatusLabel = data.status_label || "Quiet Mode"
          root.fanColor = data.color || "#94a3b8"
          root.boostActive = !!data.boost_active || !!data.max_fan_active
          root.boostRemaining = data.boost_remaining || data.max_fan_remaining || 0
          root.maxFanActive = !!data.max_fan_active || !!data.boost_active
          root.maxFanRemaining = data.max_fan_remaining || data.boost_remaining || 0
          root.maxFanCountdown = data.max_fan_countdown || (root.maxFanActive ? "02:00" : "00:00")
          root.maxFanSupported = (data.max_fan_supported !== undefined) ? !!data.max_fan_supported : true
          root.maxFanError = data.max_fan_error || ""
          root.acPower = !!data.ac_power
        } catch (e) {}
      }
    }
  }

  Process {
    id: fanActionProc
    onExited: fanProc.running = true
  }

  Process {
    id: gpuProc
    command: ["/home/pravindra/.local/bin/omarchy-gpu-toggle", "--status"]
    stdout: SplitParser {
      onRead: function(line) {
        var parts = line.trim().split("|")
        if (parts.length >= 2) {
          root.gpuMode = parts[0]
          root.gpuState = (parts[0] === "Hybrid") ? "ON" : "OFF"
        }
      }
    }
  }

  Process {
    id: gpuToggleProc
    command: ["/home/pravindra/.local/bin/omarchy-gpu-toggle"]
    onExited: {
      root.gpuSwitching = false
      gpuProc.running = true
    }
  }

  Process {
    id: kbdProc
    command: ["/home/pravindra/.local/bin/omarchy-keyboard-backlight", "get-json"]
    stdout: SplitParser {
      onRead: function(line) {
        try {
          var d = JSON.parse(line.trim())
          if (d && typeof d.brightness === "number") {
            root.kbdPct = d.percentage || 0
            root.kbdOn = !!d.isOn
          }
        } catch (e) {}
      }
    }
  }

  Process {
    id: kbdActionProc
    onExited: kbdProc.running = true
  }

  Process {
    id: hzProc
    command: ["/home/pravindra/.local/bin/waybar-refresh-rate"]
    stdout: SplitParser {
      onRead: function(line) {
        try {
          var d = JSON.parse(line.trim())
          root.refreshRate = (d.text && d.text.indexOf("144Hz") !== -1) ? "144" : "60"
        } catch (e) {}
      }
    }
  }

  Process {
    id: hzToggleProc
    command: ["/home/pravindra/.local/bin/waybar-refresh-rate", "--toggle"]
    onExited: hzProc.running = true
  }

  Timer {
    interval: 3000
    running: true
    repeat: true
    triggeredOnStart: true
    onTriggered: root.refreshAll()
  }

  // ---------------------------------------------------------------------------
  // Bar Layout (Supports Inline Expand Mode)
  // ---------------------------------------------------------------------------

  implicitWidth: contentRow.implicitWidth
  implicitHeight: root.barSize

  Row {
    id: contentRow
    anchors.verticalCenter: parent.verticalCenter
    spacing: Style.space(2)

    Row {
      visible: root.inlineExpanded
      spacing: Style.space(2)

      // 1. Fan Profile / Max Fan
      WidgetButton {
        bar: root.bar
        horizontalMargin: 6
        verticalPadding: 6
        text: root.maxFanActive ? ("🚀 " + root.maxFanCountdown) : ("󰈐 " + root.formatRpm(root.highestFan))
        active: root.maxFanActive
        useActiveColor: root.maxFanActive
        tooltipText: root.maxFanActive ?
          ("Max Fan Active (" + root.maxFanCountdown + " remaining)\nClick to Stop") :
          ("Fan: " + root.fanDisplayName + " (" + root.cpuTemp + "°C)\nLeft-Click: Cycle Profile • Right-Click: Max Fan")
        onPressed: function(btn) {
          if (btn === Qt.RightButton || root.maxFanActive) {
            root.toggleMaxFan()
          } else {
            root.cycleFanProfile()
          }
        }
      }

      // 2. GPU Mode
      WidgetButton {
        bar: root.bar
        horizontalMargin: 6
        verticalPadding: 6
        text: root.gpuMode === "Hybrid" ? "󰢮 dGPU" : "󰢮 Eco"
        active: root.gpuState === "ON"
        useActiveColor: true
        tooltipText: "GPU Mode: " + (root.gpuMode === "Hybrid" ? "Hybrid (dGPU Active)" : "Integrated (Eco Mode)") + "\nClick to toggle"
        onPressed: function() {
          root.toggleGpu()
        }
      }

      // 3. Refresh Rate
      WidgetButton {
        bar: root.bar
        horizontalMargin: 6
        verticalPadding: 6
        text: "󰍹 " + root.refreshRate + "Hz"
        tooltipText: "Refresh Rate: " + root.refreshRate + "Hz\nClick to switch 60Hz ↔ 144Hz"
        onPressed: function() {
          root.toggleHz()
        }
      }

      // 4. Keyboard Backlight
      WidgetButton {
        bar: root.bar
        horizontalMargin: 6
        verticalPadding: 6
        text: "󰌌 " + (root.kbdOn ? root.kbdPct + "%" : "OFF")
        active: root.kbdOn
        useActiveColor: true
        tooltipText: "Keyboard Backlight: " + (root.kbdOn ? root.kbdPct + "%" : "OFF") + "\nClick to cycle brightness"
        onPressed: function() {
          root.cycleKbdBrightness()
        }
      }
    }

    // Main Fan / Expand Trigger
    WidgetButton {
      id: barButton
      bar: root.bar
      anchors.verticalCenter: parent.verticalCenter
      horizontalMargin: 6
      verticalPadding: 6
      text: root.maxFanActive
        ? ("🚀 " + root.maxFanCountdown + " ")
        : (root.inlineExpanded ? "" : (root.highestFan > 0 ? ("󰈐 " + root.highestFan + " ") : "󰈐 "))
      active: root.maxFanActive || root.popupOpened || root.inlineExpanded
      useActiveColor: root.maxFanActive
      tooltipText: root.maxFanActive ?
        ("Max Fan Active (" + root.maxFanCountdown + ")\nLeft-Click: Open Panel • Right-Click: Expand/Collapse Bar") :
        "Fan & Hardware Controls\n• Left-Click: Open Panel\n• Right-Click: Expand/Collapse Bar Icons"

      Glass.GlassSurface {
        anchors.fill: parent
        anchors.topMargin: Style.space(2)
        anchors.bottomMargin: Style.space(2)
        z: -1
        shapeType: "pill"
        material: root.maxFanActive ? "tinted" : "clear"
        tint: root.maxFanActive ? "#ef4444" : Color.accent
        showShadow: false
        chromaticAberration: 0.25
        rimIntensity: 0.55
      }

      onPressed: function(btn) {
        if (btn === Qt.RightButton) {
          root.inlineExpanded = !root.inlineExpanded
        } else {
          root.toggle()
        }
      }
    }
  }

  // ---------------------------------------------------------------------------
  // Organised Expandable Control Panel
  // ---------------------------------------------------------------------------

  PopupCard {
    id: popup
    anchorItem: barButton
    owner: root
    bar: root.bar
    open: root.popupOpened
    contentWidth: popup.fittedContentWidth(Style.space(320))
    contentHeight: popup.fittedContentHeight(mainCol.implicitHeight)

    Column {
      id: mainCol
      width: parent.width
      spacing: Style.space(8)

      // 1. Hero Header: Active Mode + Live Temps + Bar Expand Toggle
      PanelHero {
        title: root.maxFanActive ? ("Max Fan • " + root.maxFanCountdown) : root.fanDisplayName
        meta: "CPU " + root.cpuTemp + "°C  •  GPU " + root.gpuTemp + "°C  •  " + (root.acPower ? "AC" : "Battery")
        iconComponent: Text {
          textFormat: Text.PlainText
          text: root.maxFanActive ? "🚀" : "󰈐"
          color: root.maxFanActive ? "#ef4444" : root.fanColor
          font.family: Style.font.family
          font.pixelSize: Style.font.display
        }
        trailingControl: Glass.GlassButton {
          text: root.inlineExpanded ? "Collapse" : "Expand"
          iconText: root.inlineExpanded ? "" : ""
          size: "xs"
          effect: "shimmer"
          tooltipText: "Expand / collapse quick icons on the top bar"
          onClicked: root.inlineExpanded = !root.inlineExpanded
        }
      }

      PanelSeparator { foreground: Color.foreground }

      // 2. Live Fan Speeds + Max Fan Boost
      PanelSectionHeader {
        text: "COOLING & FAN SPEED"
        foreground: Color.foreground
      }

      Row {
        width: parent.width
        spacing: Style.space(6)

        Repeater {
          model: [
            { label: "CPU FAN", rpm: root.cpuFan, temp: root.cpuTemp },
            { label: "GPU FAN", rpm: root.gpuFan, temp: root.gpuTemp }
          ]

          delegate: Glass.GlassSurface {
            required property var modelData
            width: (mainCol.width - Style.space(6)) / 2
            implicitHeight: cardInner.implicitHeight + Style.space(12)
            shapeType: "rounded"
            borderRadius: 16
            material: root.maxFanActive ? "tinted" : "regular"
            tint: "#ef4444"
            active: root.maxFanActive

            RowLayout {
              id: cardInner
              anchors.fill: parent
              anchors.leftMargin: Style.space(10)
              anchors.rightMargin: Style.space(10)
              spacing: Style.space(6)

              Column {
                Layout.fillWidth: true
                spacing: Style.space(1)

                Text {
                  textFormat: Text.PlainText
                  text: modelData.label
                  color: Color.muted
                  font.family: Style.font.family
                  font.pixelSize: 10
                  font.bold: true
                }

                Text {
                  textFormat: Text.PlainText
                  text: root.formatRpm(modelData.rpm)
                  color: root.maxFanActive ? "#ef4444" : Color.foreground
                  font.family: Style.font.family
                  font.pixelSize: Style.font.bodySmall
                  font.bold: true
                }
              }

              Text {
                textFormat: Text.PlainText
                text: modelData.temp + "°C"
                color: Color.muted
                font.family: Style.font.family
                font.pixelSize: Style.font.caption
                font.bold: true
                Layout.alignment: Qt.AlignVCenter
              }
            }
          }
        }
      }

      // Max Fan Error Banner (only when unsupported/error)
      Glass.GlassSurface {
        visible: !root.maxFanSupported || (root.maxFanError !== "")
        width: parent.width
        implicitHeight: errText.implicitHeight + Style.space(10)
        shapeType: "rounded"
        borderRadius: 14
        material: "tinted"
        tint: "#ef4444"

        Text {
          id: errText
          textFormat: Text.PlainText
          anchors.centerIn: parent
          width: parent.width - Style.space(12)
          text: root.maxFanError || "Max fan control requires elevated permission or custom fan curve support"
          color: "#ef4444"
          wrapMode: Text.Wrap
          horizontalAlignment: Text.AlignHCenter
          font.family: Style.font.family
          font.pixelSize: Style.font.caption
        }
      }

      // Max Fan 120s Action Row
      Row {
        width: parent.width
        spacing: Style.space(6)

        Glass.GlassButton {
          width: root.maxFanActive ? (mainCol.width - Style.space(6)) * 0.65 : mainCol.width
          text: root.maxFanActive ? ("Max Fan • " + root.maxFanCountdown) : "Max Fan Boost (120s)"
          iconText: "🚀"
          accent: "#ef4444"
          selected: root.maxFanActive
          effect: "shimmer"
          tooltipText: root.maxFanActive ?
            ("100% Fan Speed Active: " + root.maxFanCountdown + " remaining\nClick to stop") :
            "Run CPU & GPU fans at 100% for 120 seconds"
          onClicked: root.toggleMaxFan()
        }

        Glass.GlassButton {
          visible: root.maxFanActive
          width: (mainCol.width - Style.space(6)) * 0.35
          text: "Stop"
          iconText: "⏹"
          accent: "#ef4444"
          effect: "ripple"
          tooltipText: "Stop max fan boost and restore previous profile"
          onClicked: root.stopMaxFan()
        }
      }

      PanelSeparator { foreground: Color.foreground }

      // 3. Fan Profiles
      PanelSectionHeader {
        text: "FAN PROFILE"
        foreground: Color.foreground
      }

      Grid {
        width: parent.width
        columns: 2
        spacing: Style.space(6)

        Repeater {
          model: [
            { id: "chill",       cmd: "chill",       label: "Chill",   icon: "❄️", accent: "#00f0ff", tip: "Ultra-Chill: Keeps temperature ≤ 40°C" },
            { id: "auto",        cmd: "auto",        label: "Auto",    icon: "󰚩",  accent: "#38bdf8", tip: "Auto: Adaptive cooling curve" },
            { id: "balanced",    cmd: "balanced",    label: "Dynamic", icon: "󰈐",  accent: "#22c55e", tip: "Dynamic: Balanced airflow" },
            { id: "performance", cmd: "performance", label: "Turbo",   icon: "󰓅",  accent: "#f43f5e", tip: "Turbo: Aggressive cooling" }
          ]

          delegate: Glass.GlassButton {
            required property var modelData
            width: (mainCol.width - Style.space(6)) / 2
            text: modelData.label
            iconText: modelData.icon
            selected: root.fanModeId === modelData.id && !root.boostActive
            accent: modelData.accent
            effect: "shimmer"
            tooltipText: modelData.tip
            onClicked: root.setFanProfile(modelData.cmd)
          }
        }
      }

      Glass.GlassButton {
        width: parent.width
        text: "Silent"
        iconText: "󰒲"
        selected: root.fanModeId === "quiet" && !root.boostActive
        accent: "#94a3b8"
        effect: "shimmer"
        tooltipText: "Silent: Low-noise quiet mode"
        onClicked: root.setFanProfile("power-saver")
      }

      PanelSeparator { foreground: Color.foreground }

      // 4. GPU & Quick Hardware Toggles
      PanelSectionHeader {
        text: "GPU & QUICK TOGGLES"
        foreground: Color.foreground
      }

      Row {
        width: parent.width
        spacing: Style.space(6)

        Glass.GlassButton {
          width: (mainCol.width - Style.space(6)) / 2
          text: "Eco GPU"
          iconText: "󰢮"
          selected: root.gpuState === "OFF"
          accent: "#22c55e"
          effect: "shimmer"
          tooltipText: "Integrated GPU: Eco mode (battery saving)"
          onClicked: root.setGpuMode("eco")
        }

        Glass.GlassButton {
          width: (mainCol.width - Style.space(6)) / 2
          text: "dGPU"
          iconText: "󰢮"
          selected: root.gpuState === "ON"
          accent: "#f59e0b"
          effect: "shimmer"
          tooltipText: "Hybrid NVIDIA dGPU: High performance"
          onClicked: root.setGpuMode("dgpu")
        }
      }

      Row {
        width: parent.width
        spacing: Style.space(6)

        Glass.GlassButton {
          width: (mainCol.width - Style.space(6)) / 2
          text: root.refreshRate + "Hz"
          iconText: "󰍹"
          effect: "glow"
          tooltipText: "Refresh rate: Click to switch 60Hz ↔ 144Hz"
          onClicked: root.toggleHz()
        }

        Glass.GlassButton {
          width: (mainCol.width - Style.space(6)) / 2
          text: "Kbd " + (root.kbdOn ? root.kbdPct + "%" : "OFF")
          iconText: "󰌌"
          selected: root.kbdOn
          effect: "glow"
          tooltipText: "Keyboard backlight: Click to cycle brightness"
          onClicked: root.cycleKbdBrightness()
        }
      }
    }
  }
}
