import QtQuick

// Water condensed on the panel's glass, over everything: beads that grow and evaporate, and
// now and then a drop that runs down, wiping a clear trail. For skins whose "backdrop" is
// "condensation". It only draws: touches pass straight through to what's beneath.
ShaderEffect {
  readonly property size stageSize: Qt.size(width, height)
  readonly property real flow: Fx.time
  readonly property color colorA: Theme.glowA
  readonly property color colorC: Theme.accent

  fragmentShader: Qt.resolvedUrl("shaders/condensation.frag.qsb")
}
