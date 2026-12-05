import QtQuick

// The panel's background: a shader rendered small into a texture that is shown stretched to
// fill the panel and that glass tiles sample to see what's behind them. The skin's
// "backdrop" picks it: the aurora, or for "condensation" a fogged-up pane (its droplets
// are drawn over the whole panel by Condensation.qml).
Item {
  id: root

  // The texture, for Fx.backdrop.
  readonly property alias texture: small

  ShaderEffect {
    id: aurora

    width: root.width
    height: root.height

    readonly property real time: Fx.time
    readonly property real clock: Fx.clock
    readonly property size stageSize: Qt.size(root.width, root.height)
    readonly property color base: Theme.background
    readonly property color colorA: Theme.glowA
    readonly property color colorB: Theme.glowB
    readonly property color colorC: Theme.accent
    readonly property real intensity: Fx.aurora
    readonly property real alpha: Theme.backgroundOpacity
    readonly property vector4d r0: Fx.r0
    readonly property vector4d r1: Fx.r1
    readonly property vector4d r2: Fx.r2
    readonly property vector4d r3: Fx.r3

    fragmentShader: Qt.resolvedUrl(Theme.condensation ? "shaders/mist.frag.qsb" : "shaders/aurora.frag.qsb")
  }

  ShaderEffectSource {
    id: small
    sourceItem: aurora
    hideSource: true
    live: true
    smooth: true
    textureSize: Qt.size(Math.round(root.width / 4), Math.round(root.height / 4))
    width: 0
    height: 0
  }

  ShaderEffect {
    anchors.fill: parent

    readonly property var source: small
    readonly property size stageSize: Qt.size(root.width, root.height)
    readonly property real time: Fx.clock

    fragmentShader: Qt.resolvedUrl("shaders/backdrop.frag.qsb")
  }
}
