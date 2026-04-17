extends RefCounted
class_name SkillFxProceduralLibrary

## 內建程序化特效模板（煙、火、雨、扇形、裂縫、警示圓／線）。寵物技能可複製 Resource 再微調。


static func make_template(template_id: String) -> SkillFxProceduralTemplate:
	var clean := template_id.strip_edges()
	match clean:
		"warning_circle":
			return _tpl(
				clean, SkillFxProceduralTemplate.Kind.WARNING_CIRCLE, 0.5, 56.0, 3.5, 100.0, 60.0,
				22, 3.0, 24.0, 8.0, Color(1, 0.22, 0.22, 0.38), Color(1, 0.55, 0.35, 0.72)
			)
		"warning_line":
			return _tpl(
				clean, SkillFxProceduralTemplate.Kind.WARNING_LINE, 0.42, 48.0, 7.0, 128.0, 50.0,
				18, 2.0, 30.0, 6.0, Color(1, 0.25, 0.2, 0.42), Color(1, 0.82, 0.55, 0.88)
			)
		"fissure":
			return _tpl(
				clean, SkillFxProceduralTemplate.Kind.FISSURE, 0.55, 40.0, 9.0, 140.0, 40.0,
				14, 2.0, 18.0, 5.0, Color(0.35, 0.2, 0.1, 0.55), Color(0.9, 0.45, 0.2, 0.78)
			)
		"fan_wave":
			return _tpl(
				clean, SkillFxProceduralTemplate.Kind.FAN_WAVE, 0.48, 88.0, 5.0, 0.0, 78.0,
				20, 2.0, 28.0, 7.0, Color(0.55, 0.85, 1.0, 0.42), Color(0.9, 0.95, 1.0, 0.78)
			)
		"smoke":
			return _tpl(
				clean, SkillFxProceduralTemplate.Kind.SMOKE, 0.62, 64.0, 0.0, 0.0, 0.0,
				36, 3.5, 32.0, 12.0, Color(0.45, 0.45, 0.48, 0.45), Color(0.75, 0.75, 0.78, 0.55)
			)
		"fire":
			return _tpl(
				clean, SkillFxProceduralTemplate.Kind.FIRE, 0.58, 52.0, 0.0, 0.0, 0.0,
				40, 3.0, 38.0, 14.0, Color(1.0, 0.35, 0.08, 0.65), Color(1.0, 0.85, 0.2, 0.75)
			)
		"rain":
			return _tpl(
				clean, SkillFxProceduralTemplate.Kind.RAIN, 0.75, 72.0, 2.5, 0.0, 0.0,
				48, 2.0, 55.0, 0.0, Color(0.55, 0.72, 1.0, 0.42), Color(0.75, 0.88, 1.0, 0.55)
			)
		_:
			push_warning("SkillFxProceduralLibrary: unknown template_id '%s', fallback smoke" % clean)
			return make_template("smoke")


static func _tpl(
		id: String,
		kind: SkillFxProceduralTemplate.Kind,
		dur: float,
		size_px: float,
		width_px: float,
		length_px: float,
		angle_deg: float,
		particle_count: int,
		particle_size_px: float,
		drift: float,
		jitter: float,
		ca: Color,
		cb: Color
	) -> SkillFxProceduralTemplate:
	var t := SkillFxProceduralTemplate.new()
	t.template_id = id
	t.fx_kind = kind
	t.duration_sec = dur
	t.size_px = size_px
	t.width_px = width_px
	t.length_px = length_px
	t.angle_deg = angle_deg
	t.particle_count = particle_count
	t.particle_size_px = particle_size_px
	t.drift_speed = drift
	t.motion_jitter = jitter
	t.color_primary = ca
	t.color_secondary = cb
	return t
