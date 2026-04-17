extends "res://scripts/battle/states/pet_actor_anim_state.gd"

var _special_finished_connected: bool = false


func enter(_prev: RefCounted) -> void:
	_special_finished_connected = false
	var spr: Variant = _host.get("animated_sprite")
	if not (spr is AnimatedSprite2D):
		_host.call("on_special_animation_finished")
		return
	var aspr: AnimatedSprite2D = spr
	if aspr.sprite_frames == null:
		_host.call("on_special_animation_finished")
		return
	var anim_name: String = String(_host.call("get_ultimate_animation_name"))
	if anim_name.is_empty() or not aspr.sprite_frames.has_animation(anim_name):
		_host.call("on_special_animation_finished")
		return
	if not aspr.animation_finished.is_connected(_on_special_finished_local):
		aspr.animation_finished.connect(_on_special_finished_local)
	_special_finished_connected = true
	aspr.play(anim_name)


func exit(_next: RefCounted) -> void:
	var spr: Variant = _host.get("animated_sprite")
	if spr is AnimatedSprite2D:
		var aspr: AnimatedSprite2D = spr
		if _special_finished_connected and aspr.animation_finished.is_connected(_on_special_finished_local):
			aspr.animation_finished.disconnect(_on_special_finished_local)
	_special_finished_connected = false


func _on_special_finished_local() -> void:
	_host.call("on_special_animation_finished")
