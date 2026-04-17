extends Node

const UI_CONFIRM_SFX_PATH := "res://assets/ui/sfx_ui_tap_confirm_01.MP3"
const UI_CANCEL_SFX_PATH := "res://assets/ui/sfx_ui_tap_cancel_01.MP3"
const UI_SFX_BUS := "UI"
const UI_CONFIRM_VOLUME_DB := -6.0
const UI_CANCEL_VOLUME_DB := -3.0
const UI_SFX_ROLE_META_KEY := "ui_sfx_role"
const UI_SFX_ROLE_CONFIRM := "confirm"
const UI_SFX_ROLE_CANCEL := "cancel"
const UI_SFX_ROLE_SUPPRESS := "none"
const IGNORE_SCRIPT_PATHS := [
	"res://scripts/ui/WarehouseBagPanel.gd",
]

var _confirm_stream: AudioStream = null
var _cancel_stream: AudioStream = null
var _tracked_button_ids: Dictionary = {}


func _ready() -> void:
	_load_streams()
	var tree := get_tree()
	if tree == null:
		return
	if not tree.node_added.is_connected(_on_node_added):
		tree.node_added.connect(_on_node_added)
	call_deferred("_scan_existing_buttons")


func _scan_existing_buttons() -> void:
	var root := get_tree().root
	if root == null:
		return
	_scan_node_recursive(root)


func _on_node_added(node: Node) -> void:
	_scan_node_recursive(node)


func _scan_node_recursive(node: Node) -> void:
	if node is BaseButton:
		_register_button(node as BaseButton)
	for ch in node.get_children():
		if ch is Node:
			_scan_node_recursive(ch)


func _register_button(btn: BaseButton) -> void:
	if btn == null:
		return
	var id := btn.get_instance_id()
	if _tracked_button_ids.has(id):
		return
	var cb := Callable(self, "_on_global_button_pressed").bind(btn)
	btn.pressed.connect(cb)
	_tracked_button_ids[id] = true
	btn.tree_exited.connect(_on_button_tree_exited.bind(id), CONNECT_ONE_SHOT)


func _on_button_tree_exited(button_id: int) -> void:
	_tracked_button_ids.erase(button_id)


func _on_global_button_pressed(btn: BaseButton) -> void:
	if btn == null or not is_instance_valid(btn):
		return
	if btn.has_meta("suppress_global_ui_sfx") and bool(btn.get_meta("suppress_global_ui_sfx", false)):
		return
	if _is_under_ignored_owner(btn):
		return
	if btn.has_meta(UI_SFX_ROLE_META_KEY):
		var role: String = String(btn.get_meta(UI_SFX_ROLE_META_KEY, "")).to_lower()
		if role == UI_SFX_ROLE_SUPPRESS:
			return
		if role == UI_SFX_ROLE_CANCEL:
			_play_stream(_cancel_stream, UI_CANCEL_VOLUME_DB)
			return
		if role == UI_SFX_ROLE_CONFIRM:
			_play_stream(_confirm_stream, UI_CONFIRM_VOLUME_DB)
			return
	if _is_cancel_button(btn):
		_play_stream(_cancel_stream, UI_CANCEL_VOLUME_DB)
	else:
		_play_stream(_confirm_stream, UI_CONFIRM_VOLUME_DB)


func _is_under_ignored_owner(node: Node) -> bool:
	var cur: Node = node
	while cur != null:
		var script: Script = cur.get_script() as Script
		if script != null:
			var path := script.resource_path
			if IGNORE_SCRIPT_PATHS.has(path):
				return true
		cur = cur.get_parent()
	return false


func _is_cancel_button(btn: BaseButton) -> bool:
	var text := ""
	if btn is Button:
		text = String((btn as Button).text).strip_edges().to_lower()
	if text in ["取消", "關閉", "返回", "回上頁", "back", "cancel", "close"]:
		return true
	var nm: String = String(btn.name).to_lower()
	if nm.contains("cancel") or nm.contains("close") or nm.contains("back"):
		return true
	return false


func _load_streams() -> void:
	if ResourceLoader.exists(UI_CONFIRM_SFX_PATH):
		_confirm_stream = load(UI_CONFIRM_SFX_PATH) as AudioStream
	if ResourceLoader.exists(UI_CANCEL_SFX_PATH):
		_cancel_stream = load(UI_CANCEL_SFX_PATH) as AudioStream


func _play_stream(stream: AudioStream, volume_db: float) -> void:
	if stream == null:
		return
	var p := AudioStreamPlayer.new()
	p.stream = stream
	p.volume_db = volume_db
	var bus_idx := AudioServer.get_bus_index(UI_SFX_BUS)
	if bus_idx >= 0:
		p.bus = UI_SFX_BUS
	add_child(p)
	p.finished.connect(p.queue_free)
	p.play()
