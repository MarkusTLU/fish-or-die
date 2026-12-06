extends Control

signal coins_transacted

const FONT = preload("res://art/ui/m5x7.ttf")
const COIN_ICON = preload("res://art/ui/ikoon_kuld.png")
const STARTING_COINS := 0

@onready var coins_hud: Label = %GoldLabel
@onready var boat: Node2D = get_node("../../Paat")
@onready var day_hud = get_node("../DayHUD")

var coins := STARTING_COINS
var shop_panel: Control
var coins_label: Label
var dialogue_label: Label
var round_label: Label
var perks_label: Label
var depart_button: Button
var card_buttons: Dictionary = {}
var levels := {
	"Deep Line": 0,
	"Quick Reel": 0,
	"Sharper Hook": 0,
	"Double Hook": 0,
	"Golden Bait": 0,
	"Salvage Hook": 0,
}

# Iga upgrade'i tasemed: "values" on mõju, "prices" järgmise taseme hind.
# Mängu tasakaalustamiseks muuda ainult neid numbreid.
const ITEMS := [
	{"name": "Deep Line", "description": "Unlock deep water (+25)", "values": [25.0], "prices": [200], "tint": Color("31556a")},
	{"name": "Quick Reel", "description": "%sx hook speed", "values": [1.5, 2.0, 2.5], "prices": [15, 35, 70], "tint": Color("42634d")},
	{"name": "Sharper Hook", "description": "+%s sec to type", "values": [1.0, 2.0, 3.0], "prices": [25, 50, 90], "tint": Color("66543f")},
	{"name": "Double Hook", "description": "%s%% chance: two fish", "values": [0.05, 0.10, 0.15], "prices": [20, 45, 85], "tint": Color("354b70")},
	{"name": "Golden Bait", "description": "Fish bite %s%% sooner", "values": [0.10, 0.20, 0.30], "prices": [15, 35, 70], "tint": Color("756238")},
	{"name": "Salvage Hook", "description": "+%s%% rare fish weight", "values": [0.10, 0.20, 0.30], "prices": [25, 55, 100], "tint": Color("644852")},
]
const REEL_DURATION_FACTORS := [0.9, 0.8, 0.7]   # Quick Reel teeb ka väljatõmbamise kiiremaks

var card_prices: Dictionary = {}
var card_levels: Dictionary = {}
var card_descriptions: Dictionary = {}
var base_speed := -1.0
var base_reel_duration := -1.0

func _ready() -> void:
	coins_hud.text = str(coins)
	shop_panel = self
	build_shop()
	shop_panel.visible = false

func _unhandled_input(event: InputEvent) -> void:
	if visible and event is InputEventKey and event.pressed and not event.echo and event.keycode == KEY_U:
		day_hud.close_shop()
		get_viewport().set_input_as_handled()
	elif visible and event is InputEventKey and event.pressed and not event.echo and (event.keycode == KEY_E or event.keycode == KEY_ESCAPE):
		# poest välja, tagasi dokile kõndima
		get_viewport().set_input_as_handled()
		day_hud.close_shop()

func open_dock(message: String) -> void:
	dialogue_label.text = message
	perks_label.text = "PERKS: " + perk_summary()
	perks_label.tooltip_text = "After 1 survived round: Seasoned Angler (+10% attraction, 10% shorter bite wait). After 3: Deep Instinct (+25% rare fish weight). Perks last for this run."
	round_label.text = "ROUND %d: %d GOLD / %ds" % [day_hud.day_number, day_hud.quota, int(day_hud.round_duration())]
	depart_button.text = "BACK TO DOCK [E]"
	visible = true
	depart_button.grab_focus()

func close_dock() -> void:
	visible = false
	var focused := get_viewport().gui_get_focus_owner()
	if focused != null:
		focused.release_focus()

func build_shop() -> void:
	set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	mouse_filter = Control.MOUSE_FILTER_STOP

	var backdrop := ColorRect.new()
	backdrop.color = Color("101d2b")
	backdrop.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	backdrop.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(backdrop)

	var top_rule := ColorRect.new()
	top_rule.position = Vector2(8, 24)
	top_rule.size = Vector2(304, 1)
	top_rule.color = Color("557487")
	backdrop.add_child(top_rule)

	var title := make_label("DOCK SHOP", 20, Color("f2dfb7"))
	title.position = Vector2(10, 3)
	title.size = Vector2(100, 20)
	add_child(title)

	var coin_box := PanelContainer.new()
	coin_box.position = Vector2(222, 4)
	coin_box.size = Vector2(90, 18)
	coin_box.add_theme_stylebox_override("panel", panel_style(Color("203444"), Color("8ca6ad"), 1, 2))
	add_child(coin_box)
	var coin_row := HBoxContainer.new()
	coin_row.alignment = BoxContainer.ALIGNMENT_END
	coin_row.add_theme_constant_override("separation", 3)
	coin_box.add_child(coin_row)
	var coin_icon := TextureRect.new()
	coin_icon.texture = COIN_ICON
	coin_icon.custom_minimum_size = Vector2(9, 9)
	coin_icon.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
	coin_row.add_child(coin_icon)
	coins_label = make_label(str(coins), 14, Color("f2dfb7"))
	coins_label.custom_minimum_size = Vector2(24, 12)
	coins_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT
	coin_row.add_child(coins_label)

	round_label = make_label("", 12, Color("e7c77c"))
	round_label.position = Vector2(10, 27)
	round_label.size = Vector2(200, 14)
	add_child(round_label)
	depart_button = Button.new()
	depart_button.position = Vector2(218, 26)
	depart_button.size = Vector2(92, 15)
	depart_button.add_theme_font_override("font", FONT)
	depart_button.add_theme_font_size_override("font_size", 12)
	style_button(depart_button)
	depart_button.pressed.connect(day_hud.close_shop)
	add_child(depart_button)

	for index in range(ITEMS.size()):
		var item: Dictionary = ITEMS[index]
		var card := make_card(item)
		card.position = Vector2(10 + (index % 3) * 100, 43 + floori(float(index) / 3.0) * 43)
		add_child(card)

	var dialogue_box := PanelContainer.new()
	dialogue_box.position = Vector2(8, 131)
	dialogue_box.size = Vector2(304, 41)
	dialogue_box.add_theme_stylebox_override("panel", panel_style(Color("1b2b37"), Color("91a9ae"), 1, 4))
	add_child(dialogue_box)
	var dialogue_content := Control.new()
	dialogue_box.add_child(dialogue_content)
	var speaker := make_label("KRAKEN", 12, Color("e7c77c"))
	speaker.position = Vector2(4, 0)
	speaker.size = Vector2(50, 12)
	dialogue_content.add_child(speaker)
	perks_label = make_label("", 10, Color("a7d8e8"))
	perks_label.position = Vector2(63, 1)
	perks_label.size = Vector2(220, 10)
	dialogue_content.add_child(perks_label)
	dialogue_label = make_label("Oh, you survived another day. Better gear might keep you alive tomorrow.", 12, Color("e3e5df"))
	dialogue_label.position = Vector2(4, 11)
	dialogue_label.size = Vector2(285, 25)
	dialogue_label.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	dialogue_content.add_child(dialogue_label)

func make_card(item: Dictionary) -> PanelContainer:
	var card := PanelContainer.new()
	card.size = Vector2(94, 41)
	card.add_theme_stylebox_override("panel", panel_style(item["tint"], Color("9eb1ad"), 1, 3))
	var content := VBoxContainer.new()
	content.add_theme_constant_override("separation", 0)
	card.add_child(content)
	var header := HBoxContainer.new()
	header.add_theme_constant_override("separation", 2)
	content.add_child(header)
	var title := make_label(item["name"], 13, Color("fff0ce"))
	title.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	header.add_child(title)
	var level_label := make_label("", 10, Color("a7d8e8"))
	level_label.size_flags_vertical = Control.SIZE_SHRINK_BEGIN
	header.add_child(level_label)
	var description := make_label("", 10, Color("d0d9d2"))
	description.size = Vector2(82, 10)
	content.add_child(description)
	var footer := HBoxContainer.new()
	footer.add_theme_constant_override("separation", 2)
	content.add_child(footer)
	var price := make_label("", 11, Color("f2dfb7"))
	price.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	footer.add_child(price)
	var buy_button := Button.new()
	buy_button.text = "BUY"
	buy_button.custom_minimum_size = Vector2(27, 14)
	buy_button.add_theme_font_override("font", FONT)
	buy_button.add_theme_font_size_override("font_size", 10)
	style_button(buy_button)
	buy_button.pressed.connect(purchase.bind(item))
	footer.add_child(buy_button)
	card_buttons[item["name"]] = buy_button
	card_prices[item["name"]] = price
	card_levels[item["name"]] = level_label
	card_descriptions[item["name"]] = description
	refresh_card(item)
	return card


func max_level(item: Dictionary) -> int:
	return item["prices"].size()


# Mõju tekst: näitab järgmist taset, mida saab osta, või viimast, kui kõik on ostetud.
func effect_text(item: Dictionary, level_index: int) -> String:
	var text: String = item["description"]
	if not text.contains("%s"):
		return text
	var value: float = item["values"][level_index]
	if text.contains("%%"):
		return text % str(int(round(value * 100.0)))
	return text % String.num(value, 1).trim_suffix(".0")


func refresh_card(item: Dictionary) -> void:
	var item_name: String = item["name"]
	var level: int = levels[item_name]
	var top := max_level(item)
	var button: Button = card_buttons[item_name]
	card_descriptions[item_name].text = effect_text(item, mini(level, top - 1))
	card_levels[item_name].text = "" if top == 1 else "LVL %d/%d" % [level, top]
	if level >= top:
		card_prices[item_name].text = "-"
		button.text = "OWNED" if top == 1 else "MAX"
		button.disabled = true
		button.mouse_default_cursor_shape = Control.CURSOR_ARROW
	else:
		card_prices[item_name].text = "%d C" % item["prices"][level]
		button.text = "BUY"
		button.disabled = false
		button.mouse_default_cursor_shape = Control.CURSOR_POINTING_HAND

# Kõik poe nupud: sama kandiline pikslistiil igas olekus (ka hiire all ja MAX/OWNED korral).
func style_button(button: Button) -> void:
	var dark := Color("1b2b37")
	button.add_theme_color_override("font_color", Color("fff0ce"))
	button.add_theme_color_override("font_focus_color", Color("fff0ce"))
	button.add_theme_color_override("font_hover_color", dark)
	button.add_theme_color_override("font_pressed_color", dark)
	button.add_theme_color_override("font_hover_pressed_color", dark)
	button.add_theme_color_override("font_disabled_color", Color("7f8f8c"))
	button.add_theme_stylebox_override("normal", panel_style(Color("263f4d"), Color("aec0b5"), 1, 1))
	# Hiire all: nupp läheb kuldseks ja tekst tumedaks.
	button.add_theme_stylebox_override("hover", panel_style(Color("e7c77c"), Color("fff0ce"), 1, 1))
	# Vajutades: tumedam kuld ja tekst vajub 1 piksli alla.
	var pressed := panel_style(Color("b8913f"), Color("e7c77c"), 1, 1)
	pressed.content_margin_top = 2
	pressed.content_margin_bottom = 0
	button.add_theme_stylebox_override("pressed", pressed)
	button.add_theme_stylebox_override("hover_pressed", pressed)
	button.add_theme_stylebox_override("disabled", panel_style(Color(0, 0, 0, 0.18), Color("6f8584"), 1, 1))
	var focus_style := StyleBoxFlat.new()
	focus_style.bg_color = Color.TRANSPARENT
	focus_style.border_color = Color("e7c77c")
	focus_style.set_border_width_all(1)
	button.add_theme_stylebox_override("focus", focus_style)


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

func purchase(item: Dictionary) -> void:
	if not visible or day_hud.phase != day_hud.Phase.DOCK:
		return
	var item_name: String = item["name"]
	var level: int = levels[item_name]
	if level >= max_level(item):
		dialogue_label.text = "That's as good as it gets, chum."
		return
	var price: int = item["prices"][level]
	if coins < price:
		dialogue_label.text = "Not enough coins, chum. Bring me a better haul tomorrow."
		return
	coins -= price
	levels[item_name] += 1
	coins_label.text = str(coins)
	coins_hud.text = str(coins)
	coins_transacted.emit()
	apply_upgrade(item_name)
	dialogue_label.text = "A fine choice. Let's see if it helps you survive tomorrow."
	refresh_card(item)

func award_coins(amount: int) -> void:
	coins += amount
	if amount > 0:
		coins_transacted.emit()
	coins_hud.text = str(coins)
	if is_instance_valid(coins_label):
		coins_label.text = str(coins)

func item_value(item_name: String) -> float:
	var level: int = levels[item_name]
	if level <= 0:
		return 0.0
	for item in ITEMS:
		if item["name"] == item_name:
			return item["values"][level - 1]
	return 0.0


func apply_upgrade(item_name: String) -> void:
	match item_name:
		"Deep Line":
			boat.max_depth += item_value("Deep Line")
		"Quick Reel":
			# Arvutatakse alati algväärtusest, et tasemed ei korrutaks üksteist.
			if base_speed < 0.0:
				base_speed = boat.speed
				base_reel_duration = boat.reel_duration
			boat.speed = base_speed * item_value("Quick Reel")
			boat.reel_duration = base_reel_duration * REEL_DURATION_FACTORS[levels["Quick Reel"] - 1]


# Modifiers derive from owned equipment and run progress; they cannot stack
# accidentally when the dock is reopened or fishing is reset.
func bite_interval_multiplier() -> float:
	var multiplier := 1.0 - item_value("Golden Bait")
	if day_hud.rounds_survived >= 1:
		multiplier *= 0.9
	return multiplier


func bite_chance_multiplier() -> float:
	var multiplier := 1.0
	if day_hud.rounds_survived >= 1:
		multiplier *= 1.1
	return multiplier


func rarity_bonus() -> float:
	var bonus := item_value("Salvage Hook")
	if day_hud.rounds_survived >= 3:
		bonus += 0.25
	return bonus


func perk_summary() -> String:
	if day_hud.rounds_survived >= 3:
		return "ANGLER + DEEP INSTINCT"
	if day_hud.rounds_survived >= 1:
		return "ANGLER | DEEP INSTINCT AT 3"
	return "SURVIVE 1 / 3 ROUNDS TO UNLOCK"


func typing_bonus() -> float:
	return item_value("Sharper Hook")


func catch_count(roll: float) -> int:
	return 2 if roll < item_value("Double Hook") else 1
