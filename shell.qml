import QtQuick
import QtQuick.Effects
import Quickshell
import Quickshell.Hyprland
import Quickshell.Io
import Quickshell.Wayland
import "Plugins.js" as Plugins

// Run with: qs -p ~/Work/edge-panel
// Settings are in config.json and apply as soon as it is saved. The panel finds the
// Xeneon Edge by model unless config.json or EDGE_SCREEN names another monitor.
// Scaling is compensated so one layout pixel is one screen pixel.
PanelWindow {
  id: win

  readonly property string screenName: Quickshell.env("EDGE_SCREEN") || config.screen
  readonly property var focused: ToplevelManager.activeToplevel
  // What runs inside the focused window, and the plugin chosen from it. The plugin only
  // changes once the window's programs are known, so focusing herdr in a terminal goes
  // straight to herdr, not to the terminal's controls first.
  property var processes: []
  property var plugin: Plugins.resolve([], "", "", [])
  property bool inspectAgain: false
  // The Edge, or the monitor config.json or EDGE_SCREEN names. Until it's there the panel
  // stays hidden, rather than covering another monitor and moving its new windows away.
  readonly property var edgeScreen: Quickshell.screens.find(s => screenName ? s.name === screenName : /XENEON EDGE/i.test(s.model)) ?? null
  // screen.devicePixelRatio rounds fractional scales up, so ask Hyprland for the real one.
  readonly property var monitor: screen ? Hyprland.monitorFor(screen) : null
  readonly property real dpr: monitor && monitor.scale > 0 ? monitor.scale : 1

  screen: edgeScreen
  visible: !!edgeScreen
  anchors.left: true
  anchors.bottom: true
  implicitWidth: 2560 / dpr
  implicitHeight: 720 / dpr
  // The window itself is always clear, and the panel's background is drawn inside it. A
  // window that starts opaque tells Hyprland it is solid, and Quickshell doesn't take that
  // back when it turns see-through, so Hyprland stops drawing the wallpaper behind it.
  color: "transparent"
  exclusionMode: ExclusionMode.Ignore

  // Never take keyboard focus, or tapping a button would defocus the app it controls.
  // On the Top layer, fullscreen windows such as the screensaver cover the panel.
  WlrLayershell.layer: config.aboveFullscreen ? WlrLayer.Overlay : WlrLayer.Top
  WlrLayershell.keyboardFocus: WlrKeyboardFocus.None
  WlrLayershell.namespace: "edge-panel"

  // The plain background. With effects on, the backdrop draws it instead.
  Rectangle {
    anchors.fill: parent
    visible: !Fx.showBackdrop
    color: Theme.panelBackground
  }

  function updatePlugin() {
    const next = Plugins.resolve(loader.plugins, focused ? focused.appId : "", focused ? focused.title : "", processes)
    if (next !== plugin) plugin = next
  }

  onPluginChanged: pager.positionViewAtBeginning()
  onFocusedChanged: inspectSoon.restart()
  onProcessesChanged: updatePlugin()

  FileView {
    path: Quickshell.shellPath("config.json")
    watchChanges: true
    printErrors: false
    onFileChanged: reload()

    JsonAdapter {
      id: config

      property bool aboveFullscreen: false
      property int buttonColumns: 6
      property int buttonRows: 3
      property string screen: ""
      property string skin: "matte-black" // read by Theme.qml
      property real backgroundOpacity: 1 // read by Theme.qml
      property real tileOpacity: 0.85 // read by Theme.qml
    }
  }

  PluginLoader {
    id: loader
    onPluginsChanged: win.updatePlugin()
  }

  HomeAssistant { id: home }

  EdgeWindows {
    id: edgeWindows
    screen: win.edgeScreen
  }

  // Find what's running inside the focused window, as with herdr inside foot.
  Process {
    id: inspect
    command: ["sh", "-c", "hyprctl activewindow -j; echo ---; ps -eo pid=,ppid=,comm="]
    stdout: StdioCollector {
      onStreamFinished: win.processes = Plugins.windowProcesses(text)
    }
    // Focus moved again while it looked: look once more, at the window focused now.
    onExited: if (win.inspectAgain) {
      win.inspectAgain = false
      running = true
    }
  }

  Timer {
    id: inspectSoon
    interval: 50
    onTriggered: {
      if (inspect.running) win.inspectAgain = true
      else inspect.running = true
    }
  }

  // A terminal's title changes when a program starts or stops inside it.
  Connections {
    target: win.focused
    function onTitleChanged() { inspectSoon.restart() }
  }

  IpcHandler {
    target: "panel"

    function plugin(): string { return win.plugin.name }
    function page(): string { return win.plugin.pages[pager.currentIndex].name }
    function send(chord: string): void { Quickshell.execDetached(Plugins.wtypeArgs(chord)) }
    function pull(open: bool): void { pullDown.open = open }
    function swipe(index: int): void { pager.positionViewAtIndex(index, ListView.Beginning) }
    function menu(): void { edgeWindows.openMenu() }
    function home(open: bool): void { homeScreen.open = open }
    function homePage(index: int): void { homeScreen.show(index) }
    function homeShowing(): int { return homeScreen.currentPage }
    function system(open: bool): void { systemScreen.open = open }
    function systemPage(index: int): void { systemScreen.show(index) }
    function effects(on: bool): void { Fx.setEnabled(on) }
    function themes(open: bool): void { themesScreen.open = open }
    function skin(name: string): void { Theme.setSkin(name) }
  }

  Item {
    id: stage
    width: 2560
    height: 720
    scale: 1 / win.dpr
    transformOrigin: Item.TopLeft

    // How much of the app controls a sliding screen covers, 0 to 1. With a see-through
    // background the controls would show through it, so they fade out as it slides in.
    readonly property real covered: Math.max(
      homeScreen.visible ? 1 - homeScreen.x / width : 0,
      systemScreen.visible ? 1 - systemScreen.x / width : 0,
      themesScreen.visible ? 1 - themesScreen.x / width : 0,
      pullDown.visible ? 1 + pullDown.y / height : 0)
    readonly property real appOpacity: Theme.seeThrough || Fx.enabled ? 1 - covered : 1

    Component.onCompleted: Fx.stage = stage

    // With effects on: the moving background, which glass tiles also sample.
    Loader {
      id: backdrop
      anchors.fill: parent
      active: Fx.showBackdrop
      sourceComponent: Backdrop {}
      onItemChanged: Fx.backdrop = item ? item.texture : null
    }

    // With a see-through background the header stays solid: Omarchy's bar runs on every
    // monitor, the Edge included, and sits just behind it.
    Rectangle {
      visible: Theme.seeThrough
      width: parent.width
      height: 92
      color: Theme.background
    }

    // Pull down from here for workspaces and media.
    Item {
      id: header
      z: 1
      width: parent.width
      height: 92
      opacity: stage.appOpacity
      visible: opacity > 0

      // With effects on, the app's name slides in when focus moves to another app.
      property real swap: 1
      readonly property string appName: win.plugin.name
      onAppNameChanged: if (Fx.enabled) swapIn.restart()

      NumberAnimation {
        id: swapIn
        target: header
        property: "swap"
        from: 0
        to: 1
        duration: 520
        easing.type: Easing.OutQuint
      }

      ThemeText {
        id: appIcon
        x: 32
        anchors.verticalCenter: parent.verticalCenter
        text: win.plugin.icon || ""
        color: Theme.accent
        font.family: Theme.iconFont
        font.pixelSize: 52
        scale: 0.4 + 0.6 * header.swap
        rotation: (1 - header.swap) * -90
        opacity: header.swap

        // With effects on, it glows in the accent colour.
        layer.enabled: Fx.enabled
        layer.effect: MultiEffect {
          shadowEnabled: true
          shadowColor: Theme.accent
          shadowBlur: 1
          shadowOpacity: 0.9
          shadowHorizontalOffset: 0
          shadowVerticalOffset: 0
          blurMax: 24
        }
      }

      ThemeText {
        id: appName
        anchors.left: appIcon.right
        anchors.leftMargin: 20
        anchors.verticalCenter: parent.verticalCenter
        text: win.plugin.name
        color: Theme.text
        font.family: Theme.font
        font.pixelSize: 44
        font.bold: true
        opacity: header.swap
        transform: Translate { x: (1 - header.swap) * -40 }
      }

      ThemeText {
        anchors.left: appName.right
        anchors.leftMargin: 28
        anchors.right: pill.left
        anchors.rightMargin: 40
        anchors.verticalCenter: parent.verticalCenter
        elide: Text.ElideRight
        text: win.focused ? win.focused.title : "No window focused"
        color: Theme.textDim
        font.family: Theme.font
        font.pixelSize: 30
      }

      Rectangle {
        id: pill
        anchors.centerIn: parent
        width: 160
        height: 10
        radius: 5
        color: Theme.textDim
      }

      MouseArea {
        anchors.fill: parent
        preventStealing: true
        onPositionChanged: mouse => pullDown.follow(mapToItem(stage, mouse.x, mouse.y).y)
        onReleased: pullDown.release()
        onClicked: pullDown.open = true
      }

      ThemeText {
        id: pageTitle
        anchors.right: dots.left
        anchors.rightMargin: 28
        anchors.verticalCenter: parent.verticalCenter
        text: win.plugin.pages[Math.min(pager.currentIndex, win.plugin.pages.length - 1)].name
        color: Theme.text
        font.family: Theme.font
        font.pixelSize: 36
        font.bold: true
      }

      Row {
        id: dots
        anchors.right: homeButton.left
        anchors.rightMargin: 40
        anchors.verticalCenter: parent.verticalCenter
        spacing: 14

        Repeater {
          model: win.plugin.pages.length

          Rectangle {
            required property int index

            width: 22
            height: 22
            radius: 11
            // With effects on, the drop below marks the page instead.
            color: index === pager.currentIndex && !Fx.enabled ? Theme.accent : Theme.line
          }
        }
      }

      // With effects on, a drop of the accent colour that follows the swipe, stretching as it
      // moves between the dots. Laid over them, outside the Row so it isn't placed as a dot.
      Item {
        x: dots.x
        y: dots.y
        width: dots.width
        height: dots.height
        visible: Fx.enabled && win.plugin.pages.length > 1

        Rectangle {
          readonly property real position: pager.width > 0
            ? Math.max(0, Math.min(win.plugin.pages.length - 1, pager.contentX / pager.width)) : 0
          readonly property real stretch: Math.sin((position % 1) * Math.PI)

          x: position * 36 - stretch * 4
          y: (22 - height) / 2
          width: 22 + stretch * 36
          height: 22 - stretch * 6
          radius: height / 2
          color: Theme.accent

          layer.enabled: parent.visible
          layer.effect: MultiEffect {
            shadowEnabled: true
            shadowColor: Theme.accent
            shadowBlur: 0.8
            shadowHorizontalOffset: 0
            shadowVerticalOffset: 0
            blurMax: 16
          }
        }
      }

      // Opens the Home Assistant screen.
      ThemeText {
        id: homeButton
        anchors.right: systemButton.left
        anchors.rightMargin: 44
        anchors.verticalCenter: parent.verticalCenter
        text: "\u{F02DC}"
        color: Theme.textDim
        font.family: Theme.iconFont
        font.pixelSize: 48

        MouseArea {
          anchors.fill: parent
          anchors.margins: -20
          onClicked: homeScreen.open = true
        }
      }

      // Opens the System screen.
      ThemeText {
        id: systemButton
        anchors.right: parent.right
        anchors.rightMargin: 32
        anchors.verticalCenter: parent.verticalCenter
        text: "\u{F061A}"
        color: Theme.textDim
        font.family: Theme.iconFont
        font.pixelSize: 48

        MouseArea {
          anchors.fill: parent
          anchors.margins: -20
          onClicked: systemScreen.open = true
        }
      }
    }

    // The whole of the rest belongs to the focused app, one swipeable page at a time.
    // It reaches past the buttons on every side, to the panel's edges and up behind the
    // header, so their glow isn't cut off square by its clipping.
    ListView {
      id: pager

      readonly property int inset: 28
      readonly property int insetTop: 40

      y: header.height - insetTop
      width: parent.width
      height: parent.height - y
      orientation: ListView.Horizontal
      snapMode: ListView.SnapOneItem
      highlightRangeMode: ListView.StrictlyEnforceRange
      boundsBehavior: Flickable.StopAtBounds
      clip: true
      model: win.plugin.pages
      opacity: stage.appOpacity
      visible: opacity > 0
      // With effects on, it sinks back as a screen comes over it.
      scale: Fx.enabled ? 1 - 0.06 * stage.covered : 1

      delegate: Item {
        id: pageItem
        required property var modelData
        required property int index

        width: pager.width
        height: pager.height

        // With effects on, how far this page is from the middle, in pages: it turns, shrinks
        // and fades away from it like a card being turned over.
        readonly property real offset: Fx.enabled && Fx.tilt && pager.width > 0
          ? Math.max(-1, Math.min(1, (x - pager.contentX) / pager.width)) : 0

        transform: Rotation {
          origin.x: pageItem.offset > 0 ? 0 : pageItem.width
          origin.y: pageItem.height / 2
          axis { x: 0; y: 1; z: 0 }
          angle: pageItem.offset * -38
        }
        opacity: 1 - Math.abs(offset) * 0.7

        PluginPage {
          x: pager.inset
          y: pager.insetTop
          width: parent.width - 2 * pager.inset
          height: parent.height - y - pager.inset
          page: pageItem.modelData
          showing: pageItem.index === pager.currentIndex
          gridColumns: Math.max(1, config.buttonColumns)
          gridRows: Math.max(1, config.buttonRows)
        }
      }
    }

    HomeScreen {
      id: homeScreen
      home: home
      gridColumns: Math.max(1, config.buttonColumns)
      gridRows: Math.max(1, config.buttonRows)
      width: parent.width
      height: parent.height
      onOpenChanged: if (open) { systemScreen.open = false; themesScreen.open = false }
    }

    SystemScreen {
      id: systemScreen
      width: parent.width
      height: parent.height
      onOpenChanged: if (open) { homeScreen.open = false; themesScreen.open = false }
    }

    ThemesScreen {
      id: themesScreen
      width: parent.width
      height: parent.height
      onOpenChanged: if (open) { homeScreen.open = false; systemScreen.open = false }
    }

    PullDown {
      id: pullDown
      windows: edgeWindows
      onThemesRequested: themesScreen.open = true
      width: parent.width
      height: parent.height
    }

    // With effects on and a condensation skin, on top of everything: water droplets on the
    // glass. It takes no touches.
    Loader {
      anchors.fill: parent
      active: Fx.enabled && Theme.condensation
      sourceComponent: Condensation {}
    }

    // With effects on, on top of everything: water ripples where touched. It doesn't take
    // the touches.
    Loader {
      anchors.fill: parent
      active: Fx.enabled
      sourceComponent: TouchFx {}
    }
  }
}
