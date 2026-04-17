extends RefCounted
class_name SkillEffect

const DEFENSE_CONSTANT := 60.0
const ATTRIBUTE_ADVANTAGE_MUL := 1.6
const ATTRIBUTE_DISADVANTAGE_MUL := 0.6
const CRITICAL_DAMAGE_MULTIPLIER := 2.2

static func calculate_damage(
	attacker: PetAnimController,
	defender: PetAnimController,
	damage_multiplier: float,
	damage_floor: float,
	weather_damage_mul: float,
	attribute_mul: float,
	attacker_damage_bonus_pct: float = 0.0,
	attacker_crit_rate_flat: float = 0.0,
	defender_damage_reduction_pct: float = 0.0,
	attacker_grid_atk_mul: float = 1.0,
	defender_grid_def_mul: float = 1.0
) -> Dictionary:
	var atk: float = float(attacker.get_attack()) * maxf(attacker_grid_atk_mul, 0.0)
	var defense: float = float(defender.get_defense()) * maxf(defender_grid_def_mul, 0.0)
	var dr_from_def: float = defense / (defense + DEFENSE_CONSTANT)
	var base_damage: float = atk * (1.0 - dr_from_def) * damage_multiplier

	var attr_final := 1.0
	if attribute_mul > 1.001:
		attr_final = ATTRIBUTE_ADVANTAGE_MUL
	elif attribute_mul < 0.999:
		attr_final = ATTRIBUTE_DISADVANTAGE_MUL

	base_damage *= weather_damage_mul * attr_final
	base_damage *= max(0.0, 1.0 + attacker_damage_bonus_pct)
	base_damage *= max(0.0, 1.0 - defender_damage_reduction_pct)

	var crit_rate := clampf(attacker.get_crit_rate(), 0.0, 1.0)
	crit_rate = clampf(crit_rate + attacker_crit_rate_flat, 0.0, 1.0)
	var is_crit: bool = randf() <= crit_rate
	var final_damage: float = maxf(base_damage, damage_floor)
	if is_crit:
		final_damage *= CRITICAL_DAMAGE_MULTIPLIER
	return {
		"damage": final_damage,
		"is_crit": is_crit
	}

static func apply_hit_feedback(
	target: PetAnimController,
	knockback_distance: float,
	knockback_duration_sec: float
) -> void:
	target.play_hit(knockback_distance, knockback_duration_sec)

static func try_interrupt_cc(
	source: PetAnimController,
	target: PetAnimController,
	skill_data: Dictionary,
	final_duration_sec: float
) -> bool:
	var tags: Array = skill_data.get("tags", [])
	var is_cc: bool = tags.has("cc")
	if not is_cc:
		return false

	target.force_interrupt()
	if source.has_node("/root/BattleSignals"):
		var battle_bus: Node = source.get_node("/root/BattleSignals")
		battle_bus.emit_signal(
			"cc_interrupt_applied",
			source.actor_id,
			target.actor_id,
			String(skill_data.get("debuff", {}).get("type", "cc")),
			final_duration_sec
		)
	return true
