extends Node
## Scene-local feedback; each cue has its own voice so unrelated events coexist.
@onready var boat = get_node("../Paat")
@onready var hud = get_node("../UI/DayHUD")
@onready var typing = get_node("../UI/FishingMinigame")
@onready var dock = get_node("../DockView")
@onready var walk_animation: AnimatedSprite2D = get_node("../DockView/Kalur/Anim")
var bite: AudioStreamPlayer
var quota: AudioStreamPlayer
var correct: AudioStreamPlayer
var wrong: AudioStreamPlayer
var step: AudioStreamPlayer
var reel: AudioStreamPlayer
var coin: AudioStreamPlayer

func _ready() -> void:
	bite = make_voice("Bite", preload("res://art/audio/bite.wav"), -8.0)
	quota = make_voice("Quota", preload("res://art/audio/quota_reached.wav"), -8.0)
	correct = make_voice("Correct", preload("res://art/audio/typing_correct.wav"), -20.0)
	wrong = make_voice("Wrong", preload("res://art/audio/typing_wrong.wav"), -14.0)
	step = make_voice("Footstep", preload("res://art/audio/player_walk_step.wav"), -17.0)
	reel = make_voice("Reel", preload("res://art/audio/reel.wav"), -14.0)
	coin = make_voice("Coin", preload("res://art/audio/coin.wav"), -10.0)
	boat.reeling_changed.connect(on_reeling_changed)
	hud.shop.coins_transacted.connect(func() -> void: coin.play())
	boat.fish_bit.connect(func() -> void: bite.play())
	hud.quota_reached.connect(func() -> void: quota.play())
	typing.letter_typed.connect(on_letter_typed)
	walk_animation.frame_changed.connect(on_walk_frame)
	hud.round_started.connect(stop_feedback)
	hud.round_finished.connect(func(_won: bool) -> void: stop_feedback())

func make_voice(voice_name: String, stream: AudioStream, volume_db: float) -> AudioStreamPlayer:
	var voice := AudioStreamPlayer.new()
	voice.name = voice_name
	voice.stream = stream
	voice.bus = &"SFX"
	voice.volume_db = volume_db
	# Restart frequent cues rather than piling up long sample tails.
	voice.max_polyphony = 1
	add_child(voice)
	return voice

func on_letter_typed(is_correct: bool) -> void:
	if is_correct:
		wrong.stop()
		correct.play()
	else:
		correct.stop()
		wrong.play()

func on_walk_frame() -> void:
	if dock.active and not dock.paused and dock.kalur.can_move and walk_animation.animation == &"walk" and walk_animation.frame in [1, 3]:
		step.play()

func stop_feedback() -> void:
	for voice in [bite, quota, correct, wrong, step, reel]:
		voice.stop()

func on_reeling_changed(active: bool) -> void:
	if active:
		reel.play()
	else:
		reel.stop()
