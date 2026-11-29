import QtQuick
import qs.Commons
import qs.Ui
import qs.Commons as Commons

// Native GPU-accelerated Liquid Glass surface recreating:
// - dashersw/liquid-glass-js (pill/circle/rounded shapes, vertical luminance tint,
//   edge/rim refraction glow, corner boost, chromatic edge dispersion, warp glaze)
// - glass-ui.crenspire.com (regular/clear/tinted materials, 135deg specular rim border,
//   inset 1px top highlight, layered depth shadow)
Item {
  id: root

  // Shape & Geometry ("rounded" | "pill" | "circle")
  property string shapeType: "rounded"
  property real borderRadius: Style.cornerRadius > 0 ? Style.cornerRadius : 16

  // Material ("regular" | "clear" | "tinted")
  property string material: "regular"
  property color tint: Commons.Color.accent
  property real tintOpacity: material === "tinted" ? 0.36 : (material === "clear" ? 0.04 : 0.08)

  // Optical Liquid Glass Parameters (from liquid-glass-js)
  property real edgeIntensity: 0.45
  property real rimIntensity: 0.65
  property real cornerBoost: 0.55
  property real chromaticAberration: 0.40
  property bool warp: false

  // Interactive State Hooks
  property bool hovered: false
  property bool pressed: false
  property bool selected: false
  property bool active: false
  property bool glowEffect: false
  property bool showShadow: true

  // Allow caller children inside clipped glass body if desired
  default property alias innerContent: bodyClip.data

  readonly property real resolvedRadius: {
    var minDim = Math.max(2, Math.min(width, height))
    if (shapeType === "circle") return minDim / 2
    if (shapeType === "pill") return Math.max(1, height / 2)
    return Math.min(borderRadius, minDim / 2)
  }

  readonly property real baseWashAlpha: {
    var base = material === "clear" ? 0.04 : (material === "tinted" ? 0.24 : 0.08)
    if (pressed) return Math.min(0.45, base + 0.16)
    if (selected || active) return Math.min(0.38, base + 0.12)
    if (hovered) return Math.min(0.30, base + 0.07)
    return base
  }

  readonly property real effectiveTintAlpha: {
    if (material === "tinted" || selected || active) return Math.max(0.18, tintOpacity)
    if (material === "clear") return 0.0
    return Math.min(0.14, tintOpacity * 0.25)
  }

  readonly property real rimHiAlpha: {
    var hi = material === "clear" ? 0.38 : 0.44
    if (selected || active) hi = Math.min(0.85, hi + 0.26)
    if (hovered) hi = Math.min(0.82, hi + (glowEffect ? 0.30 : 0.18))
    if (pressed) hi = Math.min(0.90, hi + 0.25)
    return Math.max(0.10, Math.min(0.92, hi * (0.55 + rimIntensity * 0.65)))
  }

  readonly property real rimLoAlpha: {
    var lo = material === "clear" ? 0.06 : 0.08
    if (hovered && glowEffect) lo += 0.10
    if (selected || active) lo += 0.08
    return Math.min(0.35, lo)
  }

  readonly property color rimHiColor: (selected || active || material === "tinted")
    ? Qt.tint(Qt.rgba(1, 1, 1, rimHiAlpha), Qt.rgba(tint.r, tint.g, tint.b, 0.32))
    : Qt.rgba(1, 1, 1, rimHiAlpha)
  readonly property color rimLoColor: Qt.rgba(1, 1, 1, rimLoAlpha)

  readonly property var rimBorderSpec: ({
    color: rimHiColor,
    widths: { top: 1, right: 1, bottom: 1, left: 1 },
    gradient: {
      enabled: true,
      angle: 135,
      colors: [rimHiColor, rimLoColor, rimLoColor, rimHiColor]
    }
  })

  // Soft outer rim bloom (for hover "glow" & active depth)
  Rectangle {
    visible: root.showShadow
    anchors.fill: parent
    anchors.margins: -Style.space(1)
    radius: root.resolvedRadius + Style.space(1)
    color: "transparent"
    border.width: (root.hovered && root.glowEffect) ? 2 : 1
    border.color: (root.hovered && root.glowEffect)
      ? Qt.rgba(1, 1, 1, 0.22)
      : Qt.rgba(0, 0, 0, 0.24)
    Behavior on border.color { ColorAnimation { duration: Style.duration(160) } }
  }

  Rectangle {
    visible: root.showShadow
    anchors.fill: parent
    anchors.topMargin: Style.space(2)
    anchors.bottomMargin: -Style.space(3)
    anchors.leftMargin: -Style.space(1)
    anchors.rightMargin: -Style.space(1)
    radius: root.resolvedRadius + Style.space(1)
    color: Qt.rgba(0, 0, 0, (root.hovered && root.glowEffect) ? 0.22 : 0.16)
    z: -1
    Behavior on color { ColorAnimation { duration: Style.duration(180) } }
  }

  // Main Glass Body (clipped to pill / circle / squircle)
  Rectangle {
    id: bodyClip
    anchors.fill: parent
    radius: root.resolvedRadius
    clip: true
    color: "transparent"

    // 1. Vertical Luminance Wash (liquid-glass-js topTint -> bottomTint)
    Rectangle {
      anchors.fill: parent
      radius: parent.radius
      gradient: Gradient {
        GradientStop {
          position: 0.0
          color: Qt.rgba(1, 1, 1, Math.min(0.45, root.baseWashAlpha * 1.45))
        }
        GradientStop {
          position: 0.55
          color: Qt.rgba(0.92, 0.94, 0.98, root.baseWashAlpha * 0.72)
        }
        GradientStop {
          position: 1.0
          color: Qt.rgba(0.68, 0.72, 0.80, root.baseWashAlpha * 0.55)
        }
      }
    }

    // 2. Material Tint Overlay ("tinted" / selected / active accent wash)
    Rectangle {
      anchors.fill: parent
      radius: parent.radius
      visible: root.effectiveTintAlpha > 0.001
      color: Qt.rgba(root.tint.r, root.tint.g, root.tint.b, root.effectiveTintAlpha)
      Behavior on color { ColorAnimation { duration: Style.duration(160) } }
    }

    // 3. Convex Lens / Warp Glaze (from liquid-glass-js warp option)
    Rectangle {
      anchors.fill: parent
      radius: parent.radius
      visible: root.warp || root.edgeIntensity > 0.05
      gradient: Gradient {
        orientation: Gradient.Horizontal
        GradientStop { position: 0.0;  color: Qt.rgba(1, 1, 1, root.edgeIntensity * 0.14) }
        GradientStop { position: 0.18; color: Qt.rgba(1, 1, 1, root.warp ? 0.05 : 0.0) }
        GradientStop { position: 0.50; color: Qt.rgba(1, 1, 1, root.warp ? 0.10 : 0.0) }
        GradientStop { position: 0.82; color: Qt.rgba(1, 1, 1, root.warp ? 0.05 : 0.0) }
        GradientStop { position: 1.0;  color: Qt.rgba(1, 1, 1, root.edgeIntensity * 0.12) }
      }
    }

    // 4. Chromatic Edge Refraction Fringe (cool cyan upper-left / warm violet lower-right)
    Rectangle {
      anchors.fill: parent
      radius: parent.radius
      visible: root.chromaticAberration > 0.02
      color: "transparent"
      border.width: 1.5
      border.color: "transparent"

      Rectangle {
        anchors.fill: parent
        radius: parent.radius
        opacity: Math.min(0.32, root.chromaticAberration * (root.hovered ? 0.34 : 0.22))
        gradient: Gradient {
          orientation: Gradient.Horizontal
          GradientStop { position: 0.0; color: Qt.rgba(0.42, 0.85, 1.0, 0.35) }
          GradientStop { position: 0.25; color: "transparent" }
          GradientStop { position: 0.75; color: "transparent" }
          GradientStop { position: 1.0; color: Qt.rgba(0.92, 0.58, 1.0, 0.30) }
        }
        Behavior on opacity { NumberAnimation { duration: Style.duration(160) } }
      }
    }

    // 5. Inner Top Glossy Specular Highlight (inset 0 1px 0 var(--lg-highlight))
    Rectangle {
      anchors.top: parent.top
      anchors.left: parent.left
      anchors.right: parent.right
      anchors.topMargin: 1
      anchors.leftMargin: Math.max(4, root.resolvedRadius * 0.42)
      anchors.rightMargin: Math.max(4, root.resolvedRadius * 0.42)
      height: 1.25
      radius: 1
      gradient: Gradient {
        orientation: Gradient.Horizontal
        GradientStop { position: 0.0;  color: "transparent" }
        GradientStop { position: 0.18; color: Qt.rgba(1, 1, 1, root.hovered ? 0.62 : 0.42) }
        GradientStop { position: 0.50; color: Qt.rgba(1, 1, 1, root.hovered ? 0.78 : 0.56) }
        GradientStop { position: 0.82; color: Qt.rgba(1, 1, 1, root.hovered ? 0.62 : 0.42) }
        GradientStop { position: 1.0;  color: "transparent" }
      }
    }

    // Soft top inner glaze dome (simulates overhead rim reflection fading inward)
    Rectangle {
      anchors.top: parent.top
      anchors.left: parent.left
      anchors.right: parent.right
      height: Math.min(parent.height * 0.46, 18)
      gradient: Gradient {
        GradientStop { position: 0.0; color: Qt.rgba(1, 1, 1, root.material === "clear" ? 0.10 : 0.16) }
        GradientStop { position: 1.0; color: "transparent" }
      }
    }

    // 6. Subtle Corner Boost Catchlight (from liquid-glass-js cornerBoost)
    Rectangle {
      visible: root.cornerBoost > 0.05
      anchors.top: parent.top
      anchors.left: parent.left
      width: Math.min(parent.width * 0.36, 44)
      height: Math.min(parent.height * 0.45, 18)
      radius: root.resolvedRadius
      opacity: root.cornerBoost * (root.hovered ? 0.42 : 0.25)
      gradient: Gradient {
        GradientStop { position: 0.0; color: Qt.rgba(1, 1, 1, 0.32) }
        GradientStop { position: 1.0; color: "transparent" }
      }
    }
  }

  // 7. 135-Degree Diagonal Specular Gradient Rim Border (CurveRenderer)
  BorderOverlay {
    anchors.fill: parent
    radius: root.resolvedRadius
    borderSpec: root.rimBorderSpec
  }
}
