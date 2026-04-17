extends Node

const DIALOGUE_UI_SCENE := preload("res://scenes/ui/NpcDialogueUI.tscn")
const MOM_NPC_SCENE := preload("res://scenes/npc/MomNpc.tscn") as PackedScene
const OPENING_LINES: OpeningHomesteadPrologueData = preload("res://data/dialogue/opening_homestead_prologue.tres") as OpeningHomesteadPrologueData
const NPC_DOODOO: NpcResource = preload("res://data/npc/npc_doodoo.tres") as NpcResource
const FOOD_TEX_PATH_0 := "res://assets/npc/mom/food/frame0000.png"
const FOOD_TEX_PATH_1 := "res://assets/npc/mom/food/frame0001.png"
const HOMESTEAD_CLICK_SFX_PATHS := [
	"res://assets/sfx/farm/sfxuihomestead_click_01.MP3",
	"res://assets/sfx/farm/sfxuihomestead_click_02.MP3",
	"res://assets/sfx/farm/sfxuihomestead_click_03.MP3",
]
const HOMESTEAD_CLICK_SFX_VOLUME_DB := -8.0
const PROLOGUE_BREAKFAST_RIGHT_POP_DELAY_SEC := 0.4
const PROLOGUE_BREAKFAST_FLOAT_HALF_SEC := 1.0
const PROLOGUE_BREAKFAST_FLOAT_AMP_PX := 8.0
## 序章光球：圖檔較小時放大；入場彈跳 → 懸浮上升 → 飛向底欄（飛行時間為原設計的一半＝快一倍）。
const PROLOGUE_LIGHTBALL_APPEAR_SCALE := 0.2
const PROLOGUE_LIGHTBALL_RISE_TARGET_SCALE := 2.0
const PROLOGUE_LIGHTBALL_RISE_SEC := 0.3
const PROLOGUE_LIGHTBALL_HOVER_RISE_PX := 80.0
const PROLOGUE_LIGHTBALL_HOVER_PAUSE_SEC := 0.5
const PROLOGUE_LIGHTBALL_FLIGHT_SEC := 0.3
## 飛行終點相對 `base_scale`（= 螢幕上最後多小）；要更小就調低，須維持 > 0。
const PROLOGUE_LIGHTBALL_FLIGHT_END_SCALE := 0.2

var _dialogue_layer: CanvasLayer
var _dialogue_ui: NpcDialogueUI
## 劇場：掛在 `LAYER_DIALOGUE` 內、在 `NpcDialogueUI` 之下，接收穿透根節點的點擊以觸發「下一步」。
var _theater_tap_through: Control

var _wake_overlay_host: CanvasLayer = null

## 家園序章劇場帶（116–117 動態建立；118 為常駐立繪層，`_theater_end` 不釋放）。
var _theater_shield_layer: CanvasLayer = null
var _theater_dim_layer: CanvasLayer = null
## 常駐 root `CanvasLayer`（118）：序章演員、家園／商店 NPC 立繪皆掛此層，與對話 120 同座標系。
var _npc_portrait_layer: CanvasLayer = null
var _npc_portrait_root: Node2D = null
var _theater_dim_rect: ColorRect = null
## 劇場進行中指向 `_npc_portrait_root`；收場後清空。
var _theater_actors_root: Node2D = null
var _theater_active: bool = false
## 家園「叫媽媽」：場景內 `MomNpc` 僅作錨點，畫面上為 `_npc_bust_actor`。
var _npc_bust_actor: Node = null
var _homestead_mom_call_active: bool = false
## 媽媽還原到家園時的本地座標（相對 `MainBg`；序章開頭快取）。
var _mom_homestead_pos_cache: Vector2 = Vector2(166, 259)
const BARK_SFX_PATHS := [
	"res://assets/sfx/doodoo/dog_barking_01.MP3",
	"res://assets/sfx/doodoo/dog_barking_02.MP3",
	"res://assets/sfx/doodoo/dog_barking_03.MP3",
]
const LIGHTBALL_APPEAR_SFX_PATH := "res://assets/sfx/ui/lightball_appear.mp3"
const LIGHTBALL_FLY_SFX_PATH := "res://assets/sfx/ui/lightballfly.mp3"
## 媽媽退場後嘟嘟在演員層的目標位置（與 `HomesteadScene` 媽媽站位同座標系）。
const DOODOO_PROLOGUE_STAGE_CENTER := Vector2(178.0, 218.0)
var _homestead_mom_call_l1: PackedStringArray = PackedStringArray(["來了~~~"])
var _homestead_mom_call_l2: PackedStringArray = PackedStringArray(["有事我都在，要開心喔！"])

var _theater_food_root: Control = null
## 序章食物按鈕專用互動層（LAYER_DIALOGUE+1=121）；高於 tap-through 所在的 120，使按鈕能優先接收 gui_input。
var _theater_food_layer: CanvasLayer = null
var _prologue_mom_npc: Node = null
var _doodoo_actor: AnimatedSprite2D = null
## 序章：預載 `SpriteFrames`，避免 `mom_03` 第二句才 `load` 全包貼圖造成尖峰。
var _doodoo_sf_cache: SpriteFrames = null
## 序章：`opening_doodoo_dash` 台詞關閉時打斷 `go`／`scratch`，改播 `idle`（`trans`／光球階段不用此旗標）。
var _prologue_doodoo_dash_anim_interrupt: bool = false
var _prologue_doodoo_dash_sequence_finished: bool = false
var _bark_sfx_next_idx: int = 0
## 序章：家園在 `SubViewport` 內；演員掛 root `CanvasLayer` 時須依 `SubViewportContainer` 實際矩形映射座標（`reparent(..., true)` 跨 viewport 會錯）。
var _prologue_stage_homestead: Node = null


func _ready() -> void:
	_dialogue_layer = PresentationDirector.create_canvas_layer(PresentationDirector.LAYER_DIALOGUE, "NpcDialogueLayer")
	_theater_tap_through = Control.new()
	_theater_tap_through.name = "TheaterTapThrough"
	_theater_tap_through.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	_theater_tap_through.mouse_filter = Control.MOUSE_FILTER_STOP
	_theater_tap_through.visible = false
	_theater_tap_through.gui_input.connect(_on_theater_tap_through_gui_input)
	_dialogue_layer.add_child(_theater_tap_through)
	_dialogue_ui = DIALOGUE_UI_SCENE.instantiate() as NpcDialogueUI
	_dialogue_ui.name = "NpcDialogueUI"
	_dialogue_ui.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	_dialogue_ui.mouse_filter = Control.MOUSE_FILTER_STOP
	_dialogue_layer.add_child(_dialogue_ui)
	_ensure_npc_portrait_layer()


func get_dialogue_ui() -> NpcDialogueUI:
	if _dialogue_ui != null and is_instance_valid(_dialogue_ui):
		return _dialogue_ui
	return null


func _homestead_mom_node(homestead: Node) -> Node:
	var m: Node = homestead.get_node_or_null("MainBg/MomNpc")
	if m == null:
		m = homestead.get_node_or_null("MomNpc")
	return m


func _homestead_mom_attach_parent(homestead: Node) -> Node:
	var main_bg: Node = homestead.get_node_or_null("MainBg")
	if main_bg != null:
		return main_bg
	return homestead


## 將 SubViewport 內設計座標（家園邏輯解析度）對應到 root 演員層本地座標（與光球、早餐按鈕同一空間）。用於嘟嘟台詞定點等「純設計稿座標」。
func _homestead_subviewport_point_to_theater_root_local(homestead: Node, sub_vp_canvas_pt: Vector2) -> Vector2:
	var vp := homestead.get_viewport()
	if vp == null:
		return sub_vp_canvas_pt
	var sub_vp := vp as SubViewport
	if sub_vp == null:
		return sub_vp_canvas_pt
	var container := sub_vp.get_parent() as SubViewportContainer
	if container == null:
		return sub_vp_canvas_pt
	var mapped_rect := container.get_global_rect()
	var vis := sub_vp.get_visible_rect().size
	if vis.x <= 0.0 or vis.y <= 0.0:
		return sub_vp_canvas_pt
	return mapped_rect.position + Vector2(
		sub_vp_canvas_pt.x * mapped_rect.size.x / float(vis.x),
		sub_vp_canvas_pt.y * mapped_rect.size.y / float(vis.y)
	)


func _ensure_npc_portrait_layer() -> void:
	if _npc_portrait_layer != null and is_instance_valid(_npc_portrait_layer):
		if _npc_portrait_root == null or not is_instance_valid(_npc_portrait_root):
			_npc_portrait_root = Node2D.new()
			_npc_portrait_root.name = "NpcPortraitRoot"
			_npc_portrait_layer.add_child(_npc_portrait_root)
		return
	_npc_portrait_layer = PresentationDirector.create_canvas_layer(
		PresentationDirector.LAYER_THEATER_ACTORS, "NpcPortraitLayer"
	)
	_npc_portrait_root = Node2D.new()
	_npc_portrait_root.name = "NpcPortraitRoot"
	_npc_portrait_layer.add_child(_npc_portrait_root)
	_npc_portrait_layer.visible = false


## 家園／商店：在 root 立繪層顯示與 `anchor` 同螢幕位置的 NPC 複本（`MomNpc` 等同場景）。
func show_npc_portrait_bust_at_anchor(anchor: Node2D, bust_scene: PackedScene) -> Node:
	_ensure_npc_portrait_layer()
	hide_npc_portrait_bust()
	if bust_scene == null or anchor == null:
		return null
	var inst: Node = bust_scene.instantiate()
	_npc_portrait_root.add_child(inst)
	if inst is Node2D:
		var n2 := inst as Node2D
		n2.global_position = anchor.global_position
		n2.global_scale = anchor.global_scale
		n2.global_rotation = anchor.global_rotation
	_npc_bust_actor = inst
	_npc_portrait_layer.visible = true
	return inst


## 關閉非劇場下的立繪複本（劇場進行中不呼叫）。
func hide_npc_portrait_bust() -> void:
	if _theater_active:
		return
	if _npc_bust_actor != null and is_instance_valid(_npc_bust_actor):
		var n: Node = _npc_bust_actor
		_npc_bust_actor = null
		n.queue_free()
	if _npc_portrait_layer != null and is_instance_valid(_npc_portrait_layer):
		_npc_portrait_layer.visible = false


func is_homestead_mom_call_active() -> bool:
	return _homestead_mom_call_active


func run_homestead_prologue_if_needed(homestead: Node) -> void:
	var sm: Node = get_node_or_null("/root/SaveManager")
	if sm == null or homestead == null:
		return
	if sm.has_method("is_tutorial_completed") and sm.call("is_tutorial_completed", "prologue_mom_done"):
		return
	var ui := get_dialogue_ui()
	if ui == null:
		return
	await _run_mom_opening_sequence(homestead, ui)
	if sm.has_method("set_tutorial_completed"):
		sm.call("set_tutorial_completed", "prologue_mom_done", true)
	if sm.has_method("save_now"):
		sm.call("save_now", "prologue_triggered")


func _run_mom_opening_sequence(homestead: Node, ui: NpcDialogueUI) -> void:
	var bgm: Node = get_node_or_null("/root/BgmManager")
	if bgm != null and bgm.has_method("play_context"):
		bgm.call("play_context", "prologue")
	var mom_anchor: Node = _homestead_mom_node(homestead)
	var mom_actor: Node = null
	var current_mom_expression := ""
	var lines: OpeningHomesteadPrologueData = OPENING_LINES
	_prologue_mom_npc = null
	_prologue_stage_homestead = homestead
	_doodoo_actor = null
	_doodoo_sf_cache = null

	if mom_anchor is Node2D:
		_mom_homestead_pos_cache = (mom_anchor as Node2D).position

	_theater_begin(ui)
	_theater_set_dim_visible(true)

	# 序章媽媽：與早餐相同，在 root 演員層另 instantiate 一份，絕不把 SubViewport 內錨點 reparent 出去。
	if _theater_actors_root != null:
		var inst: Node = MOM_NPC_SCENE.instantiate()
		inst.name = "MomTheaterPrologue"
		_theater_actors_root.add_child(inst)
		mom_actor = inst
		_prologue_mom_npc = inst
		if inst is Node2D and mom_anchor is CanvasItem:
			(inst as Node2D).global_transform = (mom_anchor as CanvasItem).get_global_transform_with_canvas()

	if mom_actor != null:
		mom_actor.visible = true
		var spr0: Node = mom_actor.get_node_or_null("AnimatedSprite2D")
		if spr0 is CanvasItem:
			(spr0 as CanvasItem).visible = true

	if mom_actor != null and mom_actor is CanvasItem:
		(mom_actor as CanvasItem).modulate.a = 0.0

	await _play_eyelid_open()

	current_mom_expression = _set_mom_expression(mom_actor, current_mom_expression, "idle_down")
	## 「冠冠…醒醒呀」整段：媽媽維持全透明；下一句 `mom_01`（曬屁股）框出現後才漸顯。
	await _open_dialogue_and_wait(
		ui,
		DialogueIds.OPENING_MOM_WAKE,
		"",
		lines.wake_lines,
		0.06,
		1.0,
		true
	)

	ui.ensure_next_button_enabled()

	ui.open_dialogue(DialogueIds.OPENING_MOM_01, "媽媽", lines.mom_01)
	var mom_reveal_tween: Tween = null
	if mom_actor != null and mom_actor is CanvasItem:
		var mom_canvas := mom_actor as CanvasItem
		mom_reveal_tween = homestead.create_tween()
		mom_reveal_tween.tween_property(mom_canvas, "modulate:a", 1.0, 1.5).set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_OUT)
	await _await_dialogue_completed(ui, DialogueIds.OPENING_MOM_01)
	if mom_reveal_tween != null and is_instance_valid(mom_reveal_tween) and mom_reveal_tween.is_running():
		mom_reveal_tween.kill()
	if mom_actor != null and mom_actor is CanvasItem:
		(mom_actor as CanvasItem).modulate.a = 1.0
	await _open_dialogue_and_wait(ui, DialogueIds.OPENING_MOM_02, "媽媽", lines.mom_02)
	_dismiss_breakfast_foods()

	current_mom_expression = _set_mom_expression(mom_actor, current_mom_expression, "encourage")
	ui.open_dialogue(DialogueIds.OPENING_MOM_AFTER_BREAKFAST, "媽媽", lines.mom_after_breakfast)
	await _await_mom_encourage_animation_finished_skippable(mom_actor, ui, DialogueIds.OPENING_MOM_AFTER_BREAKFAST)
	current_mom_expression = _set_mom_expression(mom_actor, current_mom_expression, "idle_down")
	# 玩家在 encourage 期間就可能按完（含快進打字）；`dialogue_completed` 若已發過，不能再死等下一次。
	if ui.visible:
		await _await_dialogue_completed(ui, DialogueIds.OPENING_MOM_AFTER_BREAKFAST)

	current_mom_expression = _set_mom_expression(mom_actor, current_mom_expression, "worry")
	await _open_dialogue_and_wait(ui, DialogueIds.OPENING_MOM_03, "媽媽", lines.mom_03)
	_prologue_doodoo_dash_anim_interrupt = false
	ui.open_dialogue(DialogueIds.OPENING_DOODOO_DASH, "嘟嘟", lines.doodoo_dash_line)
	_prologue_doodoo_dash_sequence_finished = false
	call_deferred("_prologue_deferred_doodoo_dash_sequence")
	await _await_dialogue_completed(ui, DialogueIds.OPENING_DOODOO_DASH)
	_prologue_doodoo_dash_anim_interrupt = true
	while not _prologue_doodoo_dash_sequence_finished:
		await get_tree().process_frame
	await _open_dialogue_and_wait(ui, DialogueIds.OPENING_MOM_04, "媽媽", lines.mom_04)

	current_mom_expression = _set_mom_expression(mom_actor, current_mom_expression, "idle_down")
	await _open_dialogue_and_wait(ui, DialogueIds.OPENING_MOM_CLOSING_A, "媽媽", lines.mom_closing_a)

	ui.open_dialogue(
		DialogueIds.OPENING_MOM_CLOSING_B,
		"媽媽",
		_prologue_lines_or_default(lines.mom_closing_b, PackedStringArray(["就交給你們囉加油！"]))
	)
	ui.set_next_button_disabled(true)
	await get_tree().create_timer(0.48).timeout
	await _await_mom_encourage_animation_finished_skippable(mom_actor, ui, DialogueIds.OPENING_MOM_CLOSING_B)
	await _slide_mom_off_screen(mom_actor)
	ui.dismiss_dialogue_silent()
	ui.set_next_button_disabled(false)
	await _tween_doodoo_to_center()
	ui.open_dialogue(
		DialogueIds.OPENING_DOODOO,
		"嘟嘟",
		_prologue_lines_or_default(
			lines.doodoo_lines,
			PackedStringArray(["汪！該活動一下了～", "去「戰鬥」頁看看外面的世界吧！"])
		)
	)
	await _await_dialogue_completed(ui, DialogueIds.OPENING_DOODOO)
	await _prologue_finish_doodoo_trans_and_lightball()

	_theater_end(homestead, ui, mom_anchor)
	_apply_opening_prologue_battle_hint()


func _theater_begin(ui: NpcDialogueUI) -> void:
	if _theater_active:
		return
	_theater_active = true
	ui.set_theater_mode(true)
	if _theater_tap_through != null:
		_theater_tap_through.visible = true

	_theater_shield_layer = PresentationDirector.create_canvas_layer(
		PresentationDirector.LAYER_THEATER_INPUT_SHIELD, "TheaterInputShieldLayer"
	)
	var shield := ColorRect.new()
	shield.name = "TheaterInputShield"
	shield.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	shield.mouse_filter = Control.MOUSE_FILTER_STOP
	shield.color = Color(0.0, 0.0, 0.0, 0.0)
	_theater_shield_layer.add_child(shield)

	_theater_dim_layer = PresentationDirector.create_canvas_layer(
		PresentationDirector.LAYER_THEATER_DIM, "TheaterDimLayer"
	)
	var dim := ColorRect.new()
	dim.name = "TheaterDim"
	dim.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	dim.mouse_filter = Control.MOUSE_FILTER_IGNORE
	dim.color = Color(0.0, 0.0, 0.0, 0.28)
	dim.visible = false
	_theater_dim_layer.add_child(dim)
	_theater_dim_rect = dim

	_ensure_npc_portrait_layer()
	_theater_actors_root = _npc_portrait_root
	_npc_portrait_layer.visible = true

	var food_root := Control.new()
	food_root.name = "TheaterFoodRoot"
	food_root.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	# IGNORE：food_root 本身對輸入完全透明；子節點（食物按鈕，STOP）仍獨立接收點擊。
	# 這樣非食物區域的點擊可穿透到 layer 120 的 tap-through，不會阻塞「繼續」等按鈕。
	food_root.mouse_filter = Control.MOUSE_FILTER_IGNORE
	# 食物按鈕需高於 tap-through（LAYER_DIALOGUE=120）才能優先收到 gui_input；
	# 掛在獨立的 121 層，與 NPC 演員層（118）分離以免影響渲染堆疊。
	_theater_food_layer = PresentationDirector.create_canvas_layer(
		PresentationDirector.LAYER_DIALOGUE + 1, "TheaterFoodLayer"
	)
	_theater_food_layer.add_child(food_root)
	_theater_food_root = food_root

	if not ui.dialogue_opened.is_connected(_on_prologue_dialogue_opened):
		ui.dialogue_opened.connect(_on_prologue_dialogue_opened)
	if not ui.line_index_changed.is_connected(_on_prologue_line_index_changed):
		ui.line_index_changed.connect(_on_prologue_line_index_changed)

	call_deferred("_deferred_precache_and_stage_doodoo")


func _theater_set_dim_visible(on: bool) -> void:
	if _theater_dim_rect != null and is_instance_valid(_theater_dim_rect):
		_theater_dim_rect.visible = on


func _theater_end(_homestead: Node, ui: NpcDialogueUI, mom_anchor: Node) -> void:
	if not _theater_active:
		return
	if _dialogue_ui != null:
		if _dialogue_ui.dialogue_opened.is_connected(_on_prologue_dialogue_opened):
			_dialogue_ui.dialogue_opened.disconnect(_on_prologue_dialogue_opened)
		if _dialogue_ui.line_index_changed.is_connected(_on_prologue_line_index_changed):
			_dialogue_ui.line_index_changed.disconnect(_on_prologue_line_index_changed)
	if _doodoo_actor != null and is_instance_valid(_doodoo_actor):
		_doodoo_actor.queue_free()
	_doodoo_actor = null
	_doodoo_sf_cache = null

	# 序章媽媽為演員層複本，直接釋放；場景內錨點從未 reparent，只還原本機座標。
	if _prologue_mom_npc != null and is_instance_valid(_prologue_mom_npc):
		if _npc_portrait_root != null and _prologue_mom_npc.get_parent() == _npc_portrait_root:
			_prologue_mom_npc.queue_free()
	_prologue_mom_npc = null

	if mom_anchor != null and is_instance_valid(mom_anchor):
		if mom_anchor is Node2D:
			(mom_anchor as Node2D).position = _mom_homestead_pos_cache
		if mom_anchor is CanvasItem:
			(mom_anchor as CanvasItem).modulate = Color.WHITE
		mom_anchor.visible = false

	if _theater_food_root != null and is_instance_valid(_theater_food_root):
		for ch in _theater_food_root.get_children():
			if is_instance_valid(ch):
				ch.queue_free()
		_theater_food_root.queue_free()
		_theater_food_root = null
	if _theater_food_layer != null and is_instance_valid(_theater_food_layer):
		_theater_food_layer.queue_free()
	_theater_food_layer = null

	_theater_actors_root = null
	if _npc_portrait_layer != null and is_instance_valid(_npc_portrait_layer):
		_npc_portrait_layer.visible = false

	if _theater_dim_layer != null and is_instance_valid(_theater_dim_layer):
		_theater_dim_layer.queue_free()
	_theater_dim_layer = null
	_theater_dim_rect = null

	if _theater_shield_layer != null and is_instance_valid(_theater_shield_layer):
		_theater_shield_layer.queue_free()
	_theater_shield_layer = null

	if _wake_overlay_host != null and is_instance_valid(_wake_overlay_host):
		_wake_overlay_host.queue_free()
	_wake_overlay_host = null

	ui.set_theater_mode(false)
	if _theater_tap_through != null:
		_theater_tap_through.visible = false
	_theater_active = false
	_prologue_stage_homestead = null


func _on_theater_tap_through_gui_input(event: InputEvent) -> void:
	if not _theater_active or _dialogue_ui == null:
		return
	if not _dialogue_ui.visible or not _dialogue_ui.is_theater_mode():
		return
	var advance := false
	if event is InputEventMouseButton and event.pressed and event.button_index == MOUSE_BUTTON_LEFT:
		advance = true
	elif event is InputEventScreenTouch and event.pressed:
		advance = true
	if advance:
		_dialogue_ui.advance_from_outside_tap()
		get_viewport().set_input_as_handled()


func _on_prologue_dialogue_opened(dialogue_id: String) -> void:
	if not _theater_active:
		return
	match dialogue_id:
		DialogueIds.OPENING_MOM_02:
			_spawn_breakfast_foods()
		DialogueIds.OPENING_DOODOO:
			if _doodoo_actor != null and is_instance_valid(_doodoo_actor):
				if _doodoo_actor.animation != &"bark":
					_doodoo_try_play("idle")
		DialogueIds.OPENING_DOODOO_DASH:
			_ensure_doodoo_actor()
			_align_doodoo_behind_mom()
			_reveal_doodoo_if_staged_hidden()
			_prologue_mom_nudge_right(64.0)
			_play_bark_sfx_if_available()
		DialogueIds.OPENING_MOM_04:
			_prologue_doodoo_play_roll_then_idle_when_finished()
		DialogueIds.OPENING_MOM_CLOSING_A:
			_doodoo_try_play("go")
		DialogueIds.OPENING_MOM_CLOSING_B:
			if _prologue_mom_npc != null and _prologue_mom_npc.has_method("play_expression"):
				_prologue_mom_npc.call("play_expression", "encourage")
			_play_bark_sfx_if_available()


func _on_prologue_line_index_changed(_dialogue_id: String, _line_index: int) -> void:
	if _dialogue_id == DialogueIds.OPENING_DOODOO and _line_index == 1:
		_doodoo_try_play("bark")
		_play_bark_sfx_if_available()


func _prologue_lines_or_default(lines: PackedStringArray, fallback: PackedStringArray) -> PackedStringArray:
	if lines == null or lines.is_empty():
		return fallback
	return lines


func _slide_mom_off_screen(mom_npc: Node) -> void:
	if mom_npc == null or not is_instance_valid(mom_npc):
		return
	if not mom_npc is CanvasItem:
		return
	var mom_canvas := mom_npc as CanvasItem
	var tw := create_tween()
	tw.set_parallel(true)
	tw.tween_property(mom_npc, "position:x", (mom_npc as Node2D).position.x + 96.0, 0.45).set_trans(Tween.TRANS_CUBIC).set_ease(Tween.EASE_IN)
	tw.parallel().tween_property(mom_canvas, "modulate:a", 0.0, 0.45)
	await tw.finished


func _tween_doodoo_to_center() -> void:
	if _doodoo_actor == null or not is_instance_valid(_doodoo_actor):
		return
	var target := DOODOO_PROLOGUE_STAGE_CENTER
	if _prologue_stage_homestead != null and is_instance_valid(_prologue_stage_homestead):
		target = _homestead_subviewport_point_to_theater_root_local(_prologue_stage_homestead, DOODOO_PROLOGUE_STAGE_CENTER)
	var spr := _doodoo_actor as Node2D
	var tw := create_tween()
	tw.tween_property(spr, "position", target, 0.38).set_trans(Tween.TRANS_CUBIC).set_ease(Tween.EASE_OUT)
	await tw.finished


func run_homestead_mom_call_dialogue(homestead: Node) -> void:
	var mom_anchor: Node = _homestead_mom_node(homestead)
	if mom_anchor == null:
		return
	var ui := get_dialogue_ui()
	if ui == null:
		return
	_homestead_mom_call_active = true
	var bust: Node = null
	if mom_anchor is Node2D:
		bust = show_npc_portrait_bust_at_anchor(mom_anchor as Node2D, MOM_NPC_SCENE)
	var actor: Node = bust if bust != null else mom_anchor
	# 與序章相同：關閉對話 UI 內建全螢幕 Dim（非劇場時 Dim 會蓋住主場景，媽媽在世界層看起來偏暗）。
	ui.set_theater_mode(true)
	await _open_dialogue_and_wait(ui, DialogueIds.HOMESTEAD_MOM_CALL_1, "媽媽", _homestead_mom_call_l1)
	ui.open_dialogue(DialogueIds.HOMESTEAD_MOM_CALL_2, "媽媽", _homestead_mom_call_l2)
	if actor != null and actor.has_method("play_expression"):
		actor.call("play_expression", "encourage")
	await _await_mom_encourage_animation_finished_skippable(actor, ui, DialogueIds.HOMESTEAD_MOM_CALL_2)
	if actor != null and is_instance_valid(actor) and actor.has_method("play_expression"):
		actor.call("play_expression", "idle_down")
	# 玩家在 encourage 期間就可能按完最後一句；`dialogue_completed` 若已發過，不能在這裡死等下一次（否則收合邏輯不跑、要再按叫媽媽才藏）。
	if ui.visible:
		await _await_dialogue_completed(ui, DialogueIds.HOMESTEAD_MOM_CALL_2)
	hide_npc_portrait_bust()
	ui.set_theater_mode(false)
	_homestead_mom_call_active = false


func _await_mom_encourage_animation_finished(mom_npc: Node) -> void:
	var spr := mom_npc.get_node_or_null("AnimatedSprite2D") as AnimatedSprite2D
	if spr == null or spr.sprite_frames == null:
		return
	if not spr.sprite_frames.has_animation("encourage"):
		return
	if spr.sprite_frames.get_animation_loop("encourage"):
		push_warning("NpcDialoguePresenter: mom encourage is looped; skipping animation_finished wait")
		return
	var safety: int = 0
	while spr.animation != &"encourage" and safety < 90 and is_instance_valid(spr):
		await get_tree().process_frame
		safety += 1
	if not is_instance_valid(spr) or spr.animation != &"encourage":
		push_warning("NpcDialoguePresenter: mom encourage animation not active; skip wait")
		return
	# 自然播完，或玩家按繼續被 `_snap_mom_to_idle_expression` 切走動畫時，皆結束等待。
	while is_instance_valid(spr) and spr.animation == &"encourage":
		if not spr.is_playing():
			break
		await get_tree().process_frame


## 玩家按「繼續」翻頁或關閉對話時，打斷尚未播完的 encourage，與對話框同步。
func _await_mom_encourage_animation_finished_skippable(mom_npc: Node, ui: NpcDialogueUI, active_dialogue_id: String) -> void:
	var cb_line := func(did: String, li: int) -> void:
		if did != active_dialogue_id or li < 1:
			return
		_snap_mom_to_idle_expression(mom_npc)
	var cb_done := func(did: String) -> void:
		if did != active_dialogue_id:
			return
		_snap_mom_to_idle_expression(mom_npc)
	ui.line_index_changed.connect(cb_line)
	ui.dialogue_finished.connect(cb_done)
	await _await_mom_encourage_animation_finished(mom_npc)
	if ui.line_index_changed.is_connected(cb_line):
		ui.line_index_changed.disconnect(cb_line)
	if ui.dialogue_finished.is_connected(cb_done):
		ui.dialogue_finished.disconnect(cb_done)


func _snap_mom_to_idle_expression(mom_npc: Node) -> void:
	if mom_npc == null or not is_instance_valid(mom_npc):
		return
	if mom_npc.has_method("play_expression"):
		mom_npc.call("play_expression", "idle_down")


func _prologue_mom_nudge_right(dx: float) -> void:
	if _prologue_mom_npc is Node2D:
		var m := _prologue_mom_npc as Node2D
		var tw := create_tween()
		tw.tween_property(m, "position:x", m.position.x + dx, 0.35).set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_OUT)


## 早餐圖：使用 ResourceLoader（相容所有平台，含 HTML5）。
func _load_food_texture_png(res_path: String) -> Texture2D:
	if not ResourceLoader.exists(res_path):
		push_warning("NpcDialoguePresenter: food texture not found: %s" % res_path)
		return null
	var res: Resource = load(res_path)
	if res is Texture2D:
		return res as Texture2D
	push_warning("NpcDialoguePresenter: food texture loaded but not Texture2D: %s" % res_path)
	return null


func _spawn_breakfast_foods() -> void:
	if _theater_food_root == null:
		return
	for ch in _theater_food_root.get_children():
		ch.queue_free()
	var labels: PackedStringArray = PackedStringArray(["蒸餃", "蛋糕"])
	for i in 2:
		var food_path: String = FOOD_TEX_PATH_0 if i == 0 else FOOD_TEX_PATH_1
		var ftex: Texture2D = _load_food_texture_png(food_path)
		var b: BaseButton
		if ftex != null:
			var tb := TextureButton.new()
			tb.ignore_texture_size = true
			tb.stretch_mode = TextureButton.STRETCH_KEEP_ASPECT_CENTERED
			tb.texture_normal = ftex
			b = tb
		else:
			var btn := Button.new()
			btn.flat = true
			btn.text = labels[i] if i < labels.size() else "?"
			b = btn
		b.name = "BreakfastFood%d" % i
		b.mouse_filter = Control.MOUSE_FILTER_STOP
		# Breakfast buttons use dedicated homestead click SFX; avoid duplicate global UI click.
		b.set_meta("suppress_global_ui_sfx", true)
		b.custom_minimum_size = Vector2(84, 78) if i == 0 else Vector2(100, 93)
		var base := Vector2(96.0 + float(i) * 108.0, 238.0)
		if i == 0:
			base += Vector2(-70.0, -35.0)
		else:
			base += Vector2(45.0, 15.0)
		b.position = base
		b.pivot_offset = b.custom_minimum_size * 0.5
		b.pressed.connect(_on_breakfast_food_pressed.bind(b))
		_theater_food_root.add_child(b)
		b.scale = Vector2(0.72, 0.72)
		if i == 1:
			b.visible = false
		var tw_in := b.create_tween()
		if i == 1:
			tw_in.tween_interval(PROLOGUE_BREAKFAST_RIGHT_POP_DELAY_SEC)
			tw_in.tween_callback(func() -> void:
				if is_instance_valid(b):
					b.visible = true
			)
		tw_in.tween_property(b, "scale", Vector2.ONE, 0.2).set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)
		tw_in.finished.connect(_prologue_breakfast_spawn_in_finished.bind(b))


func _prologue_breakfast_spawn_in_finished(b: BaseButton) -> void:
	if b == null or not is_instance_valid(b) or b.has_meta("_prologue_food_dismissing"):
		return
	var base_y: float = b.position.y
	var tw_f := b.create_tween().set_loops()
	var half: float = PROLOGUE_BREAKFAST_FLOAT_HALF_SEC
	var amp: float = PROLOGUE_BREAKFAST_FLOAT_AMP_PX
	tw_f.tween_property(b, "position:y", base_y - amp, half).set_trans(Tween.TRANS_SINE).set_ease(Tween.EASE_IN_OUT)
	tw_f.tween_property(b, "position:y", base_y + amp, half).set_trans(Tween.TRANS_SINE).set_ease(Tween.EASE_IN_OUT)
	b.set_meta("_prologue_food_float_tween", tw_f)


func _stop_breakfast_food_float(ctrl: Control) -> void:
	if ctrl == null or not is_instance_valid(ctrl):
		return
	if not ctrl.has_meta("_prologue_food_float_tween"):
		return
	var ft: Tween = ctrl.get_meta("_prologue_food_float_tween") as Tween
	if ft != null and is_instance_valid(ft):
		ft.kill()
	ctrl.remove_meta("_prologue_food_float_tween")


func _on_breakfast_food_pressed(food_btn: BaseButton) -> void:
	if food_btn == null or not is_instance_valid(food_btn):
		return
	_play_random_homestead_click_sfx()
	_bounce_out_control(food_btn as Control)


func _play_random_homestead_click_sfx() -> void:
	if HOMESTEAD_CLICK_SFX_PATHS.is_empty():
		return
	var path := String(HOMESTEAD_CLICK_SFX_PATHS[randi() % HOMESTEAD_CLICK_SFX_PATHS.size()])
	if not ResourceLoader.exists(path):
		return
	var stream: AudioStream = load(path) as AudioStream
	if stream == null:
		return
	var player := AudioStreamPlayer.new()
	player.stream = stream
	player.volume_db = HOMESTEAD_CLICK_SFX_VOLUME_DB
	add_child(player)
	player.finished.connect(player.queue_free)
	player.play()


func _dismiss_breakfast_foods() -> void:
	if _theater_food_root == null:
		return
	for ch in _theater_food_root.get_children():
		if ch is Control:
			_stop_breakfast_food_float(ch as Control)
			_bounce_out_control(ch as Control)


func _bounce_out_control(ctrl: Control) -> void:
	if ctrl == null or not is_instance_valid(ctrl):
		return
	if ctrl.has_meta("_prologue_food_dismissing"):
		return
	_stop_breakfast_food_float(ctrl)
	ctrl.set_meta("_prologue_food_dismissing", true)
	var tw := create_tween()
	tw.tween_property(ctrl, "scale", Vector2(1.15, 0.85), 0.08)
	tw.parallel().tween_property(ctrl, "position:y", ctrl.position.y - 72.0, 0.22).set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_IN)
	tw.parallel().tween_property(ctrl, "modulate:a", 0.0, 0.22)
	tw.finished.connect(ctrl.queue_free)


func _precache_doodoo_sprite_frames() -> void:
	if _doodoo_sf_cache != null:
		return
	if NPC_DOODOO != null and not NPC_DOODOO.sprite_frames_path.is_empty() and ResourceLoader.exists(NPC_DOODOO.sprite_frames_path):
		_doodoo_sf_cache = load(NPC_DOODOO.sprite_frames_path) as SpriteFrames
	else:
		_doodoo_sf_cache = PrologueTheaterFx.build_doodoo_sprite_frames()


func _play_doodoo_idle_on(spr: AnimatedSprite2D) -> void:
	var sf: SpriteFrames = spr.sprite_frames
	if sf == null or sf.get_animation_names().is_empty():
		return
	var default_anim := "idle"
	if NPC_DOODOO != null and not NPC_DOODOO.default_animation.is_empty() and sf.has_animation(NPC_DOODOO.default_animation):
		default_anim = NPC_DOODOO.default_animation
	if sf.has_animation("idle"):
		spr.play("idle")
	elif sf.has_animation(default_anim):
		spr.play(default_anim)
	else:
		spr.play(sf.get_animation_names()[0])


func _attach_doodoo_sprite_frames_to(spr: AnimatedSprite2D) -> bool:
	_precache_doodoo_sprite_frames()
	if _doodoo_sf_cache == null or _doodoo_sf_cache.get_animation_names().is_empty():
		return false
	spr.sprite_frames = _doodoo_sf_cache
	_play_doodoo_idle_on(spr)
	return true


func _deferred_precache_and_stage_doodoo() -> void:
	if not _theater_active or _theater_actors_root == null:
		return
	if _doodoo_actor != null and is_instance_valid(_doodoo_actor):
		return
	var spr := AnimatedSprite2D.new()
	spr.name = "DoodooTheater"
	if not _attach_doodoo_sprite_frames_to(spr):
		spr.queue_free()
		return
	spr.modulate.a = 0.0
	spr.position = _doodoo_local_pos_behind_mom()
	spr.scale = _doodoo_stage_scale()
	spr.z_index = -1
	_theater_actors_root.add_child(spr)
	_doodoo_actor = spr


func _ensure_doodoo_actor() -> void:
	if _theater_actors_root == null:
		return
	if _doodoo_actor != null and is_instance_valid(_doodoo_actor):
		return
	var spr := AnimatedSprite2D.new()
	spr.name = "DoodooTheater"
	if not _attach_doodoo_sprite_frames_to(spr):
		spr.queue_free()
		return
	spr.modulate.a = 1.0
	spr.position = _doodoo_local_pos_behind_mom()
	spr.scale = _doodoo_stage_scale()
	spr.z_index = -1
	_theater_actors_root.add_child(spr)
	_doodoo_actor = spr


func _align_doodoo_behind_mom() -> void:
	if _doodoo_actor != null and is_instance_valid(_doodoo_actor) and _doodoo_actor is Node2D:
		(_doodoo_actor as Node2D).position = _doodoo_local_pos_behind_mom()


func _reveal_doodoo_if_staged_hidden() -> void:
	if _doodoo_actor == null or not is_instance_valid(_doodoo_actor):
		return
	var ci := _doodoo_actor as CanvasItem
	if ci.modulate.a >= 0.99:
		return
	var tw := create_tween()
	tw.tween_property(ci, "modulate:a", 1.0, 0.14).set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_OUT)


func _doodoo_local_pos_behind_mom() -> Vector2:
	if _prologue_mom_npc is Node2D:
		return (_prologue_mom_npc as Node2D).position + Vector2(-58.0, -10.0)
	return Vector2(108.0, 360.0)


func _doodoo_stage_scale() -> Vector2:
	if _prologue_mom_npc is Node2D:
		return (_prologue_mom_npc as Node2D).scale
	return Vector2.ONE


func _doodoo_try_play(anim: String) -> void:
	if _doodoo_actor == null or not is_instance_valid(_doodoo_actor):
		return
	var sf: SpriteFrames = _doodoo_actor.sprite_frames
	if sf == null:
		return
	if sf.has_animation(anim):
		_doodoo_actor.play(anim)


## 序章 `mom_04`：roll 播完自動 idle，避免玩家看完 roll 後停在最後一格空檔。
func _prologue_doodoo_play_roll_then_idle_when_finished() -> void:
	if _doodoo_actor == null or not is_instance_valid(_doodoo_actor):
		return
	var dd := _doodoo_actor as AnimatedSprite2D
	if dd.animation_finished.is_connected(_on_prologue_doodoo_roll_finished):
		dd.animation_finished.disconnect(_on_prologue_doodoo_roll_finished)
	_doodoo_try_play("roll")
	if not is_instance_valid(dd):
		return
	var sf := dd.sprite_frames
	if sf == null or not sf.has_animation(&"roll"):
		return
	if sf.get_animation_loop(&"roll"):
		return
	dd.animation_finished.connect(_on_prologue_doodoo_roll_finished, CONNECT_ONE_SHOT)


func _on_prologue_doodoo_roll_finished() -> void:
	if not _theater_active:
		return
	if _doodoo_actor == null or not is_instance_valid(_doodoo_actor):
		return
	var dd := _doodoo_actor as AnimatedSprite2D
	if dd.animation != &"roll":
		return
	_doodoo_try_play("idle")


func _prologue_deferred_doodoo_dash_sequence() -> void:
	await _prologue_doodoo_dash_go_scratch_idle_async()
	_prologue_doodoo_dash_sequence_finished = true


## `opening_doodoo_dash` 開著時：`go` → `scratch` → `idle`；`_prologue_doodoo_dash_anim_interrupt` 為 true 時改播 `idle` 並結束。
func _prologue_doodoo_dash_go_scratch_idle_async():
	await get_tree().process_frame
	if _doodoo_actor == null or not is_instance_valid(_doodoo_actor):
		return
	var dd: AnimatedSprite2D = _doodoo_actor
	var sf: SpriteFrames = dd.sprite_frames
	if sf == null:
		_doodoo_try_play("idle")
		return
	if sf.has_animation("go"):
		_doodoo_try_play("go")
		await _prologue_await_doodoo_dash_clip(dd, "go")
	if _prologue_doodoo_dash_anim_interrupt:
		_doodoo_try_play("idle")
		return
	if sf.has_animation("scratch"):
		_doodoo_try_play("scratch")
		await _prologue_await_doodoo_dash_clip(dd, "scratch")
	if _prologue_doodoo_dash_anim_interrupt:
		_doodoo_try_play("idle")
		return
	_doodoo_try_play("idle")


func _prologue_await_doodoo_dash_clip(dd: AnimatedSprite2D, anim_name: String) -> void:
	var want := StringName(anim_name)
	while is_instance_valid(dd):
		if _prologue_doodoo_dash_anim_interrupt:
			return
		if dd.animation != want:
			return
		if not dd.is_playing():
			return
		await get_tree().process_frame


func _play_bark_sfx_if_available() -> void:
	if BARK_SFX_PATHS.is_empty():
		return
	var stream: AudioStream = null
	var path_count := BARK_SFX_PATHS.size()
	for i in range(path_count):
		var idx := (_bark_sfx_next_idx + i) % path_count
		var path := String(BARK_SFX_PATHS[idx])
		if not ResourceLoader.exists(path):
			continue
		stream = load(path) as AudioStream
		if stream != null:
			_bark_sfx_next_idx = (idx + 1) % path_count
			break
	if stream == null:
		return
	var player := AudioStreamPlayer.new()
	player.stream = stream
	player.bus = "Master"
	add_child(player)
	player.finished.connect(player.queue_free)
	player.play()


func _play_sfx_if_available(path: String, bus: String = "Master", volume_db: float = 0.0) -> void:
	if path.is_empty() or not ResourceLoader.exists(path):
		return
	var stream: AudioStream = load(path) as AudioStream
	if stream == null:
		return
	var player := AudioStreamPlayer.new()
	player.stream = stream
	player.bus = bus
	player.volume_db = volume_db
	add_child(player)
	player.finished.connect(player.queue_free)
	player.play()


func _prologue_finish_doodoo_trans_and_lightball() -> void:
	if _theater_actors_root == null:
		return
	var dd: AnimatedSprite2D = _doodoo_actor
	if dd != null and is_instance_valid(dd):
		var sff: SpriteFrames = dd.sprite_frames
		if sff != null and sff.has_animation("trans"):
			dd.play("trans")
			while is_instance_valid(dd) and dd.is_playing():
				await get_tree().process_frame
		dd.queue_free()
		_doodoo_actor = null
	await _prologue_tween_lightball_to_battle_tab()


func _prologue_tween_lightball_to_battle_tab() -> void:
	if _theater_actors_root == null:
		return
	var spr: Node2D
	var anim_spr := PrologueTheaterFx.build_lightball_animated_sprite(PrologueTheaterFx.LIGHTBALL_FRAME_SEC)
	if anim_spr != null:
		anim_spr.name = "LightballTheater"
		anim_spr.modulate = Color(1.0, 0.95, 0.55, 1.0)
		spr = anim_spr
	else:
		var s2 := Sprite2D.new()
		s2.name = "LightballTheater"
		s2.modulate = Color(1.0, 0.95, 0.55, 1.0)
		var tex: Texture2D = PrologueTheaterFx.load_lightball_texture()
		if tex != null:
			s2.texture = tex
		spr = s2
	spr.position = Vector2(190.0, 240.0)
	_theater_actors_root.add_child(spr)
	_play_sfx_if_available(LIGHTBALL_APPEAR_SFX_PATH)
	await get_tree().process_frame

	var appear_scale := Vector2(PROLOGUE_LIGHTBALL_APPEAR_SCALE, PROLOGUE_LIGHTBALL_APPEAR_SCALE)
	var rise_scale := Vector2(PROLOGUE_LIGHTBALL_RISE_TARGET_SCALE, PROLOGUE_LIGHTBALL_RISE_TARGET_SCALE)
	spr.scale = appear_scale
	var from_local: Vector2 = spr.position
	var rise_to_local: Vector2 = from_local + Vector2(0.0, -PROLOGUE_LIGHTBALL_HOVER_RISE_PX)
	var tw_rise := create_tween()
	tw_rise.set_parallel(true)
	tw_rise.tween_property(spr, "position", rise_to_local, PROLOGUE_LIGHTBALL_RISE_SEC)\
		.set_trans(Tween.TRANS_CUBIC)\
		.set_ease(Tween.EASE_OUT)
	tw_rise.parallel().tween_property(spr, "scale", rise_scale, PROLOGUE_LIGHTBALL_RISE_SEC)\
		.set_trans(Tween.TRANS_QUAD)\
		.set_ease(Tween.EASE_OUT)
	await tw_rise.finished
	if not is_instance_valid(spr):
		return
	if PROLOGUE_LIGHTBALL_HOVER_PAUSE_SEC > 0.0:
		await get_tree().create_timer(PROLOGUE_LIGHTBALL_HOVER_PAUSE_SEC).timeout
		if not is_instance_valid(spr):
			return

	_play_sfx_if_available(LIGHTBALL_FLY_SFX_PATH)
	var from: Vector2 = spr.global_position
	var to: Vector2 = _get_battle_tab_target_global()
	var mid: Vector2 = (from + to) * 0.5 + Vector2(0.0, -140.0)
	var tw := create_tween()
	tw.set_parallel(true)
	var update_pos: Callable = func(u: float) -> void:
		if not is_instance_valid(spr):
			return
		var t: float = clampf(u, 0.0, 1.0)
		spr.global_position = (
			from * (1.0 - t) * (1.0 - t) + mid * 2.0 * (1.0 - t) * t + to * t * t
		)
	tw.tween_method(update_pos, 0.0, 1.0, PROLOGUE_LIGHTBALL_FLIGHT_SEC)
	var end_scale := Vector2(PROLOGUE_LIGHTBALL_FLIGHT_END_SCALE, PROLOGUE_LIGHTBALL_FLIGHT_END_SCALE)
	tw.tween_property(spr, "scale", end_scale, PROLOGUE_LIGHTBALL_FLIGHT_SEC).set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_IN)
	await tw.finished
	if is_instance_valid(spr):
		spr.queue_free()


func _get_battle_tab_target_global() -> Vector2:
	var cs: Node = get_tree().current_scene
	if cs is MainShellScene:
		return (cs as MainShellScene).get_opening_battle_hint_target_global()
	return Vector2(180.0, 600.0)


func _apply_opening_prologue_battle_hint() -> void:
	var cs: Node = get_tree().current_scene
	if cs is MainShellScene:
		(cs as MainShellScene).apply_opening_prologue_battle_hint()


func _set_mom_expression(mom_npc: Node, current: String, expr: String) -> String:
	if current == expr:
		return current
	if mom_npc != null and mom_npc.has_method("play_expression"):
		mom_npc.call("play_expression", expr)
	return expr


## 序章慢醒：先全黑閉幕 → 睜開約 1/4 → 再闔上 → 最後完全睜開。Wake 自第一幀套上；眼皮在 `LAYER_EYELID_FX`。
func _play_eyelid_open() -> void:
	if _wake_overlay_host != null and is_instance_valid(_wake_overlay_host):
		_wake_overlay_host.queue_free()
		_wake_overlay_host = null

	_wake_overlay_host = PresentationDirector.create_canvas_layer(
		PresentationDirector.LAYER_WAKE_OVERLAY, "WakeOverlayHost"
	)
	var wake_rect := ColorRect.new()
	wake_rect.name = "WakeOverlay"
	wake_rect.set_anchors_preset(Control.PRESET_FULL_RECT)
	wake_rect.color = Color.BLACK
	wake_rect.modulate = Color(1, 1, 1, 0.4)
	wake_rect.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_wake_overlay_host.add_child(wake_rect)

	var blink_layer: CanvasLayer = PresentationDirector.create_canvas_layer(
		PresentationDirector.LAYER_EYELID_FX, "EyelidFxLayer"
	)
	var rect := get_viewport().get_visible_rect()
	var w: float = rect.size.x
	var h: float = rect.size.y
	var half_h: float = h * 0.5
	var open_top: float = -half_h
	var open_bottom: float = h
	var closed_top: float = 0.0
	var closed_bottom: float = half_h
	const PEEK_FRAC := 0.25
	var top_peek: float = -PEEK_FRAC * half_h
	var bot_peek: float = half_h + PEEK_FRAC * half_h

	var top_lid := ColorRect.new()
	top_lid.color = Color.BLACK
	top_lid.mouse_filter = Control.MOUSE_FILTER_IGNORE
	top_lid.size = Vector2(w, half_h)
	top_lid.position = Vector2(0.0, closed_top)

	var bottom_lid := ColorRect.new()
	bottom_lid.color = Color.BLACK
	bottom_lid.mouse_filter = Control.MOUSE_FILTER_IGNORE
	bottom_lid.size = Vector2(w, half_h)
	bottom_lid.position = Vector2(0.0, closed_bottom)

	blink_layer.add_child(top_lid)
	blink_layer.add_child(bottom_lid)

	await get_tree().create_timer(0.14).timeout

	var tw_peek := create_tween()
	tw_peek.tween_property(top_lid, "position:y", top_peek, 0.55).set_trans(Tween.TRANS_CUBIC).set_ease(Tween.EASE_OUT)
	tw_peek.parallel().tween_property(bottom_lid, "position:y", bot_peek, 0.55).set_trans(Tween.TRANS_CUBIC).set_ease(Tween.EASE_OUT)
	await tw_peek.finished

	await get_tree().create_timer(0.1).timeout

	var tw_reclose := create_tween()
	tw_reclose.tween_property(top_lid, "position:y", closed_top, 0.42).set_trans(Tween.TRANS_CUBIC).set_ease(Tween.EASE_IN)
	tw_reclose.parallel().tween_property(bottom_lid, "position:y", closed_bottom, 0.42).set_trans(Tween.TRANS_CUBIC).set_ease(Tween.EASE_IN)
	await tw_reclose.finished

	await get_tree().create_timer(0.12).timeout

	var tw_open := create_tween()
	tw_open.tween_property(top_lid, "position:y", open_top, 1.2).set_trans(Tween.TRANS_LINEAR)
	tw_open.parallel().tween_property(bottom_lid, "position:y", open_bottom, 1.2).set_trans(Tween.TRANS_LINEAR)
	await tw_open.finished

	top_lid.queue_free()
	bottom_lid.queue_free()
	blink_layer.queue_free()


func _open_dialogue_and_wait(
	ui: NpcDialogueUI,
	dialogue_id: String,
	speaker: String,
	lines: PackedStringArray,
	typing_interval: float = -1.0,
	initial_alpha: float = 1.0,
	lock_next_until_line_complete: bool = false
) -> void:
	ui.open_dialogue(
		dialogue_id,
		speaker,
		lines,
		typing_interval,
		initial_alpha,
		lock_next_until_line_complete
	)
	await _await_dialogue_completed(ui, dialogue_id)


func _await_dialogue_completed(ui: NpcDialogueUI, dialogue_id: String) -> void:
	var signal_bus: Node = get_node_or_null("/root/SignalBus")
	if signal_bus != null:
		while true:
			var completed_id: String = await signal_bus.dialogue_completed
			if completed_id == dialogue_id:
				break
	else:
		push_error("NpcDialoguePresenter: SignalBus missing; using NpcDialogueUI.dialogue_finished fallback.")
		while true:
			var completed_fb: String = await ui.dialogue_finished
			if completed_fb == dialogue_id:
				break
