extends Node2D
class_name SkillFxProceduralRunnerNode

## 依 `SkillFxProceduralTemplate` 用 CanvasItem 繪製的短時特效（無粒子節點，適合行動裝置預算）。

var _tpl: SkillFxProceduralTemplate
var _facing: Vector2 = Vector2.RIGHT
var _t: float = 0.0
var _alive: bool = false
var _seed: int = 1


func setup(template: SkillFxProceduralTemplate, in_facing: Vector2 = Vector2.RIGHT) -> void:
	_tpl = template
	_facing = in_facing.normalized() if in_facing.length_squared() > 0.0001 else Vector2.RIGHT
	_seed = randi()
	_alive = _tpl != null
	if _alive:
		set_process(true)
		queue_redraw()


func _process(delta: float) -> void:
	if not _alive or _tpl == null:
		queue_free()
		return
	_t += delta
	if _tpl.pixel_snap:
		global_position = global_position.round()
	queue_redraw()
	var dur: float = maxf(0.02, _tpl.duration_sec)
	if _t >= dur and not _tpl.loop:
		queue_free()


func _draw() -> void:
	if _tpl == null:
		return
	var dur: float = maxf(0.02, _tpl.duration_sec)
	var p: float = clampf(_t / dur, 0.0, 1.0)
	var a: float = _alpha_by_phase(p)
	var ca: Color = _tpl.color_primary
	var cb: Color = _tpl.color_secondary
	ca.a *= a
	cb.a *= a
	match _tpl.fx_kind:
		SkillFxProceduralTemplate.Kind.WARNING_CIRCLE:
			_draw_warning_circle(p, ca, cb)
		SkillFxProceduralTemplate.Kind.WARNING_LINE:
			_draw_warning_line(p, ca, cb)
		SkillFxProceduralTemplate.Kind.FISSURE:
			_draw_fissure(p, ca, cb)
		SkillFxProceduralTemplate.Kind.FAN_WAVE:
			_draw_fan_wave(p, ca, cb)
		SkillFxProceduralTemplate.Kind.SMOKE:
			_draw_square_particles(p, ca, cb, Vector2(0, -1), _tpl.drift_speed * 0.8, true)
		SkillFxProceduralTemplate.Kind.FIRE:
			_draw_square_particles(p, ca, cb, Vector2(0, -1), _tpl.drift_speed * 1.25, false)
		SkillFxProceduralTemplate.Kind.RAIN:
			_draw_rain(p, ca, cb)


func _alpha_by_phase(p: float) -> float:
	var fi: float = maxf(0.001, _tpl.fade_in_sec)
	var fo: float = maxf(0.001, _tpl.fade_out_sec)
	if p < fi:
		return p / fi
	if p > 1.0 - fo:
		return (1.0 - p) / fo
	return 1.0


func _draw_warning_circle(p: float, ca: Color, cb: Color) -> void:
	var r: float = _tpl.size_px * (0.86 + 0.14 * sin(p * TAU * 2.0))
	var w: float = _tpl.width_px
	draw_circle(Vector2.ZERO, r, Color(ca.r, ca.g, ca.b, ca.a * 0.28))
	draw_arc(Vector2.ZERO, r, 0.0, TAU, 40, cb, w, true)


func _draw_warning_line(p: float, ca: Color, cb: Color) -> void:
	var seg_len: float = _tpl.length_px
	var w: float = _tpl.width_px
	var dir: Vector2 = _facing
	var perp: Vector2 = Vector2(-dir.y, dir.x)
	var start: Vector2 = -dir * seg_len * 0.5
	var end: Vector2 = dir * seg_len * 0.5
	draw_line(start, end, cb, w, true)
	draw_polygon(
		[start + perp * (w * 0.5), end + perp * (w * 0.5), end - perp * (w * 0.5), start - perp * (w * 0.5)],
		[Color(ca.r, ca.g, ca.b, ca.a * (0.22 + 0.2 * sin(p * TAU * 5.0)))]
	)


func _draw_fissure(p: float, ca: Color, cb: Color) -> void:
	var seg_len: float = _tpl.length_px
	var w: float = _tpl.width_px
	var pts: PackedVector2Array = PackedVector2Array()
	var steps: int = 6
	for i in range(steps + 1):
		var t0: float = float(i) / float(steps)
		var x: float = lerpf(-seg_len * 0.5, seg_len * 0.5, t0)
		var y: float = sin((t0 * 6.0 + float(_seed % 5)) * 2.1) * (w * 0.45)
		pts.append(Vector2(x, y))
	for i in range(steps):
		draw_line(pts[i], pts[i + 1], cb, maxf(1.0, w * (1.0 - p)), true)
	draw_polyline(pts, ca, 1.0, true)


func _draw_fan_wave(p: float, ca: Color, cb: Color) -> void:
	var radius: float = _tpl.size_px * (0.42 + p)
	var half: float = deg_to_rad(_tpl.angle_deg * 0.5)
	var base: float = _facing.angle()
	var poly: PackedVector2Array = PackedVector2Array([Vector2.ZERO])
	for i in range(18):
		var t0: float = float(i) / 17.0
		var ang: float = base + lerpf(-half, half, t0)
		poly.append(Vector2.RIGHT.rotated(ang) * radius)
	draw_polygon(poly, [Color(ca.r, ca.g, ca.b, ca.a * 0.38)])
	draw_polyline(poly, cb, maxf(1.0, _tpl.width_px * 0.35), true)


func _draw_square_particles(p: float, ca: Color, cb: Color, flow_dir: Vector2, speed: float, sway: bool) -> void:
	var count: int = clampi(_tpl.particle_count, 1, 256)
	var spread: float = _tpl.size_px
	var px: float = maxf(1.0, _tpl.particle_size_px)
	var jitter: float = _tpl.motion_jitter
	for i in range(count):
		var t0: float = _hashf(i * 17 + _seed)
		var life: float = fmod(p + t0, 1.0)
		var base: Vector2 = Vector2(
			(_hashf(i * 53 + 3) - 0.5) * spread,
			(_hashf(i * 97 + 11) - 0.5) * spread * 0.62
		)
		var dir: Vector2 = flow_dir.normalized()
		var off: Vector2 = dir * speed * life * 0.02
		if sway:
			off.x += sin((life * TAU * 2.0) + float(i)) * (jitter * 0.18)
		var pos: Vector2 = base + off
		var col: Color = ca if i % 2 == 0 else cb
		draw_rect(Rect2(pos, Vector2(px, px)), col, true)


func _draw_rain(p: float, ca: Color, cb: Color) -> void:
	var count: int = clampi(_tpl.particle_count, 1, 256)
	var size: float = _tpl.size_px
	var speed: float = maxf(12.0, _tpl.drift_speed)
	var w: float = maxf(1.0, _tpl.width_px)
	for i in range(count):
		var sx: float = _hashf(i * 113 + 19) * size - size * 0.5
		var phase: float = fmod(p + _hashf(i * 79 + 5), 1.0)
		var y: float = lerpf(-size * 0.5, size * 0.5, phase) + phase * speed * 0.07
		var from: Vector2 = Vector2(sx, y)
		var to: Vector2 = from + Vector2(-w * 1.5, w * 3.5)
		draw_line(from, to, ca if i % 2 == 0 else cb, w, true)


func _hashf(n: int) -> float:
	var x := float((n * 1103515245 + 12345) & 0x7fffffff)
	return fmod(x / 2147483647.0, 1.0)
