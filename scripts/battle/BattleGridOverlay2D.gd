@tool
extends Node2D
## 掛在 BattlefieldRoot 下，在 **2D 編輯器視窗** 顯示 3×3 格線（不依賴執行遊戲）。
## 座標直接讀 BattleGridManager 的 @export（grid_origin_x/y、cell_w/h），與執行期邏輯一致。

@export var grid_manager_path: NodePath = NodePath("../../BattleGridManager")
## 執行遊戲時是否仍顯示格線（預設關，避免與正式美術重疊；編輯器永遠繪製）
@export var visible_in_game: bool = false
@export var fill_color: Color = Color(0.65, 0.65, 0.65, 0.12)
@export var border_color: Color = Color(0.85, 0.85, 0.85, 0.55)
@export var border_width: float = 2.0
## 格內縮（px），避免與鄰格線條完全重疊
@export var cell_inset: float = 3.0


func _ready() -> void:
	if not Engine.is_editor_hint() and not visible_in_game:
		visible = false
	queue_redraw()


func _process(_delta: float) -> void:
	if Engine.is_editor_hint():
		queue_redraw()


func _draw() -> void:
	var gm: BattleGridManager = get_node_or_null(grid_manager_path) as BattleGridManager
	if gm == null:
		return
	var half_w: float = gm.cell_w * 0.5
	var half_h: float = gm.cell_h * 0.5
	var inset: float = clampf(cell_inset, 0.0, minf(half_w, half_h) * 0.45)
	for row in range(BattleGridManager.ROWS):
		for col in range(BattleGridManager.COLS):
			var center := Vector2(
				gm.grid_origin_x + float(col) * gm.cell_w,
				gm.grid_origin_y + float(row) * gm.cell_h
			)
			var local_c := to_local(center)
			var rect := Rect2(
				local_c.x - half_w + inset,
				local_c.y - half_h + inset,
				gm.cell_w - inset * 2.0,
				gm.cell_h - inset * 2.0
			)
			draw_rect(rect, fill_color, true)
			draw_rect(rect, border_color, false, border_width)
