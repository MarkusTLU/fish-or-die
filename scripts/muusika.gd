extends Node
## Mängu muusika ja helisätted (autoload "Muusika").
## Mängimise ajal mängib GAME_MUSIC_PATH. Peamenüü muusika on title.tscn-is.
## Sätted (muusika/heli sees või väljas) salvestuvad ja jäävad meelde ka järgmisel korral.

const SETTINGS_PATH := "user://seaded.cfg"
const GAME_MUSIC_PATH := "res://art/audio/game_music.mp3"
const SOUND_BUSES := ["SFX", "Ambience", "Kraken"]

var music_on := true
var sound_on := true
var music_volume := 1.0   # 0.0 - 1.0
var sound_volume := 1.0
var player: AudioStreamPlayer


func _ready() -> void:
	process_mode = Node.PROCESS_MODE_ALWAYS   # muusika mängib ka pausi ajal
	player = AudioStreamPlayer.new()
	player.name = "GameMusic"
	player.bus = &"Music"
	player.volume_db = -3.0   # see lugu on ~10 dB vaiksem kui peamenüü oma
	add_child(player)
	load_settings()
	apply()


func play_game_music() -> void:
	if player.playing or not ResourceLoader.exists(GAME_MUSIC_PATH):
		return
	var stream: AudioStream = load(GAME_MUSIC_PATH)
	if "loop" in stream:
		stream.loop = true
	player.stream = stream
	player.play()


func stop_game_music() -> void:
	player.stop()


func set_music_on(value: bool) -> void:
	music_on = value
	apply()
	save_settings()


func set_sound_on(value: bool) -> void:
	sound_on = value
	apply()
	save_settings()


func set_music_volume(value: float) -> void:
	music_volume = clampf(value, 0.0, 1.0)
	apply()
	save_settings()


func set_sound_volume(value: float) -> void:
	sound_volume = clampf(value, 0.0, 1.0)
	apply()
	save_settings()


func apply() -> void:
	set_bus("Music", music_on, music_volume)
	for bus in SOUND_BUSES:
		set_bus(bus, sound_on, sound_volume)


# Liuguri väärtus muudetakse detsibellideks; 0 = vaikne.
func set_bus(bus_name: String, on: bool, volume: float) -> void:
	var index := AudioServer.get_bus_index(bus_name)
	if index < 0:
		return
	AudioServer.set_bus_mute(index, not on or volume <= 0.001)
	AudioServer.set_bus_volume_db(index, linear_to_db(maxf(volume, 0.001)))


func load_settings() -> void:
	var config := ConfigFile.new()
	if config.load(SETTINGS_PATH) == OK:
		music_on = config.get_value("audio", "music_on", true)
		sound_on = config.get_value("audio", "sound_on", true)
		music_volume = config.get_value("audio", "music_volume", 1.0)
		sound_volume = config.get_value("audio", "sound_volume", 1.0)


func save_settings() -> void:
	var config := ConfigFile.new()
	config.set_value("audio", "music_on", music_on)
	config.set_value("audio", "sound_on", sound_on)
	config.set_value("audio", "music_volume", music_volume)
	config.set_value("audio", "sound_volume", sound_volume)
	config.save(SETTINGS_PATH)
