extends CanvasLayer
## Paremal üleval, ROUND-kasti kõrval olev hammasratas (või Esc) avab pausimenüü:
## RESUME, OPTIONS, HOW TO PLAY, MAIN MENU. Mäng on menüü ajal pausil.

const FONT = preload("res://art/ui/m5x7.ttf")
const GEAR = preload("res://art/ui/ratas.png")
const GRABBER = preload("res://art/ui/liugur.png")
const GRABBER_HOVER = preload("res://art/ui/liugur_kuld.png")
const HELP_TEXT := "Dock: arrows to walk, E to talk / shop / leave.\nAccept the quota from the Kraken on the right.\nLake: left / right to row. Space to cast or reel.\nUp/down: depth zone. Shallows bite most often.\nDeep: slower bites, 10g+ fish, harder phrases.\nOptional: tap F to lure. Bait helps passively.\nBite (!): Space within 2.5s, then type the text.\nMatch capitals (Shift) and spaces.\nFill the quota, row right and press E to sell."

var gear_button: Button
var overlay: ColorRect
var pages: Dictionary = {}
var music_button: Button
var sound_button: Button


func _ready() -> void:
	layer = 20
	process_mode = Node.PROCESS_MODE_ALWAYS
	UIAudio.process_mode = Node.PROCESS_MODE_ALWAYS   # nupuklõps kostab ka pausi ajal
	build_gear()
	build_menu()
	close_menu()
	Muusika.play_game_music()


func _exit_tree() -> void:
	Muusika.stop_game_music()   # peamenüüs mängib oma muusika


func build_gear() -> void:
	gear_button = Button.new()
	gear_button.position = Vector2(297, 8)   # ROUND-kastist paremal
	gear_button.size = Vector2(15, 15)
	gear_button.icon = GEAR
	gear_button.icon_alignment = HORIZONTAL_ALIGNMENT_CENTER
	gear_button.focus_mode = Control.FOCUS_NONE
	# Sama stiil nagu HUD-i kastidel, hiire all kuldne raam.
	gear_button.add_theme_stylebox_override("normal", panel_style(Color(0.063, 0.09, 0.11), Color(0.22, 0.29, 0.33), 1, 1))
	gear_button.add_theme_stylebox_override("hover", panel_style(Color("263f4d"), Color("e7c77c"), 1, 1))
	gear_button.add_theme_stylebox_override("pressed", panel_style(Color("0b1116"), Color("e7c77c"), 1, 1))
	gear_button.add_theme_stylebox_override("hover_pressed", panel_style(Color("0b1116"), Color("e7c77c"), 1, 1))
	gear_button.pressed.connect(open_menu)
	add_child(gear_button)


func build_menu() -> void:
	overlay = ColorRect.new()
	overlay.color = Color(0.03, 0.07, 0.11, 0.7)
	overlay.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	add_child(overlay)

	var main_page := make_page("PAUSED", Vector2(110, 96))
	add_menu_button(main_page, "RESUME", close_menu)
	add_menu_button(main_page, "OPTIONS", show_page.bind("options"))
	add_menu_button(main_page, "HOW TO PLAY", show_page.bind("help"))
	add_menu_button(main_page, "MAIN MENU", show_page.bind("confirm"))
	pages["main"] = main_page

	var options_page := make_page("OPTIONS", Vector2(130, 118))
	music_button = add_menu_button(options_page, "", toggle_music)
	add_slider(options_page, Muusika.music_volume, Muusika.set_music_volume)
	sound_button = add_menu_button(options_page, "", toggle_sound)
	add_slider(options_page, Muusika.sound_volume, Muusika.set_sound_volume)
	add_menu_button(options_page, "BACK", show_page.bind("main"))
	pages["options"] = options_page
	refresh_options()

	var help_page := make_page("HOW TO PLAY", Vector2(296, 164))
	var text := make_label(HELP_TEXT, 12, Color("a7d8e8"))
	help_page.get_child(0).add_child(text)
	add_menu_button(help_page, "BACK", show_page.bind("main"))
	pages["help"] = help_page

	# Kinnitus enne peamenüüsse minekut. "KEEP PLAYING" on esimene, et
	# kogemata Enteriga jooksu ära ei lõpetaks.
	var confirm_page := make_page("END THIS RUN?", Vector2(150, 78))
	var warning := make_label("All progress will be lost.", 12, Color("a7d8e8"))
	warning.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	confirm_page.get_child(0).add_child(warning)
	add_menu_button(confirm_page, "KEEP PLAYING", close_menu)
	add_menu_button(confirm_page, "END RUN", go_to_main_menu)
	pages["confirm"] = confirm_page


func make_page(title: String, page_size: Vector2) -> PanelContainer:
	var page := PanelContainer.new()
	page.size = page_size
	page.position = ((Vector2(320, 180) - page_size) / 2.0).round()
	page.add_theme_stylebox_override("panel", panel_style(Color("101d2b"), Color("aec0b5"), 1, 6))
	overlay.add_child(page)
	var column := VBoxContainer.new()
	column.add_theme_constant_override("separation", 3)
	page.add_child(column)
	var heading := make_label(title, 16, Color("f2dfb7"))
	heading.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	column.add_child(heading)
	return page


func add_menu_button(page: PanelContainer, text: String, action: Callable) -> Button:
	var button := Button.new()
	button.text = text
	button.custom_minimum_size.y = 16
	button.add_theme_font_override("font", FONT)
	button.add_theme_font_size_override("font_size", 14)
	style_button(button)
	button.pressed.connect(action)
	page.get_child(0).add_child(button)
	return button


# Helitugevuse liugur: vasakul vaikne, paremal täisvõimsus.
func add_slider(page: PanelContainer, value: float, action: Callable) -> HSlider:
	var slider := HSlider.new()
	slider.min_value = 0.0
	slider.max_value = 1.0
	slider.step = 0.05
	slider.value = value
	slider.custom_minimum_size = Vector2(0, 11)
	slider.add_theme_icon_override("grabber", GRABBER)
	slider.add_theme_icon_override("grabber_highlight", GRABBER_HOVER)
	slider.add_theme_icon_override("grabber_disabled", GRABBER)
	var track := panel_style(Color("0b1116"), Color("557487"), 1, 0)
	track.content_margin_top = 2
	track.content_margin_bottom = 2
	slider.add_theme_stylebox_override("slider", track)
	var filled := panel_style(Color("e7c77c"), Color("557487"), 1, 0)
	filled.content_margin_top = 2
	filled.content_margin_bottom = 2
	slider.add_theme_stylebox_override("grabber_area", filled)
	slider.add_theme_stylebox_override("grabber_area_highlight", filled)
	var focus := StyleBoxFlat.new()
	focus.bg_color = Color.TRANSPARENT
	focus.border_color = Color("e7c77c")
	focus.set_border_width_all(1)
	slider.add_theme_stylebox_override("focus", focus)
	slider.value_changed.connect(action)
	page.get_child(0).add_child(slider)
	return slider


func show_page(page_name: String) -> void:
	for key in pages:
		pages[key].visible = key == page_name
	# Klaviatuuriga liikujale: esimene nupp on valitud.
	for child in pages[page_name].get_child(0).get_children():
		if child is Button:
			child.grab_focus()
			break


func open_menu() -> void:
	get_tree().paused = true
	overlay.show()
	gear_button.hide()
	show_page("main")


func close_menu() -> void:
	get_tree().paused = false
	overlay.hide()
	gear_button.show()


func is_open() -> bool:
	return overlay.visible


func _unhandled_input(event: InputEvent) -> void:
	if not (event is InputEventKey and event.pressed and not event.echo and event.keycode == KEY_ESCAPE):
		return
	if is_open():
		get_viewport().set_input_as_handled()
		if pages["main"].visible:
			close_menu()
		else:
			show_page("main")
		return
	# Poes paneb Esc poe kinni, mitte ei ava menüüd.
	var shop := get_node_or_null("../UI/UpgradeStore")
	if shop and shop.visible:
		return
	get_viewport().set_input_as_handled()
	open_menu()


func toggle_music() -> void:
	Muusika.set_music_on(not Muusika.music_on)
	refresh_options()


func toggle_sound() -> void:
	Muusika.set_sound_on(not Muusika.sound_on)
	refresh_options()


func refresh_options() -> void:
	music_button.text = "MUSIC: %s" % ("ON" if Muusika.music_on else "OFF")
	sound_button.text = "SOUND: %s" % ("ON" if Muusika.sound_on else "OFF")


func go_to_main_menu() -> void:
	get_tree().paused = false
	get_tree().change_scene_to_file("res://scenes/title.tscn")


func make_label(value: String, font_size: int, color: Color) -> Label:
	var label := Label.new()
	label.text = value
	label.add_theme_font_override("font", FONT)
	label.add_theme_font_size_override("font_size", font_size)
	label.add_theme_color_override("font_color", color)
	return label


func panel_style(fill: Color, border: Color, border_width: int, margin: int) -> StyleBoxFlat:
	var style := StyleBoxFlat.new()
	style.bg_color = fill
	style.border_color = border
	style.set_border_width_all(border_width)
	style.set_content_margin_all(margin)
	return style


# Sama nupustiil nagu poes: hiire all kuldne.
func style_button(button: Button) -> void:
	var dark := Color("1b2b37")
	button.add_theme_color_override("font_color", Color("fff0ce"))
	button.add_theme_color_override("font_focus_color", Color("fff0ce"))
	button.add_theme_color_override("font_hover_color", dark)
	button.add_theme_color_override("font_pressed_color", dark)
	button.add_theme_color_override("font_hover_pressed_color", dark)
	button.add_theme_stylebox_override("normal", panel_style(Color("263f4d"), Color("aec0b5"), 1, 1))
	button.add_theme_stylebox_override("hover", panel_style(Color("e7c77c"), Color("fff0ce"), 1, 1))
	var pressed := panel_style(Color("b8913f"), Color("e7c77c"), 1, 1)
	pressed.content_margin_top = 2
	pressed.content_margin_bottom = 0
	button.add_theme_stylebox_override("pressed", pressed)
	button.add_theme_stylebox_override("hover_pressed", pressed)
	var focus := StyleBoxFlat.new()
	focus.bg_color = Color.TRANSPARENT
	focus.border_color = Color("e7c77c")
	focus.set_border_width_all(1)
	button.add_theme_stylebox_override("focus", focus)
