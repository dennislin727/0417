extends "res://scripts/battle/states/pet_actor_anim_state.gd"


func enter(_prev: RefCounted) -> void:
	var spr: Variant = _host.get("animated_sprite")
	if spr is AnimatedSprite2D:
		var aspr: AnimatedSprite2D = spr
		if bool(_host.call("has_animation_for_actor", "death")):
			if not aspr.animation_finished.is_connected(_on_death_anim_finished):
				aspr.animation_finished.connect(_on_death_anim_finished)
			aspr.play("death")
			return
	_host.hide()


func exit(_next: RefCounted) -> void:
	_disconnect_death_finished()


func _disconnect_death_finished() -> void:
	var spr: Variant = _host.get("animated_sprite")
	if spr is AnimatedSprite2D:
		var aspr: AnimatedSprite2D = spr
		if aspr.animation_finished.is_connected(_on_death_anim_finished):
			aspr.animation_finished.disconnect(_on_death_anim_finished)


func _on_death_anim_finished() -> void:
	_disconnect_death_finished()
	_host.hide()
