extends "res://scenes/pacman_view.gd"

# Pac-Man — external-sim implementation. The Rust GDNative library
# owns all game state (maze cells, pac + ghost positions, mode
# schedule, scoring); pacman_view.gd does the rendering/input/audio.
# See docs/pacman/faithful-sim.md.

const PacmanSim := preload("res://gdnative/pacman_sim.gdns")

func _make_sim() -> Reference:
	return PacmanSim.new()
