extends Node2D
## 戰鬥封印：畫圈選怪 + 法陣長壓（對齊舊專案流程；無場上主角，僅 UI 濾鏡／儀式動畫）。
class_name BattleSealManager

const GROUP_NAME := "battle_seal_manager"

## TRANSITIONING：畫圈已鎖定，等待大劍／法陣前；此時不可再畫線（否則藍線會在延遲期間亂長）。
enum SealState { IDLE, EYE_INTRO, DRAWING, TRANSITIONING, HOLDING, RESULT }

signal seal_ui_requested(is_show: bool)
signal seal_draw_progress(progress: float)
signal seal_draw_confirmed()
signal seal_sword_fall_finished()
signal seal_button_reset_requested()
signal seal_hint_text(text: String)

var battle_manager: BattleManager

var current_state: int = SealState.IDLE
@onready var line_2d: Line2D = Line2D.new()
var points: PackedVector2Array = []
var target_enemy: PetAnimController = null
var is_pressing_target: bool = false
var _intro_drawing_started: bool = false

const SEAL_SWORD_WAIT_TIME := 0.5
const DRAW_MIN_POINTS := 15
const DRAW_CLOSE_DIST := 180.0
const DRAW_SAMPLE_DIST := 12.0
const DRAW_PROGRESS_DIV := 35.0
## 長壓判定：用精靈錨點 + 較大半徑（舊專案約 180；戰鬥 UI／座標誤差需放寬）。
const FIND_RADIUS := 300.0
const SEAL_INTRO_FALLBACK_SEC := 2.8


func _ready() -> void:
	add_child(line_2d)
	line_2d.width = 15.0
	line_2d.default_color = Color(0.4, 0.8, 1.0, 0.6)
	line_2d.begin_cap_mode = Line2D.LINE_CAP_ROUND
	line_2d.end_cap_mode = Line2D.LINE_CAP_ROUND
	line_2d.visible = false
	line_2d.z_index = 20
	add_to_group(GROUP_NAME)
	if not seal_sword_fall_finished.is_connected(_on_seal_sword_fall_finished):
		seal_sword_fall_finished.connect(_on_seal_sword_fall_finished)


## 供 `BattleSealingComponent` 延遲呼叫，避免 tween 同一幀發信號 UI 來不及接。
func emit_seal_hint_deferred(text: String) -> void:
	seal_hint_text.emit(text)


func is_seal_ritual_active() -> bool:
	return current_state != SealState.IDLE


func request_start_seal() -> void:
	if battle_manager == null:
		return
	if not battle_manager.can_player_start_battle_seal():
		return
	if current_state != SealState.IDLE:
		return
	start_seal_sequence()


func request_toggle_off() -> void:
	if current_state == SealState.HOLDING:
		cancel_seal()
	elif current_state == SealState.EYE_INTRO or current_state == SealState.DRAWING:
		cancel_seal()


func start_seal_sequence() -> void:
	points.clear()
	line_2d.clear_points()
	line_2d.visible = false
	_intro_drawing_started = false
	Engine.time_scale = 1.0
	current_state = SealState.EYE_INTRO
	if battle_manager != null:
		battle_manager.notify_battle_seal_ritual(true)
	seal_ui_requested.emit(true)
	# 允許按鈕按下後立即進入可畫圈狀態，不受 open/idle 動畫串接卡住。
	call_deferred("notify_seal_intro_complete")
	## 改為由 `BattleSealUI` 在 `open` 播完（或無 open 時立刻）呼叫 `notify_seal_intro_complete`，與美術 0~12 幀對齊；此處僅保險逾時。
	var tw := get_tree().create_timer(SEAL_INTRO_FALLBACK_SEC, true, true, true)
	if not tw.timeout.is_connected(_on_seal_intro_fallback_timeout):
		tw.timeout.connect(_on_seal_intro_fallback_timeout)


func _on_seal_intro_fallback_timeout() -> void:
	if current_state == SealState.EYE_INTRO:
		notify_seal_intro_complete()


## 由 `BattleSealUI` 在 `open` 動畫結束後呼叫（或無 `open` 時 defer 呼叫）。
func notify_seal_intro_complete() -> void:
	if _intro_drawing_started:
		return
	if current_state != SealState.EYE_INTRO:
		return
	_intro_drawing_started = true
	current_state = SealState.DRAWING
	points.clear()
	line_2d.clear_points()
	line_2d.visible = true


func _enemy_anchor_screen_px(e: PetAnimController) -> Vector2:
	if e == null:
		return Vector2.ZERO
	var anchor: Node2D = e
	if e.animated_sprite != null:
		anchor = e.animated_sprite
	return get_viewport().get_canvas_transform() * anchor.global_position


func _unhandled_input(event: InputEvent) -> void:
	match current_state:
		SealState.DRAWING:
			_handle_drawing_input(event)
		SealState.HOLDING:
			_handle_holding_input(event)
		_:
			pass


func _handle_drawing_input(event: InputEvent) -> void:
	if event is InputEventMouseButton and event.button_index != MOUSE_BUTTON_LEFT:
		return
	if (event is InputEventScreenTouch or event is InputEventMouseButton) and not event.pressed:
		_finish_drawing()
	## 下筆第一點：舊專案只靠移動累點，在部分裝置上「按下後幾乎不動」會沒有點；補上一筆避免永遠無法閉合。
	if (event is InputEventScreenTouch or event is InputEventMouseButton) and event.pressed:
		var lp0 := _screen_px_to_line_local(event.position)
		if points.is_empty():
			points.append(lp0)
			line_2d.add_point(lp0)
			seal_draw_progress.emit(clampf(1.0 / DRAW_PROGRESS_DIV, 0.0, 1.0))
	if event is InputEventScreenDrag or event is InputEventMouseMotion:
		var lp := _screen_px_to_line_local(event.position)
		if points.size() == 0 or points[-1].distance_to(lp) > DRAW_SAMPLE_DIST:
			points.append(lp)
			line_2d.add_point(lp)
			var progress := clampf(float(points.size()) / DRAW_PROGRESS_DIV, 0.0, 1.0)
			seal_draw_progress.emit(progress)


func _finish_drawing() -> void:
	if current_state != SealState.DRAWING:
		return
	if points.size() > DRAW_MIN_POINTS and points[0].distance_to(points[-1]) < DRAW_CLOSE_DIST:
		## points 為 Line2D 本地座標；選怪需與 `event.position` 同一空間（視窗像素），對齊舊專案 canvas inverse 思路。
		var center := _line_local_to_screen_px(_circle_center())
		target_enemy = _find_sealable_enemy_at_screen(center)
		if is_instance_valid(target_enemy) and target_enemy.get_node_or_null("BattleSealingComponent") != null:
			current_state = SealState.TRANSITIONING
			points.clear()
			line_2d.clear_points()
			line_2d.visible = false
			await _transition_to_holding_visuals()
		else:
			_fail_and_reset()
	else:
		_fail_and_reset()


func _transition_to_holding_visuals() -> void:
	Engine.time_scale = 1.0
	seal_draw_confirmed.emit()
	var tw := get_tree().create_timer(SEAL_SWORD_WAIT_TIME, true, true)
	await tw.timeout
	_execute_sword_fall()


func _execute_sword_fall() -> void:
	line_2d.visible = false
	if is_instance_valid(target_enemy):
		var comp: Node = target_enemy.get_node("BattleSealingComponent")
		if comp != null and comp.has_method("start_struggle"):
			comp.call("start_struggle")
	current_state = SealState.HOLDING
	points.clear()
	line_2d.clear_points()


func _handle_holding_input(event: InputEvent) -> void:
	var screen_size := get_viewport_rect().size
	if event is InputEventScreenTouch or event is InputEventScreenDrag:
		if event.position.y > screen_size.y * 0.75 and event.position.x < screen_size.x * 0.5:
			return
	if event is InputEventMouseMotion:
		var mm := event as InputEventMouseMotion
		if mm.position.y > screen_size.y * 0.75 and mm.position.x < screen_size.x * 0.5:
			return
	if event is InputEventScreenTouch or event is InputEventMouseButton:
		var touching := _is_touching_enemy_screen(event.position)
		if event.pressed:
			if touching:
				is_pressing_target = true
				get_viewport().set_input_as_handled()
		else:
			is_pressing_target = false
	elif event is InputEventScreenDrag or event is InputEventMouseMotion:
		var pos: Vector2
		if event is InputEventScreenDrag:
			pos = (event as InputEventScreenDrag).position
		else:
			pos = (event as InputEventMouseMotion).position
		var mouse_held := false
		if event is InputEventMouseMotion:
			mouse_held = (event as InputEventMouseMotion).button_mask & MOUSE_BUTTON_MASK_LEFT != 0
		if is_pressing_target or mouse_held:
			if _is_touching_enemy_screen(pos):
				if mouse_held and not is_pressing_target:
					is_pressing_target = true
				get_viewport().set_input_as_handled()
			else:
				is_pressing_target = false


func resolve_sealing(success: bool) -> void:
	_intro_drawing_started = false
	current_state = SealState.RESULT
	is_pressing_target = false
	points.clear()
	line_2d.clear_points()
	line_2d.visible = false
	if battle_manager != null:
		battle_manager.on_battle_seal_resolve(success, target_enemy)
	var tw := get_tree().create_timer(1.2, true, false, true)
	await tw.timeout
	seal_button_reset_requested.emit()
	current_state = SealState.IDLE
	target_enemy = null
	if battle_manager != null:
		battle_manager.notify_battle_seal_ritual(false)


## 視窗像素（`InputEvent.position`）→ 本條 Line2D 的 local，藍線才會畫在手指底下（CanvasLayer / Control 根場景必做）。
func _screen_px_to_line_local(screen_px: Vector2) -> Vector2:
	return line_2d.get_global_transform_with_canvas().affine_inverse() * screen_px


## Line2D 本地一點 → 視窗像素，供與敵人 `global_position` 轉成視窗後比對。
func _line_local_to_screen_px(local_pt: Vector2) -> Vector2:
	return line_2d.get_global_transform_with_canvas() * local_pt


func _is_touching_enemy_screen(screen_pos: Vector2) -> bool:
	if not is_instance_valid(target_enemy):
		return false
	var enemy_screen := _enemy_anchor_screen_px(target_enemy)
	return enemy_screen.distance_to(screen_pos) < FIND_RADIUS


func _find_sealable_enemy_at_screen(center_screen: Vector2) -> PetAnimController:
	var nodes := get_tree().get_nodes_in_group("battle_sealable")
	var closest: PetAnimController = null
	var best := FIND_RADIUS
	for m in nodes:
		if not m is PetAnimController:
			continue
		var e := m as PetAnimController
		if e.is_dead or e.monster_data == null:
			continue
		var e_screen := _enemy_anchor_screen_px(e)
		var d := e_screen.distance_to(center_screen)
		if d < best:
			best = d
			closest = e
	return closest


func _circle_center() -> Vector2:
	var sum := Vector2.ZERO
	for p in points:
		sum += p
	return sum / float(points.size())


func cancel_seal() -> void:
	_intro_drawing_started = false
	if is_instance_valid(target_enemy):
		var comp: Node = target_enemy.get_node_or_null("BattleSealingComponent")
		if comp != null and comp.has_method("force_cancel_from_battle"):
			comp.call("force_cancel_from_battle")
	Engine.time_scale = 1.0
	seal_ui_requested.emit(false)
	current_state = SealState.IDLE
	points.clear()
	line_2d.clear_points()
	line_2d.visible = false
	is_pressing_target = false
	target_enemy = null
	seal_button_reset_requested.emit()
	if battle_manager != null:
		battle_manager.notify_battle_seal_ritual(false)


func _fail_and_reset() -> void:
	cancel_seal()


func _on_seal_sword_fall_finished() -> void:
	# 留空：此 signal 由 BattleSealUI 收尾時發送，預留後續串接用。
	pass
