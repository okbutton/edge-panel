import QtQuick
import Quickshell
import Quickshell.Hyprland
import Quickshell.Io

// Slides down over the app controls: each monitor's workspaces, system controls and media, whichever
// app has focus. Dragged open from the header in shell.qml, and shut from the grip
// along its bottom.
Rectangle {
  id: root

  required property var windows

  property bool open: false
  property bool dragging: false
  property real dragY: 0
  property var toggles: ({})

  // "toggle" names a key in the status output below, which lights the button when on.
  readonly property var controls: [
    { icon: "", label: "Menu", menu: true },
    { icon: "", label: "Stay awake", run: ["omarchy", "toggle", "idle", "toggle"], toggle: "awake" },
    { icon: "", label: "Night light", run: ["omarchy", "toggle", "nightlight"], toggle: "night" },
    { icon: "", label: "DND", run: ["omarchy", "toggle", "notification", "silencing"], toggle: "dnd" },
    { icon: "", label: "Mic mute", run: ["omarchy", "audio", "input", "mute"], toggle: "mic" },
    { icon: "", label: "Audio output", run: ["omarchy", "audio", "output", "switch"] },
    { icon: "", label: "Screenshot", run: ["omarchy", "capture", "screenshot"], close: true },
    { icon: "", label: "Lock", run: ["omarchy", "system", "lock"], close: true, confirm: true },
    // Glow's moving background, glass and motion: lit while on. It uses the GPU, so it's off
    // unless chosen.
    { icon: "\u{F0068}", label: "Effects", effects: true },
    { icon: "\u{F03D8}", label: "Themes", themes: true }
  ]

  // The Themes button: shell.qml opens the theme picker.
  signal themesRequested()

  // The monitors with workspaces to show: all but the Edge, left to right.
  readonly property var mainMonitors: Hyprland.monitors.values
    .filter(m => !windows.monitor || m.name !== windows.monitor.name)
    .sort((a, b) => a.x - b.x || a.y - b.y)
  // Six tiles in all, shared between the monitors: three each for two.
  readonly property int slotsPerMonitor: Math.max(1, Math.floor(6 / Math.max(1, mainMonitors.length)))

  // Connector -> block, from the state file Omarchy keeps: "block<TAB>connector<TAB>identity".
  property var blocks: ({})

  FileView {
    path: (Quickshell.env("XDG_STATE_HOME") || Quickshell.env("HOME") + "/.local/state") + "/omarchy/monitors/workspaces"
    watchChanges: true
    onFileChanged: reload()
    onLoaded: {
      const next = {}
      for (const line of text().split("\n")) {
        const [block, connector] = line.split("\t")
        if (connector) next[connector] = Number(block)
      }
      root.blocks = next
    }
  }

  // A monitor's block of ten. Without the state file, the block of what it shows, since
  // Omarchy keeps each monitor on its own.
  function blockOf(monitor) {
    if (monitor.name in blocks) return blocks[monitor.name]
    const id = monitor.activeWorkspace ? monitor.activeWorkspace.id : 0
    return id > 0 ? Math.floor((id - 1) / 10) : 0
  }

  function groupTitle(index) {
    const count = mainMonitors.length
    if (count === 1) return "Workspaces"
    const side = count === 2 ? ["Left", "Right"][index]
      : index === 0 ? "Left" : index === count - 1 ? "Right" : count === 3 ? "Middle" : "Monitor " + (index + 1)
    return side + " workspaces"
  }

  // Follows a finger while dragging, then settles open or shut.
  function follow(stageY) {
    dragging = true
    dragY = Math.max(0, Math.min(height, stageY))
  }

  function release() {
    if (!dragging) return
    open = dragY > height / 2
    dragging = false
  }

  function press(control) {
    // Stays open, to see the change.
    if (control.effects) {
      Fx.setEnabled(!Fx.enabled)
      return
    }
    if (control.themes) {
      open = false
      themesRequested()
      return
    }
    if (control.close || control.menu) open = false
    if (control.menu) windows.openMenu()
    else Quickshell.execDetached(control.run)
    if (control.toggle) refreshSoon.restart()
  }

  y: dragging ? dragY - height : (open ? 0 : -height)
  // See-through: the window's own background is behind, so none of its own.
  // With effects on, the moving background behind shows through.
  color: Theme.seeThrough || Fx.enabled ? "transparent" : Theme.background
  visible: y > -height

  Behavior on y {
    enabled: !root.dragging
    // Slower and softer with effects on.
    NumberAnimation { duration: Fx.enabled ? 320 : 180; easing.type: Fx.enabled ? Easing.OutQuint : Easing.OutCubic }
  }

  Process {
    id: status
    command: ["sh", "-c", `
      echo "awake=$(omarchy toggle idle status | jq -r 'if .enabled then "on" else "off" end')"
      echo "night=$(omarchy toggle nightlight --status | jq -r 'if .enabled then "on" else "off" end')"
      echo "dnd=$(omarchy-shell notifications isDnd)"
      wpctl get-volume @DEFAULT_AUDIO_SOURCE@ | grep -q MUTED && echo mic=on || echo mic=off
    `]
    stdout: StdioCollector {
      onStreamFinished: {
        const next = {}
        for (const line of text.split("\n")) {
          const [key, value] = line.split("=")
          if (key) next[key] = value === "on"
        }
        root.toggles = next
      }
    }
  }

  Timer {
    interval: 3000
    running: root.visible
    repeat: true
    triggeredOnStart: true
    onTriggered: status.running = true
  }

  Timer {
    id: refreshSoon
    interval: 600
    onTriggered: status.running = true
  }

  Item {
    id: left
    x: 28
    y: 24
    width: 1480
    height: parent.height - grip.height - 44

    // A group of workspace tiles for each main monitor, left to right. Each monitor owns
    // its own workspaces 1-10 (Omarchy's per-monitor blocks: the first monitor's are
    // 1-10, the next 11-20, and so on), so a tile is a slot on its monitor and goes
    // through o.workspaces.focus, the same as Super+<number>.
    Row {
      id: workspaces
      width: parent.width
      spacing: Theme.gap * 3

      Repeater {
        model: root.mainMonitors

        Column {
          id: group
          required property var modelData
          required property int index
          readonly property int block: root.blockOf(modelData)

          width: (workspaces.width - (root.mainMonitors.length - 1) * workspaces.spacing) / Math.max(1, root.mainMonitors.length)
          spacing: 12

          ThemeText {
            text: root.groupTitle(group.index)
            color: Theme.textDim
            font.family: Theme.font
            font.pixelSize: 30
            font.bold: true
          }

          // The workspaces' glows, behind this group's workspaces.
          Item {
            width: parent.width
            height: 140

            Item {
              id: workspaceGlows
              anchors.fill: parent
            }

            Row {
              id: tiles
              anchors.fill: parent
              spacing: Theme.gap

              Repeater {
                model: root.slotsPerMonitor

                Rectangle {
                  id: workspaceTile
                  required property int index
                  readonly property int slot: index + 1
                  readonly property int workspaceId: group.block * 10 + slot
                  // The focused window's workspace: touching the Edge focuses the Edge's own monitor.
                  readonly property bool current: !!Hyprland.activeToplevel && !!Hyprland.activeToplevel.workspace
                    && Hyprland.activeToplevel.workspace.id === workspaceId
                  // Showing on its monitor, though not the focused one.
                  readonly property bool visibleElsewhere: !!group.modelData.activeWorkspace
                    && group.modelData.activeWorkspace.id === workspaceId

                  width: (tiles.width - (root.slotsPerMonitor - 1) * tiles.spacing) / root.slotsPerMonitor
                  height: tiles.height
                  radius: Theme.radius
                  color: Fx.enabled ? "transparent" : current ? Theme.accent : Theme.surface
                  border.color: visibleElsewhere && !current ? Theme.accent : Theme.line
                  border.width: Fx.enabled ? 0 : Theme.borderWidth + 1
                  scale: Fx.enabled && wsTap.pressed ? 0.95 : 1
                  Behavior on scale {
                    enabled: Fx.enabled
                    SpringAnimation { spring: 6; damping: 0.28; epsilon: 0.002 }
                  }
                  Pixels {}

                  GlassFace {
                    id: wsGlass
                    beneath: workspaceGlows
                    tint: workspaceTile.current ? Theme.accent : Theme.solidSurface
                    tintAmount: workspaceTile.current ? 0.8 : (Fx.glass ? Fx.glassTint : Theme.tileOpacity)
                    borderWidth: Theme.borderWidth + 1
                    glow: workspaceTile.current ? 1 : workspaceTile.visibleElsewhere ? 0.35 : 0
                    held: wsTap.pressed ? 1 : 0
                  }

                  GlowEdge {
                    box: workspaceTile
                    beneath: workspaceGlows
                    glow: workspaceTile.current ? 1 : workspaceTile.visibleElsewhere ? 0.35 : 0
                  }

                  ThemeText {
                    anchors.centerIn: parent
                    text: workspaceTile.slot
                    color: workspaceTile.current ? Theme.background : Theme.text
                    font.family: Theme.font
                    font.pixelSize: 64
                    font.bold: true
                  }

                  MouseArea {
                    id: wsTap
                    anchors.fill: parent
                    onPressed: mouse => wsGlass.press(mouse.x, mouse.y)
                    onClicked: Quickshell.execDetached(["hyprctl", "dispatch",
                      `o.workspaces.focus(${workspaceTile.slot}, "${group.modelData.name}")`])
                  }
                }
              }
            }
          }
        }
      }
    }

    ThemeText {
      id: systemTitle
      anchors.top: workspaces.bottom
      anchors.topMargin: 24
      text: "System"
      color: Theme.textDim
      font.family: Theme.font
      font.pixelSize: 30
      font.bold: true
    }

    // The controls' glows, behind every control.
    Item {
      id: systemGlows
      anchors.fill: system
    }

    Grid {
      id: system
      anchors.top: systemTitle.bottom
      anchors.topMargin: 12
      anchors.bottom: parent.bottom
      width: parent.width
      columns: 5
      spacing: Theme.gap

      Repeater {
        model: root.controls

        ActionButton {
          required property var modelData

          // ActionButton runs commands itself; route through press() for the menu and toggles.
          action: Object.assign({}, modelData, { run: null, active: modelData.effects ? Fx.enabled : !!root.toggles[modelData.toggle] })
          glowLayer: systemGlows
          onTriggered: root.press(modelData)
          width: (system.width - 4 * system.spacing) / 5
          height: (system.height - system.spacing) / 2
        }
      }
    }
  }

  MediaCard {
    x: left.x + left.width + 28
    y: 24
    width: parent.width - x - 28
    height: parent.height - grip.height - 44
  }

  Rectangle {
    id: grip
    anchors.bottom: parent.bottom
    width: parent.width
    height: 84
    color: Fx.enabled ? "transparent" : Theme.surface
    border.color: Theme.line
    border.width: 0

    GlassFace {
      margin: 0
      shadow: false
      borderWidth: 0
    }

    Rectangle {
      anchors.centerIn: parent
      width: 160
      height: 10
      radius: 5
      color: Theme.textDim
    }

    MouseArea {
      anchors.fill: parent
      preventStealing: true
      onPositionChanged: mouse => root.follow(mapToItem(root.parent, mouse.x, mouse.y).y)
      onReleased: root.release()
      onClicked: root.open = false
    }
  }
}
