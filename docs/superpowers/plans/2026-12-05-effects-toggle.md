# Effects Toggle Implementation Plan

> **For agentic workers:** REQUIRED SUB-SKILL: Use superpowers:subagent-driven-development (recommended) or superpowers:executing-plans to implement this plan task-by-task. Steps use checkbox (`- [ ]`) syntax for tracking.

**Goal:** Merge Edge Glow's effects into Edge Panel behind one switch, an **Effects** button in the pull-down.

**Architecture:** `Fx` (singleton, from Glow) holds `enabled`, read from and written to `config.json` `effects.enabled`. Every effect is created through a Loader or binding gated on `Fx.enabled`; off, nothing per-frame exists and Edge Panel's plain look is unchanged.

**Tech Stack:** Quickshell 0.3 (Qt 6.12 Quick), GLSL 4.4 via `qsb`, Python 3 for gpuwatch.py.

**Spec:** `docs/superpowers/specs/2026-12-05-effects-toggle-design.md`

Source for everything Glow-specific: `~/Work/edge-glow` working tree (its uncommitted ripple, gpuwatch and review fixes included).

## Global Constraints

- Default `effects.enabled: false`; missing or invalid means off.
- Off: no FrameAnimation running, no gpuwatch.py process, no ShaderEffect other than GlowEdge.
- Switching on or off keeps the current app, page and open screen; no restart.
- The project has no test suite. Each task's "test" is a check on the live panel: `qs -p ~/Work/edge-panel ipc call panel …`, `grim -o HDMI-A-1` screenshots, the Quickshell log (`/run/user/1000/quickshell/by-id/<newest>/log.log`, no WARN or ERROR lines other than the portal one), and `nvidia-smi pmon -c 5 -s u` for the panel's `qs` process.

## Review Focus

- Switching repeatedly (10 times) must not leave Loaders' items, gpuwatch.py processes or ripples behind: `pgrep -c gpuwatch.py` is 0 when off, 1 when on.
- Switching while the Home screen is open on page 3 keeps it open on page 3.
- `config.json` rewritten by the toggle keeps every other key and value.
- Effects off with `backgroundOpacity` 0.6 looks as it did before this work (compare with a screenshot taken before Task 1).
- Effects on, then another program over `gpuThreshold`: frames pause, as in Glow.

---

### Task 1: The switch (Fx, shaders, config, IPC)

**Files:**
- Create: `Fx.qml`, `gpuwatch.py`, `shaders/common.glsl`, `shaders/{aurora,backdrop,glass,liquid,ripple}.frag` (+ `.qsb`), all copied from Glow
- Modify: `shaders/build.sh` (Glow's, which pastes `common.glsl`), `config.json`, `shell.qml` (IpcHandler)

**Interfaces:**
- Produces: `Fx.enabled: bool`, `Fx.setEnabled(on: bool): void`, and Glow's existing `Fx.time`, `Fx.clock`, `Fx.frame`, `Fx.stage`, `Fx.backdrop`, `Fx.ripple(x, y, strength)`, `Fx.wake()`, `Fx.motion/aurora/glass/glassTint/ripples/tilt`. IPC: `qs -p … ipc call panel effects true|false`.

- [ ] **Step 1:** Screenshot the Edge (baseline for Review Focus) and note `qs` GPU use from pmon.
- [ ] **Step 2:** Copy the files; in `Fx.qml` add `enabled` (from `effects.enabled ?? false`), gate the FrameAnimation (`running: enabled && (!eco || awake)`) and the gpuwatch Process (`running: enabled && gpuAware`), and add `setEnabled(on)`, which parses `config.json`, sets `effects.enabled`, and writes it back with `JSON.stringify(value, null, 2) + "\n"`.
- [ ] **Step 3:** Add `"effects": { "enabled": false, … Glow's keys }` to `config.json`; add `function effects(on: bool): void { Fx.setEnabled(on) }` to the IpcHandler.
- [ ] **Step 4: Check:** `ipc call panel effects true` sets `"enabled": true` in config.json with every other key unchanged; `pgrep -c gpuwatch.py` is 1; `effects false` makes it 0. Log clean. pmon unchanged from Step 1 with effects off.
- [ ] **Step 5: Commit** "Add the effects switch, off by default".

### Task 2: Background and touch

**Files:** Create `Backdrop.qml`, `TouchFx.qml` (from Glow). Modify `shell.qml`.

**Interfaces:** Consumes Task 1. Produces `Fx.stage`, `Fx.backdrop` set while on.

- [ ] **Step 1:** In `shell.qml`, keep the plain background Rectangle `visible: !Fx.enabled`; add `Loader { active: Fx.enabled; anchors.fill: parent; sourceComponent: Backdrop }` first in the stage, setting `Fx.stage`/`Fx.backdrop` from the loaded item (and clearing `Fx.backdrop` on unload); add a TouchFx Loader last in the stage.
- [ ] **Step 2: Check:** effects on shows the moving aurora and water ripples on a tap (`ipc` can't tap: check `Fx.ripple` by screenshotting after a real tap, or skip and note); off shows the baseline screenshot exactly. Toggle 10 times: log clean.
- [ ] **Step 3: Commit** "Draw Glow's background and touch ripples while effects are on".

### Task 3: Glass faces

**Files:** Create `Glass.qml` (from Glow). Modify `ActionButton.qml`, `PullDown.qml`, `MediaCard.qml`, `SystemScreen.qml`, `EnergyPage.qml`, `Graph.qml` (Glow's glow).

**Interfaces:**
- Consumes: Task 1, Task 2's `Fx.backdrop`.
- Produces: `Glass { box: Item; beneath: Item }`, where `box` is now a writable property defaulting to `parent`. Each tile keeps its plain face bound to `!Fx.enabled` (colour, border, `Pixels`, `GlowEdge`) and adds `Loader { z: -1; active: Fx.enabled; sourceComponent: Glass { box: <tile id>; beneath: <glow layer>; … Glow's properties } }`. Press ripples: the tile's MouseArea calls `glassLoader.item?.press(x, y)`.

- [ ] **Step 1:** ActionButton, workspaces, System and media buttons (with `beneath` set to the existing glow layers), media card (Glass, album art, liquid volume), System and Energy cards.
- [ ] **Step 2: Check:** effects on: pull-down and herdr page match Glow's screenshots, glow even on every side; off: match the baseline. pmon for `qs` with effects off still matches Task 1 Step 1.
- [ ] **Step 3: Commit** "Give tiles Glow's glass while effects are on".

### Task 4: Motion

**Files:** Modify `shell.qml` (header swap, page dots drop, 3D page turn, sinking pager), `PluginPage.qml` (cascade with `settled`), `ActionButton.qml` (rise, spring, breathing glow), `SideScreen.qml` and `PullDown.qml` (320 ms OutQuint slides).

**Interfaces:** Consumes Task 1. Each motion is Glow's, multiplied or gated by `Fx.enabled`; off, Edge Panel's current values (180 ms OutCubic, no tilt, no cascade).

- [ ] **Step 1:** Port each motion, gated.
- [ ] **Step 2: Check:** off: focus another app via `hyprctl dispatch`, screenshot mid-switch shows no cascade; on: cascade and header swap visible. Switching with Home open on page 3 (`ipc call panel homePage 2`, then `effects true`) keeps page 3.
- [ ] **Step 3: Commit** "Add Glow's motion while effects are on".

### Task 5: The Effects button and docs

**Files:** Modify `PullDown.qml`, `README.md`.

**Interfaces:** Consumes `Fx.enabled`, `Fx.setEnabled`.

- [ ] **Step 1:** System grid to 5 columns, `height: (system.height - system.spacing) / 2`; ninth control `{ icon: "\u{F0E0B}"-style sparkle glyph, label: "Effects", effects: true }`, `active: Fx.enabled`, pressing calls `Fx.setEnabled(!Fx.enabled)` without closing the pull-down.
- [ ] **Step 2:** README: the Effects button, Glow's effects table and GPU-sharing paragraph, `shaders/build.sh`.
- [ ] **Step 3: Check:** screenshot of the pull-down: 5x2 grid, Effects lit when on. `ipc call panel effects false` unlights it. All Review Focus checks pass.
- [ ] **Step 4: Commit** "Add the Effects button to the pull-down", then push.
