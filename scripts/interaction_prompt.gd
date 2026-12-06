extends Control
## One consistent, screen-space keycap and action label.
const FONT = preload("res://art/ui/m5x7.ttf")
var key_text := "E"
var action_text := "Dock"

func _ready() -> void:
	mouse_filter = Control.MOUSE_FILTER_IGNORE

func show_action(key: String, action: String) -> void:
	if key_text != key or action_text != action:
		key_text = key
		action_text = action
		queue_redraw()
	show()

func _draw() -> void:
	var key_width := FONT.get_string_size(key_text, HORIZONTAL_ALIGNMENT_LEFT, -1, 16).x + 6.0
	var text_width := FONT.get_string_size(action_text, HORIZONTAL_ALIGNMENT_LEFT, -1, 16).x
	var width := key_width + text_width + 13.0
	var origin := Vector2(roundf((320.0 - width) / 2.0), 157)
	draw_rect(Rect2(origin, Vector2(width, 18)), Color("101d2b"))
	draw_rect(Rect2(origin, Vector2(width, 18)), Color("557487"), false, 1)
	draw_rect(Rect2(origin + Vector2(3, 2), Vector2(key_width, 14)), Color("e7c77c"))
	draw_string(FONT, origin + Vector2(6, 13), key_text, HORIZONTAL_ALIGNMENT_LEFT, -1, 16, Color("101d2b"))
	draw_string(FONT, origin + Vector2(key_width + 7, 13), action_text, HORIZONTAL_ALIGNMENT_LEFT, -1, 16, Color("f2dfb7"))
