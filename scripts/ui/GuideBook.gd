extends Control
class_name GuideBook

@onready var tab_container: TabContainer = %TabContainer
@onready var pet_list: ItemList = %PetList
@onready var item_list: ItemList = %ItemList
@onready var detail_label: Label = %DetailLabel
@onready var jump_button: Button = %JumpSourceButton

var _pet_entries: Dictionary = {}
var _item_entries: Dictionary = {}
var _selected_item_id: String = ""

func _ready() -> void:
	pet_list.item_selected.connect(_on_pet_selected)
	item_list.item_selected.connect(_on_item_selected)
	jump_button.pressed.connect(_on_jump_source_pressed)
	_refresh_lists()

func register_pet_entry(pet_id: String, data: Dictionary) -> void:
	_pet_entries[pet_id] = data
	_refresh_lists()

func register_item_entry(item_id: String, data: Dictionary) -> void:
	_item_entries[item_id] = data
	_refresh_lists()

func get_pet_entry(pet_id: String) -> Dictionary:
	return _pet_entries.get(pet_id, {})

func get_item_entry(item_id: String) -> Dictionary:
	return _item_entries.get(item_id, {})

func request_jump_to_source_stage(item_id: String) -> void:
	# 只呼叫地圖系統介面，來源關卡實際資料由內容層提供。
	if has_node("/root/WorldMapManager"):
		var world_map_manager := get_node("/root/WorldMapManager")
		world_map_manager.call("focus_stage_by_item", item_id)

func _refresh_lists() -> void:
	if not is_node_ready():
		return

	pet_list.clear()
	for pet_id in _pet_entries.keys():
		var pet_data: Dictionary = _pet_entries.get(pet_id, {})
		pet_list.add_item("%s (%s)" % [str(pet_data.get("name", pet_id)), pet_id])

	item_list.clear()
	for item_id in _item_entries.keys():
		var item_data: Dictionary = _item_entries.get(item_id, {})
		item_list.add_item("%s (%s)" % [str(item_data.get("name", item_id)), item_id])

	jump_button.disabled = true
	_selected_item_id = ""
	detail_label.text = "請在上方列表選擇條目"

func _on_pet_selected(index: int) -> void:
	var pet_id := _key_by_index(_pet_entries, index)
	if pet_id == "":
		return
	var data: Dictionary = _pet_entries.get(pet_id, {})
	detail_label.text = "寵物：%s\n屬性：%s\n技能：%s\n進化：%s" % [
		str(data.get("name", pet_id)),
		str(data.get("attribute", "-")),
		str(data.get("skill_summary", "-")),
		str(data.get("evolution_summary", "-"))
	]
	jump_button.disabled = true
	_selected_item_id = ""

func _on_item_selected(index: int) -> void:
	var item_id := _key_by_index(_item_entries, index)
	if item_id == "":
		return
	var data: Dictionary = _item_entries.get(item_id, {})
	var stages = data.get("source_stages", PackedStringArray())
	detail_label.text = "道具：%s\n稀有度：%s\n來源：%s" % [
		str(data.get("name", item_id)),
		str(data.get("rarity", "-")),
		", ".join(stages)
	]
	_selected_item_id = item_id
	jump_button.disabled = false

func _on_jump_source_pressed() -> void:
	if _selected_item_id == "":
		return
	request_jump_to_source_stage(_selected_item_id)

func _key_by_index(dict: Dictionary, index: int) -> String:
	var keys := dict.keys()
	if index < 0 or index >= keys.size():
		return ""
	return str(keys[index])
