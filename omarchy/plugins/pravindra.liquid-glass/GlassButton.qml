import QtQuick
import QtQuick.Controls
import qs.Commons
import qs.Ui
import qs.Commons as Commons

// Exact @glass-ui/button + liquid-glass-js Button implementation for Qt Quick:
// - Materials: "regular" | "clear" | "tinted"
// - Shapes: "pill" (capsule) | "rounded" | "circle"
// - Hover effects: "none" | "glow" | "shimmer" | "ripple" | "lift" | "scale"
// - Squash & Stretch spring press: xScale 1.04, yScale 0.96 with OutBack overshoot
Item {
  id: root

  property string text: ""
  property string iconText: ""
  property string tooltipText: ""

  // @glass-ui/button & liquid-glass-js props
  property string material: (selected || active) ? "tinted" : "regular"
  property string shapeType: "pill"
  property string size: "default" // "xs" | "sm" | "default" | "lg" | "icon"
  property string effect: "shimmer" // "none" | "glow" | "shimmer" | "ripple" | "lift" | "scale"
  property real borderRadius: 16
  property color accent: Commons.Color.accent
  property color foreground: Commons.Color.foreground
  property real tintOpacity: material === "tinted" ? 0.34 : (material === "clear" ? 0.04 : 0.08)
  property bool warp: false
  property real edgeIntensity: 0.45
  property real rimIntensity: 0.68
  property real cornerBoost: 0.55
  property real chromaticAberration: 0.42

  // State props
  property bool selected: false
  property bool active: false
  property bool hasCursor: false
  property bool disabled: false
  property bool showShadow: true

  // Typography & padding
  property string fontFamily: Style.font.family
  property real fontSize: size === "lg" ? Style.font.subtitle : (size === "sm" || size === "xs" ? Style.font.caption : Style.font.body)
  property real iconSize: size === "lg" ? Style.font.iconLarge : (size === "xs" ? Style.font.iconSmall : Style.font.icon)
  property real horizontalPadding: size === "lg" ? Style.space(18) : (size === "sm" ? Style.space(10) : (size === "xs" ? Style.space(7) : (size === "icon" ? Style.space(8) : Style.space(12))))
  property real verticalPadding: size === "lg" ? Style.space(9) : (size === "sm" ? Style.space(5) : (size === "xs" ? Style.space(3) : (size === "icon" ? Style.space(8) : Style.space(6))))
  property bool leftAlign: false

  signal clicked()
  signal rightClicked()
  signal hoveredChanged(bool hovered)

  readonly property bool isHovered: !disabled && (mouseArea.containsMouse || hasCursor)
  readonly property bool isPressed: !disabled && mouseArea.pressed

  readonly property real naturalContentWidth: {
    var iconW = iconText !== "" ? iconGlyph.implicitWidth : 0
    var textW = text !== "" ? label.implicitWidth : 0
    var gap = (iconText !== "" && text !== "") ? Style.spacing.controlGap : 0
    return iconW + gap + textW
  }

  readonly property real computedSide: Math.max(
    naturalContentWidth + horizontalPadding * 2,
    Math.max(iconGlyph.implicitHeight, label.implicitHeight) + verticalPadding * 2
  )

  implicitWidth: shapeType === "circle" ? computedSide : (naturalContentWidth + horizontalPadding * 2)
  implicitHeight: shapeType === "circle" ? computedSide : (Math.max(iconGlyph.implicitHeight, label.implicitHeight) + verticalPadding * 2)
  opacity: disabled ? 0.5 : 1.0

  // Lift hover micro-interaction
  property real liftOffset: (isHovered && effect === "lift") ? -Style.space(2) : 0
  Behavior on liftOffset {
    NumberAnimation {
      duration: Style.duration(220)
      easing.type: Easing.OutCubic
    }
  }

  // Exact @glass-ui/button squash & stretch (1.04 x 0.96) + hover scale (1.05)
  transform: [
    Translate { y: root.liftOffset },
    Scale {
      origin.x: root.width / 2
      origin.y: root.height / 2
      xScale: root.isPressed ? 1.04 : ((root.isHovered && root.effect === "scale") ? 1.05 : 1.0)
      yScale: root.isPressed ? 0.96 : ((root.isHovered && root.effect === "scale") ? 1.05 : 1.0)

      Behavior on xScale {
        NumberAnimation {
          duration: Style.duration(380)
          easing.type: Easing.OutBack
          easing.overshoot: 1.6
        }
      }
      Behavior on yScale {
        NumberAnimation {
          duration: Style.duration(380)
          easing.type: Easing.OutBack
          easing.overshoot: 1.6
        }
      }
    }
  ]

  GlassSurface {
    id: surface
    anchors.fill: parent
    shapeType: root.shapeType
    borderRadius: root.borderRadius
    material: root.material
    tint: root.accent
    tintOpacity: root.tintOpacity
    edgeIntensity: root.edgeIntensity
    rimIntensity: root.rimIntensity
    cornerBoost: root.cornerBoost
    chromaticAberration: root.chromaticAberration
    warp: root.warp
    hovered: root.isHovered
    pressed: root.isPressed
    selected: root.selected
    active: root.active
    glowEffect: root.effect === "glow"
    showShadow: root.showShadow

    // Shimmer sweep effect (from hover-effects.ts)
    Item {
      id: shimmerTrack
      anchors.fill: parent
      visible: root.effect === "shimmer" && !Style.reduceMotion

      Rectangle {
        id: shimmerBeam
        width: Math.max(Style.space(28), parent.width * 0.45)
        height: parent.height * 2
        y: -parent.height * 0.5
        x: -width - Style.space(12)
        rotation: 22
        opacity: 0.0
        gradient: Gradient {
          orientation: Gradient.Horizontal
          GradientStop { position: 0.0; color: "transparent" }
          GradientStop { position: 0.5; color: Qt.rgba(1, 1, 1, 0.24) }
          GradientStop { position: 1.0; color: "transparent" }
        }
      }

      ParallelAnimation {
        id: shimmerAnim
        NumberAnimation {
          target: shimmerBeam
          property: "x"
          from: -shimmerBeam.width - Style.space(12)
          to: shimmerTrack.width + Style.space(12)
          duration: Style.duration(650)
          easing.type: Easing.OutCubic
        }
        SequentialAnimation {
          NumberAnimation { target: shimmerBeam; property: "opacity"; to: 1.0; duration: Style.duration(160) }
          NumberAnimation { target: shimmerBeam; property: "opacity"; to: 0.0; duration: Style.duration(490) }
        }
      }
    }

    // Ripple pulse effect (from hover-effects.ts + click feedback)
    Item {
      id: rippleLayer
      anchors.fill: parent
      visible: root.effect === "ripple" && !Style.reduceMotion

      Rectangle {
        id: rippleCircle
        property real maxR: Math.max(root.width, root.height) * 1.4
        width: 0
        height: 0
        radius: width / 2
        color: Qt.rgba(1, 1, 1, 0.30)
        opacity: 0
        x: rippleLayer.width / 2 - width / 2
        y: rippleLayer.height / 2 - height / 2
      }

      ParallelAnimation {
        id: rippleAnim
        NumberAnimation {
          target: rippleCircle
          property: "width"
          from: 4
          to: rippleCircle.maxR
          duration: Style.duration(420)
          easing.type: Easing.OutCubic
        }
        NumberAnimation {
          target: rippleCircle
          property: "height"
          from: 4
          to: rippleCircle.maxR
          duration: Style.duration(420)
          easing.type: Easing.OutCubic
        }
        SequentialAnimation {
          NumberAnimation { target: rippleCircle; property: "opacity"; to: 0.85; duration: Style.duration(80) }
          NumberAnimation { target: rippleCircle; property: "opacity"; to: 0.0; duration: Style.duration(340); easing.type: Easing.OutQuad }
        }
      }
    }
  }

  // Foreground Content Row
  Row {
    id: contentRow
    anchors.verticalCenter: parent.verticalCenter
    anchors.left: root.leftAlign ? parent.left : undefined
    anchors.leftMargin: root.leftAlign ? root.horizontalPadding : 0
    anchors.horizontalCenter: root.leftAlign ? undefined : parent.horizontalCenter
    spacing: Style.spacing.controlGap

    Text {
      id: iconGlyph
      textFormat: Text.PlainText
      visible: root.iconText !== ""
      text: root.iconText
      color: (root.selected || root.active) ? Qt.lighter(root.accent, 1.35) : root.foreground
      font.family: root.fontFamily
      font.pixelSize: root.iconSize
      anchors.verticalCenter: parent.verticalCenter
    }

    Text {
      id: label
      textFormat: Text.PlainText
      visible: root.text !== ""
      text: root.text
      color: (root.selected || root.active) ? Commons.Color.foreground : root.foreground
      font.family: root.fontFamily
      font.pixelSize: root.fontSize
      font.bold: root.selected || root.active
      elide: Text.ElideRight
      width: Math.min(implicitWidth, Math.max(0, root.width - root.horizontalPadding * 2 - (root.iconText !== "" ? iconGlyph.implicitWidth + contentRow.spacing : 0)))
      anchors.verticalCenter: parent.verticalCenter
    }
  }

  ToolTip {
    visible: root.tooltipText !== "" && mouseArea.containsMouse
    text: root.tooltipText
    delay: 400
    padding: 0
    background: GlassSurface {
      shapeType: "rounded"
      borderRadius: Style.cornerRadius
      material: "regular"
      showShadow: true
    }
    contentItem: Text {
      textFormat: Text.PlainText
      text: root.tooltipText
      color: Commons.Color.tooltip.text
      font.family: root.fontFamily
      font.pixelSize: Style.font.bodySmall
      leftPadding: Style.space(10)
      rightPadding: Style.space(10)
      topPadding: Style.space(6)
      bottomPadding: Style.space(6)
    }
  }

  MouseArea {
    id: mouseArea
    anchors.fill: parent
    enabled: !root.disabled
    hoverEnabled: true
    cursorShape: root.disabled ? Qt.ArrowCursor : Qt.PointingHandCursor
    acceptedButtons: Qt.LeftButton | Qt.RightButton

    onEntered: {
      root.hoveredChanged(true)
      if (root.effect === "shimmer" && !Style.reduceMotion) {
        shimmerAnim.restart()
      } else if (root.effect === "ripple" && !Style.reduceMotion) {
        rippleAnim.restart()
      }
    }

    onExited: {
      root.hoveredChanged(false)
    }

    onPressed: function(mouse) {
      if (root.effect === "ripple" && !Style.reduceMotion) {
        rippleAnim.restart()
      }
    }

    onClicked: function(mouse) {
      if (mouse.button === Qt.RightButton) {
        root.rightClicked()
      } else {
        root.clicked()
      }
    }
  }
}
