extends Node

@export var boat: Node2D
@export var day_hud: Control
@export_range(-40.0, 0.0, 0.5) var waves_volume_db := -13.0
@export_range(-40.0, 0.0, 0.5) var underwater_volume_db := -15.0
@export_range(0.1, 10.0, 0.1) var transition_seconds := 2.0
@export_range(0.0, 1.0, 0.05) var deep_waves_gain := 0.45

var depth_mix := 0.0
var startup_gain := 0.0
var waves: AudioStreamPlayer
var underwater: AudioStreamPlayer


func _ready() -> void:
	waves = make_player(preload("res://art/audio/ocean_waves_loop.wav"))
	underwater = make_player(preload("res://art/audio/deep_underwater_loop.wav"))


func make_player(stream: AudioStreamWAV) -> AudioStreamPlayer:
	var player := AudioStreamPlayer.new()
	player.stream = stream
	player.volume_db = -80.0
	player.bus = &"Ambience"
	add_child(player)
	player.play()
	return player


func _process(delta: float) -> void:
	var target_depth := 0.0
	if day_hud.is_fishing():
		match boat.state:
			boat.State.IN_WATER, boat.State.BITE, boat.State.MINIGAME:
				target_depth = clampf(inverse_lerp(0.0, boat.max_depth, boat.depth), 0.0, 1.0)
			boat.State.REELING:
				target_depth = clampf(inverse_lerp(0.0, boat.max_depth, boat.depth), 0.0, 1.0) * (1.0 - boat.reel_progress)
	depth_mix = move_toward(depth_mix, target_depth, delta / transition_seconds)
	startup_gain = move_toward(startup_gain, 1.0, delta / transition_seconds)
	set_gain(waves, db_to_linear(waves_volume_db) * lerpf(1.0, deep_waves_gain, depth_mix) * startup_gain)
	set_gain(underwater, db_to_linear(underwater_volume_db) * depth_mix * startup_gain)


func set_gain(player: AudioStreamPlayer, gain: float) -> void:
	player.volume_db = linear_to_db(maxf(gain, 0.0001))


func _exit_tree() -> void:
	for player in [waves, underwater]:
		if is_instance_valid(player):
			player.stop()
			player.stream = null
