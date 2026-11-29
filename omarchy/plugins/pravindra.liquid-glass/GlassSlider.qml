import QtQuick
import qs.Commons
import qs.Commons as Commons

// Lightweight GPU-accelerated Liquid Glass Slider drop-in replacement for PanelSlider.
// Preserves full PanelSlider API (value, minimum, maximum, step, integer, tickCount,
// dragging, liveValue, moved, released, rightClicked) with zero offscreen shader overhead.
Item {
  id: root

  property QtObject bar: null
  property real value: 0
  property real minimum: 0
  property real maximum: 1
  property real step: 0.05
  property bool integer: false
  property color trackColor: Qt.rgba(1, 1, 1, 0.10)
  property color fillColor: Commons.Color.accent
  property color knobColor: Commons.Color.foreground
  property bool dragging: false
  property real trackHeight: Math.max(7, Math.round(Style.spacing.controlHeight * 0.24))
  property real knobSize: Math.max(15, Math.round(Style.spacing.controlHeight * 0.56))
  property real knobWidth: Math.round(knobSize * 1.35)
  property real liveValue: value

  property int tickCount: 0
  property color tickColor: Qt.rgba(1, 1, 1, 0.28)

  onValueChanged: if (!dragging) liveValue = value

  signal moved(real value)
  signal released(real value)
  signal rightClicked()

  implicitWidth: Style.space(200)
  implicitHeight: Math.max(Style.space(24), knobSize + Style.spacing.md)

  readonly property real range: Math.max(0.0001, maximum - minimum)
  readonly property real progress: Math.max(0, Math.min(1, (liveValue - minimum) / range))
  readonly property bool _hot: mouseArea.containsMouse || root.dragging
  readonly property bool mirrored: LayoutMirroring.enabled

  function trackX(fraction) {
    return track.x + track.width * (root.mirrored ? 1 - fraction : fraction)
  }

  // Recessed Liquid Glass Track
  Rectangle {
    id: track
    anchors.verticalCenter: parent.verticalCenter
    anchors.left: parent.left
    anchors.right: parent.right
    anchors.leftMargin: root.knobWidth / 2
    anchors.rightMargin: root.knobWidth / 2
    height: root.trackHeight
    radius: height / 2
    color: root.trackColor
    border.width: 1
    border.color: Qt.rgba(1, 1, 1, 0.16)

    // Subtle lower-lip rim catchlight inside the glass groove
    Rectangle {
      anchors.bottom: parent.bottom
      anchors.left: parent.left
      anchors.right: parent.right
      anchors.leftMargin: parent.radius
      anchors.rightMargin: parent.radius
      height: 1
      color: Qt.rgba(1, 1, 1, 0.16)
    }
  }

  // Glossy Liquid Fill Bar
  Rectangle {
    id: fill
    anchors.verticalCenter: track.verticalCenter
    anchors.left: root.mirrored ? undefined : track.left
    anchors.right: root.mirrored ? track.right : undefined
    height: track.height
    radius: track.radius
    width: root.progress > 0 ? Math.max(height, track.width * root.progress) : 0
    clip: true

    gradient: Gradient {
      GradientStop { position: 0.0; color: Qt.lighter(root.fillColor, 1.24) }
      GradientStop { position: 1.0; color: Qt.rgba(root.fillColor.r, root.fillColor.g, root.fillColor.b, 0.86) }
    }

    // Crisp 1px top specular glaze on the active fill
    Rectangle {
      anchors.top: parent.top
      anchors.left: parent.left
      anchors.right: parent.right
      anchors.topMargin: 1
      anchors.leftMargin: Math.max(3, track.radius)
      anchors.rightMargin: Math.max(3, track.radius)
      height: 1
      radius: 0.5
      color: Qt.rgba(1, 1, 1, 0.50)
    }

    Behavior on width {
      enabled: !root.dragging
      NumberAnimation { duration: Style.duration(140); easing.type: Easing.OutCubic }
    }
  }

  // Optional step notches (for Text Size slider etc.)
  Repeater {
    model: root.tickCount > 1 ? root.tickCount : 0
    Rectangle {
      required property int index
      width: Math.max(1, Style.space(2))
      height: root.trackHeight + Style.space(4)
      radius: 1
      color: root.tickColor
      anchors.verticalCenter: track.verticalCenter
      x: root.trackX(index / (root.tickCount - 1)) - width / 2
    }
  }

  // Liquid Glass Capsule Thumb
  GlassSurface {
    id: knob
    width: root.knobWidth
    height: root.knobSize
    shapeType: "pill"
    material: root._hot ? "tinted" : "regular"
    tint: root.fillColor
    tintOpacity: root.dragging ? 0.36 : 0.20
    rimIntensity: root._hot ? 0.90 : 0.70
    chromaticAberration: root._hot ? 0.55 : 0.30
    hovered: root._hot
    pressed: root.dragging
    glowEffect: true
    anchors.verticalCenter: track.verticalCenter
    x: Math.max(0, Math.min(root.width - width, root.trackX(root.progress) - width / 2))

    transform: Scale {
      origin.x: knob.width / 2
      origin.y: knob.height / 2
      xScale: root.dragging ? 1.12 : (root._hot ? 1.08 : 1.0)
      yScale: root.dragging ? 0.94 : (root._hot ? 1.08 : 1.0)

      Behavior on xScale {
        NumberAnimation { duration: Style.duration(260); easing.type: Easing.OutBack; easing.overshoot: 1.5 }
      }
      Behavior on yScale {
        NumberAnimation { duration: Style.duration(260); easing.type: Easing.OutBack; easing.overshoot: 1.5 }
      }
    }

    Behavior on x {
      enabled: !root.dragging
      NumberAnimation { duration: Style.duration(140); easing.type: Easing.OutCubic }
    }
  }

  MouseArea {
    id: mouseArea
    anchors.fill: parent
    hoverEnabled: true
    cursorShape: Qt.PointingHandCursor
    acceptedButtons: Qt.LeftButton | Qt.RightButton

    function valueFromX(mx) {
      if (track.width <= 0) return root.minimum
      var fraction = Math.max(0, Math.min(1, (mx - track.x) / track.width))
      if (root.mirrored) fraction = 1 - fraction
      var raw = root.minimum + fraction * root.range
      if (root.integer) raw = Math.round(raw)
      return Math.max(root.minimum, Math.min(root.maximum, raw))
    }

    onPressed: function(mouse) {
      if (mouse.button !== Qt.LeftButton) return
      root.dragging = true
      var next = valueFromX(mouse.x)
      root.liveValue = next
      root.moved(next)
    }
    onClicked: function(mouse) {
      if (mouse.button === Qt.RightButton) root.rightClicked()
    }
    onPositionChanged: function(mouse) {
      if (!root.dragging) return
      var next = valueFromX(mouse.x)
      root.liveValue = next
      root.moved(next)
    }
    onReleased: function(mouse) {
      if (mouse.button !== Qt.LeftButton) return
      root.dragging = false
      root.released(root.liveValue)
      root.liveValue = root.value
    }
    onWheel: function(wheel) {
      var delta = wheel.angleDelta.y > 0 ? root.step : -root.step
      var next = Math.max(root.minimum, Math.min(root.maximum, root.liveValue + delta))
      if (root.integer) next = Math.round(next)
      root.liveValue = next
      root.moved(next)
      root.released(next)
    }
  }
}
