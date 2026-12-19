import QtQuick
import Quickshell
import Quickshell.Io
import qs.Commons
import qs.Commons as Commons
import qs.Ui

Panel {
  id: root
  moduleName: "pravindra.gpu"
  ipcTarget: "pravindra.gpu"

  property string mode: ""
  property string power: ""
  property bool switching: false
  property bool desiredOn: false
  property string lastError: ""
  readonly property bool gpuOn: mode === "Hybrid" || mode === "AsusMuxDgpu"
  // While switching, show the requested state so the knob throws instantly.
  readonly property bool shownOn: switching ? desiredOn : gpuOn

  implicitWidth: button.implicitWidth
  implicitHeight: button.implicitHeight

  function refresh() {
    if (!statusProc.running) statusProc.running = true
  }

  function setGpu(on) {
    if (switching || on === gpuOn) return
    desiredOn = on
    switching = true
    lastError = ""
    toggleProc.command = ["sh", "-c", "\"$HOME/.local/bin/gpu-toggle\" " + (on ? "on" : "off")]
    toggleProc.running = true
  }

  Process {
    id: statusProc
    command: ["sh", "-c", "supergfxctl -g; supergfxctl -S"]
    stdout: StdioCollector {
      waitForEnd: true
      onStreamFinished: {
        const lines = String(text || "").trim().split("\n")
        root.mode = (lines[0] || "").trim()
        root.power = (lines[1] || "").trim()
      }
    }
  }

  Process {
    id: toggleProc
    stderr: StdioCollector { waitForEnd: true; onStreamFinished: root.lastError = String(text || "").trim().slice(0, 300) }
    onExited: function(exitCode) {
      root.switching = false
      if (exitCode === 0) root.lastError = ""
      root.refresh()
    }
  }

  Timer {
    interval: root.opened ? 2000 : 8000
    running: true
    repeat: true
    triggeredOnStart: true
    onTriggered: root.refresh()
  }

  BarIconButton {
    id: button
    anchors.fill: parent
    bar: root.bar
    text: ""
    slotSize: Style.bar.statusSlot
    active: root.gpuOn
    dimmed: !root.gpuOn
    tooltipText: root.opened ? "" : "NVIDIA GPU: " + (root.gpuOn ? "ON" : "OFF")
    onPressed: function(b) { root.toggle() }
  }

  KeyboardPanel {
    id: panel
    anchorItem: button
    owner: root
    bar: root.bar
    open: root.opened
    focusTarget: panel.loadedContent
    contentWidth: panel.fittedContentWidth(Style.space(300))
    contentHeight: panel.fittedContentHeight(panel.loadedContentHeight)

    content: PanelKeyCatcher {
      anchors.fill: parent
      implicitHeight: column.implicitHeight
      onActivateRequested: root.setGpu(!root.gpuOn)
      onCloseRequested: root.close()
      onTabRequested: function(direction) { root.switchPanel(direction) }

      Column {
        id: column
        anchors.left: parent.left
        anchors.right: parent.right
        anchors.top: parent.top
        spacing: Style.space(12)

        PanelSectionHeader {
          text: "Graphics"
          foreground: root.bar ? root.bar.foreground : Commons.Color.foreground
          fontFamily: root.bar ? root.bar.fontFamily : Style.font.family
        }

        Item {
          width: parent.width
          implicitHeight: Math.max(labels.implicitHeight, gpuSwitch.implicitHeight)

          Column {
            id: labels
            anchors.left: parent.left
            anchors.right: gpuSwitch.left
            anchors.rightMargin: Style.space(12)
            anchors.verticalCenter: parent.verticalCenter
            spacing: Style.space(2)

            Text {
              textFormat: Text.PlainText
              text: "NVIDIA GPU"
              color: root.bar ? root.bar.foreground : Commons.Color.foreground
              font.family: root.bar ? root.bar.fontFamily : Style.font.family
              font.pixelSize: Style.font.subtitle
            }
            Text {
              width: parent.width
              textFormat: Text.PlainText
              wrapMode: Text.Wrap
              text: root.switching
                ? (root.desiredOn ? "Turning on…" : "Turning off…")
                : (root.gpuOn ? "On" : "Off") + (root.mode ? " · " + root.mode : "") + (root.power ? " · " + root.power : "")
              color: root.bar ? root.bar.foreground : Commons.Color.foreground
              opacity: 0.7
              font.family: root.bar ? root.bar.fontFamily : Style.font.family
              font.pixelSize: Style.font.caption
            }
          }

          ToggleSwitch {
            id: gpuSwitch
            anchors.right: parent.right
            anchors.verticalCenter: parent.verticalCenter
            checked: root.shownOn
            busy: root.switching
            foreground: root.bar ? root.bar.foreground : Commons.Color.foreground
            onToggled: root.setGpu(!root.gpuOn)
          }
        }

        Text {
          visible: root.lastError !== ""
          width: parent.width
          textFormat: Text.PlainText
          wrapMode: Text.Wrap
          text: root.lastError
          color: Commons.Color.urgent
          font.family: root.bar ? root.bar.fontFamily : Style.font.family
          font.pixelSize: Style.font.caption
        }
      }
    }
  }
}
