extends "res://scripts/battle/states/pet_actor_anim_state.gd"


func enter(_prev: RefCounted) -> void:
	var spr: Variant = _host.get("animated_sprite")
	if spr is AnimatedSprite2D:
		var aspr: AnimatedSprite2D = spr
		if bool(_host.call("has_animation_for_actor", "attack")):
			aspr.play("attack")
	var normal_attack: Dictionary = {}
	var raw_na: Variant = _host.call("get_normal_attack")
	if raw_na is Dictionary:
		normal_attack = raw_na as Dictionary
	var range_type: String = String(normal_attack.get("range_type", "melee"))
	if range_type == "melee":
		_host.call("run_melee_attack_motion", _host.call("consume_pending_attack_target"), _host.call("consume_pending_dash_sec"))
	else:
		_host.call("run_ranged_attack_motion", _host.call("consume_pending_dash_sec"))


func exit(_next: RefCounted) -> void:
	pass
