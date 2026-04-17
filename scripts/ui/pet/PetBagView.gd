extends Control

signal pet_slot_selected(instance_id: String)

enum SortMode { TIME, SPECIES, ATTRIBUTE, LEVEL, STAR, RARITY }

const _SORT_LABELS: Array[String] = ["入手順序", "種類", "屬性", "等級", "星級", "稀有度"]

const _RARITY_ORDER: Dictionary = {
	"base":      0,
	"evolved_1": 1,
	"evolved_2": 2,
	"special":   3,
}

@onready var grid: GridContainer        = $VBox/ScrollContainer/GridContainer
@onready var sort_label: Label          = %SortLabel
@onready var sort_btn: TextureButton    = %SortBtn

var _pet_slot_scene: PackedScene = preload("res://scenes/ui/PetSlot.tscn")
var _sort_mode: int = SortMode.TIME


func _ready() -> void:
	sort_btn.pressed.connect(_on_sort_btn_pressed)


func refresh() -> void:
	for c in grid.get_children():
		c.queue_free()
	if not SaveManager.has_method("get_pet_roster"):
		return
	var roster: Array[Dictionary] = SaveManager.get_pet_roster()
	var sorted_roster := _get_sorted_roster(roster)
	for entry in sorted_roster:
		if not (entry is Dictionary):
			continue
		var instance_id: String = String(entry.get("instance_id", ""))
		if instance_id.is_empty():
			continue
		var slot: Node = _pet_slot_scene.instantiate()
		grid.add_child(slot)
		slot.call("setup", entry)
		if slot is BaseButton:
			(slot as BaseButton).pressed.connect(pet_slot_selected.emit.bind(instance_id))


func _on_sort_btn_pressed() -> void:
	_sort_mode = (_sort_mode + 1) % SortMode.size()
	sort_label.text = _SORT_LABELS[_sort_mode]
	refresh()
	_bounce_sort_btn()


func _get_sorted_roster(roster: Array[Dictionary]) -> Array[Dictionary]:
	if _sort_mode == SortMode.TIME:
		return roster.duplicate()

	# 載入所有 PetResource 以取得 species / attribute / rarity
	var enriched: Array[Dictionary] = []
	for entry in roster:
		var form_id: String = String(entry.get("form_id", ""))
		var res: PetResource = _load_pet_resource(form_id)
		var d: Dictionary = entry.duplicate()
		if res != null:
			d["_species"]   = res.species
			d["_attribute"] = res.attribute
			d["_rarity"]    = res.rarity
		else:
			d["_species"]   = ""
			d["_attribute"] = ""
			d["_rarity"]    = "base"
		enriched.append(d)

	match _sort_mode:
		SortMode.SPECIES:
			enriched.sort_custom(func(a, b):
				return String(a["_species"]) < String(b["_species"]))
		SortMode.ATTRIBUTE:
			enriched.sort_custom(func(a, b):
				return String(a["_attribute"]) < String(b["_attribute"]))
		SortMode.LEVEL:
			enriched.sort_custom(func(a, b):
				return int(a.get("pet_level", 1)) > int(b.get("pet_level", 1)))
		SortMode.STAR:
			enriched.sort_custom(func(a, b):
				return int(a.get("star_level", 1)) > int(b.get("star_level", 1)))
		SortMode.RARITY:
			enriched.sort_custom(func(a, b):
				var ra: int = _RARITY_ORDER.get(String(a["_rarity"]), 0)
				var rb: int = _RARITY_ORDER.get(String(b["_rarity"]), 0)
				return ra > rb)

	# 去除輔助欄位後回傳
	var result: Array[Dictionary] = []
	for d in enriched:
		var clean: Dictionary = d.duplicate()
		clean.erase("_species")
		clean.erase("_attribute")
		clean.erase("_rarity")
		result.append(clean)
	return result


func _load_pet_resource(form_id: String) -> PetResource:
	if form_id.is_empty():
		return null
	var path := "res://data/pets/%s.tres" % form_id
	if not ResourceLoader.exists(path):
		return null
	var res: Resource = load(path)
	if res is PetResource:
		return res as PetResource
	return null


func _bounce_sort_btn() -> void:
	if sort_btn == null or sort_btn.is_queued_for_deletion():
		return
	sort_btn.pivot_offset = sort_btn.size * 0.5
	var tw := sort_btn.create_tween()
	tw.tween_property(sort_btn, "scale", Vector2(0.72, 0.72), 0.07)
	tw.tween_property(sort_btn, "scale", Vector2(1.18, 1.18), 0.10)
	tw.tween_property(sort_btn, "scale", Vector2.ONE, 0.08)
