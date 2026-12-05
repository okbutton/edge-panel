import QtQuick

// A soft halo of light around a box, like Edge Glow's lit tiles but still: it has no
// animation of its own, so it costs nothing until it turns on or off. Set glow from 0 (off)
// to 1. The skin's "glow" scales it; 0 turns it off.
//
// A box in a grid draws its glow in `beneath`, an item laid over the grid but behind every
// tile in it (anchors.fill the grid, declared before it). Drawn inside the box instead, the
// glow would cover the tiles drawn before it and hide under the ones drawn after.
ShaderEffect {
  id: root

  required property Item box
  property Item beneath: null
  property real glow: 0
  property color color: Theme.accent
  property real margin: 40

  readonly property size boxSize: Qt.size(box.width, box.height)
  readonly property real radius: box.radius ?? Theme.radius
  readonly property real strength: glow * Theme.glow

  // Without `beneath`, beneath the box itself: only a direct child with a negative z draws
  // beneath its parent.
  parent: beneath || box
  x: (beneath ? box.x : 0) - margin
  y: (beneath ? box.y : 0) - margin
  z: -1
  width: box.width + 2 * margin
  height: box.height + 2 * margin
  opacity: beneath ? box.opacity : 1
  // With effects on, the box's glass draws its glow instead (GlassFace).
  visible: !Fx.enabled && strength > 0.001 && box.visible

  Behavior on glow { NumberAnimation { duration: 260; easing.type: Easing.OutCubic } }

  fragmentShader: Qt.resolvedUrl("shaders/glow.frag.qsb")
}
