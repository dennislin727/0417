extends Node2D
class_name BattleTelegraphLayer

## 在 3×3 格位上疊加「即將命中」的地板紅色圓形警示（外圈固定、內圈隨時間長大）。
## 必須掛在 BattlefieldRoot（與棋盤同一座標系），否則格心座標與 CanvasLayer 對不齊。
## BattleManager 在 Boss 施法前呼叫 show_warning()；
## windup 結束後呼叫 clear_warning()，或波次切換時呼叫 clear_all()。

var _cells: Array[BattleCellCircleWarning] = []
## 每次 show_warning／clear 遞增，避免舊 timer 回呼清到新警示。
var _warn_generation: Array[int] = []


func _ready() -> void:
	z_index = 40


## 由 BattleManager._ready() 在 grid 初始化後呼叫一次
func setup(cell_positions: Array, cell_size: Vector2) -> void:
	for child in get_children():
		child.queue_free()
	_cells.clear()
	_warn_generation.clear()

	for i in range(cell_positions.size()):
		var cell := BattleCellCircleWarning.new()
		cell.name = "TelegraphCell_%d" % i
		cell.size = cell_size
		cell.position = (cell_positions[i] as Vector2) - cell_size * 0.5
		cell.mouse_filter = Control.MOUSE_FILTER_IGNORE
		cell.visible = false
		add_child(cell)
		_cells.append(cell)
		_warn_generation.append(0)


## 在 cell_idx 格顯示圓形警示，內圈在 duration 內長大；結束後自動清除。
## 若該格已有警示則重置計時與進度。
func show_warning(cell_idx: int, duration: float) -> void:
	if cell_idx < 0 or cell_idx >= _cells.size():
		return
	_warn_generation[cell_idx] += 1
	var gen: int = _warn_generation[cell_idx]

	var cell := _cells[cell_idx]
	cell.visible = true
	cell.reset_visual()
	cell.begin_windup(duration)

	var timer := get_tree().create_timer(maxf(0.05, duration), true, false, true)
	timer.timeout.connect(func() -> void:
		if cell_idx >= _cells.size():
			return
		if _warn_generation[cell_idx] != gen:
			return
		clear_warning(cell_idx)
	)


## 立即清除 cell_idx 格的警示
func clear_warning(cell_idx: int) -> void:
	if cell_idx < 0 or cell_idx >= _cells.size():
		return
	_warn_generation[cell_idx] += 1
	var cell := _cells[cell_idx]
	cell.visible = false
	cell.set_process(false)
	cell.reset_visual()


## 清除所有格位警示（波次切換時呼叫）
func clear_all() -> void:
	for i in range(_cells.size()):
		clear_warning(i)
