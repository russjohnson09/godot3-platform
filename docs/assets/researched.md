# Researched asset candidates

External packs evaluated for tileset/collision work. Shipped files are
registered in `manifest.md`; this table is the shortlist record - why
things were picked or passed on.

## Tileset / collision packs (evaluated 2025 for POC level)

| Pack | License | Collision data | Notes |
|---|---|---|---|
| [SASET Gothic Side-Scroller](https://saset.itch.io/gothic-side-scroller-tileset) | royalty-free, no reshare | JSON "boxes" per tile; Godot 4.7 TileSets with collision + one-way platforms | 16x16, 47-shape terrain, slopes/stairs/stamps. Free taste = 125 tiles (graveyard earth, fog) - POC scope. Full kit $2.99. **AI-assisted (disclosed Claude-drawn)** |
| [Mythryl Candlelit Castle](https://mythrylstudio.itch.io/pixel-platformer-candlelit-castle) | custom permissive | ships Godot/Tiled/Unity with autotiling + collision + example levels | 16x16 gothic castle interior; paid only |
| [Kenney Platformer Base for Tiled](https://opengameart.org/content/kenney-platformer-base-pack-for-tiled) | CC0 | real .tsx tile-collision objectgroups | 70x70 flat vector - wrong art direction |
| [Grab3D cozy tilesets](https://grab3d.com/tilesets/) | CC0 | collision JSON + TMX/TSX | 64px tiles, cozy themes - wrong scale and vibe |
| [ansimuz GothicVania Patreon Collection](https://opengameart.org/content/gothicvania-patreons-collection) | CC0 | none (stamp-style sheets like cemetery) | same artist as current art; castle env + dark castle tilesets - same collision problem likely |
| [Pixel Adventure (pixel_frog)](https://pixelfrog-assets.itch.io/pixel-adventure-1) | CC0 | none official; big community ecosystem | bright/cartoony 16x16 - safe fallback, wrong vibe |
| [8-BIT HORROR (BTL)](https://btl-games.itch.io/8bit-horror-tiles-sprites) | CC0 | none | NES 3-color - too primitive for SNES target |
| [Platformer Collision Masks (noodle)](https://opengameart.org/content/platformer-collision-masks) | CC0 | 16px collision masks + atlas xml | masks only, no visual tiles |

## Decisions

- **POC ground/terrain: SASET free taste** - only candidate that is 16x16
  pixel art in the gothic-graveyard direction AND built as a real
  terrain system with machine-readable collision boxes. Shipped: earth
  fog sheet, checkpoint lamp strips, JSON mask/shape table
  (`godot/assets/environment/saset/`), generated into `saset.tres` by
  `godot/tools/gen_saset_tileset.gd`.
- **SASET expansion path: paid full pack ($2.99)** - same page; 4
  grounds, back-wall tiles, 6 moving parts, 32 decorations, 5 lights,
  Aseprite sources + a Godot 4.7 example project. Buy when the POC
  terrain proves out and more variety is needed.
- **SASET companion packs** (same art family, worth grabbing when we
  need them): free hero character at
  [saset.itch.io/gothic-platformer-hero](https://saset.itch.io/gothic-platformer-hero)
  (jumps 44px - matches our scale), free backgrounds at
  [saset.itch.io/gothic-parallax-backgrounds](https://saset.itch.io/gothic-parallax-backgrounds).
- **Backgrounds/props/enemies stay ansimuz cemetery** - same theme,
  already shipped, CC-BY-3.0.
- Open-standard takeaway: "collision data" in the wild means Tiled
  .tsx objectgroups or pack JSON boxes; packs with literal engine
  collision are rare. The durable requirement is a tileable grid
  where fill=solid / top=surface is implied by design.

## Doors / indicators (evaluated 2026 for overworld gating)

- **Overworld gate: Sevarihk Animated Stone Gate** - picked. 160px
  frames, closed+open doorway frames, flat panel for gem overlays,
  Nordic style fits the graveyard art. CC-BY 4.0 - credited in
  `godot/CREDITS.txt`. Passed: SpiderDave 16x32 door sheet (too
  small), Nordic tileset (orthogonal top-down, wrong perspective).
- **Gem sockets: software_atelier 32px jewels** - picked (via the
  CC0 Gem Icons collection). Green/blue/red read cleanly at ~18px
  on the gate face; dim by modulate for uncleared.
