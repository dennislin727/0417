extends "res://scripts/battle/states/pet_actor_anim_state.gd"


func enter(_prev: RefCounted) -> void:
	var spr: Variant = _host.get("animated_sprite")
	if spr is AnimatedSprite2D:
		var aspr: AnimatedSprite2D = spr
		if bool(_host.call("has_animation_for_actor", "hit")):
			aspr.play("hit")
	var knockback_distance: float = float(_host.call("consume_pending_knockback_distance"))
	var knockback_duration_sec: float = float(_host.call("consume_pending_knockback_duration"))
	var retreat := Vector2(knockback_distance, 0.0)
	var team: String = String(_host.get("team"))
	if team == "ally":
		retreat.x *= -1.0
	var tw: Tween = _host.call("create_motion_tween") as Tween
	tw.tween_property(_host, "global_position", _host.global_position + retreat, knockback_duration_sec)
	var origin: Vector2 = _host.call("get_origin_position") as Vector2
	tw.tween_property(_host, "global_position", origin, knockback_duration_sec)
	tw.finished.connect(Callable(_host, "on_hit_motion_finished"))


func exit(_next: RefCounted) -> void:
	pass
