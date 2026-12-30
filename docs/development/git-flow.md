# Git flow

- `main` is the only long-lived branch — always releasable.
- Work happens on short-lived feature branches off `main`
  (e.g. `pacman`, `touch-controls`); open a PR when green.
- **All merges into `main` are squash merges** — one commit per
  feature, no merge bubbles, branch history stays linear.
- Delete the feature branch after the squash merge; new work starts a
  fresh branch off the updated `main`.
- Keep commits on the feature branch working (CI green), but don't
  polish them — the squash message is what `main` remembers.

## AI agent rules

- Never commit directly to `main` unless explicitly told to.
- On `main`? Check out a new branch before committing.
- Already on a feature branch? Stay on it - do not create another.
- Commit and push early and often on the feature branch.

## Rust crates

Three scoped rules, not a blanket ban:

- **Binding layer stays hand-rolled.** The `gdnative` crate is
  broken on our toolchains (bindgen emits an opaque stub, 752
  errors). If a crate needs real Godot types (strings, dictionaries,
  signals), reach for the patched `gdnative` vendoring documented
  in `docs/pong/extension-sim.md` rather than piling on crates.
- **Sim crates**: deps are allowed if they build for every target
  that crate actually ships to (Windows/Linux/Android/Pi today).
  Web export is opt-in per crate — audit deps when a web build is
  requested; most pure-Rust deps are wasm-safe anyway. Deps doing
  OS I/O or pulling C libraries are the ones that break wasm32.
- **Tool crates** (utilities, converters - not shipped sims): no
  dep restriction; small well-aged crates (`flate2`, `serde`) are
  fine. Targets are **Windows first, Linux second** - no need to
  build for the sim target matrix. Pi-specific tooling lives in a
  **separate pi cargo project** (`rust/pi-tools/`), not in the
  general tool crates.

Keep each compile fast and single-purpose regardless.
