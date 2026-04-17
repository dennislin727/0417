extends Control

const _PetProgression := preload("res://scripts/progression/PetProgression.gd")

signal back_pressed
signal evolution_pressed
signal release_pressed

@export var evolution_manager_path: NodePath = NodePath("../../PetEvolutionManager")

@onready var _back_btn: Button = $VBox/TopBar/BackButton
@onready var _sprite: AnimatedSprite2D = $VBox/HeaderRow/SpriteWrap/AnimatedSprite2D
@onready var _name_label: Label = $VBox/HeaderRow/InfoBlock/NameLabel
@onready var _nick_label: Label = $VBox/HeaderRow/InfoBlock/NicknameLabel
@onready var _exp_bar: Control = $VBox/HeaderRow/InfoBlock/ExpBar
@onready var _star_line: Label = $VBox/HeaderRow/InfoBlock/StarRow/StarLineLabel
@onready var _strengthen_btn: Button = $VBox/HeaderRow/InfoBlock/StarRow/StrengthenButton
@onready var _essence_line: Label = $VBox/HeaderRow/InfoBlock/BattleBonusHint
@onready var _evo_btn: Button = $VBox/EvolutionButton
@onready var _story: Label = $VBox/DetailsScroll/DetailsInner/StoryLabel
@onready var _skills: Label = $VBox/DetailsScroll/DetailsInner/SkillSection
@onready var _release_btn: Button = $VBox/Footer/ReleaseButton
@onready var _confirm_release: ConfirmationDialog = $ConfirmRelease
@onready var _confirm_star: ConfirmationDialog = $ConfirmStarUpgrade
@onready var _star_upgrade_message: AcceptDialog = $StarUpgradeMessage

var _evolution_manager: EvolutionManager
var _current_instance_id: String = ""


func _ready() -> void:
	_evolution_manager = get_node_or_null(evolution_manager_path) as EvolutionManager
	_back_btn.pressed.connect(back_pressed.emit)
	_evo_btn.pressed.connect(_on_evolution_button_pressed)
	_strengthen_btn.pressed.connect(_on_strengthen_pressed)
	_release_btn.pressed.connect(_on_release_pressed)
	_confirm_release.confirmed.connect(_on_release_confirmed)
	_confirm_star.confirmed.connect(_on_star_upgrade_confirmed)
	_bind_progress_signals()


func _bind_progress_signals() -> void:
	if not has_node("/root/ProgressionSignals"):
		return
	var bus: Node = get_node("/root/ProgressionSignals")
	if bus.has_signal("pet_star_upgraded") and not bus.pet_star_upgraded.is_connected(_on_bus_pet_progress):
		bus.pet_star_upgraded.connect(_on_bus_pet_progress)
	if bus.has_signal("pet_level_changed") and not bus.pet_level_changed.is_connected(_on_bus_pet_progress):
		bus.pet_level_changed.connect(_on_bus_pet_progress)
	if bus.has_signal("pet_evolved") and not bus.pet_evolved.is_connected(_on_bus_pet_evolved):
		bus.pet_evolved.connect(_on_bus_pet_evolved)


func _on_bus_pet_progress(instance_id: String, _a: int, _b: int) -> void:
	if _current_instance_id.is_empty() or instance_id != _current_instance_id:
		return
	refresh(_current_instance_id)


func _on_bus_pet_evolved(instance_id: String, _from_form_id: String, _to_form_id: String, _is_special: bool) -> void:
	if _current_instance_id.is_empty() or instance_id != _current_instance_id:
		return
	refresh(_current_instance_id)


func refresh(instance_id: String) -> void:
	_current_instance_id = instance_id
	if instance_id.is_empty():
		return
	var entry: Dictionary = _find_roster_entry(instance_id)
	if entry.is_empty():
		return
	var form_id: String = String(entry.get("form_id", ""))
	var star: int = clampi(int(entry.get("star_level", 1)), 1, 5)
	var pet_level: int = clampi(int(entry.get("pet_level", 1)), 1, _PetProgression.MAX_PET_LEVEL)
	var pet_exp: int = maxi(0, int(entry.get("pet_exp", 0)))
	var pet: PetResource = _load_pet_resource(form_id)
	_name_label.text = pet.display_name if pet != null and not pet.display_name.is_empty() else form_id
	_nick_label.text = "Lv.%d（暱稱之後開放）" % pet_level
	_star_line.text = "星級：★%d" % star

	var essence_id := _resolve_star_essence_item_id(entry, pet, form_id)
	var have := 0
	if SaveManager.has_method("get_inventory_item") and not essence_id.is_empty():
		have = int(SaveManager.get_inventory_item(essence_id))
	var need_next := 0
	if _evolution_manager != null and star < 5:
		need_next = int(_evolution_manager.star_essence_costs.get(star, 0))
	_essence_line.text = _format_essence_line(_item_display_name(essence_id), have, star, need_next)

	_strengthen_btn.visible = star < 5
	var can_open_confirm := _evolution_manager != null and not essence_id.is_empty() and star < 5 and need_next > 0
	_strengthen_btn.disabled = not can_open_confirm

	if _exp_bar.has_method("set_pet_level_progress"):
		var need := _PetProgression.exp_required_to_next_pet_level(pet_level)
		_exp_bar.call("set_pet_level_progress", pet_level, pet_exp, need)
	elif _exp_bar.has_method("set_star_level"):
		_exp_bar.call("set_star_level", star)
	var is_final: bool = false
	if pet != null:
		is_final = pet.is_final_form
	if _evolution_manager == null:
		_evo_btn.visible = false
	else:
		_evo_btn.visible = not is_final
		_evo_btn.disabled = false
		_evo_btn.text = "進化預覽"
	_setup_sprite(pet)
	_story.text = _build_story_text(pet)
	_skills.text = _build_skills_text(pet)


func _resolve_star_essence_item_id(entry: Dictionary, pet: PetResource, form_id: String) -> String:
	if pet != null and not pet.star_essence_item_id.is_empty():
		return pet.star_essence_item_id
	var from_save: String = String(entry.get("essence_item_id", ""))
	if not from_save.is_empty():
		return from_save
	if form_id.is_empty():
		return ""
	var tokens := form_id.split("_")
	if tokens.size() < 2:
		return ""
	return "pet_essence_%s_001" % String(tokens[1])


func _item_display_name(item_id: String) -> String:
	if item_id.is_empty():
		return "精華"
	var ir: ItemResource = ItemDataHelper.load_item_by_id(item_id)
	if ir != null and not ir.display_name.is_empty():
		return ir.display_name
	return item_id


func _format_essence_line(essence_display_name: String, have: int, star: int, need_next: int) -> String:
	if star >= 5:
		return "持有%s：%d（已滿星）" % [essence_display_name, have]
	if need_next <= 0:
		return "持有%s：%d / 升星需要：—" % [essence_display_name, have]
	return "持有%s：%d / 升星需要：%d" % [essence_display_name, have, need_next]


func _find_roster_entry(instance_id: String) -> Dictionary:
	if not SaveManager.has_method("get_pet_roster"):
		return {}
	for e in SaveManager.get_pet_roster():
		if String(e.get("instance_id", "")) == instance_id:
			return e
	return {}


func _load_pet_resource(form_id: String) -> PetResource:
	var path := "res://data/pets/%s.tres" % form_id
	if not ResourceLoader.exists(path):
		return null
	var r: Resource = load(path)
	return r as PetResource


func _setup_sprite(pet: PetResource) -> void:
	_sprite.sprite_frames = null
	_sprite.visible = false
	if pet == null or pet.sprite_frames_path.is_empty():
		return
	var sf: Resource = load(pet.sprite_frames_path)
	if sf is SpriteFrames:
		_sprite.sprite_frames = sf as SpriteFrames
		_sprite.visible = true
		if _sprite.sprite_frames.has_animation("idle"):
			_sprite.play("idle")
		elif _sprite.sprite_frames.get_animation_names().size() > 0:
			_sprite.play(_sprite.sprite_frames.get_animation_names()[0])


func _build_story_text(pet: PetResource) -> String:
	if pet == null:
		return ""
	return "屬性：%s　性格：%s\n一般技「%s」能穩定輸出；請在戰鬥中善用牠的定位。" % [
		pet.attribute,
		pet.personality,
		String(pet.normal_attack.get("name", ""))
	]


func _build_skills_text(pet: PetResource) -> String:
	if pet == null:
		return ""
	var a: Dictionary = pet.skill_active
	var p: Dictionary = pet.skill_passive
	var lines: PackedStringArray = []
	lines.append("主動：%s — %s" % [String(a.get("name", "")), String(a.get("description", ""))])
	lines.append("被動：%s — %s" % [String(p.get("name", "")), String(p.get("description", ""))])
	return "\n".join(lines)


func _on_evolution_button_pressed() -> void:
	if _evolution_manager == null or _current_instance_id.is_empty():
		return
	evolution_pressed.emit()


func _on_strengthen_pressed() -> void:
	if _current_instance_id.is_empty() or _evolution_manager == null:
		return
	var entry: Dictionary = _find_roster_entry(_current_instance_id)
	if entry.is_empty():
		return
	var form_id: String = String(entry.get("form_id", ""))
	var pet: PetResource = _load_pet_resource(form_id)
	var essence_id: String = _resolve_star_essence_item_id(entry, pet, form_id)
	if essence_id.is_empty():
		return
	var star: int = clampi(int(entry.get("star_level", 1)), 1, 5)
	var need: int = int(_evolution_manager.star_essence_costs.get(star, 0))
	if star >= 5 or need <= 0:
		return
	_confirm_star.dialog_text = "確認升星嗎？"
	_confirm_star.popup_centered()


func _on_star_upgrade_confirmed() -> void:
	if _current_instance_id.is_empty() or _evolution_manager == null:
		return
	var entry: Dictionary = _find_roster_entry(_current_instance_id)
	if entry.is_empty():
		return
	var form_id: String = String(entry.get("form_id", ""))
	var pet: PetResource = _load_pet_resource(form_id)
	var essence_id: String = _resolve_star_essence_item_id(entry, pet, form_id)
	if essence_id.is_empty():
		return
	var result: Dictionary = _evolution_manager.request_star_upgrade(_current_instance_id, essence_id)
	if not bool(result.get("ok", false)):
		_show_star_upgrade_failure(result)
		return
	refresh(_current_instance_id)


func _show_star_upgrade_failure(result: Dictionary) -> void:
	var reason: String = String(result.get("reason", ""))
	var msg: String
	match reason:
		"essence_insufficient":
			var req: int = int(result.get("required", 0))
			if req > 0:
				msg = "精華不足，升星需要 %d 個。" % req
			else:
				msg = "精華不足，無法升星。"
		"already_max_star":
			msg = "已達最高星級。"
		"pet_not_found":
			msg = "找不到寵物資料。"
		"cost_not_configured":
			msg = "升星成本未設定。"
		_:
			msg = "升星失敗（%s）。" % reason
			push_warning("升星失敗: " + reason)
	_star_upgrade_message.dialog_text = msg
	_star_upgrade_message.popup_centered()


func _on_release_pressed() -> void:
	if _current_instance_id.is_empty():
		return
	_confirm_release.dialog_text = "確定要讓這隻寵物離開隊伍嗎？此操作無法復原。"
	_confirm_release.popup_centered()


func _on_release_confirmed() -> void:
	if _current_instance_id.is_empty():
		return
	release_pressed.emit()
