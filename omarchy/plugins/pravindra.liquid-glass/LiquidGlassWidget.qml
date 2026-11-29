import QtQuick
import QtQuick.Layouts
import Quickshell
import Quickshell.Io
import qs.Commons
import qs.Ui
import qs.Commons as Commons

BarWidget {
  id: root
  moduleName: "pravindra.liquid-glass"

  property bool popupOpened: false
  readonly property bool opened: popupOpened

  // Live Optical Tuning Parameters (matching dashersw/liquid-glass-js & @glass-ui/button)
  property string activeMaterial: "regular" // "regular" | "clear" | "tinted"
  property string activeEffect: "shimmer"   // "shimmer" | "glow" | "ripple" | "lift" | "scale" | "none"
  property real edgeIntensity: 0.45
  property real rimIntensity: 0.68
  property real cornerBoost: 0.55
  property real chromaticAberration: 0.42
  property real tintOpacity: 0.34
  property bool warpEnabled: true
  property int clickCount: 0

  function open() { root.popupOpened = true }
  function close() { root.popupOpened = false }
  function toggle() { root.popupOpened = !root.popupOpened }

  IpcHandler {
    target: "pravindra.liquid-glass"
    function toggle() { root.toggle() }
    function open() { root.open() }
    function close() { root.close() }
  }

  implicitWidth: triggerBtn.implicitWidth
  implicitHeight: root.barSize

  WidgetButton {
    id: triggerBtn
    bar: root.bar
    anchors.verticalCenter: parent.verticalCenter
    fixedWidth: Style.space(26)
    fixedHeight: root.barSize
    text: "󰂵"
    active: root.popupOpened
    useActiveColor: false
    tooltipText: "Liquid Glass UI Studio\nClick to inspect materials, effects & optics"

    GlassSurface {
      width: Style.space(22)
      height: Style.space(22)
      anchors.centerIn: parent
      z: -1
      shapeType: "circle"
      material: root.popupOpened ? "tinted" : "clear"
      showShadow: false
      chromaticAberration: 0.28
      rimIntensity: 0.62
    }

    onPressed: function() { root.toggle() }
  }

  KeyboardPanel {
    id: popup
    anchorItem: triggerBtn
    owner: root
    bar: root.bar
    open: root.popupOpened
    contentWidth: popup.fittedContentWidth(Style.space(350))
    contentHeight: popup.fittedContentHeight(mainCol.implicitHeight)

    Column {
      id: mainCol
      width: parent.width
      spacing: Style.space(8)

      PanelHero {
        title: "Liquid Glass UI"
        meta: "@glass-ui/button  •  liquid-glass-js"
        iconComponent: Text {
          textFormat: Text.PlainText
          text: "󰂵"
          color: Commons.Color.accent
          font.family: Style.font.family
          font.pixelSize: Style.font.display
        }
        trailingControl: GlassButton {
          text: "Reset"
          size: "xs"
          material: "clear"
          effect: "glow"
          onClicked: {
            root.activeMaterial = "regular"
            root.activeEffect = "shimmer"
            root.edgeIntensity = 0.45
            root.rimIntensity = 0.68
            root.cornerBoost = 0.55
            root.chromaticAberration = 0.42
            root.tintOpacity = 0.34
            root.warpEnabled = true
          }
        }
      }

      PanelSeparator { foreground: Color.foreground }

      // 1. Nested Glass Container + Interactive @glass-ui/button Variants
      PanelSectionHeader {
        text: "NESTED GLASS & @GLASS-UI/BUTTON"
        foreground: Color.foreground
      }

      GlassSurface {
        width: parent.width
        implicitHeight: nestedCol.implicitHeight + Style.space(18)
        shapeType: "rounded"
        borderRadius: 24
        material: root.activeMaterial
        tintOpacity: root.tintOpacity
        edgeIntensity: root.edgeIntensity
        rimIntensity: root.rimIntensity
        cornerBoost: root.cornerBoost
        chromaticAberration: root.chromaticAberration
        warp: root.warpEnabled

        Column {
          id: nestedCol
          anchors.centerIn: parent
          width: parent.width - Style.space(18)
          spacing: Style.space(8)

          // Row of the 3 Glass Materials
          Row {
            width: parent.width
            spacing: Style.space(6)

            Repeater {
              model: [
                { key: "regular", label: "Regular" },
                { key: "clear",   label: "Clear" },
                { key: "tinted",  label: "Tinted" }
              ]

              delegate: GlassButton {
                required property var modelData
                width: (nestedCol.width - Style.space(12)) / 3
                text: modelData.label
                size: "sm"
                shapeType: "pill"
                material: modelData.key
                selected: root.activeMaterial === modelData.key
                effect: root.activeEffect
                edgeIntensity: root.edgeIntensity
                rimIntensity: root.rimIntensity
                cornerBoost: root.cornerBoost
                chromaticAberration: root.chromaticAberration
                tintOpacity: root.tintOpacity
                warp: root.warpEnabled
                onClicked: {
                  root.activeMaterial = modelData.key
                  root.clickCount++
                }
              }
            }
          }

          // Row of the 3 liquid-glass-js Shapes: Pill, Rounded, Circle
          Row {
            anchors.horizontalCenter: parent.horizontalCenter
            spacing: Style.space(8)

            GlassButton {
              text: "Continue"
              iconText: "✦"
              shapeType: "pill"
              material: root.activeMaterial
              effect: root.activeEffect
              edgeIntensity: root.edgeIntensity
              rimIntensity: root.rimIntensity
              cornerBoost: root.cornerBoost
              chromaticAberration: root.chromaticAberration
              tintOpacity: root.tintOpacity
              warp: root.warpEnabled
              onClicked: root.clickCount++
            }

            GlassButton {
              text: "Rounded"
              shapeType: "rounded"
              borderRadius: 14
              material: root.activeMaterial
              effect: root.activeEffect
              edgeIntensity: root.edgeIntensity
              rimIntensity: root.rimIntensity
              cornerBoost: root.cornerBoost
              chromaticAberration: root.chromaticAberration
              tintOpacity: root.tintOpacity
              warp: root.warpEnabled
              onClicked: root.clickCount++
            }

            GlassButton {
              iconText: "✓"
              shapeType: "circle"
              size: "icon"
              material: "tinted"
              effect: root.activeEffect
              edgeIntensity: root.edgeIntensity
              rimIntensity: root.rimIntensity
              cornerBoost: root.cornerBoost
              chromaticAberration: root.chromaticAberration
              tintOpacity: root.tintOpacity
              warp: root.warpEnabled
              onClicked: root.clickCount++
            }
          }
        }
      }

      PanelSeparator { foreground: Color.foreground }

      // 2. Hover & Press Effect Selector
      PanelSectionHeader {
        text: "INTERACTION EFFECTS (HOVER / PRESS)"
        foreground: Color.foreground
      }

      Grid {
        width: parent.width
        columns: 3
        spacing: Style.space(6)

        Repeater {
          model: [
            { key: "shimmer", label: "Shimmer" },
            { key: "glow",    label: "Glow" },
            { key: "ripple",  label: "Ripple" },
            { key: "lift",    label: "Lift" },
            { key: "scale",   label: "Scale" },
            { key: "none",    label: "Squash" }
          ]

          delegate: GlassButton {
            required property var modelData
            width: (mainCol.width - Style.space(12)) / 3
            size: "sm"
            text: modelData.label
            selected: root.activeEffect === modelData.key
            effect: modelData.key
            onClicked: root.activeEffect = modelData.key
          }
        }
      }

      PanelSeparator { foreground: Color.foreground }

      // 3. Optical Shader Parameters (from liquid-glass-js)
      PanelSectionHeader {
        text: "OPTICS & REFRACTION"
        foreground: Color.foreground
      }

      Column {
        width: parent.width
        spacing: Style.space(4)

        Repeater {
          model: [
            { key: "edge",   label: "Edge Refraction", val: root.edgeIntensity },
            { key: "rim",    label: "Rim Specular",    val: root.rimIntensity },
            { key: "chrome", label: "Chromatic Rim",   val: root.chromaticAberration },
            { key: "tint",   label: "Tint Opacity",    val: root.tintOpacity }
          ]

          delegate: RowLayout {
            required property var modelData
            width: mainCol.width
            spacing: Style.space(8)

            Text {
              textFormat: Text.PlainText
              text: modelData.label
              color: Color.muted
              font.family: Style.font.family
              font.pixelSize: Style.font.caption
              Layout.preferredWidth: Style.space(102)
            }

            GlassSlider {
              bar: root.bar
              Layout.fillWidth: true
              minimum: 0
              maximum: 1
              step: 0.02
              value: modelData.val
              onMoved: function(v) {
                if (modelData.key === "edge") root.edgeIntensity = v
                else if (modelData.key === "rim") root.rimIntensity = v
                else if (modelData.key === "chrome") root.chromaticAberration = v
                else if (modelData.key === "tint") root.tintOpacity = v
              }
            }

            Text {
              textFormat: Text.PlainText
              text: Math.round(modelData.val * 100) + "%"
              color: Color.foreground
              font.family: Style.font.family
              font.pixelSize: Style.font.caption
              horizontalAlignment: Text.AlignRight
              Layout.preferredWidth: Style.space(34)
            }
          }
        }
      }

      RowLayout {
        width: parent.width
        spacing: Style.space(8)

        GlassButton {
          Layout.fillWidth: true
          size: "sm"
          text: root.warpEnabled ? "Convex Warp: ON" : "Convex Warp: OFF"
          selected: root.warpEnabled
          effect: root.activeEffect
          onClicked: root.warpEnabled = !root.warpEnabled
        }

        Text {
          textFormat: Text.PlainText
          text: "Presses: " + root.clickCount
          color: Color.muted
          font.family: Style.font.family
          font.pixelSize: Style.font.caption
          Layout.alignment: Qt.AlignVCenter
        }
      }
    }
  }
}
