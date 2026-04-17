extends Control
class_name WorldMapManager

@onready var chapter_1_button: Button = %Chapter1Button
@onready var chapter_2_button: Button = %Chapter2Button
@onready var chapter_3_button: Button = %Chapter3Button
@onready var chapter_stage_list_ui: ChapterStageListUI = %ChapterStageListUI
@onready var debug_unlock_ch2_button: Button = %DebugUnlockChapter2Button
@onready var debug_reset_progress_button: Button = %DebugResetProgressButton
@onready var chapter_1_point: Marker2D = %Chapter1Point
@onready var chapter_2_point: Marker2D = %Chapter2Point
@onready var chapter_3_point: Marker2D = %Chapter3Point

const STAGE_RESOURCE_DIR := "res://data/stages"

## HTML5 上極少數情況 `get_files_at` 仍回空；備援清單與 `data/stages` 目錄同步維護。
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

var _chapter_stage_data: Dictionary = {}
var _sorted_stage_ids_by_chapter: Dictionary = {}

func _ready() -> void:
	chapter_1_button.pressed.connect(_open_chapter.bind(1))
	chapter_2_button.pressed.connect(_open_chapter.bind(2))
	chapter_3_button.pressed.connect(_open_chapter.bind(3))
	debug_unlock_ch2_button.pressed.connect(_debug_unlock_chapter_2)
	debug_reset_progress_button.pressed.connect(_debug_reset_stage_progress)
	var show_debug: bool = OS.is_debug_build()
	debug_unlock_ch2_button.visible = show_debug
	debug_reset_progress_button.visible = show_debug
	_load_stage_resources()
	_refresh_chapter_unlocks()
	_position_chapter_buttons()
	call_deferred("_apply_pending_world_map_stage_focus")

func _process(_delta: float) -> void:
	_position_chapter_buttons()

func _refresh_chapter_unlocks() -> void:
	chapter_1_button.disabled = false
	chapter_2_button.disabled = not _is_chapter_unlocked(2)
	chapter_3_button.disabled = not _is_chapter_unlocked(3)

func _position_chapter_buttons() -> void:
	_place_button_on_point(chapter_1_button, chapter_1_point)
	_place_button_on_point(chapter_2_button, chapter_2_point)
	_place_button_on_point(chapter_3_button, chapter_3_point)

func _place_button_on_point(button: Button, point: Marker2D) -> void:
	if button == null or point == null:
		return
	var p := point.global_position
	button.global_position = p - (button.size * 0.5)

func _is_chapter_unlocked(chapter_id: int) -> bool:
	if chapter_id <= 1:
		return true
	if not has_node("/root/SaveManager"):
		return false
	var prev_chapter_last_stage := _get_last_stage_id_of_chapter(chapter_id - 1)
	if prev_chapter_last_stage == "":
		return false
	var save_manager: Node = get_node("/root/SaveManager")
	return save_manager.is_stage_cleared(prev_chapter_last_stage)

func _open_chapter(chapter_id: int) -> void:
	var chapter_stages: Array[Dictionary] = []
	for stage_data in _chapter_stage_data.get(chapter_id, []):
		var with_state: Dictionary = stage_data.duplicate(true)
		with_state["unlocked"] = _is_stage_unlocked(chapter_id, str(stage_data.get("stage_id", "")))
		with_state["stars"] = _get_stage_stars(str(stage_data.get("stage_id", "")))
		chapter_stages.append(with_state)
	chapter_stage_list_ui.show_chapter(chapter_id, chapter_stages)

func _is_stage_unlocked(chapter_id: int, stage_id: String) -> bool:
	var sorted_ids: Array = _sorted_stage_ids_by_chapter.get(chapter_id, [])
	var stage_index := sorted_ids.find(stage_id)
	if stage_index == 0:
		return _is_chapter_unlocked(chapter_id)
	if stage_index < 0:
		return false
	if not has_node("/root/SaveManager"):
		return false
	var prev_stage_id := str(sorted_ids[stage_index - 1])
	var save_manager: Node = get_node("/root/SaveManager")
	return save_manager.is_stage_cleared(prev_stage_id)

func _get_stage_stars(stage_id: String) -> int:
	if not has_node("/root/SaveManager"):
		return 0
	var save_manager: Node = get_node("/root/SaveManager")
	return save_manager.get_stage_stars(stage_id)

func _load_stage_resources() -> void:
	_chapter_stage_data.clear()
	_sorted_stage_ids_by_chapter.clear()

	var stage_files := _list_stage_resource_files()
	for file_path in stage_files:
		var stage_res: Resource = load(file_path)
		if not (stage_res is StageResource):
			continue

		var chapter_id: int = max(1, stage_res.chapter)
		if not _chapter_stage_data.has(chapter_id):
			_chapter_stage_data[chapter_id] = []

		_chapter_stage_data[chapter_id].append({
			"stage_id": stage_res.stage_id,
			"stage_name": stage_res.stage_name,
			"recommended_attribute": _infer_recommended_attribute(stage_res),
			"resource_path": file_path
		})

	for chapter_id in _chapter_stage_data.keys():
		var stage_arr: Array = _chapter_stage_data[chapter_id]
		stage_arr.sort_custom(func(a: Dictionary, b: Dictionary) -> bool:
			return _extract_stage_order(str(a.get("stage_id", ""))) < _extract_stage_order(str(b.get("stage_id", "")))
		)
		_chapter_stage_data[chapter_id] = stage_arr

		var sorted_ids: Array = []
		for stage_data in stage_arr:
			sorted_ids.append(str(stage_data.get("stage_id", "")))
		_sorted_stage_ids_by_chapter[chapter_id] = sorted_ids

	for fixed_chapter in [1, 2, 3]:
		if not _chapter_stage_data.has(fixed_chapter):
			_chapter_stage_data[fixed_chapter] = []
			_sorted_stage_ids_by_chapter[fixed_chapter] = []

func _list_stage_resource_files() -> PackedStringArray:
	var out := PackedStringArray()
	# 使用靜態 API 以相容 HTML5/PCK 虛擬檔案系統
	var files := DirAccess.get_files_at(STAGE_RESOURCE_DIR)
	for file_name: String in files:
		if file_name.ends_with(".tres") or file_name.ends_with(".res"):
			out.append(STAGE_RESOURCE_DIR.path_join(file_name))
	if out.is_empty():
		for p: String in _STAGE_FILE_FALLBACK:
			if ResourceLoader.exists(p):
				out.append(p)
	return out

func _extract_stage_order(stage_id: String) -> int:
	var tokens := stage_id.split("_")
	if tokens.is_empty():
		return 999999
	var tail := tokens[tokens.size() - 1]
	var as_int := int(tail)
	return as_int if as_int > 0 else 999999

func _get_last_stage_id_of_chapter(chapter_id: int) -> String:
	var sorted_ids: Array = _sorted_stage_ids_by_chapter.get(chapter_id, [])
	if sorted_ids.is_empty():
		return ""
	return str(sorted_ids[sorted_ids.size() - 1])

func _infer_recommended_attribute(stage_res: StageResource) -> String:
	if stage_res.fixed_weather == "sunny":
		return "fire"
	if stage_res.fixed_weather == "rainy":
		return "water"
	return "-"

func _debug_unlock_chapter_2() -> void:
	if not has_node("/root/SaveManager"):
		return
	var save_manager: Node = get_node("/root/SaveManager")
	for stage_data in _chapter_stage_data.get(1, []):
		var stage_id = str(stage_data.get("stage_id", ""))
		if stage_id != "":
			save_manager.record_stage_result(stage_id, 3, true)
	save_manager.save_now("debug_unlock_chapter_2")
	_refresh_chapter_unlocks()

func _debug_reset_stage_progress() -> void:
	if not has_node("/root/SaveManager"):
		return
	var save_manager: Node = get_node("/root/SaveManager")
	for chapter_id in _chapter_stage_data.keys():
		for stage_data in _chapter_stage_data.get(chapter_id, []):
			var stage_id = str(stage_data.get("stage_id", ""))
			if stage_id != "":
				save_manager.record_stage_result(stage_id, 0, false)
	save_manager.save_now("debug_reset_stage_progress")
	_refresh_chapter_unlocks()


func _apply_pending_world_map_stage_focus() -> void:
	if not has_node("/root/GameFlow"):
		return
	var gf: Node = get_node("/root/GameFlow")
	if not gf.has_method("consume_world_map_stage_focus"):
		return
	var stage_id := String(gf.call("consume_world_map_stage_focus"))
	if stage_id.is_empty():
		return
	var chapter_id := _chapter_id_for_stage(stage_id)
	if chapter_id <= 0:
		chapter_id = 1
	_open_chapter(chapter_id)
	if chapter_stage_list_ui != null and chapter_stage_list_ui.has_method("focus_stage_row"):
		chapter_stage_list_ui.call_deferred("focus_stage_row", stage_id)


func _chapter_id_for_stage(stage_id: String) -> int:
	if has_node("/root/StageCatalog"):
		var catalog: Node = get_node("/root/StageCatalog")
		if catalog.has_method("get_stage"):
			var st: Resource = catalog.call("get_stage", stage_id) as Resource
			if st != null and st is StageResource:
				return max(1, (st as StageResource).chapter)
	var parts := stage_id.split("_")
	if parts.size() >= 2 and parts[0] == "stage":
		var n := int(parts[1])
		return n if n > 0 else 1
	return 1
