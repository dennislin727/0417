extends Node2D
class_name SkillFxAnimPipelinePlayer

## 依 `SkillFxAnimTracksResource` 依序播放最多三軌 `AnimatedSprite2D`（手繪序列）。


func play_and_finish(res: SkillFxAnimTracksResource) -> void:
	if res == null:
		queue_free()
		return
	z_index = res.render_z_index
	await _play_segment(res.telegraph_frames, res.telegraph_animation, res.telegraph_sec, res.track_modulate)
	await _play_segment(res.cast_frames, res.cast_animation, res.cast_sec, res.track_modulate)
	await _play_segment(res.impact_frames, res.impact_animation, res.impact_sec, res.track_modulate)
	queue_free()


func _play_segment(frames: SpriteFrames, anim_name: String, hold_sec: float, mod: Color) -> void:
	if frames == null or hold_sec <= 0.0:
		return
	var names := frames.get_animation_names()
	if names.is_empty():
		return
	var which := anim_name.strip_edges()
	if which.is_empty() or not frames.has_animation(which):
		which = names[0]
	var spr := AnimatedSprite2D.new()
	spr.centered = true
	spr.sprite_frames = frames
	spr.modulate = mod
	add_child(spr)
	spr.play(which)
	await get_tree().create_timer(hold_sec, true, false, true).timeout
	spr.queue_free()
