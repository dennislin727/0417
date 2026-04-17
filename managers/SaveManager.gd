extends Node

const _PetProgression := preload("res://scripts/progression/PetProgression.gd")

const SAVE_PATH := "user://save_data.cfg"
const SETTINGS_PATH := "user://settings.cfg"
const STAGE_STARS_PREFIX := "stars_"
const STAGE_CLEAR_PREFIX := "cleared_"
## 家園展示寵物固定槽位數（含空位，以空字串保留陣型）。
const HOMESTEAD_DISPLAY_SLOT_COUNT := 5

var _save_file := ConfigFile.new()
var _settings_file := ConfigFile.new()

func _ready() -> void:
	apply_autoload_bootstrap()

func apply_autoload_bootstrap() -> void:
	load_or_create()
	_connect_signal_bus()

func load_or_create() -> void:
	var save_err = _save_file.load(SAVE_PATH)
	if save_err != OK:
		_build_default_save()
		_write_save()
	_migrate_save_if_needed()

	var settings_err = _settings_file.load(SETTINGS_PATH)
	if settings_err != OK:
		_build_default_settings()
		_write_settings()

func has_save_data() -> bool:
	return FileAccess.file_exists(SAVE_PATH)

func get_stamina_snapshot() -> Dictionary:
	var account_level: int = clampi(int(_save_file.get_value("player", "account_level", 1)), 1, 99)
	var max_stamina: int = _PetProgression.max_stamina_for_account_level(account_level)
	var current: int = int(_save_file.get_value("stamina", "current", max_stamina))
	current = clampi(current, 0, max_stamina)
	return {
		"current_stamina": current,
		"max_stamina": max_stamina,
		"recover_interval_sec": int(_save_file.get_value("stamina", "recover_interval_sec", 300)),
		"last_recover_unix": int(_save_file.get_value("stamina", "last_recover_unix", Time.get_unix_time_from_system()))
	}

func set_stamina_snapshot(snapshot: Dictionary) -> void:
	var max_stamina: int = int(snapshot.get("max_stamina", 45))
	var current: int = clampi(int(snapshot.get("current_stamina", max_stamina)), 0, max_stamina)
	_save_file.set_value("stamina", "current", current)
	_save_file.set_value("stamina", "max", max_stamina)
	_save_file.set_value("stamina", "recover_interval_sec", int(snapshot.get("recover_interval_sec", 300)))
	_save_file.set_value("stamina", "last_recover_unix", int(snapshot.get("last_recover_unix", Time.get_unix_time_from_system())))

func request_save_stamina_snapshot(snapshot: Dictionary, reason: String = "stamina_update") -> bool:
	set_stamina_snapshot(snapshot)
	return save_now(reason)

func get_stage_stars(stage_id: String) -> int:
	return int(_save_file.get_value("stage_progress", STAGE_STARS_PREFIX + stage_id, 0))

func is_stage_three_starred(stage_id: String) -> bool:
	return get_stage_stars(stage_id) >= 3

func is_stage_cleared(stage_id: String) -> bool:
	return bool(_save_file.get_value("stage_progress", STAGE_CLEAR_PREFIX + stage_id, false))

func record_stage_result(stage_id: String, stars: int, is_clear: bool) -> void:
	_save_file.set_value("stage_progress", STAGE_STARS_PREFIX + stage_id, clampi(stars, 0, 3))
	_save_file.set_value("stage_progress", STAGE_CLEAR_PREFIX + stage_id, is_clear)

func set_inventory_item(item_id: String, amount: int) -> void:
	_save_file.set_value("inventory", item_id, max(amount, 0))

func get_inventory_item(item_id: String) -> int:
	return int(_save_file.get_value("inventory", item_id, 0))

func get_all_inventory() -> Dictionary:
	var out := {}
	if not _save_file.has_section("inventory"):
		return out
	for key in _save_file.get_section_keys("inventory"):
		out[key] = int(_save_file.get_value("inventory", key, 0))
	return out

func get_currency(currency_id: String, default_value: int = 0) -> int:
	return int(_save_file.get_value("player", currency_id, default_value))

func set_currency(currency_id: String, value: int) -> void:
	var normalized: int = maxi(value, 0)
	_save_file.set_value("player", currency_id, normalized)
	if has_node("/root/EconomySignals"):
		get_node("/root/EconomySignals").emit_signal("currency_changed", currency_id, normalized)

func add_currency(currency_id: String, amount: int) -> int:
	var current: int = get_currency(currency_id, 0)
	var updated: int = maxi(current + amount, 0)
	set_currency(currency_id, updated)
	return updated

func get_farm_slots() -> Array[Dictionary]:
	var slots: Variant = _save_file.get_value("farm", "slots", [])
	var out: Array[Dictionary] = []
	for slot_data in slots:
		if slot_data is Dictionary:
			out.append(slot_data)
	return out

func set_farm_slots(slots: Array[Dictionary]) -> void:
	_save_file.set_value("farm", "slots", slots)

func get_shop_unlocks() -> PackedStringArray:
	var unlocks: Variant = _save_file.get_value("shops", "recipe_unlocks", PackedStringArray())
	if unlocks is PackedStringArray:
		return unlocks
	if unlocks is Array:
		return PackedStringArray(unlocks)
	return PackedStringArray()

func set_shop_unlocks(unlocks: PackedStringArray) -> void:
	_save_file.set_value("shops", "recipe_unlocks", unlocks)


func get_homestead_display_slots() -> Array[String]:
	var raw: Variant = _save_file.get_value("homestead", "display_slots", [])
	var tmp: Array[String] = []
	if raw is PackedStringArray:
		for i in range(raw.size()):
			tmp.append(String(raw[i]).strip_edges())
	elif raw is Array:
		for id in raw:
			tmp.append(String(id).strip_edges())
	var out: Array[String] = []
	for i in range(HOMESTEAD_DISPLAY_SLOT_COUNT):
		if i < tmp.size():
			out.append(tmp[i])
		else:
			out.append("")
	return out


func set_homestead_display_slots(instance_ids: Array[String]) -> void:
	# 固定長度、可含空字串，以保留家園展示槽位與陣型（舊存檔緊湊列表會由 get 端補空位）。
	var packed := PackedStringArray()
	for i in range(HOMESTEAD_DISPLAY_SLOT_COUNT):
		var s := ""
		if i < instance_ids.size():
			s = String(instance_ids[i]).strip_edges()
		packed.append(s)
	_save_file.set_value("homestead", "display_slots", packed)


func get_battle_party_order() -> PackedStringArray:
	var raw: Variant = _save_file.get_value("player", "battle_party_order", PackedStringArray())
	var base: PackedStringArray = PackedStringArray()
	if raw is PackedStringArray and raw.size() > 0:
		for i in range(raw.size()):
			base.append(String(raw[i]))
	else:
		base = _infer_default_battle_party_order()
	while base.size() < 3:
		base.append("")
	if base.size() > 3:
		return PackedStringArray([base[0], base[1], base[2]])
	return base


func set_battle_party_order(order: PackedStringArray) -> void:
	var out := PackedStringArray()
	for i in range(3):
		if i < order.size():
			out.append(String(order[i]).strip_edges())
		else:
			out.append("")
	_save_file.set_value("player", "battle_party_order", out)


func get_battle_elixir_loadout() -> PackedStringArray:
	var raw: Variant = _save_file.get_value("player", "battle_elixir_loadout", PackedStringArray(["", ""]))
	var out := PackedStringArray()
	if raw is PackedStringArray:
		for i in range(mini(2, raw.size())):
			out.append(String(raw[i]).strip_edges())
	elif raw is Array:
		for i in range(mini(2, (raw as Array).size())):
			out.append(String((raw as Array)[i]).strip_edges())
	while out.size() < 2:
		out.append("")
	return out


func set_battle_elixir_loadout(loadout: PackedStringArray) -> void:
	var out := PackedStringArray()
	for i in range(2):
		if i < loadout.size():
			out.append(String(loadout[i]).strip_edges())
		else:
			out.append("")
	_save_file.set_value("player", "battle_elixir_loadout", out)


func _infer_default_battle_party_order() -> PackedStringArray:
	var preferred := PackedStringArray(["pet_party_1", "pet_party_2", "pet_party_3"])
	var ok := true
	for id in preferred:
		if not _save_file.has_section_key("pets", String(id)):
			ok = false
			break
	if ok:
		return preferred
	var roster := get_pet_roster()
	var out := PackedStringArray()
	for i in range(mini(3, roster.size())):
		out.append(String(roster[i].get("instance_id", "")))
	while out.size() < 3:
		out.append("")
	return out


func get_account_progress() -> Dictionary:
	return {
		"account_level": clampi(int(_save_file.get_value("player", "account_level", 1)), 1, 99),
		"account_exp": maxi(0, int(_save_file.get_value("player", "account_exp", 0)))
	}


func set_account_progress(account_level: int, account_exp: int) -> void:
	_save_file.set_value("player", "account_level", clampi(account_level, 1, 99))
	_save_file.set_value("player", "account_exp", maxi(0, account_exp))


func set_npc_outfit_item(npc_id: String, item_id: String) -> void:
	_save_file.set_value("npcs", "outfit_%s" % npc_id, item_id)


func get_npc_outfit_item(npc_id: String) -> String:
	return String(_save_file.get_value("npcs", "outfit_%s" % npc_id, ""))

func set_tutorial_completed(tutorial_id: String, completed: bool) -> void:
	_save_file.set_value("tutorial", tutorial_id, completed)

func is_tutorial_completed(tutorial_id: String) -> bool:
	return bool(_save_file.get_value("tutorial", tutorial_id, false))

func clear_tutorial_progress() -> void:
	_save_file.erase_section("tutorial")

func save_now(reason: String = "manual") -> bool:
	var ok := _write_save()
	if has_node("/root/SignalBus"):
		var signal_bus := get_node("/root/SignalBus")
		signal_bus.emit_signal("save_completed", reason, ok)
	return ok

func request_save(reason: String) -> void:
	# 對外統一入口，內部仍由 SaveManager 執行寫入。
	save_now(reason)

func request_save_stage_result(stage_id: String, stars: int, is_clear: bool) -> bool:
	record_stage_result(stage_id, stars, is_clear)
	return save_now("stage_result")

func get_pet_roster() -> Array[Dictionary]:
	var out: Array[Dictionary] = []
	if not _save_file.has_section("pets"):
		return out
	for key in _save_file.get_section_keys("pets"):
		var raw_entry: Variant = _save_file.get_value("pets", key, {})
		if raw_entry is Dictionary:
			out.append({
				"instance_id": String(raw_entry.get("instance_id", key)),
				"form_id": String(raw_entry.get("form_id", "")),
				"star_level": clampi(int(raw_entry.get("star_level", 1)), 1, 5),
				"essence_item_id": String(raw_entry.get("essence_item_id", "")),
				"pet_level": clampi(int(raw_entry.get("pet_level", 1)), 1, _PetProgression.MAX_PET_LEVEL),
				"pet_exp": maxi(0, int(raw_entry.get("pet_exp", 0)))
			})
		elif raw_entry is String:
			# 舊存檔相容：舊格式僅存 form_id 字串。
			out.append({
				"instance_id": String(key),
				"form_id": String(raw_entry),
				"star_level": 1,
				"essence_item_id": "",
				"pet_level": 1,
				"pet_exp": 0
			})
	return out

func set_pet_roster(roster: Array[Dictionary]) -> void:
	_save_file.erase_section("pets")
	for entry in roster:
		var instance_id = String(entry.get("instance_id", ""))
		if instance_id.is_empty():
			continue
		_save_file.set_value("pets", instance_id, {
			"instance_id": instance_id,
			"form_id": String(entry.get("form_id", "")),
			"star_level": clampi(int(entry.get("star_level", 1)), 1, 5),
			"essence_item_id": String(entry.get("essence_item_id", "")),
			"pet_level": clampi(int(entry.get("pet_level", 1)), 1, _PetProgression.MAX_PET_LEVEL),
			"pet_exp": maxi(0, int(entry.get("pet_exp", 0)))
		})

func upsert_pet_entry(instance_id: String, form_id: String, star_level: int, essence_item_id: String = "") -> void:
	if instance_id.is_empty():
		return
	var existing: Dictionary = {}
	if _save_file.has_section_key("pets", instance_id):
		var raw_existing: Variant = _save_file.get_value("pets", instance_id, {})
		if raw_existing is Dictionary:
			existing = (raw_existing as Dictionary).duplicate(true)
	var pet_level: int = clampi(int(existing.get("pet_level", 1)), 1, _PetProgression.MAX_PET_LEVEL)
	var pet_exp: int = maxi(0, int(existing.get("pet_exp", 0)))
	_save_file.set_value("pets", instance_id, {
		"instance_id": instance_id,
		"form_id": form_id,
		"star_level": clampi(star_level, 1, 5),
		"essence_item_id": essence_item_id,
		"pet_level": pet_level,
		"pet_exp": pet_exp
	})

func request_save_evolution(pet_instance_id: String, to_form_id: String, star_level: int = 1, essence_item_id: String = "") -> bool:
	upsert_pet_entry(pet_instance_id, to_form_id, star_level, essence_item_id)
	return save_now("pet_evolution")

func request_save_pet_roster(roster: Array[Dictionary], reason: String = "pet_roster_update") -> bool:
	set_pet_roster(roster)
	return save_now(reason)

func request_save_farm_harvest(slot_id: String, item_id: String, amount: int) -> bool:
	_save_file.set_value("farm", slot_id, {"item_id": item_id, "amount": amount, "at": Time.get_unix_time_from_system()})
	return save_now("farm_harvest")

func request_save_quest_completion(quest_id: String) -> bool:
	_save_file.set_value("quests", quest_id, "completed")
	return save_now("quest_completed")

func get_setting(key: String, default_value: Variant = null) -> Variant:
	return _settings_file.get_value("settings", key, default_value)

func set_setting(key: String, value: Variant) -> void:
	_settings_file.set_value("settings", key, value)
	_write_settings()
	if has_node("/root/SignalBus"):
		var signal_bus := get_node("/root/SignalBus")
		signal_bus.emit_signal("settings_changed", key, value)

func _build_default_save() -> void:
	_save_file.set_value("meta", "created_unix", Time.get_unix_time_from_system())
	_save_file.set_value("meta", "schema_version", 6)
	_save_file.set_value("player", "gold", 0)
	_save_file.set_value("player", "account_level", 1)
	_save_file.set_value("player", "account_exp", 0)
	_save_file.set_value(
		"player",
		"battle_party_order",
		PackedStringArray(["pet_party_1", "pet_party_2", "pet_party_3"])
	)
	_save_file.set_value("player", "battle_elixir_loadout", PackedStringArray(["", ""]))
	_save_file.set_value("stamina", "current", 45)
	_save_file.set_value("stamina", "max", 45)
	_save_file.set_value("stamina", "recover_interval_sec", 300)
	_save_file.set_value("stamina", "last_recover_unix", Time.get_unix_time_from_system())
	_save_file.set_value("pets", "pet_party_1", {
		"instance_id": "pet_party_1",
		"form_id": "squirrel/pet_squirrel_001",
		"star_level": 1,
		"essence_item_id": "pet_essence_squirrel_001",
		"pet_level": 1,
		"pet_exp": 0
	})
	_save_file.set_value("pets", "pet_party_2", {
		"instance_id": "pet_party_2",
		"form_id": "bat/pet_bat_001",
		"star_level": 1,
		"essence_item_id": "pet_essence_bat_001",
		"pet_level": 1,
		"pet_exp": 0
	})
	_save_file.set_value("pets", "pet_party_3", {
		"instance_id": "pet_party_3",
		"form_id": "beetle/pet_beetle_001",
		"star_level": 1,
		"essence_item_id": "pet_essence_beetle_001",
		"pet_level": 1,
		"pet_exp": 0
	})
	_save_file.set_value("farm", "slots", [])
	_save_file.set_value("shops", "recipe_unlocks", PackedStringArray())
	# 新手可直接種田／一般欄有收成圖示（不依賴編輯器場景上的 demo 旗標）
	_save_file.set_value("inventory", "seed_ice_flower", 25)
	_save_file.set_value("inventory", "seed_honey_bloom", 25)
	_save_file.set_value("inventory", "seed_golden_wheat", 25)
	_save_file.set_value("inventory", "honey_bloom", 20)

func _build_default_settings() -> void:
	_settings_file.set_value("settings", "bgm", 80)
	_settings_file.set_value("settings", "sfx", 80)
	_settings_file.set_value("settings", "language", "zh_TW")
	_settings_file.set_value("settings", "push_enabled", true)

func reset_to_default_settings() -> void:
	_settings_file = ConfigFile.new()
	_build_default_settings()
	_write_settings()

func delete_all_save_data() -> bool:
	_save_file = ConfigFile.new()
	_build_default_save()
	return _write_save()

func _write_save() -> bool:
	return _save_file.save(SAVE_PATH) == OK

func _write_settings() -> bool:
	return _settings_file.save(SETTINGS_PATH) == OK

func _on_save_requested(reason: String) -> void:
	save_now(reason)

func _connect_signal_bus() -> void:
	if not has_node("/root/SignalBus"):
		return
	var signal_bus: Node = get_node("/root/SignalBus")
	if not signal_bus.save_requested.is_connected(_on_save_requested):
		signal_bus.save_requested.connect(_on_save_requested)

func _migrate_save_if_needed() -> void:
	var schema_version := int(_save_file.get_value("meta", "schema_version", 1))
	if schema_version < 2:
		_migrate_to_schema_2()
		schema_version = int(_save_file.get_value("meta", "schema_version", 1))
	if schema_version < 3:
		_migrate_to_schema_3()
		schema_version = int(_save_file.get_value("meta", "schema_version", 1))
	if schema_version < 4:
		_migrate_to_schema_4()
		schema_version = int(_save_file.get_value("meta", "schema_version", 1))
	if schema_version < 5:
		_migrate_to_schema_5()
		schema_version = int(_save_file.get_value("meta", "schema_version", 1))
	if schema_version < 6:
		_migrate_to_schema_6()
	var touched_defaults: bool = false
	if not _save_file.has_section_key("player", "battle_elixir_loadout"):
		_save_file.set_value("player", "battle_elixir_loadout", PackedStringArray(["", ""]))
		touched_defaults = true
	if touched_defaults:
		_write_save()


func _migrate_to_schema_2() -> void:
	var migrated_roster: Array[Dictionary] = []
	var has_legacy := false
	if _save_file.has_section("pets"):
		for key in _save_file.get_section_keys("pets"):
			var raw_entry: Variant = _save_file.get_value("pets", key, {})
			if raw_entry is Dictionary:
				migrated_roster.append({
					"instance_id": String(raw_entry.get("instance_id", key)),
					"form_id": String(raw_entry.get("form_id", "")),
					"star_level": clampi(int(raw_entry.get("star_level", 1)), 1, 5),
					"essence_item_id": String(raw_entry.get("essence_item_id", _infer_essence_from_form(String(raw_entry.get("form_id", "")))))
				})
			elif raw_entry is String:
				has_legacy = true
				var legacy_form_id := String(raw_entry)
				migrated_roster.append({
					"instance_id": String(key),
					"form_id": legacy_form_id,
					"star_level": 1,
					"essence_item_id": _infer_essence_from_form(legacy_form_id)
				})

	if not migrated_roster.is_empty():
		set_pet_roster(migrated_roster)
	_save_file.set_value("meta", "schema_version", 2)
	if has_legacy:
		_save_file.set_value("meta", "last_migration_note", "pets_string_to_dict")
	_write_save()


func _migrate_to_schema_3() -> void:
	if _save_file.has_section("pets"):
		for key in _save_file.get_section_keys("pets"):
			var raw_entry: Variant = _save_file.get_value("pets", key, {})
			if raw_entry is not Dictionary:
				continue
			var d: Dictionary = (raw_entry as Dictionary).duplicate(true)
			if not d.has("pet_level"):
				d["pet_level"] = 1
			if not d.has("pet_exp"):
				d["pet_exp"] = 0
			_save_file.set_value("pets", key, d)

	if not _save_file.has_section_key("player", "account_level"):
		_save_file.set_value("player", "account_level", 1)
	if not _save_file.has_section_key("player", "account_exp"):
		_save_file.set_value("player", "account_exp", 0)

	var raw_order: Variant = _save_file.get_value("player", "battle_party_order", PackedStringArray())
	var need_order := true
	if raw_order is PackedStringArray and raw_order.size() > 0:
		need_order = false
	if need_order:
		_save_file.set_value("player", "battle_party_order", _infer_default_battle_party_order())

	_save_file.set_value("meta", "schema_version", 3)
	_save_file.set_value("meta", "last_migration_note", "pet_level_account_exp_party_order")
	_write_save()


func _migrate_to_schema_4() -> void:
	if _save_file.has_section("pets"):
		for key in _save_file.get_section_keys("pets"):
			var raw_entry: Variant = _save_file.get_value("pets", key, {})
			if raw_entry is not Dictionary:
				continue
			var d: Dictionary = (raw_entry as Dictionary).duplicate(true)
			var form_id: String = String(d.get("form_id", ""))
			if not form_id.is_empty():
				d["essence_item_id"] = _infer_essence_from_form(form_id)
			_save_file.set_value("pets", key, d)
	_save_file.set_value("meta", "schema_version", 4)
	_save_file.set_value("meta", "last_migration_note", "pet_star_essence_from_resource")
	_write_save()


## 舊的 attribute-based form_id 對應到新的 species/filename 格式
const _FORM_ID_MIGRATION_MAP: Dictionary = {
	"pet_water_001":      "bat/pet_bat_001",
	"pet_water_002":      "bat/pet_bat_002",
	"pet_water_003":      "bat/pet_bat_003",
	"pet_water_boss_001": "bat/pet_bat_boss",
	"pet_fire_001":       "squirrel/pet_squirrel_001",
	"pet_fire_002":       "squirrel/pet_squirrel_002",
	"pet_wood_001":       "beetle/pet_beetle_001",
}

func _migrate_to_schema_5() -> void:
	if _save_file.has_section("pets"):
		for key in _save_file.get_section_keys("pets"):
			var raw: Variant = _save_file.get_value("pets", key, {})
			if raw is not Dictionary:
				continue
			var d: Dictionary = (raw as Dictionary).duplicate(true)
			var old_id: String = String(d.get("form_id", ""))
			if _FORM_ID_MIGRATION_MAP.has(old_id):
				var new_id: String = String(_FORM_ID_MIGRATION_MAP[old_id])
				d["form_id"] = new_id
				d["essence_item_id"] = _infer_essence_from_form(new_id)
				_save_file.set_value("pets", key, d)
	_save_file.set_value("meta", "schema_version", 5)
	_save_file.set_value("meta", "last_migration_note", "pet_form_id_species_paths")
	_write_save()


func _migrate_to_schema_6() -> void:
	# itch/HTML5 舊存檔常缺種子又無法進關；僅在三種起始種子皆無時補發一次
	var seed_sum: int = (
		get_inventory_item("seed_ice_flower")
		+ get_inventory_item("seed_honey_bloom")
		+ get_inventory_item("seed_golden_wheat")
	)
	if seed_sum <= 0:
		set_inventory_item("seed_ice_flower", 25)
		set_inventory_item("seed_honey_bloom", 25)
		set_inventory_item("seed_golden_wheat", 25)
		if get_inventory_item("honey_bloom") <= 0:
			set_inventory_item("honey_bloom", 20)
	_save_file.set_value("meta", "schema_version", 6)
	_save_file.set_value("meta", "last_migration_note", "starter_seeds_web_html5")
	_write_save()


func _infer_essence_from_form(form_id: String) -> String:
	if form_id.is_empty():
		return ""
	var path := "res://data/pets/%s.tres" % form_id
	if ResourceLoader.exists(path):
		var loaded: Resource = load(path)
		if loaded is PetResource:
			var pet: PetResource = loaded as PetResource
			if not pet.star_essence_item_id.is_empty():
				return pet.star_essence_item_id
			if not pet.species.is_empty():
				return "pet_essence_%s_001" % pet.species
	# legacy fallback: "species/pet_species_001" → split by "/" gets species
	var slash_idx := form_id.find("/")
	if slash_idx > 0:
		return "pet_essence_%s_001" % form_id.substr(0, slash_idx)
	var tokens := form_id.split("_")
	if tokens.size() < 2:
		return ""
	return "pet_essence_%s_001" % String(tokens[1])
