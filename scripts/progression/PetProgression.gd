extends RefCounted

## 寵物戰鬥等級／經驗與關卡池分配（對齊 DESIGN_BIBLE §9.8）
## 以 preload 引用本腳本，勿依賴 class_name（須早於 Autoload 解析）

const MAX_PET_LEVEL: int = 50

## 戰鬥向 HP／攻／防 星級倍率（與原 `EvolutionManager.star_growth_multipliers` 一致；唯一數值表）
const STAR_BATTLE_TIER_MULT: Dictionary = {
	1: {"hp": 1.0, "atk": 1.0, "def": 1.0},
	2: {"hp": 1.12, "atk": 1.12, "def": 1.08},
	3: {"hp": 1.25, "atk": 1.25, "def": 1.16},
	4: {"hp": 1.42, "atk": 1.42, "def": 1.24},
	5: {"hp": 1.62, "atk": 1.62, "def": 1.34}
}

## 每升 1 級，HP／攻／防 在星級倍率之上再乘 (1 + LEVEL_STAT_PER_STEP)（1 級為基準）
const LEVEL_STAT_PER_STEP: float = 0.008


static func get_star_battle_multiplier(star: int) -> Dictionary:
	var s: int = clampi(star, 1, 5)
	return STAR_BATTLE_TIER_MULT.get(s, STAR_BATTLE_TIER_MULT[1]).duplicate(true)


static func pet_level_stat_multiplier(level: int) -> float:
	var lv: int = clampi(level, 1, MAX_PET_LEVEL)
	return 1.0 + float(lv - 1) * LEVEL_STAT_PER_STEP


static func apply_star_and_level_to_stats(base_stats: Dictionary, star: int, level: int) -> Dictionary:
	var sm: Dictionary = get_star_battle_multiplier(star)
	var lm: float = pet_level_stat_multiplier(level)
	var out: Dictionary = base_stats.duplicate(true)
	for k in ["hp", "atk", "def"]:
		var v: float = float(out.get(k, 0))
		out[k] = int(round(v * float(sm.get(k, 1.0)) * lm))
	return out


static func battle_bonus_summary_line(star: int, level: int) -> String:
	var sm: Dictionary = get_star_battle_multiplier(star)
	var lm: float = pet_level_stat_multiplier(level)
	var hp_pct: int = int(round((float(sm.get("hp", 1.0)) * lm - 1.0) * 100.0))
	return "戰鬥屬性（HP／攻／防）：相對 ★1／Lv1 約 %+d%%（已含星級與等級）" % hp_pct


static func _emit_pet_level_changed(instance_id: String, from_level: int, to_level: int) -> void:
	if instance_id.is_empty():
		return
	var tree: SceneTree = Engine.get_main_loop() as SceneTree
	if tree == null or tree.root == null:
		return
	var bus: Node = tree.root.get_node_or_null("/root/ProgressionSignals")
	if bus != null and bus.has_signal("pet_level_changed"):
		bus.emit_signal("pet_level_changed", instance_id, from_level, to_level)


static func exp_required_to_next_pet_level(current_level: int) -> int:
	if current_level < 1:
		return exp_required_to_next_pet_level(1)
	if current_level >= MAX_PET_LEVEL:
		return 0
	return 48 + current_level * 4


static func split_pet_battle_exp_pool(total: int, roster_by_id: Dictionary, deployed_instance_ids: Array) -> Dictionary:
	var grants: Dictionary = {}
	if total <= 0 or deployed_instance_ids.is_empty():
		return grants
	var eligible: Array[String] = []
	for instance_id_variant in deployed_instance_ids:
		var instance_id := String(instance_id_variant).strip_edges()
		if instance_id.is_empty():
			continue
		var entry: Variant = roster_by_id.get(instance_id, null)
		if entry == null or entry is not Dictionary:
			continue
		var lv: int = clampi(int((entry as Dictionary).get("pet_level", 1)), 1, MAX_PET_LEVEL)
		if lv >= MAX_PET_LEVEL:
			continue
		eligible.append(instance_id)
	if eligible.is_empty():
		return grants
	var each: int = floori(float(total) / float(eligible.size()))
	if each <= 0:
		return grants
	for instance_id in eligible:
		grants[instance_id] = each
	return grants


static func add_pet_battle_exp_to_entry(entry: Dictionary, gain: int) -> Dictionary:
	var level: int = clampi(int(entry.get("pet_level", 1)), 1, MAX_PET_LEVEL)
	var cur_pet_exp: int = maxi(0, int(entry.get("pet_exp", 0)))
	if gain <= 0 or level >= MAX_PET_LEVEL:
		entry["pet_level"] = level
		entry["pet_exp"] = cur_pet_exp
		return entry
	var remaining: int = gain
	while remaining > 0 and level < MAX_PET_LEVEL:
		var need: int = exp_required_to_next_pet_level(level)
		var room: int = need - cur_pet_exp
		if room <= 0:
			level += 1
			cur_pet_exp = 0
			continue
		if remaining < room:
			cur_pet_exp += remaining
			remaining = 0
		else:
			remaining -= room
			level += 1
			cur_pet_exp = 0
	entry["pet_level"] = level
	entry["pet_exp"] = cur_pet_exp
	return entry


const MAX_ACCOUNT_LEVEL: int = 99


static func account_exp_to_next_level(current_level: int) -> int:
	if current_level < 1:
		return account_exp_to_next_level(1)
	if current_level >= MAX_ACCOUNT_LEVEL:
		return 0
	return 80 + current_level * 10


static func max_stamina_for_account_level(account_level: int) -> int:
	var lv: int = clampi(account_level, 1, MAX_ACCOUNT_LEVEL)
	return 45 + (lv - 1)


static func add_account_exp(save_manager: Node, gain: int) -> void:
	if save_manager == null or not save_manager.has_method("get_account_progress") or not save_manager.has_method("set_account_progress"):
		return
	if gain <= 0:
		return
	var prog: Dictionary = save_manager.call("get_account_progress") as Dictionary
	var level: int = clampi(int(prog.get("account_level", 1)), 1, MAX_ACCOUNT_LEVEL)
	var cur_account_exp: int = maxi(0, int(prog.get("account_exp", 0)))
	var remaining: int = gain
	while remaining > 0 and level < MAX_ACCOUNT_LEVEL:
		var need: int = account_exp_to_next_level(level)
		var room: int = need - cur_account_exp
		if room <= 0:
			level += 1
			cur_account_exp = 0
			continue
		if remaining < room:
			cur_account_exp += remaining
			remaining = 0
		else:
			remaining -= room
			level += 1
			cur_account_exp = 0
	save_manager.call("set_account_progress", level, cur_account_exp)
	_refresh_stamina_max(save_manager)


static func _refresh_stamina_max(save_manager: Node) -> void:
	var tree: SceneTree = Engine.get_main_loop() as SceneTree
	if tree == null or tree.root == null:
		return
	var stamina: Node = tree.root.get_node_or_null("/root/StaminaManager")
	if stamina == null or not save_manager.has_method("get_stamina_snapshot"):
		return
	var snap: Dictionary = save_manager.call("get_stamina_snapshot") as Dictionary
	if stamina.has_method("refresh_max_from_save_snapshot"):
		stamina.call("refresh_max_from_save_snapshot", snap)


static func _pet_display_name_from_entry(entry: Dictionary) -> String:
	var form_id: String = String(entry.get("form_id", ""))
	if form_id.is_empty():
		return String(entry.get("instance_id", ""))
	var path := "res://data/pets/%s.tres" % form_id
	if not ResourceLoader.exists(path):
		return form_id
	var pr: Resource = load(path)
	if pr is PetResource:
		var pn: String = (pr as PetResource).display_name
		if not pn.is_empty():
			return pn
	return form_id


## 不寫檔；與 apply_stage_progression 使用相同分配規則，供結算 UI 顯示
static func compute_clear_summary(
	save_manager: Node,
	stage_res: Resource,
	deployed_instance_ids: Array,
	run_count: int = 1
) -> Dictionary:
	var out: Dictionary = {
		"pet_exp_lines": PackedStringArray(),
		"account_exp": 0,
		"pet_pool_note": ""
	}
	if save_manager == null or stage_res == null:
		return out
	var runs: int = maxi(run_count, 1)
	var account_each: int = int(stage_res.account_exp_on_clear) * runs
	out["account_exp"] = account_each
	var pet_total: int = int(stage_res.pet_battle_exp_total) * runs
	if pet_total <= 0:
		return out
	if not save_manager.has_method("get_pet_roster"):
		return out
	var roster: Array = save_manager.call("get_pet_roster") as Array
	var by_id: Dictionary = {}
	for e in roster:
		if e is Dictionary:
			var d: Dictionary = (e as Dictionary).duplicate(true)
			by_id[String(d.get("instance_id", ""))] = d
	var grants: Dictionary = split_pet_battle_exp_pool(pet_total, by_id, deployed_instance_ids)
	var lines: PackedStringArray = PackedStringArray()
	if grants.is_empty():
		if pet_total > 0:
			out["pet_pool_note"] = "寵物戰鬥經驗：本關無可分配（出戰寵物均已滿級或無有效編隊）"
	else:
		for instance_id in grants.keys():
			var g: int = int(grants[instance_id])
			if g <= 0:
				continue
			var ent: Variant = by_id.get(instance_id, null)
			var label: String = String(instance_id)
			if ent is Dictionary:
				label = _pet_display_name_from_entry(ent as Dictionary)
			lines.append("%s  +%d 戰鬥經驗" % [label, g])
	out["pet_exp_lines"] = lines
	return out


static func apply_stage_progression(
	save_manager: Node,
	_stage_id: String,
	stage_res: Resource,
	deployed_instance_ids: Array,
	run_count: int = 1
) -> void:
	if save_manager == null or stage_res == null:
		return
	var runs: int = maxi(run_count, 1)
	var pet_total: int = int(stage_res.pet_battle_exp_total) * runs
	var account_each: int = int(stage_res.account_exp_on_clear) * runs
	if pet_total <= 0 and account_each <= 0:
		return
	if not save_manager.has_method("get_pet_roster") or not save_manager.has_method("set_pet_roster"):
		return
	var roster: Array = save_manager.call("get_pet_roster") as Array
	var by_id: Dictionary = {}
	for e in roster:
		if e is Dictionary:
			var d: Dictionary = (e as Dictionary).duplicate(true)
			by_id[String(d.get("instance_id", ""))] = d
	var grants: Dictionary = split_pet_battle_exp_pool(pet_total, by_id, deployed_instance_ids)
	for instance_id in grants.keys():
		var g: int = int(grants[instance_id])
		if g <= 0:
			continue
		var entry: Variant = by_id.get(instance_id, null)
		if entry == null or entry is not Dictionary:
			continue
		var entry_dict: Dictionary = entry as Dictionary
		var old_lv: int = clampi(int(entry_dict.get("pet_level", 1)), 1, MAX_PET_LEVEL)
		add_pet_battle_exp_to_entry(entry_dict, g)
		var new_lv: int = clampi(int(entry_dict.get("pet_level", 1)), 1, MAX_PET_LEVEL)
		if new_lv != old_lv:
			_emit_pet_level_changed(String(instance_id), old_lv, new_lv)
	for i in range(roster.size()):
		if roster[i] is not Dictionary:
			continue
		var inst: String = String((roster[i] as Dictionary).get("instance_id", ""))
		if inst.is_empty():
			continue
		if by_id.has(inst):
			roster[i] = by_id[inst]
	save_manager.call("set_pet_roster", roster)
	if account_each > 0:
		add_account_exp(save_manager, account_each)
