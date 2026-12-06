extends Node
## Persistent click voice so Play / Retry clicks survive scene changes.
var click: AudioStreamPlayer

func _ready() -> void:
	click = AudioStreamPlayer.new()
	click.name = "ButtonClick"
	click.stream = preload("res://art/audio/button.wav")
	click.bus = &"SFX"
	click.volume_db = -14.0
	add_child(click)
	get_tree().node_added.connect(on_node_added)

func on_node_added(node: Node) -> void:
	if node is BaseButton and not node.pressed.is_connected(play_click):
		node.pressed.connect(play_click)

func play_click() -> void:
	click.play()
