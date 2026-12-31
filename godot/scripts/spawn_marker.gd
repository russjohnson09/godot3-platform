extends Position2D

# Spawn point authored in LDtk (Entities layer) and emitted by
# tools/ldtk_to_level.gd. Dormant data - SpawnManager reads these
# markers and instances/frees enemies as the camera window moves.
# See docs/design/spawning.md.

export var character := "skeleton"
export var hp := 1
export var speed := 0.0  # 0 -> enemy.tscn default
export var patrol_min := 0.0
export var patrol_max := 0.0
export var facing := -1
export var respawn := true
