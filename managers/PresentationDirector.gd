extends Node

## 全螢幕／氛圍呈現的單一出口（架構手冊 §8.2）。
## 新功能請由此建立 `CanvasLayer`，勿在任意 Autoload 直接 `CanvasLayer.new()` 掛層而不登記。

const LAYER_TOAST := 90
const LAYER_WAKE_OVERLAY := 115
## 劇場堆疊（數字介於 Wake 與對話之間；繪製順序見 `docs/THEATER_VS_HOMESTEAD_LINES.md` 附錄）。
const LAYER_THEATER_INPUT_SHIELD := 116
const LAYER_THEATER_DIM := 117
const LAYER_THEATER_ACTORS := 118
## 119：保留。插入新劇場層前請先更新 `docs/SUBVIEWPORT_ROOT_CANVAS_CONTRACT.md` §4 與本檔附錄。
## 對話層高於 118：`NpcDialogueUI` 內全屏 Dim 若仍顯示會蓋演員——劇場時禁用內建 Dim、壓暗用 117（見 `docs/THEATER_VS_HOMESTEAD_LINES.md` §4.1）。
const LAYER_DIALOGUE := 120
const LAYER_EYELID_FX := 125

var _registered_layers: Array[CanvasLayer] = []


func _ready() -> void:
	name = "PresentationDirector"


## 建立並掛在 PresentationDirector 底下的 `CanvasLayer`（仍參與整窗繪製，見契約文件）。
func create_canvas_layer(layer_value: int, node_name: String) -> CanvasLayer:
	var cl := CanvasLayer.new()
	cl.name = node_name
	cl.layer = layer_value
	add_child(cl)
	_registered_layers.append(cl)
	cl.tree_exiting.connect(func() -> void: _registered_layers.erase(cl))
	return cl


## 除錯／審查：目前由此節點建立的層（含已排程釋放者可能仍列至 tree_exiting）。
func get_registered_layer_count() -> int:
	return _registered_layers.size()
