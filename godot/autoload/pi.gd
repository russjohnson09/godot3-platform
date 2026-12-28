extends Node

# Pi (FRT/KMS) global behavior. FRT builds report OS.has_feature("FRT").

func _ready() -> void:
	if OS.has_feature("FRT"):
		Input.set_mouse_mode(Input.MOUSE_MODE_HIDDEN)
