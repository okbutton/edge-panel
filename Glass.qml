import QtQuick

// A glass face for a box: put one inside any Rectangle whose own colour is transparent and
// border width 0. It draws beneath the box's contents, taking the box's radius and border
// colour, and spills `margin` past the box's edges for its glow and shadow.
// press(x, y) sends ripples out from that point.
//
// A box in a grid sets `beneath`: an item laid over the grid but behind every tile in it
// (anchors.fill the grid, declared before it). Its glow and shadow are then drawn there
// rather than here, where they would cover the tiles drawn before it and hide under the
// ones drawn after. The box may have a `rise` property, a vertical offset its glow follows.
ShaderEffect {
  id: root

  // The box it's the face of: its parent, unless it is loaded (see GlassFace).
  property Item box: parent
  property Item beneath: null

  property real margin: 32
  property color tint: Theme.solidSurface
  property real tintAmount: Fx.glass ? Fx.glassTint : Theme.tileOpacity
  property color edge: box.border ? box.border.color : Theme.line
  property color glowColor: Theme.accent
  // 0 to 1: lights the border and glows around the box.
  property real glow: 0
  // 0 to 1: brightens it while a finger is down.
  property real held: 0
  property real borderWidth: Theme.borderWidth
  property real radius: box.radius ?? Theme.radius
  property bool shadow: true

  function press(x, y) {
    if (!Theme.touchEffects) return
    pressAt = Qt.point(x, y)
    pressAnimation.restart()
  }

  x: -margin
  y: -margin
  z: -1
  width: box.width + 2 * margin
  height: box.height + 2 * margin

  property point pressAt: Qt.point(-10000, -10000)
  property real pressAge: 1

  readonly property size boxSize: Qt.size(box.width, box.height)
  // Where the box is on the stage, followed every frame so glass in a moving page or a
  // sliding screen keeps showing what's really behind it.
  readonly property point origin: {
    Fx.frame
    return Fx.stage ? box.mapToItem(Fx.stage, 0, 0) : Qt.point(0, 0)
  }
  readonly property size stageSize: Fx.stage ? Qt.size(Fx.stage.width, Fx.stage.height) : Qt.size(2560, 720)
  readonly property var backdrop: Fx.backdrop
  readonly property real time: Fx.clock
  readonly property real glassOn: Fx.glass ? 1 : 0
  readonly property real shadowOn: shadow ? 1 : 0
  // What the shader draws: 0 everything, 1 the glass only, 2 the glow and shadow only.
  readonly property real part: beneath ? 1 : 0

  Behavior on glow { NumberAnimation { duration: 260; easing.type: Easing.OutCubic } }
  Behavior on held { NumberAnimation { duration: 140 } }

  NumberAnimation {
    id: pressAnimation
    target: root
    property: "pressAge"
    from: 0
    to: 1
    duration: 1100
  }

  fragmentShader: Qt.resolvedUrl("shaders/glass.frag.qsb")

  // The glow and shadow, in `beneath`, following the box as it bounces and rises in.
  ShaderEffect {
    parent: root.beneath
    visible: !!root.beneath && root.box.visible
    x: root.box.x - root.margin
    y: root.box.y + (root.box.rise ?? 0) - root.margin
    width: root.width
    height: root.height
    scale: root.box.scale
    opacity: root.box.opacity

    readonly property size boxSize: root.boxSize
    readonly property real margin: root.margin
    readonly property point origin: root.origin
    readonly property size stageSize: root.stageSize
    readonly property real radius: root.radius
    readonly property real borderWidth: root.borderWidth
    readonly property color tint: root.tint
    readonly property real tintAmount: root.tintAmount
    readonly property color edge: root.edge
    readonly property color glowColor: root.glowColor
    readonly property real glow: root.glow
    readonly property real held: root.held
    readonly property point pressAt: root.pressAt
    readonly property real pressAge: root.pressAge
    readonly property real time: root.time
    readonly property real glassOn: root.glassOn
    readonly property real shadowOn: root.shadowOn
    readonly property real part: 2
    readonly property var backdrop: root.backdrop

    fragmentShader: root.fragmentShader
  }
}
