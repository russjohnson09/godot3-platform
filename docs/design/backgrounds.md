# Backgrounds and parallax

Backgrounds are **wrapper-scene territory** - the generated
`_name.tscn` scenes stay geometry-only; each `scenes/name.tscn`
wrapper owns its backdrop (see `levels.md`).

## Convention

- `scenes/parallax_default.tscn` is the base: a
  `ParallaxBackground` with industrial-pack layers at real
  `motion_scale` values (0.2 / 0.45 / 0.7 / 0.9 back-to-front)
  and mirrored sprites so they scroll with the camera.
- Level wrappers instance it as the first child. It is a
  **placeholder** - the industrial set is off-theme (gothic
  platformer needs sky/treeline/graveyard layers); treat it as
  the layout skeleton, not the art.
- Developers tweak per level in the wrapper: swap textures,
  change `motion_scale`/`motion_mirroring`, reorder layers,
  tint with `CanvasModulate`. In Godot 3 enable *editable
  children* on the instance to touch the layer nodes directly.
- A level can also skip the default and build its own
  `ParallaxBackground` - the convention is a starting point,
  not a requirement.

## Picking art later

When real gothic layers land they should come in the same
shape: one flat far plate (sky/mountains), a mid silhouette
layer, and a near detail layer, each tiling horizontally.
Candidate sources and picks go in `docs/assets/researched.md`.
