extends Control

signal round_started
signal round_finished(won: bool)
signal dock_rejected
signal quota_reached

enum Phase { DOCK, FISHING, GAME_OVER }

const FONT = preload("res://art/ui/m3x6.ttf")
@export_range(15.0, 600.0, 5.0) var day_length_seconds := 120.0
@export var starting_quota := 50
@export var quota_multiplier := 1.5
@export var extra_seconds_per_round := 5.0

@onready var shop = get_node("../UpgradeStore")
@onready var fishing_minigame = get_node("../FishingMinigame")
@onready var boat = get_node("../../Paat")
@onready var fish_school = get_node("../../FishSchool")
@onready var dock_view = get_node("../../DockView")
var dock_message := ""

var phase := Phase.DOCK
var day_number := 1
var rounds_survived := 0
var quota := 0
var catch_value := 0
var bucket_count := 0
var total_gold_earned := 0
var time_remaining := 0.0
@onready var day_label: Label = %RoundLabel
@onready var timer_label: Label = %TimerLabel
@onready var quota_label: Label = %CatchProgress
@onready var message_label: Label = %KrakenMessage
@onready var catch_text_color: Color = quota_label.get_theme_color("font_color")
@export var quota_met_color := Color("79bd68")
var message_time := 0.0

func _ready() -> void:
	quota = starting_quota
	time_remaining = round_duration()
	update_hud()
	# Sibling shop/boat references are initialized after this node's _ready.
	open_initial_dock.call_deferred()

func open_initial_dock() -> void:
	boat.reset_fishing(true)
	dock_view.shop_requested.connect(open_shop)
	dock_view.row_out_requested.connect(start_round)
	show_dock("Catch at least %d gold of fish. Return before the deep claims you." % quota)

# Dokivaade: kalur kõnnib dokil, poe saab avada E-ga poe ees
func show_dock(message: String) -> void:
	dock_message = message
	dock_view.enter(message)

func open_shop() -> void:
	dock_view.paused = true
	shop.open_dock(dock_message)

func close_shop() -> void:
	shop.close_dock()
	dock_view.paused = false

func round_duration() -> float:
	return day_length_seconds + (day_number - 1) * extra_seconds_per_round

func is_fishing() -> bool:
	return phase == Phase.FISHING

func start_round() -> void:
	if phase != Phase.DOCK or not dock_view.quota_accepted:
		return
	catch_value = 0
	bucket_count = 0
	time_remaining = round_duration()
	message_time = 0.0
	message_label.text = ""
	fish_school.replenish()
	boat.reset_fishing(true)
	shop.close_dock()
	dock_view.leave()
	phase = Phase.FISHING
	update_hud()
	round_started.emit()

func _process(delta: float) -> void:
	if not is_fishing():
		return
	if message_time > 0.0:
		message_time -= delta
		if message_time <= 0.0:
			message_label.text = ""
	time_remaining = maxf(0.0, time_remaining - delta)
	update_hud()
	if time_remaining <= 0.0:
		if catch_value >= quota:
			complete_round()
		else:
			end_run()

func record_catch(value: int, count: int = 1) -> void:
	if not is_fishing():
		return
	var already_met := catch_value >= quota
	bucket_count += count
	catch_value += value
	update_hud()
	if catch_value >= quota and not already_met:
		quota_reached.emit()
		show_message("QUOTA MET - RETURN TO THE DOCK")

func go_to_dock() -> void:
	if not is_fishing():
		return
	if catch_value < quota:
		show_message("KRAKEN: Not enough fish! %d / %d GOLD" % [catch_value, quota])
		boat.boat_x = boat.max_x - 14.0
		dock_rejected.emit()
		return
	complete_round()

func complete_round() -> void:
	if not is_fishing():
		return
	phase = Phase.DOCK
	round_finished.emit(true)
	boat.reset_fishing(true)
	var sold_value := catch_value
	var sold_count := bucket_count
	shop.award_coins(sold_value)
	total_gold_earned += sold_value
	rounds_survived += 1
	day_number += 1
	quota = ceili(quota * quota_multiplier)
	catch_value = 0
	bucket_count = 0
	time_remaining = round_duration()
	message_label.text = ""
	update_hud()
	show_dock("Sold %d fish for %d gold. Next quota: %d gold." % [sold_count, sold_value, quota])

func end_run() -> void:
	if not is_fishing():
		return
	phase = Phase.GAME_OVER
	round_finished.emit(false)
	boat.reset_fishing()
	boat.set_process(false)
	shop.close_dock()
	message_label.text = ""
	var overlay := ColorRect.new()
	overlay.name = "GameOverOverlay"
	overlay.color = Color(0, 0, 0, 0)
	overlay.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	get_parent().add_child(overlay)
	var dim := create_tween()
	dim.tween_property(overlay, "color:a", 0.38, 0.6)
	dim.tween_interval(1.9)
	dim.tween_property(overlay, "color:a", 1.0, 0.7)
	var attack := preload("res://scripts/kraken_death.gd").new()
	attack.name = "KrakenDeath"
	boat.get_parent().add_child(attack)
	var content := VBoxContainer.new()
	content.position = Vector2(30, 24)
	content.size = Vector2(260, 132)
	content.add_theme_constant_override("separation", 3)
	overlay.add_child(content)
	content.hide()
	for text_value in ["GAME OVER", "The Kraken claimed your boat.", "Catch: %d / %d gold" % [catch_value, quota], "Rounds survived: %d" % rounds_survived, "Gold: %d   Total earned: %d" % [shop.coins, total_gold_earned]]:
		var label := Label.new()
		label.text = text_value
		label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
		label.add_theme_font_override("font", FONT)
		label.add_theme_font_size_override("font_size", 14)
		content.add_child(label)
	var retry := Button.new()
	retry.text = "TRY AGAIN"
	retry.add_theme_font_override("font", FONT)
	retry.add_theme_font_size_override("font_size", 14)
	retry.pressed.connect(restart_run)
	content.add_child(retry)
	var title_button := Button.new()
	title_button.text = "TITLE SCREEN"
	title_button.add_theme_font_override("font", FONT)
	title_button.add_theme_font_size_override("font_size", 14)
	title_button.pressed.connect(func() -> void: get_tree().change_scene_to_file("res://scenes/title.tscn"))
	content.add_child(title_button)
	attack.finished.connect(func() -> void:
		content.show()
		retry.grab_focus()
		attack.queue_free()
	)
	attack.start(boat, boat.water)

func restart_run() -> void:
	get_tree().reload_current_scene()

func show_message(value: String) -> void:
	message_label.text = value
	message_time = 3.0

func update_hud() -> void:
	day_label.text = "ROUND %d" % day_number
	var seconds := ceili(time_remaining)
	timer_label.text = "%02d:%02d" % [seconds / 60, seconds % 60]
	quota_label.text = "CATCH %d / %d GOLD" % [catch_value, quota]
	quota_label.add_theme_color_override("font_color", quota_met_color if catch_value >= quota else catch_text_color)
