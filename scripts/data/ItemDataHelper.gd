extends RefCounted
class_name ItemDataHelper

static var _item_path_cache: Dictionary = {}
static var _item_path_cache_ready: bool = false


static func load_item_by_id(item_id: String) -> ItemResource:
	var path: String = _resolve_item_resource_path(item_id)
	if path.is_empty():
		return null
	var res: Resource = load(path)
	if res is ItemResource:
		return res as ItemResource
	return null


static func item_has_tag(item_id: String, tag: String) -> bool:
	var item: ItemResource = load_item_by_id(item_id)
	if item == null:
		return false
	return item.tags.has(tag)


static func _resolve_item_resource_path(item_id: String) -> String:
	_ensure_item_path_cache()
	if _item_path_cache.has(item_id):
		return String(_item_path_cache[item_id])
	return ""


static func _ensure_item_path_cache() -> void:
	if _item_path_cache_ready:
		return
	_item_path_cache.clear()
	_index_item_paths_recursive("res://data/farm")
	_index_item_paths_recursive("res://data/items")
	_index_item_paths_recursive("res://data/headgears")
	_index_item_paths_recursive("res://data/tops")
	_index_item_paths_recursive("res://data/pets")
	_item_path_cache_ready = true


static func _index_item_paths_recursive(dir_path: String) -> void:
	# 靜態 DirAccess API：HTML5/PCK 下 instance 的 list_dir 遍歷 res:// 子目錄常失敗（ARCHITECTURE §E-8）
	var files := DirAccess.get_files_at(dir_path)
	for f: String in files:
		if not (f.ends_with(".tres") or f.ends_with(".res")):
			continue
		var full_path := dir_path.path_join(f)
		if not ResourceLoader.exists(full_path):
			continue
		var loaded: Resource = load(full_path)
		if loaded is not ItemResource:
			continue
		var item: ItemResource = loaded as ItemResource
		var file_stem: String = f.trim_suffix(".tres").trim_suffix(".res")
		var cache_key: String = item.item_id.strip_edges() if not item.item_id.is_empty() else file_stem
		if cache_key.is_empty():
			continue
		if not _item_path_cache.has(cache_key):
			_item_path_cache[cache_key] = full_path
		if not file_stem.is_empty() and file_stem != cache_key and not _item_path_cache.has(file_stem):
			_item_path_cache[file_stem] = full_path
	var dirs := DirAccess.get_directories_at(dir_path)
	for d: String in dirs:
		if d.begins_with("."):
			continue
		_index_item_paths_recursive(dir_path.path_join(d))
