extends Node
## Mängu hiirekursor: tavaliselt piksli-nool, nupu kohal piksli-käsi.
## Autoload (Project Settings > Globals), töötab kõigis stseenides.

const ARROW = preload("res://art/ui/kursor.png")
const HAND = preload("res://art/ui/kursor_kasi.png")


func _ready() -> void:
	Input.set_custom_mouse_cursor(ARROW, Input.CURSOR_ARROW, Vector2(0, 0))
	Input.set_custom_mouse_cursor(HAND, Input.CURSOR_POINTING_HAND, Vector2(10, 1))   # sõrmeots
	get_tree().node_added.connect(_on_node_added)


# Iga uus nupp näitab hiire all kätt (ka need, mis tehakse koodis).
func _on_node_added(node: Node) -> void:
	if node is BaseButton:
		node.mouse_default_cursor_shape = Control.CURSOR_POINTING_HAND
