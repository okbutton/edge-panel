import QtQuick
import QtQuick.Effects
import Quickshell.Services.Mpris
import Quickshell.Services.Pipewire

// Always on screen: now playing and the system volume. With effects on, the album art,
// blurred, fills the card behind its glass, and the volume is a bar of liquid.
Rectangle {
  id: root

  readonly property var players: Mpris.players ? Mpris.players.values : []
  readonly property var player: players.find(p => p.isPlaying) ?? players[0] ?? null
  readonly property var sink: Pipewire.defaultAudioSink
  readonly property real volume: sink && sink.audio ? sink.audio.volume : 0
  readonly property string art: player && player.trackArtUrl ? player.trackArtUrl : ""

  radius: Theme.radius
  color: Fx.enabled ? "transparent" : Theme.surface
  border.color: Theme.line
  border.width: Fx.enabled ? 0 : Theme.borderWidth
  Pixels {}
  GlassFace {}

  // With effects on: the album art, blurred and dimmed, cut to the card's rounded shape.
  Loader {
    anchors.fill: parent
    active: Fx.enabled && root.art !== ""
    sourceComponent: Item {
      opacity: artImage.status === Image.Ready ? 0.55 : 0
      visible: opacity > 0

      Behavior on opacity { NumberAnimation { duration: 600 } }

      Image {
        id: artImage
        anchors.fill: parent
        source: root.art
        fillMode: Image.PreserveAspectCrop
        asynchronous: true
        visible: false
        sourceSize: Qt.size(512, 512)
      }

      Rectangle {
        id: artMask
        anchors.fill: parent
        radius: root.radius
        visible: false
        layer.enabled: true
      }

      MultiEffect {
        anchors.fill: parent
        source: artImage
        blurEnabled: true
        blur: 1
        blurMax: 64
        saturation: 0.25
        brightness: -0.25
        maskEnabled: true
        maskSource: artMask
      }
    }
  }

  PwObjectTracker { objects: root.sink ? [root.sink] : [] }

  // The transport buttons' glows, behind every button. Outside the column, which would
  // otherwise lay it out as one of its rows.
  Item {
    id: transportGlows
    x: column.x + transport.x
    y: column.y + transport.y
    width: transport.width
    height: transport.height
  }

  Column {
    id: column
    anchors.fill: parent
    anchors.margins: 28
    spacing: 22

    ThemeText {
      width: parent.width
      elide: Text.ElideRight
      text: root.player ? (root.player.trackTitle || "Unknown track") : "Nothing playing"
      color: Theme.text
      font.family: Theme.font
      font.pixelSize: 40
      font.bold: true
    }

    ThemeText {
      width: parent.width
      elide: Text.ElideRight
      text: root.player ? (root.player.trackArtist || root.player.identity) : " "
      color: Theme.textDim
      font.family: Theme.font
      font.pixelSize: Theme.labelSize
    }

    Row {
      id: transport
      width: parent.width
      spacing: Theme.gap

      Repeater {
        model: [
          { icon: "", run: () => root.player && root.player.previous() },
          { icon: root.player && root.player.isPlaying ? "" : "", main: true, run: () => root.player && root.player.togglePlaying() },
          { icon: "", run: () => root.player && root.player.next() }
        ]

        Rectangle {
          id: transportButton
          required property var modelData

          width: (transport.width - 2 * Theme.gap) / 3
          height: 130
          radius: Theme.radius
          color: Fx.enabled ? "transparent" : tap.pressed ? Theme.surfacePressed : Theme.inset
          border.color: Theme.line
          border.width: 0
          opacity: root.player ? 1 : 0.4
          scale: Fx.enabled && tap.pressed ? 0.93 : 1
          Behavior on scale {
            enabled: Fx.enabled
            SpringAnimation { spring: 6; damping: 0.28; epsilon: 0.002 }
          }

          GlassFace {
            id: buttonGlass
            beneath: transportGlows
            margin: 20
            tint: Theme.background
            held: tap.pressed ? 1 : 0
            // Play/pause glows while something plays.
            glow: transportButton.modelData.main && root.player && root.player.isPlaying ? 0.7 : 0
          }

          // Play/pause glows while something plays.
          GlowEdge {
            box: transportButton
            beneath: transportGlows
            margin: 24
            glow: transportButton.modelData.main && root.player && root.player.isPlaying ? 0.7 : 0
          }

          ThemeText {
            anchors.centerIn: parent
            text: parent.modelData.icon
            color: Theme.accent
            font.family: Theme.iconFont
            font.pixelSize: 60
          }

          MouseArea {
            id: tap
            anchors.fill: parent
            onPressed: mouse => buttonGlass.press(mouse.x, mouse.y)
            onClicked: parent.modelData.run()
          }
        }
      }
    }

    // Drag anywhere along the bar to set the volume.
    Item {
      width: parent.width
      height: 110

      ThemeText {
        id: volumeIcon
        anchors.verticalCenter: parent.verticalCenter
        width: 96
        text: ""
        color: Theme.text
        font.family: Theme.iconFont
        font.pixelSize: 56
      }

      Rectangle {
        id: track
        anchors.left: volumeIcon.right
        anchors.right: parent.right
        anchors.verticalCenter: parent.verticalCenter
        height: 84
        radius: Theme.radius
        color: Fx.enabled ? "transparent" : Theme.inset

        Rectangle {
          visible: !Fx.enabled
          width: track.width * Math.min(root.volume, 1)
          height: parent.height
          radius: Theme.radius
          color: Theme.accent
        }

        // With effects on, the volume is liquid: it slides to a new level and sloshes for a
        // moment when it changes.
        Loader {
          anchors.fill: parent
          active: Fx.enabled
          sourceComponent: ShaderEffect {
            id: liquid
            property real level: Math.min(root.volume, 1)
            property real stir: 0
            readonly property size size: Qt.size(width, height)
            readonly property real radius: Theme.radius
            readonly property real time: Fx.clock
            readonly property color fill: Theme.accent
            readonly property color well: Qt.rgba(Theme.background.r, Theme.background.g, Theme.background.b, 0.7)

            Behavior on level { SpringAnimation { spring: 4; damping: 0.35; epsilon: 0.001 } }
            onLevelChanged: { stir = 1; calm.restart() }

            NumberAnimation {
              id: calm
              target: liquid
              property: "stir"
              to: 0
              duration: 1400
              easing.type: Easing.OutCubic
            }

            fragmentShader: Qt.resolvedUrl("shaders/liquid.frag.qsb")
          }
        }

        ThemeText {
          anchors.centerIn: parent
          text: Math.round(root.volume * 100) + "%"
          color: Theme.text
          style: Fx.enabled ? Text.Outline : Text.Normal
          styleColor: Qt.rgba(0, 0, 0, 0.35)
          font.family: Theme.font
          font.pixelSize: Theme.labelSize
          font.bold: true
        }

        MouseArea {
          anchors.fill: parent
          preventStealing: true

          function apply(mouse) {
            if (root.sink && root.sink.audio) root.sink.audio.volume = Math.max(0, Math.min(1, mouse.x / width))
          }

          onPressed: mouse => apply(mouse)
          onPositionChanged: mouse => apply(mouse)
        }
      }
    }
  }
}
