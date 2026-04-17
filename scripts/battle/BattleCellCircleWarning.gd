extends Control
class_name BattleCellCircleWarning

## 單格地板警示：外圈固定半徑，內部填色隨時間長大至接近外圈（命中前）。
## 座標與舊版 ColorRect 一致：`position` 為格左上角、`size` 為格尺寸。

const RING_WIDTH_PX: float = 3.2

var _windup_sec: float = 1.0
var _elapsed: float = 0.0


func reset_visual() -> void:
	_elapsed = 0.0
	queue_redraw()


func begin_windup(duration_sec: float) -> void:
	_windup_sec = maxf(0.05, duration_sec)
	_elapsed = 0.0
	set_process(true)
	queue_redraw()


func _ready() -> void:
	mouse_filter = MOUSE_FILTER_IGNORE


func _process(delta: float) -> void:
	_elapsed += delta
	queue_redraw()


func _draw() -> void:
	var center: Vector2 = size * 0.5
	var max_r: float = minf(size.x, size.y) * 0.48
	if max_r < 2.0:
		return
	var p: float = clampf(_elapsed / _windup_sec, 0.0, 1.0)
	var t_fill: float = ease(p, -1.35)
	var inner0: float = maxf(2.5, max_r * 0.07)
	var fill_r: float = lerpf(inner0, max_r, t_fill)

	var ring_col := Color(0.62, 0.05, 0.04, lerpf(0.52, 0.88, p))
	var fill_col := Color(0.95, 0.22, 0.14, lerpf(0.22, 0.5, p))

	draw_circle(center, fill_r, fill_col)
	draw_arc(center, max_r, 0.0, TAU, 48, ring_col, RING_WIDTH_PX, true)
