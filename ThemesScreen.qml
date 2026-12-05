import QtQuick
import Quickshell
import Quickshell.Io

// The theme picker, opened from Themes in the pull-down. A tile for each skin in skins/, and
// one for "omarchy", each drawn in that skin's own colours and font. Tapping one switches
// the panel to it at once and saves it to config.json "skin".
SideScreen {
  id: root

  title: "Themes"
  icon: "\u{F03D8}"

  // Each skin's own file, by name, as read from skins/.
  property var files: ({})
  // The current Omarchy theme's colours, for "omarchy" and skins built on it.
  property var omarchy: ({})

  // The skins to show: Omarchy's first, then the files in name order.
  readonly property var names: ["omarchy"].concat(Object.keys(files).sort())

  // A skin's full look: its own keys over its base's, over the defaults, with "@name"
  // colours followed to the colour they name.
  function look(name) {
    const own = name === "omarchy" ? {} : files[name] || {}
    const baseName = name === "omarchy" ? "omarchy" : own.base || ""
    const base = baseName === "omarchy" ? omarchy : files[baseName] || {}
    const all = Object.assign({}, Theme.defaults, base, own)
    for (const key in all) {
      let v = all[key]
      for (let hops = 0; typeof v === "string" && v.startsWith("@") && hops < 4; hops++) v = all[v.slice(1)]
      all[key] = v
    }
    return all
  }

  // "matte-black" as "Matte Black", unless the skin gives its own "name".
  function label(name) {
    if (name === "omarchy") return "Omarchy"
    const own = files[name] || {}
    return own.name || name.split("-").map(w => w.charAt(0).toUpperCase() + w.slice(1)).join(" ")
  }

  function detail(name) {
    const own = files[name] || {}
    const notes = []
    if (name === "omarchy" || own.base === "omarchy") notes.push("Follows your Omarchy theme")
    if (own.backdrop === "condensation") notes.push("Condensation")
    return notes.join(" · ")
  }

  // Each skin file as a line: its name, a tab, then its JSON on one line.
  Process {
    id: lister
    command: ["sh", "-c", `cd "$1" && for f in *.json; do [ -e "$f" ] || continue; printf '%s\\t' "\${f%.json}"; tr -d '\\n' < "$f"; echo; done`, "sh", Quickshell.shellPath("skins")]
    stdout: StdioCollector {
      onStreamFinished: {
        const next = {}
        for (const line of text.split("\n")) {
          const tab = line.indexOf("\t")
          if (tab < 1) continue
          try {
            next[line.slice(0, tab)] = JSON.parse(line.slice(tab + 1))
          } catch (error) {
            console.warn(`Themes: skins/${line.slice(0, tab)}.json: ${error.message}`)
          }
        }
        root.files = next
      }
    }
  }

  FileView {
    path: Theme.omarchyDir + "/theme/colors.toml"
    watchChanges: true
    printErrors: false
    onFileChanged: reload()
    onLoaded: root.omarchy = Theme.fromOmarchy(text())
  }

  // Looks again each time it opens, so a skin just added shows up.
  onOpenChanged: if (open) lister.running = true
  Component.onCompleted: lister.running = true

  Flickable {
    anchors.fill: parent
    contentHeight: grid.height
    clip: true
    boundsBehavior: Flickable.StopAtBounds

    Grid {
      id: grid
      width: parent.width
      columns: 3
      spacing: Theme.gap

      Repeater {
        model: root.names

        Rectangle {
          id: tile

          required property string modelData
          readonly property var skin: root.look(modelData)
          readonly property bool current: Theme.skinName === modelData

          width: (grid.width - 2 * grid.spacing) / 3
          height: 280
          radius: Theme.radius
          color: skin.background
          border.color: current ? Theme.accent : skin.line
          border.width: current ? Theme.borderWidth * 2 + 2 : Theme.borderWidth
          scale: tap.pressed ? 0.97 : 1
          Behavior on scale { NumberAnimation { duration: 120 } }

          // A button in the skin's colours, as it would look on the panel.
          Rectangle {
            id: sample
            x: 32
            y: 32
            width: 150
            height: 150
            radius: Math.min(Number(tile.skin.radius) || 0, 40)
            color: tile.skin.surface
            border.color: tile.skin.accent
            border.width: Math.max(2, Number(tile.skin.borderWidth) || 0)

            Text {
              anchors.centerIn: parent
              text: "\u{F03D8}"
              color: tile.skin.accent
              font.family: tile.skin.iconFont
              font.pixelSize: 64
            }
          }

          Column {
            anchors.left: sample.right
            anchors.leftMargin: 32
            anchors.right: parent.right
            anchors.rightMargin: 32
            anchors.verticalCenter: sample.verticalCenter
            spacing: 10

            Text {
              width: parent.width
              elide: Text.ElideRight
              text: root.label(tile.modelData)
              color: tile.skin.text
              font.family: tile.skin.font
              font.capitalization: tile.skin.uppercase === true ? Font.AllUppercase : Font.MixedCase
              font.pixelSize: 40
              font.bold: true
            }

            Text {
              width: parent.width
              elide: Text.ElideRight
              visible: text !== ""
              text: root.detail(tile.modelData)
              color: tile.skin.textDim
              font.family: tile.skin.font
              font.capitalization: tile.skin.uppercase === true ? Font.AllUppercase : Font.MixedCase
              font.pixelSize: 24
            }
          }

          // Its colours.
          Row {
            x: 32
            anchors.bottom: parent.bottom
            anchors.bottomMargin: 32
            spacing: 14

            Repeater {
              model: ["surface", "accent", "text", "textDim", "glowA", "glowB", "danger"]

              Rectangle {
                required property string modelData
                width: 40
                height: 40
                radius: 20
                color: tile.skin[modelData]
                border.color: tile.skin.line
                border.width: 2
              }
            }
          }

          Text {
            anchors.right: parent.right
            anchors.rightMargin: 32
            anchors.bottom: parent.bottom
            anchors.bottomMargin: 32
            visible: tile.current
            text: "\u{F012C}"
            color: Theme.accent
            font.family: Theme.iconFont
            font.pixelSize: 48
          }

          MouseArea {
            id: tap
            anchors.fill: parent
            onClicked: Theme.setSkin(tile.modelData)
          }
        }
      }
    }
  }
}
