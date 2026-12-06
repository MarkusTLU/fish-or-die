extends Control

const FONT = preload("res://art/ui/m5x7.ttf")
var menu: VBoxContainer
var help_panel: PanelContainer
var play_button: Button

func _ready() -> void:
	var theme_resource := Theme.new()
	theme_resource.default_font = FONT
	theme_resource.default_font_size = 14
	theme = theme_resource
	for path in ["Taevas", "Kuu", "Mets taga", "Mets keskel", "Mets ees", "Vesi"]:
		var background := TextureRect.new()
		background.texture = load("res://art/taust/%s.png" % path)
		background.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
		background.mouse_filter = Control.MOUSE_FILTER_IGNORE
		add_child(background)
	var shade := ColorRect.new()
	shade.color = Color(0.03, 0.07, 0.11, 0.55)
	shade.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	shade.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(shade)
	menu = VBoxContainer.new()
	menu.position = Vector2(50, 26)
	menu.size = Vector2(220, 130)
	menu.add_theme_constant_override("separation", 5)
	add_child(menu)
	var title := label("Type the Tide", 36, Color("f2dfb7"))
	menu.add_child(title)
	menu.add_child(label("The deep is hungry. So are you.", 14, Color("a7d8e8")))
	play_button = button("PLAY", start_game)
	menu.add_child(play_button)
	menu.add_child(button("HOW TO PLAY", show_help))
	menu.add_child(label("Catch. Sell. Upgrade. Survive another night.", 12, Color("e7c77c")))
	build_help()
	play_button.grab_focus()

func label(text: String, font_size: int, color: Color) -> Label:
	var result := Label.new()
	result.text = text
	result.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	result.add_theme_font_size_override("font_size", font_size)
	result.add_theme_color_override("font_color", color)
	return result

func button(text: String, action: Callable) -> Button:
	var result := Button.new()
	result.text = text
	result.custom_minimum_size.y = 20
	for state in ["normal", "hover", "pressed", "focus"]:
		var style := StyleBoxFlat.new()
		style.bg_color = Color("294353") if state == "hover" else Color("101d2b")
		style.border_color = Color("e7c77c") if state == "focus" else Color("557487")
		style.set_border_width_all(1)
		result.add_theme_stylebox_override(state, style)
	result.pressed.connect(action)
	return result

func build_help() -> void:
	help_panel = PanelContainer.new()
	help_panel.position = Vector2(12, 8)
	help_panel.size = Vector2(296, 164)
	var style := StyleBoxFlat.new()
	style.bg_color = Color("101d2b")
	style.set_content_margin_all(6)
	help_panel.add_theme_stylebox_override("panel", style)
	add_child(help_panel)
	var column := VBoxContainer.new()
	column.add_theme_constant_override("separation", 3)
	help_panel.add_child(column)
	column.add_child(label("HOW TO SURVIVE", 20, Color("f2dfb7")))
	column.add_child(label("Dock: arrows to walk, E to talk / shop / leave.\nAccept the quota from the Kraken on the right.\nLake: left / right to row. Space to cast or reel.\nUp/down: depth zone. Shallows bite most often.\nDeep: slower bites, 10g+ fish, harder phrases.\nOptional: tap F to lure. Bait helps passively.\nBite (!): Space within 2.5s, then type the text.\nMatch capitals (Shift) and spaces.\nFill the quota, row right and press E to sell.", 12, Color("a7d8e8")))
	column.add_child(button("BACK", hide_help))
	help_panel.hide()

func show_help() -> void:
	menu.hide()
	help_panel.show()
	(help_panel.get_child(0).get_child(2) as Button).grab_focus()

func hide_help() -> void:
	help_panel.hide()
	menu.show()
	play_button.grab_focus()

func _unhandled_input(event: InputEvent) -> void:
	if event.is_action_pressed("ui_cancel") and help_panel.visible:
		hide_help()
		get_viewport().set_input_as_handled()

func start_game() -> void:
	get_tree().change_scene_to_file("res://main.tscn")
