extends Control
## 封印儀式 UI：濾鏡 + 儀式用 AnimatedSprite2D（非場上主角）。
class_name BattleSealUI

const BASE := "res://assets/battle_seal/seal_UI"

@onready var filter: ColorRect = $Filter
@onready var actor: AnimatedSprite2D = $ActorPlayer
@onready var hint_label: Label = get_node_or_null("HintLabel") as Label

var _is_ready_to_draw: bool = false
var _is_finishing: bool = false


func _ready() -> void:
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	_reset_ui()
	var mgr: Node = get_parent()
	if mgr != null:
		if not mgr.seal_ui_requested.is_connected(_on_seal_ui_requested):
			mgr.seal_ui_requested.connect(_on_seal_ui_requested)
		if not mgr.seal_draw_progress.is_connected(_on_draw_progress):
			mgr.seal_draw_progress.connect(_on_draw_progress)
		if not mgr.seal_draw_confirmed.is_connected(_on_draw_confirmed):
			mgr.seal_draw_confirmed.connect(_on_draw_confirmed)
		if mgr.has_signal("seal_hint_text") and not mgr.seal_hint_text.is_connected(_on_seal_hint_text):
			mgr.seal_hint_text.connect(_on_seal_hint_text)
	if actor != null and not actor.animation_finished.is_connected(_on_animation_finished):
		actor.animation_finished.connect(_on_animation_finished)
	if actor != null and actor.sprite_frames == null:
		actor.sprite_frames = _build_actor_sprite_frames()
	if hint_label != null:
		hint_label.z_as_relative = false
		hint_label.z_index = 2000
		hint_label.move_to_front()
	if actor != null:
		actor.centered = true


func _build_actor_sprite_frames() -> SpriteFrames:
	var sf := SpriteFrames.new()
	_add_anim_from_sorted_pngs(sf, &"open", BASE.path_join("soul"), 0, 8, 10.0, false)
	_add_anim_from_sorted_pngs(sf, &"spell_idle", BASE.path_join("idle"), 0, 99, 8.0, true)
	var spell_dir := BASE.path_join("spell")
	if DirAccess.open(spell_dir) == null:
		spell_dir = BASE.path_join("magic_circle")
	_add_anim_from_sorted_pngs(sf, &"spell", spell_dir, 0, 99, 10.0, false)
	_add_anim_from_sorted_pngs(sf, &"sword_fall", spell_dir, 0, 99, 14.0, false)
	return sf


func _add_anim_from_sorted_pngs(
	sf: SpriteFrames,
	anim_name: StringName,
	dir_path: String,
	first_index: int,
	last_index: int,
	fps: float,
	loop: bool
) -> void:
	var dir := DirAccess.open(dir_path)
	if dir == null:
		return
	var names: Array[String] = []
	dir.list_dir_begin()
	var fn := dir.get_next()
	while fn != "":
		if not dir.current_is_dir() and fn.ends_with(".png") and not fn.ends_with(".import"):
			names.append(fn)
		fn = dir.get_next()
	dir.list_dir_end()
	names.sort()
	var textures: Array[Texture2D] = []
	for n in names:
		var full := "%s/%s" % [dir_path, n]
		var tex: Texture2D = load(full) as Texture2D
		if tex != null:
			textures.append(tex)
	if textures.is_empty():
		return
	var use := textures.slice(first_index, mini(last_index + 1, textures.size()))
	if use.is_empty():
		return
	sf.add_animation(anim_name)
	sf.set_animation_speed(anim_name, fps)
	sf.set_animation_loop(anim_name, loop)
	for t in use:
		sf.add_frame(anim_name, t)


func _on_seal_hint_text(t: String) -> void:
	if hint_label == null:
		return
	hint_label.text = t
	if t.is_empty():
		hint_label.hide()
	else:
		hint_label.show()


func _reset_ui() -> void:
	if hint_label != null:
		hint_label.hide()
		hint_label.text = ""
	if filter != null:
		filter.hide()
	if actor != null:
		actor.hide()
		actor.scale = Vector2.ONE
		_is_ready_to_draw = false
		_is_finishing = false
		actor.speed_scale = 1.0


func _on_seal_ui_requested(is_show: bool) -> void:
	if is_show:
		_reset_ui()
		if filter != null:
			filter.show()
		if actor != null:
			actor.show()
			actor.scale = Vector2(2.6, 2.6)
			## `open` 依美術 FPS 播放（例如 12fps、0~12 幀）；勿用 speed_scale 拉快，否則與「播完才可畫圈」脫節。
			if actor.sprite_frames != null and actor.sprite_frames.has_animation(&"open"):
				actor.speed_scale = 1.0
				actor.play(&"open")
			elif actor.sprite_frames != null and actor.sprite_frames.has_animation(&"spell_idle"):
				actor.speed_scale = 4.0
				actor.play(&"spell_idle")
				_is_ready_to_draw = true
				call_deferred("_notify_seal_intro_complete")
	else:
		_reset_ui()


func _on_draw_confirmed() -> void:
	_is_finishing = true
	_is_ready_to_draw = false
	if actor != null:
		actor.speed_scale = 1.0
		if actor.sprite_frames != null and actor.sprite_frames.has_animation(&"sword_fall"):
			actor.play(&"sword_fall")
		else:
			_reset_ui()
			var mgr := get_parent() as BattleSealManager
			if mgr != null:
				mgr.seal_sword_fall_finished.emit()


func _on_animation_finished() -> void:
	if actor == null:
		return
	if actor.animation == &"open":
		if actor.sprite_frames != null and actor.sprite_frames.has_animation(&"spell_idle"):
			actor.speed_scale = 4.0
			actor.play(&"spell_idle")
		_is_ready_to_draw = true
		_notify_seal_intro_complete()
	elif actor.animation == &"sword_fall":
		_reset_ui()
		var mgr := get_parent() as BattleSealManager
		if mgr != null:
			mgr.seal_sword_fall_finished.emit()


func _on_draw_progress(progress: float) -> void:
	if actor == null or not _is_ready_to_draw or _is_finishing or not actor.visible:
		return
	if progress > 0.01:
		if actor.animation != &"spell" and actor.sprite_frames != null and actor.sprite_frames.has_animation(&"spell"):
			actor.play(&"spell")
			actor.speed_scale = 1.0
		var frames := actor.sprite_frames.get_frame_count(&"spell")
		if frames > 0:
			actor.frame = clampi(int(progress * float(frames - 1)), 0, frames - 1)
			actor.pause()
	else:
		if actor.sprite_frames != null and actor.sprite_frames.has_animation(&"spell_idle"):
			actor.play(&"spell_idle")
			actor.speed_scale = 4.0


func _notify_seal_intro_complete() -> void:
	var mgr := get_parent()
	if mgr != null and mgr.has_method("notify_seal_intro_complete"):
		mgr.call("notify_seal_intro_complete")
