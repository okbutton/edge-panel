import QtQuick

// With effects on, a pane of glass for the box it sits in (see Glass.qml); off, nothing.
// The box keeps its plain face for effects off itself: its colour and border, Pixels and
// GlowEdge, which step aside while effects are on.
Loader {
  id: face

  property Item box: parent
  // Where the glass draws its glow and shadow: see Glass.qml.
  property Item beneath: null
  property color tint: Theme.solidSurface
  property real tintAmount: Fx.glass ? Fx.glassTint : Theme.tileOpacity
  property color glowColor: Theme.accent
  property real glow: 0
  property real held: 0
  property real borderWidth: Theme.borderWidth
  property real margin: 32
  property bool shadow: true

  // Sends ripples through the glass from a touch at x, y in the box.
  function press(x, y) {
    if (item) item.press(x, y)
  }

  z: -1
  // Only once the backdrop it samples is there.
  active: Fx.enabled && !!Fx.backdrop
  sourceComponent: Glass {
    box: face.box
    beneath: face.beneath
    tint: face.tint
    tintAmount: face.tintAmount
    glowColor: face.glowColor
    glow: face.glow
    held: face.held
    borderWidth: face.borderWidth
    margin: face.margin
    shadow: face.shadow
  }
}
