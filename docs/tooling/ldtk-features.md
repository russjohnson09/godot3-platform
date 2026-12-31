# LDtk - what it does and doesn't give us

Scope check for `tooling/ldtk.md`: what LDtk 1.5.3 provides toward
the final game versus what stays ours.

## Provides

- Static level authoring: IntGrid layers (our solidity), Tiles
  layers (decor art), Entity layers with typed custom fields
  (enums, ints/floats/bools, points, colors, file and entity
  cross-refs, arrays) - the fields feed our converter as data.
- Multiple levels per project + a world map view (we keep one
  level per `.ldtk` file).
- Per-level metadata we consume: bounds (`pxWid`/`pxHei` -> camera
  limits), identifier. Plus `bgColor` and a single background
  image (`bgRelPath`) - flat backdrop, positioned, no layers.
- `parallaxFactorX/Y` + `parallaxScaling` fields on layer defs -
  data hints a consumer could read; nothing renders motion.
- Rule-based autotiling, per-tile custom data/tags/enums, PNG and
  Tiled export, custom commands (can run the converter on save) -
  all available, all currently unused.
- Deterministic JSON: diffs cleanly and CI can diff regenerated
  output (`development/ci.md`).

## Editor preview vs the real game

The editor is an **approximation**, not WYSIWYG:

- Tiles-layer decor (fringe/stamps) renders with the real SASET
  sheet art - that part matches.
- The Solid IntGrid renders as flat colored squares - LDtk never
  sees the resolved SASET terrain the converter picks via the
  mask/depth tables.
- Entities render as labeled rectangles (or a configured tile
  image via the def's `tileRenderMode` - possible but not set up).
- Nothing shows spawn gating, camera limits, parallax, or player
  physics. The true preview is running the converted scene.

## Doesn't provide

- **Parallax scrolling** - `bgRelPath` is one flat image; the
  parallax fields are inert data. Real parallax stays in the
  hand-owned wrapper scene (`ParallaxBackground`, as in poc_level).
- **Behavior** - entities are pure data (identifier + position +
  fields). No enemy actions, AI, or scripting: `enemy.gd` +
  `characters.mse.json` (MSE) own animation and behavior; LDtk
  fields only parameterize them (`character`, `patrol_*`,
  `speed`, `facing`, `respawn`).
- **Animation** - no animated tiles or entities; everything is a
  static placement.
- **Collision semantics** - no concept of shapes; solidity is our
  IntGrid convention only.
- **Audio, HUD, lives/score, gameplay tuning** - outside its scope.
- **Runtime** - editor + JSON only; consumption is the offline
  converter, nothing runs inside the engine.
