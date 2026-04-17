extends Resource
class_name BattleConfigResource

@export var ui_layout: Dictionary = {
	"top_bar_height": 50.0,
	"enemy_zone_height": 160.0,
	"mid_zone_height": 160.0,
	"ally_zone_height": 160.0,
	"bottom_bar_height": 110.0
}

@export var atb_settings: Dictionary = {
	"atb_max": 100.0,
	"default_speed": 10.0
}

@export var battle_rules: Dictionary = {
	"default_damage_floor": 1.0,
	"crit_bounce_duration_sec": 0.3,
	"knockback_duration_sec": 0.2,
	"knockback_distance": 12.0,
	"attribute_advantage_mul": 1.2,
	"attribute_disadvantage_mul": 0.85,
	"default_hit_rate": 1.0
}

@export var ultimate_settings: Dictionary = {
	"pause_sec": 0.5,
	"cut_in_slide_sec": 0.2,
	"cut_in_hold_sec": 0.3
}

@export var weather_modifiers: Dictionary = {
	"sunny": {"fire_damage_mul": 1.1},
	"rainy": {"water_damage_mul": 1.1},
	"night": {"debuff_duration_add_sec": 2.0},
	"foggy": {"hit_rate_mul": 0.85},
	"none": {}
}

@export var projectile_settings: Dictionary = {
	"travel_time_sec": 0.2
}

@export var feedback_settings: Dictionary = {
	"crit_bounce_offset_y": -10.0,
	"loot_lift_offset_y": -16.0
}

@export var animation_settings: Dictionary = {
	"fallback_motion_sec": 0.2,
	"ranged_recoil_distance": 8.0
}

@export var transition_settings: Dictionary = {
	"wave_push_distance_x": -16.0,
	"wave_push_duration_sec": 0.25,
	"announce_hold_sec": 1.0,
	"background_push_distance_x": -24.0,
	"background_push_duration_sec": 0.4,
	"enemy_entry_offset_x": 32.0,
	"enemy_entry_duration_sec": 0.3,
	"enemy_entry_stagger_sec": 0.08
}
