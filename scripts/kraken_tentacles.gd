extends RefCounted
## Shared tentacle artwork for the dock creature and its lake appearances.
const PIXELS = preload("res://scripts/kraken_pixels.gd")
const ARM_COUNT := 5

static func arm_points(arm: int, elapsed: float) -> PackedVector2Array:
	var points := PackedVector2Array()
	for step in range(23):
		var t := float(step) / 22.0
		points.append(Vector2(arm * 13 - 25 + sin(t * 4.0 + arm + elapsed) * t * 10.0, 5 + t * 40))
	return points

static func draw_arms(canvas: CanvasItem, elapsed: float, opacity: float = 1.0) -> void:
	for arm in range(ARM_COUNT):
		draw_arm(canvas, arm_points(arm, elapsed), opacity)

static func draw_arm(canvas: CanvasItem, points: PackedVector2Array, opacity: float = 1.0) -> void:
	var outline := Color("182b38")
	var highlight := Color("355367")
	var sucker := Color("6c8a8b")
	outline.a = opacity
	highlight.a = opacity
	sucker.a = opacity
	PIXELS.stroke(canvas, points, outline, 7)
	PIXELS.stroke(canvas, points, highlight, 3)
	for step in range(4):
		canvas.draw_rect(Rect2(points[8 + step * 3].round(), Vector2(2, 2)), sucker)
