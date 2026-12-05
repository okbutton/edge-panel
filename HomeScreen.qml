import QtQuick

// The Home Assistant screen, opened from the house in the panel's header. Its pages swipe
// sideways like an app's, and the tabs beside its title jump straight to one.
SideScreen {
  id: root

  required property var home
  property int gridColumns: 6
  property int gridRows: 3

  // Energy comes first, when Home Assistant's energy dashboard is set up.
  readonly property var latestPages: (home.showEnergy ? [{ name: "Energy", energy: true }] : []).concat(home.pages)
  // Home Assistant's pages reload whenever Home opens. A new list sends the pager back to its
  // first page, so it's replaced only when it differs, and the pager put back where it was.
  property var pages: []
  onLatestPagesChanged: {
    if (JSON.stringify(latestPages) === JSON.stringify(pages)) return
    const keep = pager.currentIndex
    pages = latestPages
    if (keep > 0 && keep < pager.count) {
      pager.currentIndex = keep
      pager.positionViewAtIndex(keep, ListView.Beginning)
    }
  }
  Component.onCompleted: pages = latestPages

  // The page asked for, until the pager can show it: it can't move while the screen is
  // shut, and Home Assistant's pages may not have loaded yet.
  property int pendingPage: -1
  // The page showing.
  readonly property int currentPage: pager.currentIndex

  function show(index) {
    open = true
    pendingPage = index
    showPending()
  }

  function showPending() {
    if (pendingPage < 0 || pendingPage >= pager.count || !visible || !pager.visible) return
    pager.currentIndex = pendingPage
    pager.positionViewAtIndex(pendingPage, ListView.Beginning)
    pendingPage = -1
  }

  onVisibleChanged: if (visible) Qt.callLater(showPending)
  onOpenChanged: if (!open) pendingPage = -1

  title: "Home"
  icon: "\u{F02DC}"

  Binding {
    target: root.home
    property: "active"
    value: root.visible
  }

  Binding {
    target: root.home
    property: "perPage"
    value: root.gridColumns * root.gridRows
  }

  tabs: Row {
    anchors.verticalCenter: parent.verticalCenter
    spacing: 40

    Repeater {
      model: root.pages

      ThemeText {
        required property var modelData
        required property int index

        text: modelData.name
        color: index === pager.currentIndex ? Theme.accent : Theme.textDim
        font.family: Theme.font
        font.pixelSize: 34
        font.bold: index === pager.currentIndex

        MouseArea {
          anchors.fill: parent
          anchors.margins: -16
          onClicked: pager.positionViewAtIndex(parent.index, ListView.Beginning)
        }
      }
    }
  }

  ListView {
    id: pager

    // Reaches past the buttons to the panel's edges and up behind the header, so their
    // glow isn't cut off square by its clipping. Each page is inset by as much.
    anchors.fill: parent
    anchors.margins: -28
    anchors.topMargin: -40
    orientation: ListView.Horizontal
    snapMode: ListView.SnapOneItem
    highlightRangeMode: ListView.StrictlyEnforceRange
    boundsBehavior: Flickable.StopAtBounds
    clip: true
    model: root.pages
    onCountChanged: Qt.callLater(root.showPending)

    delegate: Item {
      required property var modelData

      width: pager.width
      height: pager.height

      Loader {
        anchors.fill: parent
        anchors.margins: 28
        anchors.topMargin: 40
        sourceComponent: parent.modelData.energy ? energyPage : buttonPage
      }

      Component {
        id: energyPage

        EnergyPage { home: root.home }
      }

      Component {
        id: buttonPage

        Item {
          // The buttons' glows, behind every button.
          Item {
            id: glows
            anchors.fill: grid
          }

          Grid {
            id: grid
            anchors.fill: parent
            columns: root.gridColumns
            spacing: Theme.gap

            Repeater {
              model: modelData.actions

              ActionButton {
                required property var modelData

                action: modelData
                glowLayer: glows
                onTriggered: root.home.press(modelData)
                width: (grid.width - (root.gridColumns - 1) * grid.spacing) / root.gridColumns
                height: (grid.height - (root.gridRows - 1) * grid.spacing) / root.gridRows
              }
            }
          }
        }
      }
    }
  }

  ThemeText {
    anchors.centerIn: parent
    width: parent.width - 200
    visible: root.pages.length === 0
    horizontalAlignment: Text.AlignHCenter
    wrapMode: Text.WordWrap
    text: !root.home.configured ? "Add your Home Assistant URL and a long-lived access token to home.json"
      : root.home.error || "Loading…"
    color: Theme.textDim
    font.family: Theme.font
    font.pixelSize: Theme.labelSize
  }
}
