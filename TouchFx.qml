import QtQuick

// Lies over the whole panel and ripples like water wherever it's touched, sending a wave
// through the background. It only watches: touches still reach whatever is beneath.
Item {
  id: root

  PointHandler {
    id: point
    acceptedDevices: PointerDevice.TouchScreen | PointerDevice.Mouse
    onActiveChanged: {
      if (!active) return
      const at = point.point.position
      Fx.ripple(at.x, at.y)
      if (Fx.ripples && Theme.touchEffects) drop.createObject(root, { cx: at.x, cy: at.y })
    }
  }

  Component {
    id: drop

    ShaderEffect {
      id: effect

      property real cx
      property real cy
      property real progress: 0
      readonly property color color: Theme.accent
      readonly property size size: Qt.size(width, height)
      readonly property real seed: Math.random() * 100

      x: cx - width / 2
      y: cy - height / 2
      width: 520
      height: 520
      fragmentShader: Qt.resolvedUrl("shaders/ripple.frag.qsb")

      NumberAnimation on progress {
        from: 0
        to: 1
        duration: 1500
        running: true
        onFinished: effect.destroy()
      }
    }
  }
}
