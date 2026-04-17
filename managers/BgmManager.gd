extends Node

const AUDIO_BUS_BGM := "BGM"
const STAGE_DATA_DIR := "res://data/stages"
const CROSSFADE_SEC := 0.5
const GLOBAL_VOLUME_OFFSET_DB := -5.0
const SETTINGS_BGM_KEY := "bgm"

const CONTEXT_LOGO := "logo"
const CONTEXT_PROLOGUE := "prologue"
const CONTEXT_HOME := "home"
const CONTEXT_WORLD_MAP := "world_map"
const CONTEXT_SHOP := "shop"
const CONTEXT_PET := "pet"
const CONTEXT_BATTLE_NORMAL_EARLY := "battle_normal_early"
const CONTEXT_BATTLE_BOSS_EARLY := "battle_boss_early"
const CONTEXT_BATTLE_NORMAL_FINAL := "battle_normal_final"
const CONTEXT_BATTLE_BOSS_FINAL := "battle_boss_final"

const CONTEXT_PATHS := {
	CONTEXT_LOGO: "res://assets/sfx/music/opening.MP3",
	CONTEXT_PROLOGUE: "res://assets/sfx/music/prelude.MP3",
	CONTEXT_HOME: "res://assets/sfx/music/home.mp3",
	CONTEXT_WORLD_MAP: "res://assets/sfx/music/map.MP3",
	CONTEXT_SHOP: "res://assets/sfx/music/shopstreet.mp3",
	CONTEXT_PET: "res://assets/sfx/music/pet.mp3",
	CONTEXT_BATTLE_NORMAL_EARLY: "res://assets/sfx/music/fight_01.mp3",
	CONTEXT_BATTLE_BOSS_EARLY: "res://assets/sfx/music/fianlfightmap.mp3",
	CONTEXT_BATTLE_NORMAL_FINAL: "res://assets/sfx/music/fight_02.mp3",
	CONTEXT_BATTLE_BOSS_FINAL: "res://assets/sfx/music/finalboss.MP3",
}

var _player_a: AudioStreamPlayer
var _player_b: AudioStreamPlayer
var _active_player_a: bool = true
var _current_context: String = ""
var _current_stream_path: String = ""
var _target_volume_db: float = GLOBAL_VOLUME_OFFSET_DB
var _chapter_last_stage_ids: Dictionary = {}
var _missing_path_warned: Dictionary = {}
var _crossfade_tween: Tween


func _ready() -> void:
	_init_players()
	_rebuild_chapter_last_stage_ids()
	_connect_signal_bus()
	_apply_bgm_setting_initial()


func play_context(context: String, force: bool = false) -> void:
	var stream_path: String = String(CONTEXT_PATHS.get(context, ""))
	if stream_path.is_empty():
		return
	if not force and _current_context == context:
		return
	_play_stream_path(stream_path, context, force)


func keep_current() -> void:
	# Explicit no-op API for callers that must preserve current BGM.
	return


func play_battle_early_for_stage(stage_id: String) -> void:
	if _is_chapter_last_stage(stage_id):
		play_context(CONTEXT_BATTLE_BOSS_EARLY)
	else:
		play_context(CONTEXT_BATTLE_NORMAL_EARLY)


func on_battle_wave_changed(stage_id: String, wave_index: int, total_waves: int) -> void:
	if total_waves <= 0 or wave_index < 0:
		return
	var is_last_stage: bool = _is_chapter_last_stage(stage_id)
	if wave_index >= total_waves - 1:
		if is_last_stage:
			play_context(CONTEXT_BATTLE_BOSS_FINAL)
		else:
			play_context(CONTEXT_BATTLE_NORMAL_FINAL)
		return
	if is_last_stage:
		play_context(CONTEXT_BATTLE_BOSS_EARLY)
	else:
		play_context(CONTEXT_BATTLE_NORMAL_EARLY)


func play_result_music() -> void:
	play_context(CONTEXT_WORLD_MAP)


func _init_players() -> void:
	_player_a = AudioStreamPlayer.new()
	_player_b = AudioStreamPlayer.new()
	_player_a.name = "BgmPlayerA"
	_player_b.name = "BgmPlayerB"
	_configure_player(_player_a)
	_configure_player(_player_b)
	_player_a.finished.connect(_on_player_finished.bind(_player_a))
	_player_b.finished.connect(_on_player_finished.bind(_player_b))
	add_child(_player_a)
	add_child(_player_b)


func _configure_player(player: AudioStreamPlayer) -> void:
	player.autoplay = false
	player.volume_db = -80.0
	if AudioServer.get_bus_index(AUDIO_BUS_BGM) >= 0:
		player.bus = AUDIO_BUS_BGM
	else:
		player.bus = "Master"


func _active_player() -> AudioStreamPlayer:
	return _player_a if _active_player_a else _player_b


func _inactive_player() -> AudioStreamPlayer:
	return _player_b if _active_player_a else _player_a


func _play_stream_path(stream_path: String, context: String, force: bool) -> void:
	if stream_path == _current_stream_path and not force:
		_current_context = context
		return
	if not ResourceLoader.exists(stream_path):
		if not _missing_path_warned.has(stream_path):
			_missing_path_warned[stream_path] = true
			push_warning("BgmManager: missing BGM file %s" % stream_path)
		return
	var stream: AudioStream = load(stream_path) as AudioStream
	if stream == null:
		return
	var from_player := _active_player()
	var to_player := _inactive_player()
	to_player.stream = stream
	to_player.volume_db = -80.0
	to_player.play()
	if _crossfade_tween != null and is_instance_valid(_crossfade_tween) and _crossfade_tween.is_running():
		_crossfade_tween.kill()
	_crossfade_tween = create_tween()
	_crossfade_tween.tween_property(to_player, "volume_db", _target_volume_db, CROSSFADE_SEC).set_trans(Tween.TRANS_SINE).set_ease(Tween.EASE_OUT)
	if from_player.playing:
		_crossfade_tween.parallel().tween_property(from_player, "volume_db", -80.0, CROSSFADE_SEC).set_trans(Tween.TRANS_SINE).set_ease(Tween.EASE_IN)
		_crossfade_tween.finished.connect(func() -> void:
			if from_player.playing:
				from_player.stop()
		, CONNECT_ONE_SHOT)
	_active_player_a = not _active_player_a
	_current_context = context
	_current_stream_path = stream_path


func _on_player_finished(player: AudioStreamPlayer) -> void:
	if player == null or not is_instance_valid(player):
		return
	if _current_stream_path.is_empty():
		return
	if player != _active_player():
		return
	player.volume_db = _target_volume_db
	player.play()


func _connect_signal_bus() -> void:
	var bus: Node = get_node_or_null("/root/SignalBus")
	if bus == null:
		return
	if bus.has_signal("settings_changed") and not bus.settings_changed.is_connected(_on_settings_changed):
		bus.settings_changed.connect(_on_settings_changed)


func _on_settings_changed(key: String, value: Variant) -> void:
	if key != SETTINGS_BGM_KEY:
		return
	_apply_volume_from_percent(float(value))


func _apply_bgm_setting_initial() -> void:
	var sm: Node = get_node_or_null("/root/SaveManager")
	if sm == null or not sm.has_method("get_setting"):
		_apply_volume_from_percent(80.0)
		return
	_apply_volume_from_percent(float(sm.call("get_setting", SETTINGS_BGM_KEY, 80)))


func _apply_volume_from_percent(percent_raw: float) -> void:
	var percent: float = clampf(percent_raw, 0.0, 100.0)
	if percent <= 0.0:
		_target_volume_db = -80.0
	else:
		_target_volume_db = linear_to_db(percent / 100.0) + GLOBAL_VOLUME_OFFSET_DB
	_target_volume_db = clampf(_target_volume_db, -80.0, 6.0)
	var active := _active_player()
	if active != null and is_instance_valid(active):
		active.volume_db = _target_volume_db if active.playing else active.volume_db


func _rebuild_chapter_last_stage_ids() -> void:
	_chapter_last_stage_ids.clear()
	var by_chapter: Dictionary = {}
	# 使用靜態 API 以相容 HTML5/PCK 虛擬檔案系統
	var files := DirAccess.get_files_at(STAGE_DATA_DIR)
	for file_name: String in files:
		if not file_name.ends_with(".tres") and not file_name.ends_with(".res"):
			continue
		var path := STAGE_DATA_DIR.path_join(file_name)
		var stage: StageResource = load(path) as StageResource
		if stage == null or stage.stage_id.is_empty():
			continue
		var chapter: int = max(stage.chapter, 1)
		var current_best: Dictionary = by_chapter.get(chapter, {})
		var order: int = _extract_stage_order(stage.stage_id)
		var prev_order: int = int(current_best.get("order", -1))
		if order > prev_order:
			by_chapter[chapter] = {"order": order, "stage_id": stage.stage_id}
	for chapter_key in by_chapter.keys():
		var d: Dictionary = by_chapter[chapter_key]
		_chapter_last_stage_ids[chapter_key] = String(d.get("stage_id", ""))


func _is_chapter_last_stage(stage_id: String) -> bool:
	var stage: StageResource = null
	var catalog: Node = get_node_or_null("/root/StageCatalog")
	if catalog != null and catalog.has_method("get_stage"):
		stage = catalog.call("get_stage", stage_id) as StageResource
	if stage == null:
		return false
	var chapter: int = max(stage.chapter, 1)
	var chapter_last: String = String(_chapter_last_stage_ids.get(chapter, ""))
	return chapter_last == stage_id


func _extract_stage_order(stage_id: String) -> int:
	var parts: PackedStringArray = stage_id.split("_")
	if parts.is_empty():
		return -1
	var tail := String(parts[parts.size() - 1])
	return int(tail)
