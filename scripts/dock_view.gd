extends Node2D
## Dokivaade: kalur kõnnib doki peal.
## Vasakul on paat, keskel pood ja paremal Kraken.
## See vaade on peastseeni (main.tscn) sees, nii et kuld, päev ja kvoot jäävad alles.

signal shop_requested
signal row_out_requested

const UI_FONT = preload("res://art/ui/m5x7.ttf")
const SHOP_LEFT := 40.0     # poe laud (x 40-80)
const SHOP_RIGHT := 80.0
const BOAT_X := 2.0         # doki vasak ots, kus paat ootab

@onready var kalur = $Kalur
@onready var ui_layer: CanvasLayer = $DockUI

@onready var day_hud = get_node("../UI/DayHUD")
var quota_accepted := false
var dialogue: PanelContainer
var dialogue_text: Label
var accept_button: Button
var active := false   # kas dokivaade on praegu ekraanil
var paused := false   # pood on lahti -> kalur ei liigu
var prompt: Control


func _ready() -> void:
	prompt = preload("res://scripts/interaction_prompt.gd").new()
	ui_layer.add_child(prompt)
	build_dialogue()
	leave()


func make_label(size: int, color: Color) -> Label:
	var label := Label.new()
	label.add_theme_font_override("font", UI_FONT)
	label.add_theme_font_size_override("font_size", size)
	label.add_theme_color_override("font_color", color)
	label.add_theme_color_override("font_outline_color", Color("11151a"))
	label.add_theme_constant_override("outline_size", 0)
	label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	return label


# Mängija jõuab dokile (paadist välja)
func enter(_message: String) -> void:
	quota_accepted = false
	dialogue.hide()
	active = true
	paused = false
	visible = true
	ui_layer.visible = true
	kalur.place_at(BOAT_X)   # kalur astub paadist dokile


# Mängija sõuab välja järvele
func leave() -> void:
	kalur.can_move = false
	active = false
	visible = false
	ui_layer.visible = false


func near_shop() -> bool:
	var centre: float = kalur.x_pos + 5.0   # kaluri pilt on 10 px lai
	return centre >= SHOP_LEFT and centre <= SHOP_RIGHT


func at_boat() -> bool:
	return kalur.x_pos <= BOAT_X + 0.5


func near_kraken() -> bool:
	return kalur.x_pos >= 130.0


func _process(_delta: float) -> void:
	if not active:
		return
	kalur.can_move = not paused
	if paused:
		prompt.visible = false
	elif near_shop():
		prompt.show_action("E", "Shop")
	elif near_kraken():
		prompt.show_action("E", "Talk to Kraken")
	elif at_boat() and quota_accepted:
		prompt.show_action("E", "Row out")
	elif not quota_accepted:
		prompt.show_action("< >", "Meet Kraken")
	else:
		prompt.show_action("< >", "Back to boat")



func _unhandled_input(event: InputEvent) -> void:
	if not active or paused:
		return
	if event is InputEventKey and event.pressed and not event.echo and event.keycode == KEY_E:
		if near_shop():
			get_viewport().set_input_as_handled()
			shop_requested.emit()
		elif near_kraken():
			get_viewport().set_input_as_handled()
			open_dialogue()
		elif at_boat() and quota_accepted:
			get_viewport().set_input_as_handled()
			row_out_requested.emit()


func build_dialogue() -> void:
	dialogue = PanelContainer.new()
	dialogue.position = Vector2(12, 111)
	dialogue.size = Vector2(296, 64)
	var style := StyleBoxFlat.new()
	style.bg_color = Color("101d2b")
	style.border_color = Color("557487")
	style.set_border_width_all(1)
	style.set_content_margin_all(5)
	dialogue.add_theme_stylebox_override("panel", style)
	ui_layer.add_child(dialogue)
	var column := VBoxContainer.new()
	column.add_theme_constant_override("separation", 2)
	dialogue.add_child(column)
	dialogue_text = make_label(12, Color("f2dfb7"))
	dialogue_text.add_theme_constant_override("outline_size", 0)
	dialogue_text.horizontal_alignment = HORIZONTAL_ALIGNMENT_LEFT
	dialogue_text.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	dialogue_text.custom_minimum_size = Vector2(280, 35)
	column.add_child(dialogue_text)
	accept_button = Button.new()
	accept_button.add_theme_font_override("font", UI_FONT)
	accept_button.add_theme_font_size_override("font_size", 12)
	for state in ["normal", "hover", "pressed", "focus"]:
		var button_style := StyleBoxFlat.new()
		button_style.bg_color = Color("294353") if state == "hover" else Color("101d2b")
		button_style.border_color = Color("e7c77c") if state == "focus" else Color("557487")
		button_style.set_border_width_all(1)
		accept_button.add_theme_stylebox_override(state, button_style)
	accept_button.pressed.connect(accept_quota)
	column.add_child(accept_button)
	dialogue.hide()


func open_dialogue() -> void:
	paused = true
	kalur.can_move = false
	var taunt := "Feed me, and you may see another night."
	if day_hud.rounds_survived > 0:
		taunt = "Still breathing? Then bring me more."
	dialogue_text.text = "KRAKEN: %s\nRound %d: %d gold in %ds. %s" % [taunt, day_hud.day_number, day_hud.quota, int(day_hud.round_duration()), "Catch sold. Gold is yours." if day_hud.rounds_survived > 0 else "Buy gear, then return to your boat."]
	accept_button.text = "ACCEPT QUOTA" if not quota_accepted else "BACK TO DOCK"
	dialogue.show()
	accept_button.grab_focus()


func accept_quota() -> void:
	quota_accepted = true
	paused = false
	dialogue.hide()
	accept_button.release_focus()
