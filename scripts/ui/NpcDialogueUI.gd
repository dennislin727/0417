extends Control
class_name NpcDialogueUI

@onready var speaker_label: Label = %SpeakerLabel
@onready var line_label: Label = %LineLabel
@onready var next_button: Button = %NextButton
@onready var secondary_button: Button = %SecondaryButton
@onready var wood_frame: NinePatchRect = %WoodFrame

const DEFAULT_TYPING_INTERVAL_SEC := 0.022
const TYPING_SFX_CANDIDATE_PATHS := [
	"res://assets/sfx/ui/speacktype.mp3",
	"res://assets/sfx/ui/speaktype.mp3",
]
const TYPING_SFX_RETRIGGER_SEC := 0.08
const TYPING_SFX_BUS := "UI"
const TYPING_SFX_VOLUME_DB := -2.0
const UI_SFX_ROLE_META_KEY := "ui_sfx_role"
const UI_SFX_ROLE_CONFIRM := "confirm"
const UI_SFX_ROLE_CANCEL := "cancel"

signal dialogue_opened(dialogue_id: String)
## 目前顯示的台詞列索引（從 0 起）；換行或開新對話時發出，供序章導播對齊動畫。
signal line_index_changed(dialogue_id: String, line_index: int)
## 對話 UI 收束時必發（與 `SignalBus.dialogue_completed` 對齊）；`SignalBus` 缺失時供 Presenter 等候。
signal dialogue_finished(dialogue_id: String)
signal primary_action_pressed(dialogue_id: String)
signal secondary_action_pressed(dialogue_id: String)

## 劇場序章：全屏壓暗改由 `LAYER_THEATER_DIM`（117）；根節點改 `IGNORE` 以免蓋過演員層點擊。
var _theater_mode: bool = false
var _dim_rect: ColorRect

var _lines: PackedStringArray = []
var _index: int = 0
var _dialogue_id: String = ""
var _is_typing: bool = false
var _typing_interval_sec: float = DEFAULT_TYPING_INTERVAL_SEC
var _typing_elapsed_sec: float = 0.0
var _restore_alpha_tween: Tween
var _lock_next_until_line_complete: bool = false
## 序章：僅木框／講者、無台詞；鎖空白點擊等同下一步。
var _empty_shell_active: bool = false
## 若為 true，按主按鈕到最後一句時不自動關框，改發 `primary_action_pressed` 交給外層流程處理。
var _hold_on_last_line_primary_action: bool = false
var _typing_sfx_stream: AudioStream = null
var _typing_sfx_player: AudioStreamPlayer = null
var _typing_sfx_missing_warned: bool = false
var _typing_sfx_retrigger_left_sec: float = 0.0


func _ready() -> void:
	_dim_rect = get_node_or_null("Dim") as ColorRect
	next_button.pressed.connect(_on_next_pressed)
	secondary_button.pressed.connect(_on_secondary_pressed)
	next_button.set_meta(UI_SFX_ROLE_META_KEY, UI_SFX_ROLE_CONFIRM)
	secondary_button.set_meta(UI_SFX_ROLE_META_KEY, UI_SFX_ROLE_CANCEL)
	_apply_visual_assets()
	_ensure_typing_sfx_player()
	visible = false
	set_process(true)


func is_theater_mode() -> bool:
	return _theater_mode


## 劇場：隱藏內建全屏 Dim、根節點 `IGNORE`、木框及佈局容器全設 `IGNORE`（Button 自保 `STOP`）。
## 非劇場還原預設（全屏 Dim + 根 `STOP`）。
func set_theater_mode(enabled: bool) -> void:
	_theater_mode = enabled
	if _dim_rect != null:
		_dim_rect.visible = not enabled
	if enabled:
		mouse_filter = Control.MOUSE_FILTER_IGNORE
		if wood_frame != null:
			# 把 WoodFrame 與所有佈局容器設為 IGNORE，讓 Button 以外的區域點擊可穿透
			# 到主場景的世界 UI（例如快速採收鈕）。Button 自帶 STOP，不受影響。
			_set_non_button_mouse_filter(wood_frame, Control.MOUSE_FILTER_IGNORE)
	else:
		mouse_filter = Control.MOUSE_FILTER_STOP
		if wood_frame != null:
			_set_non_button_mouse_filter(wood_frame, Control.MOUSE_FILTER_STOP)


## 遞迴設置 `node` 本身（若非 Button）及其所有非 Button 子節點的 mouse_filter。
## Button 節點保留其固有的 MOUSE_FILTER_STOP，確保對話按鈕仍可點擊。
func _set_non_button_mouse_filter(node: Control, filter: Control.MouseFilter) -> void:
	node.mouse_filter = filter
	for child in node.get_children():
		if child is Button:
			continue
		if child is Control:
			_set_non_button_mouse_filter(child as Control, filter)


## 劇場下「點對話外空白」等同下一步：`NpcDialogueLayer` 內 `TheaterTapThrough` 呼叫。
func advance_from_outside_tap() -> void:
	if _empty_shell_active:
		return
	if not visible:
		return
	_on_next_pressed()


## 序章用：只顯示對話框與講者名，不顯示台詞、不發 `dialogue_completed`；關閉請用 `close_empty_dialogue_frame`。
func open_empty_dialogue_frame(dialogue_id: String, speaker: String) -> void:
	_empty_shell_active = true
	_dialogue_id = dialogue_id
	_lines.clear()
	_index = 0
	_lock_next_until_line_complete = false
	_typing_interval_sec = DEFAULT_TYPING_INTERVAL_SEC
	speaker_label.text = speaker
	line_label.text = ""
	line_label.visible_characters = 0
	_is_typing = false
	_stop_typing_sfx()
	visible = true
	next_button.disabled = true
	modulate = Color.WHITE
	dialogue_opened.emit(_dialogue_id)
	line_index_changed.emit(_dialogue_id, _index)


func close_empty_dialogue_frame() -> void:
	if not _empty_shell_active:
		return
	_empty_shell_active = false
	visible = false
	speaker_label.text = ""
	line_label.text = ""
	line_label.visible_characters = 0
	_stop_typing_sfx()
	_lines.clear()
	_index = 0
	_dialogue_id = ""
	next_button.disabled = false


## 強制收合對話 UI、不發 `dialogue_completed`／`dialogue_finished`（序章媽媽退場銜接嘟嘟用）。
func dismiss_dialogue_silent() -> void:
	_empty_shell_active = false
	visible = false
	_lines.clear()
	_index = 0
	_dialogue_id = ""
	_hold_on_last_line_primary_action = false
	_lock_next_until_line_complete = false
	_is_typing = false
	_stop_typing_sfx()
	speaker_label.text = ""
	line_label.text = ""
	line_label.visible_characters = 0
	next_button.disabled = false
	next_button.visible = true
	set_dual_action_mode(false)
	modulate = Color.WHITE


func open_dialogue(
	dialogue_id: String,
	speaker: String,
	lines: PackedStringArray,
	typing_interval: float = -1.0,
	initial_alpha: float = 1.0,
	lock_next_until_line_complete: bool = false
) -> void:
	_empty_shell_active = false
	_dialogue_id = dialogue_id
	_lines = lines
	_index = 0
	_hold_on_last_line_primary_action = false
	_lock_next_until_line_complete = lock_next_until_line_complete
	if typing_interval > 0.0:
		_typing_interval_sec = typing_interval
	else:
		_typing_interval_sec = DEFAULT_TYPING_INTERVAL_SEC
	speaker_label.text = speaker
	_refresh_line()
	visible = true
	dialogue_opened.emit(_dialogue_id)
	line_index_changed.emit(_dialogue_id, _index)
	if initial_alpha < 1.0:
		modulate = Color(1.0, 1.0, 1.0, clampf(initial_alpha, 0.0, 1.0))
	else:
		modulate = Color.WHITE
	if _lock_next_until_line_complete:
		next_button.disabled = true
	else:
		next_button.disabled = false
	next_button.visible = true
	set_dual_action_mode(false)


func ensure_next_button_enabled() -> void:
	next_button.disabled = false


func set_next_button_disabled(disabled: bool) -> void:
	next_button.disabled = disabled


func set_next_button_text(text: String) -> void:
	next_button.text = text
	set_next_button_sfx_role(_default_sfx_role_for_label(text))


func set_next_button_visible(visible_flag: bool) -> void:
	next_button.visible = visible_flag
	if not visible_flag:
		secondary_button.visible = false


func set_dual_action_mode(enabled: bool, primary_text: String = "繼續", secondary_text: String = "取消") -> void:
	next_button.text = primary_text
	secondary_button.text = secondary_text
	secondary_button.visible = enabled
	set_next_button_sfx_role(_default_sfx_role_for_label(primary_text))
	set_secondary_button_sfx_role(_default_sfx_role_for_label(secondary_text))


func set_next_button_sfx_role(role: String) -> void:
	next_button.set_meta(UI_SFX_ROLE_META_KEY, role)


func set_secondary_button_sfx_role(role: String) -> void:
	secondary_button.set_meta(UI_SFX_ROLE_META_KEY, role)


func _default_sfx_role_for_label(label_text: String) -> String:
	var t: String = label_text.strip_edges().to_lower()
	if t in ["取消", "關閉", "返回", "回上頁", "back", "cancel", "close"]:
		return UI_SFX_ROLE_CANCEL
	return UI_SFX_ROLE_CONFIRM


func set_secondary_button_disabled(disabled: bool) -> void:
	secondary_button.disabled = disabled


func set_hold_on_last_line_primary_action(enabled: bool) -> void:
	_hold_on_last_line_primary_action = enabled


func replace_current_line(text: String, speaker: String = "") -> void:
	if _dialogue_id.is_empty():
		return
	if not speaker.is_empty():
		speaker_label.text = speaker
	_lines = PackedStringArray([text])
	_index = 0
	line_label.text = text
	line_label.visible_characters = -1
	_typing_elapsed_sec = 0.0
	_is_typing = false
	_stop_typing_sfx()
	line_index_changed.emit(_dialogue_id, _index)


func restore_alpha(
	duration: float = 0.4,
	trans_type: int = Tween.TRANS_LINEAR,
	ease_type: int = Tween.EASE_IN_OUT
) -> void:
	if _restore_alpha_tween != null and _restore_alpha_tween.is_running():
		_restore_alpha_tween.kill()
	_restore_alpha_tween = create_tween()
	_restore_alpha_tween.tween_property(self, "modulate:a", 1.0, duration).set_trans(trans_type).set_ease(ease_type)


func _on_next_pressed() -> void:
	if _empty_shell_active:
		return
	if _is_typing:
		_reveal_current_line_immediately()
		return
	_index += 1
	if _index >= _lines.size():
		if _hold_on_last_line_primary_action:
			_index = _lines.size() - 1
			primary_action_pressed.emit(_dialogue_id)
			return
		_stop_typing_sfx()
		visible = false
		_typing_interval_sec = DEFAULT_TYPING_INTERVAL_SEC
		modulate = Color.WHITE
		_lock_next_until_line_complete = false
		next_button.disabled = false
		set_dual_action_mode(false)
		dialogue_finished.emit(_dialogue_id)
		if has_node("/root/SignalBus"):
			var signal_bus: Node = get_node("/root/SignalBus")
			signal_bus.emit_signal("dialogue_completed", _dialogue_id)
		return
	_refresh_line()
	line_index_changed.emit(_dialogue_id, _index)
	if _lock_next_until_line_complete:
		next_button.disabled = true


func _refresh_line() -> void:
	line_label.text = _lines[_index] if _index < _lines.size() else ""
	line_label.visible_characters = 0
	_typing_elapsed_sec = 0.0
	_is_typing = not line_label.text.is_empty()
	if _is_typing:
		_start_typing_sfx()
	else:
		_stop_typing_sfx()


func _process(delta: float) -> void:
	if not visible:
		_stop_typing_sfx()
		return
	if _is_typing:
		var line_text: String = line_label.text
		var total_chars: int = line_text.length()
		if total_chars <= 0:
			_is_typing = false
			_stop_typing_sfx()
		else:
			_typing_elapsed_sec += delta
			var should_show: int = min(total_chars, int(floor(_typing_elapsed_sec / _typing_interval_sec)))
			line_label.visible_characters = should_show
			if should_show >= total_chars:
				_is_typing = false
				_stop_typing_sfx()
			else:
				_tick_typing_sfx(delta)

	if _lock_next_until_line_complete and not _is_typing:
		var t: String = line_label.text
		if t.is_empty():
			next_button.disabled = false
			_lock_next_until_line_complete = false
		else:
			var vc: int = line_label.visible_characters
			if vc >= t.length() or vc == -1:
				next_button.disabled = false
				_lock_next_until_line_complete = false


func _unhandled_input(event: InputEvent) -> void:
	if not visible:
		return
	if _theater_mode:
		return
	if event is InputEventMouseButton and event.pressed and event.button_index == MOUSE_BUTTON_LEFT:
		_on_next_pressed()
		get_viewport().set_input_as_handled()


func _reveal_current_line_immediately() -> void:
	_is_typing = false
	_stop_typing_sfx()
	line_label.visible_characters = -1
	if _lock_next_until_line_complete:
		next_button.disabled = false
		_lock_next_until_line_complete = false


## 懶初始化：第一次實際要播聲音時才載入，此時場景已完整進入 tree，import cache 確保可用。
func _ensure_typing_sfx_player() -> bool:
	if _typing_sfx_player == null or not is_instance_valid(_typing_sfx_player):
		_typing_sfx_player = AudioStreamPlayer.new()
		_typing_sfx_player.volume_db = TYPING_SFX_VOLUME_DB
		if AudioServer.get_bus_index(TYPING_SFX_BUS) >= 0:
			_typing_sfx_player.bus = TYPING_SFX_BUS
		add_child(_typing_sfx_player)
	if _typing_sfx_stream == null:
		for path in TYPING_SFX_CANDIDATE_PATHS:
			if not ResourceLoader.exists(path):
				continue
			_typing_sfx_stream = load(path) as AudioStream
			if _typing_sfx_stream != null:
				break
		if _typing_sfx_stream == null:
			if not _typing_sfx_missing_warned:
				_typing_sfx_missing_warned = true
				var paths_text := ", ".join(PackedStringArray(TYPING_SFX_CANDIDATE_PATHS))
				push_warning(
					"NpcDialogueUI: typing sfx missing. Please add one of: %s" %
					[paths_text]
				)
			return false
	_typing_sfx_player.stream = _typing_sfx_stream
	return true


func _start_typing_sfx() -> void:
	if not _ensure_typing_sfx_player():
		return
	_play_typing_sfx_once()
	_typing_sfx_retrigger_left_sec = TYPING_SFX_RETRIGGER_SEC


func _tick_typing_sfx(delta: float) -> void:
	if _typing_sfx_stream == null:
		return
	_typing_sfx_retrigger_left_sec -= delta
	if _typing_sfx_retrigger_left_sec > 0.0:
		return
	_play_typing_sfx_once()
	_typing_sfx_retrigger_left_sec = TYPING_SFX_RETRIGGER_SEC


func _play_typing_sfx_once() -> void:
	if not _ensure_typing_sfx_player():
		return
	if _typing_sfx_player.playing:
		_typing_sfx_player.stop()
	_typing_sfx_player.play()


func _stop_typing_sfx() -> void:
	_typing_sfx_retrigger_left_sec = 0.0
	if _typing_sfx_player != null and is_instance_valid(_typing_sfx_player):
		if _typing_sfx_player.playing:
			_typing_sfx_player.stop()


func _exit_tree() -> void:
	if _typing_sfx_player != null and is_instance_valid(_typing_sfx_player):
		if _typing_sfx_player.playing:
			_typing_sfx_player.stop()
		_typing_sfx_player.queue_free()
	_typing_sfx_player = null


func _apply_visual_assets() -> void:
	if wood_frame != null and ResourceLoader.exists("res://assets/ui/wood_frame.png"):
		var tex: Texture2D = load("res://assets/ui/wood_frame.png") as Texture2D
		if tex != null:
			wood_frame.texture = tex
	if ResourceLoader.exists("res://assets/ui/PixelFont.ttf"):
		var font_file: FontFile = load("res://assets/ui/PixelFont.ttf") as FontFile
		if font_file != null:
			speaker_label.add_theme_font_override("font", font_file)
			line_label.add_theme_font_override("font", font_file)
			next_button.add_theme_font_override("font", font_file)
			secondary_button.add_theme_font_override("font", font_file)
			# 與 WoodFrame 高度連動：框縮小時字級略降，避免貼到 NinePatch 邊角。
			speaker_label.add_theme_font_size_override("font_size", 13)
			line_label.add_theme_font_size_override("font_size", 12)
			next_button.add_theme_font_size_override("font_size", 12)
			secondary_button.add_theme_font_size_override("font_size", 12)


func _on_secondary_pressed() -> void:
	secondary_action_pressed.emit(_dialogue_id)
