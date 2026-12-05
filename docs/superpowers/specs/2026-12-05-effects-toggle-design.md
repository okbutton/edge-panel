# Effects toggle: Edge Glow merged into Edge Panel

## Intent

Edge Glow, a fork of Edge Panel, redraws the panel with GPU shaders: a moving aurora
background, glass tiles, water ripples on touch, 3D page turns, a liquid volume bar and
blurred album art. It looks good but redraws every frame, using 15–25% of the GPU while
idle. Bruce wants one panel, with Glow's look as something he switches on and off as he
goes, depending on what he's doing. Off must cost what Edge Panel costs today: nothing
while idle.

## Goals

- One codebase: Edge Panel gains Glow's effects behind a single switch.
- The switch is a button in the pull-down's System section, **Effects**, lit when on.
- The choice persists across restarts: `config.json` `effects.enabled`.
- With effects off, the panel looks and costs exactly as Edge Panel does now: no
  per-frame redraws, no shaders beyond GlowEdge's, no GPU watcher running.
- With effects on, everything Edge Glow does, including pausing while another program
  needs the GPU (gpuwatch.py, `gpuAware`, `gpuThreshold`).
- Switching takes effect at once, without restarting the panel.

## Non-goals

- A still/idle mode for the effects (decided against in the Glow review).
- Merging Glow's skins changes beyond what the effects need (`glowA`, `glowB`).
- Keeping Edge Glow as a separate project; it can be archived afterwards.

## Anti-goals

- Effects off costing anything per frame, or the plain look changing.
- Switching losing the current app page or open screen.

## Constraints

- Quickshell (Qt Quick), Hyprland, the Xeneon Edge at 2560x720.
- Shaders are GLSL 4.4 compiled to `.qsb` by `shaders/build.sh` (Glow's version, which
  pastes in `common.glsl`).

## Approaches

1. **One set of components, each with a plain and an effects face (picked).** Each tile,
   the background and the animations check `Fx.enabled`. Glass, the aurora backdrop and
   the touch ripples are created through Loaders only while effects are on, so off they
   don't exist. Switching is instant and keeps state. More edits across files, but one
   codebase that can't drift.
2. Two shells in one repo (`shell.qml` and Glow's), the toggle restarting the panel on
   the other. Least merging, but every file is duplicated and will drift again, and each
   switch blanks the panel for a second and loses the page.
3. Effects as an overlay only (background and ripples), keeping plain tiles. Cheap, but
   loses the glass, which is most of the look.

Picked 1, Claude's call: it's the only one that keeps a single codebase and switches
without a restart.

## Design

- `Fx.qml` (from Glow) becomes the effects switch: `enabled` from `effects.enabled`
  (default false), `setEnabled(on)` writes it back to `config.json`. Its FrameAnimation
  and the gpuwatch.py Process run only while enabled.
- Background: `shell.qml`'s plain background rectangle when off; Glow's `Backdrop` in a
  Loader when on.
- Tiles (ActionButton, workspaces, media buttons and card, System and Energy cards): the
  plain face (colour, border, `Pixels`, `GlowEdge`) when off; a Loader with `Glass`
  when on. `Glass` takes its box explicitly, as a Loader sits between them. Both faces
  draw their glow and shadow in the grid's shared glow layer.
- Motion (button cascade and spring, header app swap, page dot drop, 3D page turn,
  sinking pages, slower screen slides, liquid volume, album art, touch ripples): only
  while enabled; off, each falls back to Edge Panel's current behaviour.
- Pull-down: the System grid becomes 5 columns, with **Effects** as the ninth control,
  lit from `Fx.enabled`, toggling `Fx.setEnabled`.
- README: the Effects button and the `effects` settings.

## Left to the builder

- How each component switches faces (bindings vs. Loaders), as long as off creates no
  shader items beyond GlowEdge.
- The Effects icon.
