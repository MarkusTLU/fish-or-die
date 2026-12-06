extends Node2D

signal fish_bit
signal reeling_changed(active: bool)

@export var speed := 40.0
@export var min_depth := 4.0
@export var max_depth := 40.0
@export var bob_height := 0.8
@export var drift_distance := 2.0
@export var row_speed := 30.0      # kui kiiresti paat sõuab (pikslit sekundis)
@export var min_x := 8.0           # kui kaugele vasakule paat minna saab
@export var max_x := 186.0         # kui kaugele paremale (enne doki esimest posti)
@export var wake_force := 0.0      # kui palju paat sõites vett loksutab (0 = üldse mitte)
@export var rocking_angle := 0.012
@export var max_tilt := 0.12   # kui palju lained paati maksimaalselt kallutavad
const FISH_CATALOG = preload("res://scripts/fish_catalog.gd")
const UI_FONT = preload("res://art/ui/m5x7.ttf")

const SURFACE_Y := 10.0            # veepind (106 - 96)
const LINE_X := -5.0               # kus tamiil vette läheb
const HANG_LENGTH := 6.0           # kui pikalt konks otsas ripub
const ROD_VECTOR := Vector2(-24, -16)  # käest õnge otsani
const HULL_LEFT := 4.0     # paadi põhja vasak ots (Paat-i suhtes)
const HULL_RIGHT := 44.0   # paadi põhja parem ots

@export_range(0.1, 30.0, 0.1) var bite_interval := 2.5
@export_range(0.0, 1.0, 0.01) var bite_chance := 0.5
@export_range(0.1, 5.0, 0.1) var reel_duration := 1.1

enum State { IDLE, CASTING, IN_WATER, BITE, MINIGAME, REELING }
var state := State.IDLE
var depth := 0.0
var fly_t := 0.0   # 0 = konks õnge otsas, 1 = konks vees
var sailing_time := 0.0
var rest_position := Vector2.ZERO
var facing_left := true
var boat_x := 0.0   # paadi praegune asukoht (x), muutub sõudes
var rest_rotation := 0.0
var waterline := 0.0   # kui sügavalt paat vees istub
var bite_cooldown := 0.0
var bite_elapsed := 0.0
var bite_check_elapsed := 0.0
var bite_zone := ""
var lure_bonus := 0.0
var lure_cooldown := 0.0
var strike_remaining := 0.0
const STRIKE_WINDOW := 2.5
var reel_progress := 0.0
var reel_start := Vector2.ZERO
var reel_surface := Vector2.ZERO
var reel_surface_time := 0.5
var reel_broke_surface := false
var reel_tween: Tween
var cast_tween: Tween
var target_fish: Sprite2D
var caught_count := 1
var catch_popup: Control

@export var rod: Sprite2D
@export var water: VeePind   # dünaamiline veepind
@onready var water_plop: AudioStreamPlayer = $WaterPlop
@onready var line: Line2D = $Tamiil
@onready var bobber: Sprite2D = $Ujuk
@onready var hook: Sprite2D = $Konks
@onready var fish_school = get_node("../FishSchool")
@onready var fishing_minigame = get_node("../UI/FishingMinigame")
@onready var upgrade_store = get_node("../UI/UpgradeStore")
@onready var day_hud = get_node("../UI/DayHUD")
@onready var dock_prompt: Control = %DockPrompt

func _ready() -> void:
	rest_position = position
	boat_x = position.x
	rest_rotation = rotation
	if water:
		waterline = 10.0   # paadi pildi 10. rida on veepinna kõrgusel
	line.width = 1.0
	line.default_color = Color("9aa7b0")
	fishing_minigame.fish_caught.connect(_on_fish_caught)
	fishing_minigame.fish_escaped.connect(_on_fish_escaped)
	catch_popup = preload("res://scripts/catch_popup.gd").new()
	catch_popup.name = "CatchPopup"
	get_node("../UI").add_child.call_deferred(catch_popup)


# Kas paat on doki juures ja valmis dokile minema?
func is_at_dock() -> bool:
	return day_hud.is_fishing() and state == State.IDLE and boat_x >= max_x - 0.5 and not upgrade_store.visible


func _unhandled_input(event: InputEvent) -> void:
	if day_hud.is_fishing() and event.is_action_pressed("attract_fish"):
		attract_fish()
		get_viewport().set_input_as_handled()
	if event is InputEventKey and event.pressed and not event.echo and event.keycode == KEY_E and is_at_dock():
		dock_prompt.visible = false
		day_hud.go_to_dock()
		get_viewport().set_input_as_handled()

# Kus õnge ots praegu on (arvestab pööramist)
func rod_tip() -> Vector2:
	return rod.position + ROD_VECTOR.rotated(rod.rotation)

# Mirror around the hull centre so changing direction keeps the same footprint.
func facing_offset() -> float:
	return 0.0 if facing_left else HULL_LEFT + HULL_RIGHT

func fishing_x() -> float:
	return boat_x + facing_offset() + LINE_X * (1.0 if facing_left else -1.0)

func _process(delta: float) -> void:
	if not day_hud.is_fishing():
		dock_prompt.visible = false
		return
	if bite_cooldown > 0.0:
		bite_cooldown -= delta
	sailing_time += delta
	# Sõudmine nooltega vasakule ja paremale.
	# Ainult siis, kui õng on üleval. Kui konks on vees, tuleb see enne tühikuga välja tõmmata.
	if state == State.IDLE:
		var row_dir := Input.get_axis("ui_left", "ui_right")
		if row_dir != 0.0:
			facing_left = row_dir < 0.0
			scale.x = 1.0 if facing_left else -1.0
			boat_x = clampf(boat_x + row_dir * row_speed * delta, min_x, max_x)
			if water and wake_force > 0.0:
				# Paadi taha tekib väike vool
				var stern_x := boat_x + (HULL_RIGHT + 2.0 if row_dir < 0.0 else HULL_LEFT - 2.0)
				water.splash(stern_x, wake_force)
	if state == State.BITE:
		dock_prompt.show_action("SPACE", "Strike")
	elif state == State.IN_WATER:
		dock_prompt.show_action("UP/DOWN", FISH_CATALOG.depth_zone(depth)["name"] + " | F: lure")
	elif is_at_dock():
		dock_prompt.show_action("E", "Dock")
	else:
		dock_prompt.hide()
	var drift_x := 0.0   # automaatne triivimine on välja lülitatud, paati liigutab mängija
	if water:
		# Paat õõtsub samas rütmis veepinna rahuliku lainetusega.
		# Konksu tekitatud väikesed lained paati ei liiguta.
		var left_x := boat_x + drift_x + HULL_LEFT
		var right_x := boat_x + drift_x + HULL_RIGHT
		var left_y: float = water.idle_height_at(left_x)
		var right_y: float = water.idle_height_at(right_x)
		var surface := (left_y + right_y) * 0.5
		position = Vector2(boat_x + drift_x + facing_offset(), round(surface - waterline))
		var tilt := atan2(right_y - left_y, HULL_RIGHT - HULL_LEFT)
		rotation = clampf(tilt, -max_tilt, max_tilt)
		# Paadi põhi jääb vee alla: vesi joonistatakse paadi kohal ka paadi ette
		water.set_front_range(boat_x + drift_x - 2.0, boat_x + drift_x + 51.0)
	else:
		position = Vector2(boat_x + drift_x + facing_offset(), rest_position.y + sin(sailing_time * 1.8) * bob_height)
		rotation = rest_rotation + sin(sailing_time * 1.35) * rocking_angle
	if state == State.MINIGAME:
		return

	if Input.is_action_just_pressed("ui_accept"):
		if state == State.IDLE:
			start_cast()
		elif state == State.IN_WATER:
			start_reeling()
		elif state == State.BITE and is_instance_valid(target_fish):
			state = State.MINIGAME
			queue_redraw()
			fishing_minigame.start_game(target_fish)

	var tip := rod_tip()
	# Keep the float and submerged hook in the water as the boat rocks.
	var water_position := Vector2(fishing_x(), rest_position.y + SURFACE_Y)
	var bob := to_local(get_parent().to_global(water_position))
	if water:
		# Ujuk kõigub koos lainetega
		var surface_here: float = water.height_at(water_position.x)
		bob = to_local(get_parent().to_global(Vector2(water_position.x, surface_here - 1.0)))

	match state:
		State.IDLE:
			bobber.visible = false
			var hang := tip + Vector2(0, HANG_LENGTH)
			hook.position = hang + Vector2(-2, 0)
			line.points = PackedVector2Array([tip, hang])

		State.CASTING:
			bobber.visible = false
			# Konks lendab kaarega õnge otsast veepinnale
			var start := tip + Vector2(0, HANG_LENGTH)
			var p := start.lerp(bob, fly_t)
			p.y -= sin(fly_t * PI) * 12.0
			hook.position = p + Vector2(-2, 0)
			line.points = PackedVector2Array([tip, p])

		State.IN_WATER, State.BITE:
			if state == State.IN_WATER:
				var dir := Input.get_axis("ui_up", "ui_down")
				depth = clamp(depth + dir * speed * delta, min_depth, max_depth)
			var hook_pos := to_local(get_parent().to_global(water_position + Vector2(0, depth)))
			bobber.visible = true
			bobber.position = bob + Vector2(-1, 2) if state == State.BITE else bob + Vector2(-1, -2)
			hook.position = hook_pos + Vector2(-2, 0)
			line.points = PackedVector2Array([tip, bob, hook_pos])
			if state == State.IN_WATER:
				update_bite_chance(delta)
			elif state == State.BITE:
				strike_remaining = maxf(0.0, strike_remaining - delta)
				if strike_remaining <= 0.0:
					_on_fish_escaped()
				queue_redraw()

		State.REELING:
			update_reeling(reel_progress)

func _draw() -> void:
	if state == State.BITE:
		draw_string(UI_FONT, bobber.position + Vector2(-1, -7), "!", HORIZONTAL_ALIGNMENT_LEFT, -1, 14, Color("f2dfb7"))

# A zone supplies frequent random checks plus a hard limit on unlucky waits.
func update_bite_chance(delta: float, roll: float = -1.0) -> void:
	if bite_cooldown > 0.0:
		return
	var zone := FISH_CATALOG.depth_zone(depth)
	if bite_zone != zone["name"]:
		reset_bite_wait()
		bite_zone = zone["name"]
	lure_cooldown = maxf(0.0, lure_cooldown - delta)
	bite_elapsed += delta
	bite_check_elapsed += delta
	var interval: float = maxf(0.1, bite_interval * 0.4 * upgrade_store.bite_interval_multiplier())
	var max_wait: float = zone["max_wait"] * upgrade_store.bite_interval_multiplier() / upgrade_store.bite_chance_multiplier()
	if bite_elapsed < max_wait:
		if bite_check_elapsed < interval:
			return
		bite_check_elapsed = fmod(bite_check_elapsed, interval)
		var chance := clampf(bite_chance * zone["bite_multiplier"] * upgrade_store.bite_chance_multiplier() + lure_bonus, 0.0, 1.0)
		lure_bonus = 0.0
		var bite_roll := randf() if roll < 0.0 else roll
		if bite_roll >= chance:
			return

	target_fish = Sprite2D.new()
	var species := FISH_CATALOG.roll_species(depth, upgrade_store.rarity_bonus(), randf())
	target_fish.texture = species["texture"]
	# Source artwork faces left: anchor its mouth at the hook's tip.
	target_fish.offset = Vector2(target_fish.texture.get_width() * 0.5, 0.0)
	target_fish.position = Vector2(2, 1)
	hook.add_child(target_fish)
	state = State.BITE
	strike_remaining = STRIKE_WINDOW
	fish_bit.emit()
	queue_redraw()

# Two deliberate taps fill the bonus; holding F and key repeat do not count.
func attract_fish() -> void:
	if state != State.IN_WATER or bite_cooldown > 0.0 or lure_cooldown > 0.0:
		return
	var zone := FISH_CATALOG.depth_zone(depth)
	if bite_zone != zone["name"]:
		reset_bite_wait()
		bite_zone = zone["name"]
	lure_bonus = minf(0.25, lure_bonus + 0.125)
	lure_cooldown = 0.3
	if water:
		water.splash(fishing_x(), 0.25)


func reset_bite_wait() -> void:
	bite_elapsed = 0.0
	bite_check_elapsed = 0.0
	bite_zone = ""
	lure_bonus = 0.0
	lure_cooldown = 0.0
	strike_remaining = 0.0


func clear_target_fish() -> void:
	if is_instance_valid(target_fish):
		target_fish.queue_free()
	target_fish = null

func _on_fish_caught() -> void:
	if not day_hud.is_fishing() or state != State.MINIGAME:
		return
	# Bank a completed challenge immediately, even at the end of a round.
	if is_instance_valid(target_fish):
		caught_count = upgrade_store.catch_count(randf())
		day_hud.record_catch(fish_school.get_fish_value(target_fish) * caught_count, caught_count)
	start_reeling()


func start_reeling() -> void:
	if reel_tween != null and reel_tween.is_valid():
		reel_tween.kill()
	state = State.REELING
	reeling_changed.emit(true)
	# Store the line attachment rather than the sprite's top-left corner.
	reel_start = to_global(hook.position + Vector2(2, 0))
	var surface_y := rest_position.y + SURFACE_Y
	if water:
		surface_y = water.height_at(fishing_x())
	reel_surface = get_parent().to_global(Vector2(fishing_x(), surface_y))
	reel_surface.x = reel_start.x
	var depth_ratio := clampf(depth / max_depth, 0.0, 1.0)
	reel_surface_time = lerpf(0.28, 0.58, depth_ratio)
	reel_broke_surface = false
	reel_progress = 0.0
	var duration := reel_duration * lerpf(0.8, 1.3, depth_ratio)
	if not is_instance_valid(target_fish):
		duration *= 0.8
	reel_tween = create_tween()
	# Timing is shaped per phase below; a single ease would stall at the surface.
	reel_tween.tween_method(update_reeling, 0.0, 1.0, duration)
	reel_tween.tween_callback(finish_reeling)
	update_reeling(0.0)
	queue_redraw()


func update_reeling(progress: float) -> void:
	reel_progress = progress
	var lift := smoothstep(0.0, 0.84, progress)
	rod.rotation = 0.24 * sin(lift * PI)
	var tip := rod_tip()
	var hang := tip + Vector2(0, HANG_LENGTH)
	var anchor: Vector2
	if progress < reel_surface_time:
		var pull := progress / reel_surface_time
		anchor = to_local(reel_start.lerp(reel_surface, pull * pull))
		bobber.visible = true
		bobber.position = to_local(reel_surface) + Vector2(-1, -2)
		line.points = PackedVector2Array([tip, to_local(reel_surface), anchor])
	else:
		if not reel_broke_surface:
			reel_broke_surface = true
			if water:
				water.splash(fishing_x(), -0.8)
			water_plop.pitch_scale = randf_range(1.08, 1.16)
			water_plop.play()
		bobber.visible = false
		var launch := to_local(reel_surface)
		var flight := clampf((progress - reel_surface_time) / (0.84 - reel_surface_time), 0.0, 1.0)
		var eased := 1.0 - pow(1.0 - flight, 2.0)
		var rise := maxf(8.0, launch.y - hang.y)
		anchor = launch.bezier_interpolate(launch + Vector2(0, -rise * 0.65), hang + Vector2(-7, -8), hang, eased)
		if progress > 0.84:
			var settle := (progress - 0.84) / 0.16
			var swing := 0.45 * sin(settle * TAU) * pow(1.0 - settle, 2.0)
			anchor = tip + Vector2(sin(swing), cos(swing)) * HANG_LENGTH
		var points := PackedVector2Array()
		for index in range(9):
			var t := float(index) / 8.0
			var sag := sin(t * PI) * sin(progress * PI) * 1.5
			points.append(tip.lerp(anchor, t) + Vector2(0, sag))
		line.points = points
	hook.position = anchor + Vector2(-2, 0)
	if is_instance_valid(target_fish):
		target_fish.rotation = sin(progress * TAU * 2.0) * 0.18 * sin(progress * PI)


func finish_reeling() -> void:
	reeling_changed.emit(false)
	update_reeling(1.0)
	rod.rotation = 0.0
	if is_instance_valid(target_fish):
		catch_popup.show_catch(target_fish.texture, fish_school.get_fish_value(target_fish) * caught_count, caught_count)
	clear_target_fish()
	state = State.IDLE
	reset_bite_wait()
	bite_cooldown = 0.8
	queue_redraw()

func _on_fish_escaped() -> void:
	clear_target_fish()
	state = State.IN_WATER
	reset_bite_wait()
	bite_cooldown = 1.5
	queue_redraw()

func start_cast() -> void:
	state = State.CASTING
	reset_bite_wait()
	fly_t = 0.0
	depth = min_depth
	cast_tween = create_tween()
	var tw := cast_tween
	# 1) Õng läheb selja taha
	tw.tween_property(rod, "rotation", 1.4, 0.4).set_trans(Tween.TRANS_SINE).set_ease(Tween.EASE_OUT)
	# 2) Kiire vise ette
	tw.tween_property(rod, "rotation", -0.25, 0.12).set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_IN)
	# 3) Konks lendab vette, õng tuleb samal ajal tagasi paigale
	tw.tween_property(self, "fly_t", 1.0, 0.35)
	tw.parallel().tween_property(rod, "rotation", 0.0, 0.25)
	tw.tween_callback(_on_hook_lands)


func _on_hook_lands() -> void:
	state = State.IN_WATER
	water_plop.pitch_scale = randf_range(0.97, 1.03)
	water_plop.play()
	if water:
		water.splash(fishing_x(), 1.2)


# Cancel pending casts/challenges on every round transition.
func reset_fishing(at_dock: bool = false) -> void:
	reeling_changed.emit(false)
	if is_instance_valid(catch_popup):
		catch_popup.cancel()
	if cast_tween != null and cast_tween.is_valid():
		cast_tween.kill()
	if reel_tween != null and reel_tween.is_valid():
		reel_tween.kill()
	fishing_minigame.cancel()
	clear_target_fish()
	reset_bite_wait()
	state = State.IDLE
	depth = min_depth
	rod.rotation = 0.0
	bobber.visible = false
	bite_cooldown = 0.0
	dock_prompt.visible = false
	if at_dock:
		boat_x = max_x
		facing_left = true
		scale.x = 1.0
		position.x = boat_x
	queue_redraw()
