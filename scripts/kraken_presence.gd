extends Node2D

const DISTANT = preload("res://art/audio/kraken_distant.wav")
const APPROACHING = preload("res://art/audio/kraken_approaching.wav")
const GROWL = preload("res://art/audio/kraken_growl.wav")
const WHISPERS: Array[String] = [
	"Something coils beneath the surface.",
	"A low call rolls through the water.",
	"The deep is listening.",
]

@export var day_hud: Control
@export var fishing_minigame: Control
@export var water: Node2D
@export_range(-40.0, 0.0, 0.5) var distant_volume_db := -19.0
@export_range(-40.0, 0.0, 0.5) var approaching_volume_db := -15.0
@export_range(-40.0, 0.0, 0.5) var growl_volume_db := -12.0
@export_range(0.0, 0.6, 0.01) var shadow_opacity := 0.24

var rng := RandomNumberGenerator.new()
var event_remaining := 0.0
var warned_approaching := false
var growl_cooldown := 0.0
var shadow_age := 0.0
var shadow_duration := 0.0
var shadow_x := 0.0
var shadow_direction := 1.0
var shadow_strength := 1.0
var ambient_voice: AudioStreamPlayer
var growl_voice: AudioStreamPlayer
var ambient_fade: Tween
var growl_fade: Tween


func _ready() -> void:
	rng.randomize()
	ambient_voice = make_voice()
	growl_voice = make_voice()
	day_hud.round_started.connect(start_round)
	day_hud.round_finished.connect(finish_round)
	day_hud.dock_rejected.connect(reject_dock)


func make_voice() -> AudioStreamPlayer:
	var voice := AudioStreamPlayer.new()
	voice.bus = &"Kraken"
	add_child(voice)
	return voice


func start_round() -> void:
	stop_sounds()
	warned_approaching = false
	growl_cooldown = 0.0
	shadow_duration = 0.0
	event_remaining = rng.randf_range(9.0, 16.0)
	queue_redraw()


func finish_round(won: bool) -> void:
	stop_sounds()
	shadow_duration = 0.0
	queue_redraw()
	if not won:
		growl_fade = play_sound(growl_voice, GROWL, growl_volume_db)


func reject_dock() -> void:
	if not day_hud.is_fishing() or growl_cooldown > 0.0:
		return
	stop_sounds()
	growl_cooldown = GROWL.get_length() + 1.0
	growl_fade = play_sound(growl_voice, GROWL, growl_volume_db - 2.0)
	show_shadow(1.0)
	event_remaining = maxf(event_remaining, 12.0)


func _process(delta: float) -> void:
	growl_cooldown = maxf(0.0, growl_cooldown - delta)
	if not day_hud.is_fishing():
		return
	if shadow_duration > 0.0:
		shadow_age += delta
		if shadow_age >= shadow_duration:
			shadow_duration = 0.0
		queue_redraw()
	event_remaining -= delta
	# Do not distract from typing, or overlap a previous call/growl.
	if fishing_minigame.active or ambient_voice.playing or growl_voice.playing:
		return
	var quota_unmet: bool = day_hud.catch_value < day_hud.quota
	var time_fraction: float = day_hud.time_remaining / day_hud.round_duration()
	if quota_unmet and time_fraction <= 0.3 and not warned_approaching:
		warned_approaching = true
		ambient_fade = play_sound(ambient_voice, APPROACHING, approaching_volume_db)
		show_shadow(1.3)
		try_message("The Kraken draws closer. Fill the quota.")
		event_remaining = 18.0
	elif event_remaining <= 0.0:
		var pressure := 1.0 - clampf(time_fraction, 0.0, 1.0) if quota_unmet else 0.0
		show_shadow(lerpf(0.8, 1.1, pressure))
		if rng.randf() < 0.7:
			ambient_fade = play_sound(ambient_voice, DISTANT, distant_volume_db)
		if rng.randf() < 0.4:
			try_message(WHISPERS[rng.randi_range(0, WHISPERS.size() - 1)])
		event_remaining = lerpf(26.0, 15.0, pressure) + rng.randf_range(-3.0, 3.0)


func try_message(message: String) -> void:
	# Quota progress and dock rejection messages always take precedence.
	if day_hud.message_time <= 0.0:
		day_hud.show_message(message)


func show_shadow(strength: float) -> void:
	shadow_age = 0.0
	shadow_duration = rng.randf_range(4.5, 6.0)
	shadow_x = rng.randf_range(35.0, 175.0)
	shadow_direction = -1.0 if rng.randf() < 0.5 else 1.0
	shadow_strength = strength
	queue_redraw()


func play_sound(voice: AudioStreamPlayer, stream: AudioStream, volume_db: float) -> Tween:
	# Cancel a pending transition fade before reusing its voice.
	var previous := ambient_fade if voice == ambient_voice else growl_fade
	if previous != null and previous.is_valid():
		previous.kill()
	voice.stream = stream
	voice.volume_db = -60.0
	voice.play()
	var fade := create_tween()
	fade.tween_property(voice, "volume_db", volume_db, 0.3)
	fade.tween_interval(maxf(0.0, stream.get_length() - 1.1))
	fade.tween_property(voice, "volume_db", -60.0, 0.8)
	fade.tween_callback(voice.stop)
	return fade


func stop_sounds() -> void:
	# Preserve the current gain when a round or a priority growl interrupts a cue.
	if ambient_fade != null and ambient_fade.is_valid():
		ambient_fade.kill()
	if growl_fade != null and growl_fade.is_valid():
		growl_fade.kill()
	ambient_fade = create_tween()
	ambient_fade.tween_property(ambient_voice, "volume_db", -60.0, 0.3)
	ambient_fade.tween_callback(ambient_voice.stop)
	growl_fade = create_tween()
	growl_fade.tween_property(growl_voice, "volume_db", -60.0, 0.3)
	growl_fade.tween_callback(growl_voice.stop)


func _draw() -> void:
	if shadow_duration <= 0.0 or not day_hud.is_fishing():
		return
	var progress := clampf(shadow_age / shadow_duration, 0.0, 1.0)
	var reveal := sin(progress * PI)
	var tint := Color(0.035, 0.09, 0.13, shadow_opacity * reveal * reveal * shadow_strength)
	for arm in range(3):
		draw_colored_polygon(tentacle_polygon(arm, progress), tint)


func tentacle_polygon(arm: int, progress: float) -> PackedVector2Array:
	var drift := shadow_direction * (progress - 0.5) * 24.0
	var root := Vector2(shadow_x + arm * 14.0 + drift, 190.0)
	# Entire silhouettes stay beneath the surface, even at their highest point.
	var tip := Vector2(root.x + shadow_direction * (18.0 + arm * 4.0), water.surface_y + 17.0 + arm * 7.0)
	var control_a := root + Vector2(shadow_direction * -24.0, -30.0)
	var control_b := tip + Vector2(shadow_direction * 24.0, 9.0)
	var left := PackedVector2Array()
	var right := PackedVector2Array()
	for index in range(25):
		var t := float(index) / 24.0
		var point := root.bezier_interpolate(control_a, control_b, tip, t)
		var next := root.bezier_interpolate(control_a, control_b, tip, minf(1.0, t + 0.01))
		var previous := root.bezier_interpolate(control_a, control_b, tip, maxf(0.0, t - 0.01))
		var tangent := (next - previous).normalized()
		var normal := Vector2(-tangent.y, tangent.x)
		point.x += sin(t * TAU + progress * TAU + arm) * 2.0 * t
		var radius := lerpf(5.0, 0.5, t)
		left.append(point + normal * radius)
		right.append(point - normal * radius)
	right.reverse()
	left.append_array(right)
	return left
