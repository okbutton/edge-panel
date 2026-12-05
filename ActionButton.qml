import QtQuick
import Quickshell
import "Plugins.js" as Plugins

Rectangle {
  id: root

  required property var action
  property bool armed: false
  // Where its glow is drawn: see GlowEdge.
  property Item glowLayer: null

  // After any second tap; the plugin's own keys, run or hypr have been sent by then.
  signal triggered()

  readonly property color statusColor: action.status === "working" ? Theme.accent
    : action.status === "blocked" ? Theme.danger
    : action.status === "done" ? Theme.text
    : Theme.textDim

  function trigger() {
    if (action.confirm && !armed) {
      armed = true
      Plugins.arm(action.label, 3000)
      disarm.interval = 3000
      disarm.restart()
      return
    }
    armed = false
    Plugins.disarm(action.label)
    const command = Plugins.command(action)
    if (command) Quickshell.execDetached(command)
    triggered()
  }

  radius: Theme.radius
  // With effects on: a delay before it rises into place when its page appears, so a page
  // cascades in.
  property int enterDelay: 0
  property bool animateIn: false
  property real entered: animateIn ? 0 : 1
  // How far below its place it is while rising in; its glow follows.
  readonly property real rise: (1 - entered) * 46

  opacity: entered
  transform: Translate { y: root.rise }
  // With effects on, it gives under a finger and springs back.
  scale: Fx.enabled && touch.pressed ? 0.95 : 1

  Behavior on scale {
    enabled: Fx.enabled
    SpringAnimation { spring: 6; damping: 0.28; epsilon: 0.002 }
  }

  SequentialAnimation {
    running: root.animateIn
    // Glass follows where its box is only while frames are running.
    ScriptAction { script: Fx.wake() }
    PauseAnimation { duration: root.enterDelay }
    NumberAnimation { target: root; property: "entered"; to: 1; duration: 460; easing.type: Easing.OutBack; easing.overshoot: 1.6 }
  }

  // With effects on, the glass below is its face instead.
  color: Fx.enabled ? "transparent" : armed ? Theme.danger : touch.pressed ? Theme.surfacePressed : Theme.surface
  border.color: action.active || touch.pressed ? (action.danger ? Theme.danger : Theme.accent) : Theme.line
  border.width: Fx.enabled ? 0 : action.active ? 2 * Theme.borderWidth : Theme.borderWidth
  Pixels {}

  GlassFace {
    id: glass
    beneath: root.glowLayer
    tint: root.armed ? Theme.danger : Theme.solidSurface
    tintAmount: root.armed ? 0.85 : (Fx.glass ? Fx.glassTint : Theme.tileOpacity)
    glowColor: root.armed || root.action.danger || root.action.status === "blocked" ? Theme.danger : Theme.accent
    borderWidth: root.action.active ? 2 * Theme.borderWidth : Theme.borderWidth
    held: touch.pressed ? 1 : 0
    // Lit when on; breathing while its work is under way.
    glow: root.armed || root.action.active ? 1
      : root.action.status === "working" ? 0.45 + 0.35 * Math.sin(Fx.clock * 3)
      : root.action.status === "blocked" ? 0.6
      : 0
  }

  // Lit when on, and while its work is under way or waiting on you. It holds still rather
  // than breathing, so a busy agent doesn't keep the panel redrawing.
  GlowEdge {
    box: root
    beneath: root.glowLayer
    color: root.armed || root.action.danger || root.action.status === "blocked" ? Theme.danger : Theme.accent
    glow: root.armed || root.action.active ? 1
      : root.action.status === "working" || root.action.status === "blocked" ? 0.6
      : 0
  }

  // A dangerous button needs a second tap, so a stray touch can't close anything.
  Timer {
    id: disarm
    interval: 3000
    onTriggered: {
      root.armed = false
      Plugins.disarm(root.action.label)
    }
  }

  // Rebuilt while waiting for its second tap: carry on waiting for the time left.
  Component.onCompleted: {
    const left = Plugins.armedFor(action.label)
    if (!action.confirm || left <= 0) return
    armed = true
    disarm.interval = left
    disarm.restart()
  }

  Column {
    anchors.centerIn: parent
    width: parent.width - 24
    spacing: root.action.detail ? 8 : 14

    ThemeText {
      width: parent.width
      horizontalAlignment: Text.AlignHCenter
      // Shrinks the icon when a short button also has a detail line to fit.
      height: root.action.detail ? Math.min(implicitHeight, root.height - 40 - label.implicitHeight - detail.implicitHeight - 16) : implicitHeight
      fontSizeMode: Text.VerticalFit
      text: root.action.icon || ""
      color: root.armed ? Theme.background
        : root.action.status ? root.statusColor
        : root.action.danger ? Theme.danger
        : Theme.text
      font.family: Theme.iconFont
      font.pixelSize: Theme.iconSize
    }

    ThemeText {
      id: label
      width: parent.width
      horizontalAlignment: Text.AlignHCenter
      elide: Text.ElideRight
      text: root.armed ? "Tap again" : root.action.label
      color: root.armed ? Theme.background : root.action.detail ? Theme.text : Theme.textDim
      font.family: Theme.font
      font.pixelSize: Theme.labelSize
    }

    ThemeText {
      id: detail
      width: parent.width
      visible: !!root.action.detail
      horizontalAlignment: Text.AlignHCenter
      elide: Text.ElideRight
      text: root.action.detail || ""
      color: root.statusColor
      font.family: Theme.font
      font.pixelSize: Theme.detailSize
    }
  }

  MouseArea {
    id: touch
    anchors.fill: parent
    onPressed: mouse => glass.press(mouse.x, mouse.y)
    onClicked: root.trigger()
  }
}
