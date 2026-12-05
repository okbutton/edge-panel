import QtQuick

// A soft halo of light around a box, like Edge Glow's lit tiles but still: it has no
// animation of its own, so it costs nothing until it turns on or off. Put one inside any
// Rectangle and set glow from 0 (off) to 1. The skin's "glow" scales it; 0 turns it off.
ShaderEffect {
  id: root

  readonly property Item box: parent
  property real glow: 0
  property color color: Theme.accent
  property real margin: 40

  readonly property size boxSize: Qt.size(box.width, box.height)
  readonly property real radius: box.radius ?? Theme.radius
  readonly property real strength: glow * Theme.glow

  // Beneath the box: only a direct child with a negative z draws beneath its parent.
  x: -margin
  y: -margin
  z: -1
  width: box.width + 2 * margin
  height: box.height + 2 * margin
  visible: strength > 0.001

  Behavior on glow { NumberAnimation { duration: 260; easing.type: Easing.OutCubic } }

  fragmentShader: Qt.resolvedUrl("shaders/glow.frag.qsb")
}
