extends RefCounted

const DURATION := 0.72

static func spin_angle(heading: float, phase: float) -> float:
	return heading - 0.4 + TAU * clampf(phase / 0.86, 0.0, 1.0)

static func draw_spin(canvas: CanvasItem, blade_id: String, reach: float, head: float, phase: float) -> void:
	var palette: Dictionary = ProgressManager.BLADE_DEFS.get(blade_id, ProgressManager.BLADE_DEFS["default"])
	var primary: Color = palette["col1"]
	var accent: Color = palette["col2"]
	var rear := primary
	if blade_id == "celestial":
		primary = Color("ff5aaf")
		accent = Color("ffe171")
		rear = Color("73f6fb")

	var opacity := lerpf(0.68, 1.0, smoothstep(0.0, 0.12, phase)) * (1.0 - smoothstep(0.83, 1.0, phase))
	# Leave an angular gap between each segment of the rotating fan.
	_draw_sector(canvas, reach * 0.84, head - 2.38, 0.48, reach * 0.22,
		Color(rear, opacity * 0.35), Color(rear, opacity * 0.45))
	_draw_sector(canvas, reach * 0.92, head - 1.73, 0.57, reach * 0.34,
		Color(primary, opacity * 0.52), Color(rear, opacity * 0.72))
	var edge := Color(accent.lerp(Color.WHITE, 0.78), opacity)
	_draw_sector(canvas, reach, head - 0.98, 0.98, reach * 0.52, Color(primary, opacity), edge)
	var blade_direction := Vector2.from_angle(head)
	var blade_side := blade_direction.orthogonal()
	canvas.draw_colored_polygon(PackedVector2Array([
		blade_direction * (reach * 0.48) - blade_side * (reach * 0.10),
		blade_direction * (reach * 0.82) - blade_side * (reach * 0.12),
		blade_direction * reach,
		blade_direction * (reach * 0.54) + blade_side * (reach * 0.06),
	]), edge)

static func _draw_sector(canvas: CanvasItem, radius: float, start: float, span: float, width: float, fill: Color, edge: Color) -> void:
	const STEPS := 12
	var points := PackedVector2Array()
	var colors := PackedColorArray()
	for i in range(STEPS + 1):
		var fraction := float(i) / STEPS
		points.append(Vector2.from_angle(start + span * fraction) * radius)
		colors.append(Color(edge, edge.a * lerpf(0.26, 1.0, fraction)))
	for i in range(STEPS, -1, -1):
		var fraction := float(i) / STEPS
		var depth := width * lerpf(0.12, 1.0, fraction)
		points.append(Vector2.from_angle(start + span * fraction) * (radius - depth))
		colors.append(Color(fill, fill.a * lerpf(0.14, 0.94, fraction)))
	canvas.draw_polygon(points, colors)
	canvas.draw_arc(Vector2.ZERO, radius - 1.3, start + span * 0.35, start + span, STEPS, edge, 2.6, true)
