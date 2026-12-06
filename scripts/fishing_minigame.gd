extends Control

signal fish_caught
signal fish_escaped
signal letter_typed(correct: bool)

const FISH_CATALOG = preload("res://scripts/fish_catalog.gd")
const FONT = preload("res://art/ui/m5x7.ttf")
const EASY_WORDS: Array[String] = ["Bait", "Net", "Wave", "Reel"]
const MEDIUM_WORDS: Array[String] = ["Keep reeling", "Cold water", "Hungry Kraken"]
const HARD_WORDS: Array[String] = ["The deep remembers", "Kraken is watching", "No one escapes the deep"]

@onready var upgrade_store = get_node("../UpgradeStore")
var mistake_flash := 0.0
var active := false
var target_fish: Sprite2D
var target_text := ""
var typed_text := ""
var time_limit := 0.0
var time_remaining := 0.0
var fish_screen_position := Vector2.ZERO

func _ready() -> void:
	set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	visible = false
	mouse_filter = Control.MOUSE_FILTER_STOP

func start_game(fish: Sprite2D) -> void:
	if not is_instance_valid(fish):
		return
	active = true
	target_fish = fish
	typed_text = ""
	var species := FISH_CATALOG.for_texture(fish.texture)
	var choices: Array[String] = EASY_WORDS
	if species["tier"] == 2:
		choices = HARD_WORDS
	elif species["tier"] == 1:
		choices = MEDIUM_WORDS
	target_text = choices[randi_range(0, choices.size() - 1)]
	mistake_flash = 0.0
	time_limit = 2.8 + float(target_text.length()) * 0.34 + upgrade_store.typing_bonus()
	time_remaining = time_limit
	visible = true
	update_fish_position()
	queue_redraw()

func _input(event: InputEvent) -> void:
	if not active or not event is InputEventKey or not event.pressed or event.echo:
		return
	if event.keycode == KEY_ESCAPE:
		finish(false)
		get_viewport().set_input_as_handled()
		return
	get_viewport().set_input_as_handled()
	if event.unicode < 32 or event.ctrl_pressed or event.meta_pressed:
		return
	var character := String.chr(event.unicode)
	if character == target_text.substr(typed_text.length(), 1):
		letter_typed.emit(true)
		typed_text += character
		mistake_flash = 0.0
		if typed_text == target_text:
			finish(true)
	else:
		letter_typed.emit(false)
		mistake_flash = 0.25
	queue_redraw()

func _process(delta: float) -> void:
	if not active:
		return
	if not is_instance_valid(target_fish):
		finish(false)
		return
	mistake_flash = maxf(0.0, mistake_flash - delta)
	time_remaining = maxf(0.0, time_remaining - delta)
	update_fish_position()
	queue_redraw()
	if time_remaining <= 0.0:
		finish(false)

func update_fish_position() -> void:
	if is_instance_valid(target_fish):
		fish_screen_position = target_fish.to_global(target_fish.offset)

func finish(caught: bool) -> void:
	active = false
	visible = false
	if caught:
		fish_caught.emit()
	else:
		fish_escaped.emit()

func _draw() -> void:
	if not active:
		return
	var panel_width := 184.0
	var panel_height := 45.0
	var panel_position := Vector2(
		clampf(fish_screen_position.x - panel_width * 0.5, 4.0, size.x - panel_width - 4.0),
		clampf(fish_screen_position.y - 50.0, 4.0, size.y - panel_height - 4.0)
	)
	var panel_rect := Rect2(panel_position, Vector2(panel_width, panel_height))
	draw_rect(panel_rect, Color("172b37"))
	draw_rect(panel_rect, Color("91a9ae"), false, 1.0)
	var cursor := panel_position + Vector2(6, 12)
	for index in range(target_text.length()):
		var character := target_text.substr(index, 1)
		var color := Color("e7c77c") if index < typed_text.length() else Color("e3e5df")
		if index == typed_text.length() and mistake_flash > 0.0:
			color = Color("e77968")
			draw_rect(Rect2(cursor + Vector2(0, 2), Vector2(5, 1)), color)
		draw_string(FONT, cursor, character, HORIZONTAL_ALIGNMENT_LEFT, -1, 12, color)
		cursor.x += FONT.get_string_size(character, HORIZONTAL_ALIGNMENT_LEFT, -1, 12).x

	var bar_rect := Rect2(panel_position + Vector2(6, 16), Vector2(panel_width - 12, 4))
	draw_rect(bar_rect, Color("0c151e"))
	var remaining_width := bar_rect.size.x * (time_remaining / time_limit)
	draw_rect(Rect2(bar_rect.position, Vector2(remaining_width, bar_rect.size.y)), Color("df9860" if time_remaining < time_limit * 0.3 else "79bd68"))

	draw_string(FONT, panel_position + Vector2(6, 32), "Match case + spaces. Shift for capitals.", HORIZONTAL_ALIGNMENT_LEFT, int(panel_width - 12), 10, Color("a7d8e8"))
	draw_string(FONT, panel_position + Vector2(6, 41), "Wrong keys cost time. Esc: release fish", HORIZONTAL_ALIGNMENT_LEFT, int(panel_width - 12), 10, Color("e77968") if mistake_flash > 0.0 else Color("a7d8e8"))


# Transition cancellation must not emit catch/escape signals.
func cancel() -> void:
	active = false
	visible = false
	target_fish = null
	queue_redraw()
