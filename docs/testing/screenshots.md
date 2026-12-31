# Screenshot baselines and visual diff

Deterministic captures of the real game scenes, gated in CI. Model
ported from godot3-planets/godot3-solitaire - same pinned image,
same tolerant diff.

## Pieces

- `godot/tools/capture_screenshots.tscn` + `.gd` - tooling scene
  that instances the real wrapper scenes, runs a fixed physics
  frame count, and saves the viewport as PNGs at the Game HAT
  panel size (480x320 = 2x the 240x160 canvas).
- `godot/screenshots/gamehat/` - committed baselines. Only ever
  written by the pinned image (or update-snapshots CI) - a native
  GPU/FreeType capture is not byte-stable, never commit local output.
  `screenshots/.gdignore` keeps the PNGs out of the import cache
  and the export bundles - they are test artifacts, not assets.
- `godot/screenshots/local/` - gitignored; `--local` previews land
  here for eyeballing.
- `godot/tools/image_diff.gd` - tolerant pixel compare (per-channel
  epsilon; added/deleted files hard-fail).
- `scripts/capture-screenshots.sh` [--local] - native capture.
- `scripts/capture-screenshots-docker.sh` - baseline regeneration
  via the pinned image (pulls GHCR, builds `Dockerfile.visual`
  when absent or `VISUAL_BUILD_IMAGE=1`).
- `.github/workflows/visual.yml` - PR diff job +
  `update-snapshots` regeneration input; publishes the image to
  GHCR on main pushes.

## Determinism rules

- `Session` is redirected to `user://capture-save.cfg` and cleared
  flags are wiped - door lamps render unlit regardless of the dev's
  real save.
- Fixed physics frame count per scene; no input; Dummy audio.
- `LP_NUM_THREADS=1` - llvmpipe's tiled rasterizer is thread-racy
  on edge pixels; single-threaded is byte-stable.

## Changing a scene on purpose

Run `scripts/capture-screenshots-docker.sh` on the branch and
commit the regenerated PNGs (or Actions -> Visual diff ->
update-snapshots=true). The PR diff then compares against the new
baselines.
