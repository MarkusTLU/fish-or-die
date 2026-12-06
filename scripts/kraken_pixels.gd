extends RefCounted
## Rasterize creature geometry into 1x1 world pixels, independent of UI scaling.
static func stroke(canvas: CanvasItem, points: PackedVector2Array, color: Color, width: int) -> void:
	if points.is_empty():
		return
	var visited: Dictionary = {}
	for index in range(maxi(1, points.size() - 1)):
		var start := points[index]
		var end := points[mini(index + 1, points.size() - 1)]
		var steps := maxi(1, ceili(maxf(absf(end.x - start.x), absf(end.y - start.y))))
		for step in range(steps + 1):
			var pixel := Vector2i(start.lerp(end, float(step) / steps).round())
			if not visited.has(pixel):
				visited[pixel] = true
				canvas.draw_rect(Rect2(Vector2(pixel) - Vector2.ONE * floorf(width / 2.0), Vector2.ONE * width), color)

static func silhouette(canvas: CanvasItem, points: PackedVector2Array, color: Color) -> void:
	var bounds := Rect2(points[0], Vector2.ZERO)
	for point in points:
		bounds = bounds.expand(point)
	for y in range(floori(bounds.position.y), ceili(bounds.end.y)):
		var scan_y := float(y) + 0.5
		var crossings: Array[float] = []
		for index in range(points.size()):
			var a := points[index]
			var b := points[(index + 1) % points.size()]
			if (a.y <= scan_y and b.y > scan_y) or (b.y <= scan_y and a.y > scan_y):
				crossings.append(a.x + (scan_y - a.y) * (b.x - a.x) / (b.y - a.y))
		crossings.sort()
		for index in range(0, crossings.size() - 1, 2):
			var left := ceili(crossings[index] - 0.5)
			var right := ceili(crossings[index + 1] - 0.5)
			canvas.draw_rect(Rect2(left, y, right - left, 1), color)
