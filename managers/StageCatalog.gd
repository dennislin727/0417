extends Node

const STAGE_DATA_DIR := "res://data/stages"

## 與 `WorldMapManager._STAGE_FILE_FALLBACK` 對齊；掃描失敗時仍能進關。
const _STAGE_FILE_FALLBACK: PackedStringArray = [
	"res://data/stages/stage_1_1.tres",
	"res://data/stages/stage_1_2.tres",
	"res://data/stages/stage_1_3.tres",
	"res://data/stages/stage_1_4.tres",
	"res://data/stages/stage_1_5.tres",
	"res://data/stages/stage_1_6.tres",
	"res://data/stages/stage_1_7.tres",
	"res://data/stages/stage_2_1.tres",
	"res://data/stages/stage_2_2.tres",
	"res://data/stages/stage_2_3.tres",
	"res://data/stages/stage_2_4.tres",
	"res://data/stages/stage_2_5.tres",
	"res://data/stages/stage_2_6.tres",
]

var _stage_map: Dictionary = {}

func _ready() -> void:
	reload()

func reload() -> void:
	_stage_map.clear()
	var files := DirAccess.get_files_at(STAGE_DATA_DIR)
	if files.is_empty():
		push_warning("StageCatalog: no stage files at %s (HTML5 若掃描失敗請檢查匯出/PCK)" % STAGE_DATA_DIR)
		return
	for file_name: String in files:
		if not file_name.ends_with(".tres") and not file_name.ends_with(".res"):
			continue
		_load_stage_file(STAGE_DATA_DIR.path_join(file_name))
	if _stage_map.is_empty():
		for p: String in _STAGE_FILE_FALLBACK:
			if ResourceLoader.exists(p):
				_load_stage_file(p)

func get_stage(stage_id: String) -> StageResource:
	if _stage_map.has(stage_id):
		return _stage_map[stage_id] as StageResource
	return null

func get_stage_stamina_cost(stage_id: String, fallback_cost: int = 3) -> int:
	var stage := get_stage(stage_id)
	if stage == null:
		return max(fallback_cost, 0)
	return max(stage.stamina_cost, 0)

func can_sweep(stage_id: String, achieved_stars: int) -> bool:
	var stage := get_stage(stage_id)
	if stage == null:
		return false
	if not stage.sweep_unlocked_by_three_star:
		return true
	return achieved_stars >= 3

func _load_stage_file(path: String) -> void:
	var resource = load(path)
	if resource == null:
		return
	if resource is not StageResource:
		return
	var stage := resource as StageResource
	if stage.stage_id.is_empty():
		return
	_stage_map[stage.stage_id] = stage
