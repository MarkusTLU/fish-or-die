extends Node2D
## A single staged attack: rise, grip, pull, disappear beneath the water.
signal finished
const TENTACLES = preload("res://scripts/kraken_tentacles.gd")
const DURATION := 3.2
var progress := 0.0
var boat: Node2D
var water: VeePind
var start_position := Vector2.ZERO
var start_rotation := 0.0
var centre_x := 0.0
var splashed := false
var submerged: ShaderMaterial

func start(target: Node2D, lake: VeePind) -> void:
	boat = target
	water = lake
	start_position = boat.position
	start_rotation = boat.rotation
	centre_x = boat.boat_x + 24.0
	z_index = 1
	submerged = ShaderMaterial.new()
	submerged.shader = preload("res://shaders/kraken_water.gdshader")
	submerged.set_shader_parameter("surface_y", water.surface_y)
	material = submerged
	# Materials on a Node2D do not automatically affect its sprite children.
	# Give every boat visual the same world-space waterline as the tentacles.
	boat.material = submerged
	for visual in boat.find_children("*", "CanvasItem", true, false):
		visual.material = submerged
	var attack := create_tween()
	attack.tween_method(update_attack, 0.0, 1.0, DURATION)
	attack.tween_callback(func() -> void: finished.emit())

func update_attack(value: float) -> void:
	progress = value
	submerged.set_shader_parameter("surface_y", water.height_at(centre_x))
	var pull := smoothstep(0.48, 0.94, progress)
	boat.position = start_position + Vector2(sin(progress * TAU * 3.0) * sin(progress * PI) * 1.5, pull * 100.0)
	boat.rotation = start_rotation + pull * 0.38
	boat.modulate.a = 1.0 - smoothstep(0.68, 0.95, progress)
	if not splashed and progress >= 0.48:
		splashed = true
		water.splash(centre_x, 3.0)
		boat.water_plop.play()
	queue_redraw()

func _draw() -> void:
	if not is_instance_valid(boat):
		return
	var rise := smoothstep(0.06, 0.40, progress)
	var pull := smoothstep(0.48, 0.94, progress)
	for arm in range(TENTACLES.ARM_COUNT):
		var side := float(arm) - 2.0
		var root := Vector2(centre_x + side * 16.0, 208.0)
		var grip := Vector2(centre_x + side * 8.0, start_position.y - 7.0 + absf(side) * 3.0 + pull * 100.0)
		var tip := root.lerp(grip, rise)
		var points := PackedVector2Array()
		for step in range(23):
			var t := float(step) / 22.0
			var point := root.bezier_interpolate(root + Vector2(side * 9.0, -38.0), tip + Vector2(side * 5.0, -19.0 * rise), tip, t)
			point.x += sin(t * 4.0 + arm + progress * 5.0) * sin(t * PI) * 3.0
			points.append(point)
		TENTACLES.draw_arm(self, points)
