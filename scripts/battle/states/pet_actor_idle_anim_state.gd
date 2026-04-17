extends "res://scripts/battle/states/pet_actor_anim_state.gd"


func enter(_prev: RefCounted) -> void:
	var spr: Variant = _host.get("animated_sprite")
	if spr is AnimatedSprite2D:
		var aspr: AnimatedSprite2D = spr
		if aspr.sprite_frames != null and aspr.sprite_frames.has_animation("idle"):
			aspr.play("idle")
