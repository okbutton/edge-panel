pragma Singleton

import QtQuick
import Quickshell
import Quickshell.Io

// The shared state behind the shader effects: a clock, the stage the effects are laid
// out on, the backdrop texture the glass bends, and recent touches rippling through it.
// Settings come from the "effects" object in config.json, and apply as soon as it is saved.
Singleton {
  id: root

  // Seconds since start. `time` drives the slow motion and runs at `motion` speed; `clock`
  // is real time, for touches and presses.
  property real time: 0
  property real clock: 0
  // Counts frames, so a binding can depend on it to update every frame.
  property int frame: 0

  // Set by shell.qml.
  property Item stage: null
  property Item backdrop: null

  // config.json "effects". Off, nothing here runs and the panel keeps its plain look.
  property bool enabled: false
  property real motion: 1        // speed of the background; 0 stops it
  property real aurora: 1        // how strongly the background shows its colours, 0 to 1
  property bool glass: true      // tiles bend and blur what's behind them
  property real glassTint: 0.5   // how much of a tile is its own colour rather than see-through
  property bool ripples: true    // touches ripple like water through the background
  property bool tilt: true       // pages turn in 3D as they're swiped
  property bool gpuAware: true   // step back while another program is working the GPU
  property real gpuThreshold: 20 // percent of the GPU other programs use before it does

  // Another program needs the GPU. The panel then stops drawing every frame: the background
  // holds still and only touches, presses and page changes animate, for a few seconds each.
  property bool eco: false
  // GPU use by other programs and by the panel itself, in percent, from gpuwatch.py.
  property real gpuOthers: 0
  property real gpuSelf: 0
  // Readings in a row quiet enough to leave eco, so a game's loading screen doesn't flicker
  // it on and off.
  property int quietReadings: 0
  // In eco, frames run while this is on.
  property bool awake: false

  // Turns the effects on or off, saving the choice to config.json "effects.enabled".
  function setEnabled(on) {
    let config = {}
    // Read it afresh, so a change saved by hand a moment ago isn't written over.
    configFile.reload()
    try {
      config = JSON.parse(configFile.text())
    } catch (error) {
      console.warn(`Effects: config.json can't be read, so it isn't saved: ${error.message}`)
      enabled = on
      return
    }
    config.effects = Object.assign({}, config.effects, { enabled: !!on })
    configFile.setText(JSON.stringify(config, null, 2) + "\n")
    enabled = !!on
  }

  // Something is about to move: draw every frame for a while, even in eco.
  function wake() {
    if (!eco) return
    awake = true
    sleep.restart()
  }

  // Four recent touches, oldest replaced first: x, y in stage pixels, clock, strength.
  property vector4d r0: Qt.vector4d(0, 0, -100, 0)
  property vector4d r1: Qt.vector4d(0, 0, -100, 0)
  property vector4d r2: Qt.vector4d(0, 0, -100, 0)
  property vector4d r3: Qt.vector4d(0, 0, -100, 0)
  property int nextRipple: 0

  function ripple(x, y, strength) {
    wake()
    if (!ripples || !Theme.touchEffects) return
    const r = Qt.vector4d(x, y, clock, strength ?? 1)
    switch (nextRipple) {
      case 0: r0 = r; break
      case 1: r1 = r; break
      case 2: r2 = r; break
      default: r3 = r
    }
    nextRipple = (nextRipple + 1) % 4
  }

  Timer {
    id: sleep
    // Long enough for the slowest effect, a touch's wave, to settle.
    interval: 3200
    onTriggered: root.awake = false
  }

  onEcoChanged: console.info(eco ? `Edge Glow: another program is using ${Math.round(gpuOthers)}% of the GPU; effects paused`
                                 : "Edge Glow: the GPU is free again; effects resumed")

  Process {
    running: root.enabled && root.gpuAware
    command: ["python3", Quickshell.shellPath("gpuwatch.py"), "3"]
    stdout: SplitParser {
      onRead: line => {
        let reading
        try {
          reading = JSON.parse(line)
        } catch (error) {
          return
        }
        root.gpuOthers = reading.others
        root.gpuSelf = reading.self
        if (reading.others >= root.gpuThreshold) {
          root.quietReadings = 0
          root.eco = true
        } else if (reading.others < root.gpuThreshold / 2 && ++root.quietReadings >= 3) {
          root.eco = false
        }
      }
    }
  }

  onGpuAwareChanged: if (!gpuAware) eco = false
  // Whether the backdrop is loaded. It goes a moment after effects are turned off, once the
  // glass that samples it has gone, so no glass is left drawing without it.
  property bool showBackdrop: false
  onEnabledChanged: {
    if (enabled) {
      showBackdrop = true
      return
    }
    eco = false
    awake = false
    Qt.callLater(() => { if (!enabled) showBackdrop = false })
  }

  FrameAnimation {
    running: root.enabled && (!root.eco || root.awake)
    onTriggered: {
      root.clock += frameTime
      root.time += frameTime * root.motion
      root.frame++
    }
  }

  FileView {
    id: configFile
    path: Quickshell.shellPath("config.json")
    // Read at once, so setEnabled() never finds it empty.
    blockLoading: true
    watchChanges: true
    printErrors: false
    onFileChanged: reload()
    onLoaded: {
      let e = {}
      try {
        e = JSON.parse(text()).effects || {}
      } catch (error) {}
      root.enabled = e.enabled === true
      const num = (v, d, lo, hi) => isNaN(Number(v ?? d)) ? d : Math.max(lo, Math.min(hi, Number(v ?? d)))
      root.motion = num(e.motion, 1, 0, 10)
      root.aurora = num(e.aurora, 1, 0, 1)
      root.glass = e.glass ?? true
      root.glassTint = num(e.glassTint, 0.5, 0, 1)
      root.ripples = e.ripples ?? true
      root.tilt = e.tilt ?? true
      root.gpuAware = e.gpuAware ?? true
      root.gpuThreshold = num(e.gpuThreshold, 20, 1, 100)
    }
  }
}
