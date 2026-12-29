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

## Rust crates

Sim crates stay dependency-free and single-purpose — the hand-rolled
GDNative pattern keeps each compile under ~1s. Don't add `Cargo.toml`
deps casually; if a crate needs real Godot types (strings,
dictionaries, signals), reach for the patched `gdnative` vendoring
documented in `docs/pong/extension-sim.md` rather than piling on
crates.
