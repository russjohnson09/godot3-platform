extends "res://scenes/pacman_view.gd"

# Pac-Man — engine-pathfinding implementation. pacman_engine_sim.gd
# owns the same rules/state in pure GDScript but routes ghosts with
# Godot's built-in AStar2D instead of the arcade's greedy tile choice.
# See docs/pacman/engine-pathfinding.md.

const EngineSim := preload("res://scenes/pacman_engine_sim.gd")

func _make_sim() -> Reference:
	return EngineSim.new()
