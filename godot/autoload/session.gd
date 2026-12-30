extends Node

# Cross-scene state carried through get_tree().change_scene().
# Door exits record which door to arrive at in the next scene
# (docs/design/levels.md); room for per-level persistence later.
var arrive_door := ""
