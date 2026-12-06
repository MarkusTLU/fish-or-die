extends Node2D
## Pixel-built dock creature, drawn on the same 320x180 grid as the artwork.
const PIXELS = preload("res://scripts/kraken_pixels.gd")
const TENTACLES = preload("res://scripts/kraken_tentacles.gd")
var elapsed := 0.0
@onready var water: VeePind = get_node("../VeePind")
var water_material: ShaderMaterial
var surface_ripples: Node2D

func _ready() -> void:
	water_material = ShaderMaterial.new()
	water_material.shader = preload("res://shaders/kraken_water.gdshader")
	material = water_material
	surface_ripples = Node2D.new()
	surface_ripples.use_parent_material = false
	add_child(surface_ripples)
	surface_ripples.draw.connect(draw_surface_ripples)

func draw_surface_ripples() -> void:
	# Continue the lake surface across the entire creature, with no gaps.
	for x in range(-38, 39):
		var y := water.height_at(position.x + x) - position.y
		surface_ripples.draw_rect(Rect2(x, y, 1, 1), Color("5b86a3"))

func _process(delta: float) -> void:
	elapsed += delta
	water_material.set_shader_parameter("surface_y", water.surface_y)
	surface_ripples.queue_redraw()
	queue_redraw()

func _draw() -> void:
	var lift := roundf(sin(elapsed * 1.4) * 2.0)
	draw_set_transform(Vector2(0, lift))
	TENTACLES.draw_arms(self, elapsed)
	PIXELS.silhouette(self, PackedVector2Array([Vector2(-30, 8), Vector2(-27, -14), Vector2(-17, -29), Vector2(0, -35), Vector2(17, -29), Vector2(27, -14), Vector2(30, 8), Vector2(18, 19), Vector2(-18, 19)]), Color("294353"))
	PIXELS.stroke(self, PackedVector2Array([Vector2(-25, -13), Vector2(-16, -26), Vector2(0, -31), Vector2(15, -26)]), Color("436375"), 2)
	for side in [-1, 1]:
		draw_rect(Rect2(Vector2(side * 14 - 5, -4), Vector2(10, 5)), Color("e7c77c"))
		draw_rect(Rect2(Vector2(side * 14 - 1, -4), Vector2(2, 5)), Color("11171c"))
