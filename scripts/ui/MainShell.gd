extends Control
class_name MainShellScene

enum TabId { BATTLE, PET, HOME, SHOP, SYSTEM }

const SCENE_MAP: String = "res://scenes/WorldMapScene.tscn"
const SCENE_PET: String = "res://scenes/PetUpgradeScene.tscn"
const SCENE_HOME: String = "res://scenes/HomesteadScene.tscn"
const SCENE_SHOP: String = "res://scenes/ShopScene.tscn"
const SCENE_SETTINGS: String = "res://scenes/SettingsScene.tscn"
## 分頁 SubViewport 邏輯解析度（手冊／`SUBVIEWPORT_ROOT_CANVAS_CONTRACT.md` 所稱之 360×640；拆成 int const 以避開少數版本對 `const Vector2i(...)` 的限制）。
const DESIGN_VIEWPORT_WIDTH := 360
const DESIGN_VIEWPORT_HEIGHT := 640
## 新手教學／序章提示箭頭（美術預設朝下；旋轉可改指向）。
const TUTORIAL_ARROW_TEXTURE_PATH := "res://assets/ui/itemslot/inv_tab_change.png"
const TUTORIAL_ARROW_SCALE := 0.3

@onready var stamina_label: Label = %StaminaLabel
@onready var gold_label: Label = %GoldLabel
@onready var content_host: MarginContainer = %ContentHost
@onready var tab_subviewport: SubViewport = %TabSubViewport
@onready var bottom_bg: TextureRect = %BottomBg
@onready var selected_indicator: TextureRect = %TabSelectedBg
@onready var btn_battle: Button = %TabBattle
@onready var btn_pet: Button = %TabPet
@onready var btn_home: Button = %TabHome
@onready var btn_shop: Button = %TabShop
@onready var btn_system: Button = %TabSystem

var _current_tab: int = -1
var _indicator_tween: Tween


func _ready() -> void:
	btn_battle.pressed.connect(_on_tab_battle)
	btn_pet.pressed.connect(_on_tab_pet)
	btn_home.pressed.connect(_on_tab_home)
	btn_shop.pressed.connect(_on_tab_shop)
	btn_system.pressed.connect(_on_tab_system)
	_apply_tab_visual_assets()
	_bind_signal_bus()
	_refresh_currency_from_save()
	var first_tab: int = TabId.HOME
	if has_node("/root/GameFlow"):
		var gf: Node = get_node("/root/GameFlow")
		if gf.has_method("consume_shell_tab"):
			first_tab = int(gf.call("consume_shell_tab"))
	_select_tab(first_tab)


func _bind_signal_bus() -> void:
	if has_node("/root/StageSignals"):
		var st: Node = get_node("/root/StageSignals")
		if st.has_signal("stamina_changed") and not st.stamina_changed.is_connected(_on_stamina_changed):
			st.stamina_changed.connect(_on_stamina_changed)
	if has_node("/root/EconomySignals"):
		var ec: Node = get_node("/root/EconomySignals")
		if ec.has_signal("currency_changed") and not ec.currency_changed.is_connected(_on_currency_changed):
			ec.currency_changed.connect(_on_currency_changed)
	if not has_node("/root/SignalBus"):
		return
	var bus: Node = get_node("/root/SignalBus")
	if bus.has_signal("npc_paper_doll_mode_requested") and not bus.npc_paper_doll_mode_requested.is_connected(_on_paper_doll_requested):
		bus.npc_paper_doll_mode_requested.connect(_on_paper_doll_requested)
	if bus.has_signal("dialogue_completed") and not bus.dialogue_completed.is_connected(_on_dialogue_completed_hint):
		bus.dialogue_completed.connect(_on_dialogue_completed_hint)
	if bus.has_signal("request_navigation") and not bus.request_navigation.is_connected(_on_request_navigation):
		bus.request_navigation.connect(_on_request_navigation)


func _refresh_currency_from_save() -> void:
	if not has_node("/root/SaveManager"):
		return
	var sm: Node = get_node("/root/SaveManager")
	if not sm.has_method("get_stamina_snapshot") or not sm.has_method("get_currency"):
		return
	var snap: Dictionary = sm.call("get_stamina_snapshot") as Dictionary
	var cur: int = int(snap.get("current_stamina", 0))
	var mx: int = int(snap.get("max_stamina", 1))
	stamina_label.text = "體力 %d/%d" % [cur, mx]
	var gold: int = int(sm.call("get_currency", "gold", 0))
	gold_label.text = "金幣 %d" % gold


func _on_stamina_changed(current: int, max_value: int) -> void:
	stamina_label.text = "體力 %d/%d" % [current, max_value]


func _on_currency_changed(currency_id: String, new_value: int) -> void:
	if currency_id == "gold":
		gold_label.text = "金幣 %d" % new_value


func _on_tab_battle() -> void:
	_press_feedback(btn_battle)
	_select_tab(TabId.BATTLE)


func _on_tab_pet() -> void:
	_press_feedback(btn_pet)
	_select_tab(TabId.PET)


func _on_tab_home() -> void:
	_press_feedback(btn_home)
	_select_tab(TabId.HOME)


func _on_tab_shop() -> void:
	_press_feedback(btn_shop)
	_select_tab(TabId.SHOP)


func _on_tab_system() -> void:
	_press_feedback(btn_system)
	_select_tab(TabId.SYSTEM)


func _select_tab(tab: int) -> void:
	_current_tab = tab
	_sync_bgm_for_tab(tab)
	_clear_content()
	match tab:
		TabId.BATTLE:
			_push_scene(SCENE_MAP)
		TabId.PET:
			_push_scene(SCENE_PET)
		TabId.HOME:
			_push_scene(SCENE_HOME)
		TabId.SHOP:
			_push_scene(SCENE_SHOP)
		TabId.SYSTEM:
			_push_scene(SCENE_SETTINGS)
	_update_tab_styles()


func _sync_bgm_for_tab(tab: int) -> void:
	var bgm: Node = get_node_or_null("/root/BgmManager")
	if bgm == null or not bgm.has_method("play_context"):
		return
	match tab:
		TabId.BATTLE:
			bgm.call("play_context", "world_map")
		TabId.PET:
			bgm.call("play_context", "pet")
		TabId.HOME:
			bgm.call("play_context", "home")
		TabId.SHOP:
			bgm.call("play_context", "shop")
		TabId.SYSTEM:
			if bgm.has_method("keep_current"):
				bgm.call("keep_current")


func _clear_content() -> void:
	# 使用 free() 而非 queue_free()：確保舊分頁場景在同幀內釋放，避免 WebGL 與切換時序問題（見 `ARCHITECTURE.md` §E-8）。
	# `SubViewport`／`SubViewportContainer` 固定在 `MainShell.tscn`，與頂欄同為靜態排版；僅替換子場景。
	if tab_subviewport == null:
		return
	for child in tab_subviewport.get_children():
		child.free()


func _push_scene(path: String) -> void:
	if not ResourceLoader.exists(path):
		push_warning("MainShell: missing scene %s" % path)
		return
	var packed: PackedScene = load(path) as PackedScene
	if packed == null:
		return
	var inst: Node = packed.instantiate()
	tab_subviewport.add_child(inst)
	# 主分頁切回寵物時強制從背包開始（避免仍停在詳情／進化子頁）
	if path == SCENE_PET and inst.has_method("_reset_nav_to_bag"):
		inst.call_deferred("_reset_nav_to_bag")


func _update_tab_styles() -> void:
	_set_tab_active(btn_battle, _current_tab == TabId.BATTLE)
	_set_tab_active(btn_pet, _current_tab == TabId.PET)
	_set_tab_active(btn_home, _current_tab == TabId.HOME)
	_set_tab_active(btn_shop, _current_tab == TabId.SHOP)
	_set_tab_active(btn_system, _current_tab == TabId.SYSTEM)
	call_deferred("_first_frame_sync")


func _set_tab_active(button: Button, active: bool) -> void:
	if active:
		button.modulate = Color(1.2, 1.2, 1.2, 1.0)
	else:
		button.modulate = Color(0.7, 0.7, 0.7, 0.7)


func _apply_tab_visual_assets() -> void:
	_try_set_texture_rect(bottom_bg, "res://assets/ui/tab_bar_bg.png")
	_try_set_texture_rect(selected_indicator, "res://assets/ui/tab_selected_bg.png")
	_try_set_button_icon(btn_battle, "res://assets/ui/icon/icon_001.png")
	_try_set_button_icon(btn_pet, "res://assets/ui/icon/icon_002.png")
	_try_set_button_icon(btn_home, "res://assets/ui/icon/icon_003.png")
	_try_set_button_icon(btn_shop, "res://assets/ui/icon/icon_004.png")
	_try_set_button_icon(btn_system, "res://assets/ui/icon/icon_005.png")
	btn_battle.text = ""
	btn_pet.text = ""
	btn_home.text = ""
	btn_shop.text = ""
	btn_system.text = ""
	btn_battle.flat = true
	btn_pet.flat = true
	btn_home.flat = true
	btn_shop.flat = true
	btn_system.flat = true
	selected_indicator.visible = selected_indicator.texture != null


func _try_set_texture_rect(node: TextureRect, path: String) -> void:
	if node == null or not ResourceLoader.exists(path):
		return
	var tex: Texture2D = load(path) as Texture2D
	if tex != null:
		node.texture = tex


func _try_set_button_icon(button: Button, path: String) -> void:
	if button == null or not ResourceLoader.exists(path):
		return
	var tex: Texture2D = load(path) as Texture2D
	if tex != null:
		button.icon = tex
		button.text = ""


func _sync_selected_indicator(animated: bool = true) -> void:
	if selected_indicator == null:
		return
	var target: Control = _tab_to_button(_current_tab)
	if target == null:
		return
	var target_position: Vector2 = target.global_position - selected_indicator.get_parent().global_position
	if selected_indicator.texture != null:
		var tex_size: Vector2 = selected_indicator.texture.get_size()
		if tex_size.x > 0.0 and tex_size.y > 0.0:
			selected_indicator.size = tex_size
		else:
			selected_indicator.size = Vector2(52, 30)
	else:
		selected_indicator.size = Vector2(52, 30)
	target_position += (target.size - selected_indicator.size) * 0.5
	target_position.y -= 2.0
	selected_indicator.visible = true
	selected_indicator.z_index = -1
	if not animated:
		selected_indicator.position = target_position
		return
	if _indicator_tween != null and _indicator_tween.is_running():
		_indicator_tween.kill()
	_indicator_tween = create_tween()
	_indicator_tween.tween_property(selected_indicator, "position", target_position, 0.25).set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)


func _first_frame_sync() -> void:
	await get_tree().process_frame
	_sync_selected_indicator(false)


func _press_feedback(button: Button) -> void:
	if button == null:
		return
	button.pivot_offset = button.size * 0.5
	var tw: Tween = create_tween()
	tw.tween_property(button, "scale", Vector2(0.92, 0.92), 0.06)
	tw.tween_property(button, "scale", Vector2(1.04, 1.04), 0.08)
	tw.tween_property(button, "scale", Vector2.ONE, 0.06)


func _tab_to_button(tab: int) -> Control:
	match tab:
		TabId.BATTLE:
			return btn_battle
		TabId.PET:
			return btn_pet
		TabId.HOME:
			return btn_home
		TabId.SHOP:
			return btn_shop
		TabId.SYSTEM:
			return btn_system
	return null


func _emit_game_flow_shell_tab(tab: int) -> void:
	var bus: Node = get_node_or_null("/root/SignalBus")
	if bus != null and bus.has_signal("game_flow_shell_tab_requested"):
		bus.emit_signal("game_flow_shell_tab_requested", tab)


func _emit_game_flow_homestead_shop(shop_type: String) -> void:
	var bus: Node = get_node_or_null("/root/SignalBus")
	if bus != null and bus.has_signal("game_flow_homestead_shop_requested"):
		bus.emit_signal("game_flow_homestead_shop_requested", shop_type)


func _emit_game_flow_world_map_stage_focus(stage_id: String) -> void:
	var bus: Node = get_node_or_null("/root/SignalBus")
	if bus != null and bus.has_signal("game_flow_world_map_stage_focus_requested"):
		bus.emit_signal("game_flow_world_map_stage_focus_requested", stage_id)


func _on_request_navigation(screen: String, sub: String) -> void:
	var key := String(screen).to_upper()
	match key:
		"SHOP":
			if sub == "blacksmith":
				_emit_game_flow_shell_tab(GameFlow.TAB_HOME)
				_emit_game_flow_homestead_shop("blacksmith")
				_select_tab(TabId.HOME)
			else:
				_emit_game_flow_shell_tab(GameFlow.TAB_SHOP)
				_select_tab(TabId.SHOP)
		"STAGE":
			var stage_id := String(sub).strip_edges()
			if stage_id.is_empty():
				stage_id = GameFlow.DEFAULT_WORLD_MAP_STAGE_ID
			_emit_game_flow_shell_tab(GameFlow.TAB_BATTLE)
			_emit_game_flow_world_map_stage_focus(stage_id)
			_select_tab(TabId.BATTLE)
		"HOME", "HOMESTEAD":
			_emit_game_flow_shell_tab(GameFlow.TAB_HOME)
			_select_tab(TabId.HOME)
		"PET":
			_emit_game_flow_shell_tab(GameFlow.TAB_PET)
			_select_tab(TabId.PET)
		_:
			push_warning("MainShell: unknown request_navigation screen=%s sub=%s" % [screen, sub])


func pop_to_home() -> void:
	_select_tab(TabId.HOME)


func _on_dialogue_completed_hint(dialogue_id: String) -> void:
	# `opening_doodoo` 的切分頁／箭頭改由 `NpcDialoguePresenter` 在光球與劇場收束後呼叫
	# `apply_opening_prologue_battle_hint()`，避免對話 `dialogue_completed` 一觸發就清掉家園。
	if dialogue_id == DialogueIds.OPENING_DOODOO:
		return


## 序章光球落地後：切戰鬥分頁並顯示暫時教學箭頭（原 `_on_dialogue_completed_hint` 內容）。
func apply_opening_prologue_battle_hint() -> void:
	_emit_game_flow_shell_tab(GameFlow.TAB_BATTLE)
	_select_tab(TabId.BATTLE)
	var g := Vector2(btn_battle.global_position.x + 1.0, btn_battle.global_position.y - 56.0)
	var local_pos: Vector2 = get_global_transform().affine_inverse() * g
	show_tutorial_arrow(local_pos, 0.0)


## 顯示教學箭頭（共用圖檔，固定比例）。`rotation_rad` 可改指向；漂浮方向會依箭頭指向自動切成上下或左右。
func show_tutorial_arrow(at_local_position: Vector2, rotation_rad: float = 0.0, float_loops: int = 4, float_distance: float = 10.0, float_duration: float = 0.28) -> TextureRect:
	var arrow := TextureRect.new()
	arrow.name = "TutorialArrow"
	arrow.size = Vector2(64, 64)
	arrow.position = at_local_position
	arrow.pivot_offset = arrow.size * 0.5
	arrow.rotation = rotation_rad
	arrow.scale = Vector2.ONE * TUTORIAL_ARROW_SCALE
	arrow.z_index = 55
	arrow.mouse_filter = Control.MOUSE_FILTER_IGNORE
	if ResourceLoader.exists(TUTORIAL_ARROW_TEXTURE_PATH):
		var tex: Texture2D = load(TUTORIAL_ARROW_TEXTURE_PATH) as Texture2D
		if tex != null:
			arrow.texture = tex
			arrow.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
	else:
		var fallback := Label.new()
		fallback.text = "↓"
		fallback.add_theme_font_size_override("font_size", 32)
		arrow.add_child(fallback)
	add_child(arrow)
	var base_pos: Vector2 = arrow.position
	var float_delta: Vector2 = _get_tutorial_arrow_float_delta(rotation_rad, float_distance)
	var tw: Tween = arrow.create_tween().set_loops(float_loops)
	tw.tween_property(arrow, "position", base_pos + float_delta, float_duration)
	tw.tween_property(arrow, "position", base_pos, float_duration)
	tw.finished.connect(arrow.queue_free)
	return arrow


func _get_tutorial_arrow_float_delta(rotation_rad: float, float_distance: float) -> Vector2:
	var pointing_dir: Vector2 = Vector2.DOWN.rotated(rotation_rad)
	if absf(pointing_dir.x) >= absf(pointing_dir.y):
		return Vector2(-signf(pointing_dir.x) * float_distance, 0.0)
	return Vector2(0.0, -signf(pointing_dir.y) * float_distance)


func get_opening_battle_hint_target_global() -> Vector2:
	return btn_battle.get_global_rect().get_center()


func _on_paper_doll_requested(npc_id: String) -> void:
	var dlg: AcceptDialog = AcceptDialog.new()
	dlg.title = "裝扮模式（骨架）"
	dlg.dialog_text = "NPC %s 紙娃娃介面待美術與存檔欄位完整後擴充。" % npc_id
	add_child(dlg)
	dlg.popup_centered()
	dlg.confirmed.connect(dlg.queue_free)
