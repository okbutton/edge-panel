import QtQuick
import Quickshell.Io

// One swipeable page. Its buttons are either fixed ("actions"), or come from a
// command that prints a JSON array of them ("live"), run only while the page is showing.
Item {
  id: root

  required property var page
  required property bool showing
  // Fixed pages use a grid of this size, so buttons keep one size whatever their number.
  // Live pages share the whole page between their buttons, as they're few and carry detail.
  property int gridColumns: 6
  property int gridRows: 3

  property var liveActions: []
  readonly property var actions: page.live ? liveActions : (page.actions || [])
  readonly property int rows: page.live ? (actions.length <= 5 ? 1 : 2) : gridRows
  readonly property int columns: page.live ? Math.max(1, Math.ceil(actions.length / rows)) : gridColumns
  // With effects on, buttons rise in when the page is first built, not each time a live
  // page refreshes.
  property bool settled: false
  Timer { interval: 1200; running: true; onTriggered: root.settled = true }

  Process {
    id: live
    command: root.page.live ? root.page.live.command : []

    stdout: StdioCollector {
      onStreamFinished: {
        try {
          root.liveActions = JSON.parse(text)
        } catch (error) {
          console.warn(`Bad output from live page ${root.page.name}: ${error.message}`)
        }
      }
    }
  }

  Timer {
    interval: root.page.live ? (root.page.live.interval || 2000) : 2000
    running: !!root.page.live && root.showing
    repeat: true
    triggeredOnStart: true
    onTriggered: live.running = true
  }

  // The buttons' glows, behind every button.
  Item {
    id: glows
    anchors.fill: grid
  }

  Grid {
    id: grid
    anchors.fill: parent
    columns: root.columns
    spacing: Theme.gap

    Repeater {
      model: root.actions

      ActionButton {
        required property var modelData
        required property int index

        action: modelData
        glowLayer: glows
        // Sweeps in from the top-left corner.
        enterDelay: 30 * (index % root.columns + Math.floor(index / root.columns))
        animateIn: Fx.enabled && !root.settled
        width: (grid.width - (root.columns - 1) * grid.spacing) / root.columns
        height: (grid.height - (root.rows - 1) * grid.spacing) / root.rows
      }
    }
  }

  ThemeText {
    anchors.centerIn: parent
    visible: root.actions.length === 0
    text: root.page.live ? "Nothing to show" : "No controls on this page"
    color: Theme.textDim
    font.family: Theme.font
    font.pixelSize: Theme.labelSize
  }
}
