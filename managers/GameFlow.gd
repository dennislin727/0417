extends Node
## 跨場景導航意圖（避免腳本循環引用 class_name）。
## 入佇：外部 UI／場景應只經 `SignalBus` 的 `game_flow_*_requested`（由本節點 `_ready` 訂閱並轉成 `request_*`），勿在業務腳本直接呼叫 `request_*`，以免繞過單一入口。
## 出佇：`consume_shell_tab` 由 `MainShell`；`consume_world_map_stage_focus` 由 `WorldMapManager`；`consume_pet_evolution_focus` 由 `PetUpgradeScene`。`consume_homestead_shop` **預定**由 `HomesteadScene`（家園 `_ready` 等單點）讀取以開甜點店／鐵匠等子 UI；**現況尚未掛勾**時勿另增第二消費端，以免佇列被誤讀。`IntegrityTest` 僅作契約探針，非產品消費端。新增消費端時請同步本註解與 `ARCHITECTURE.md`「跨場景導航」一節。

const TAB_BATTLE: int = 0
const TAB_PET: int = 1
const TAB_HOME: int = 2
const TAB_SHOP: int = 3
const TAB_SYSTEM: int = 4

## 從寵物進化等 UI 導向戰鬥分頁時，未指定關卡則預設捲到 1-1。
const DEFAULT_WORLD_MAP_STAGE_ID: String = "stage_1_1"

var _pending_shell_tab: int = TAB_HOME
var _pending_homestead_shop: String = ""
var _pending_evolution_material_item_id: String = ""
var _pending_world_map_stage_id: String = ""


func _ready() -> void:
	_connect_signal_bus_intents()


func _connect_signal_bus_intents() -> void:
	var bus: Node = get_node_or_null("/root/SignalBus")
	if bus == null:
		return
	if bus.has_signal("game_flow_shell_tab_requested") and not bus.game_flow_shell_tab_requested.is_connected(_on_shell_tab_requested_signal):
		bus.game_flow_shell_tab_requested.connect(_on_shell_tab_requested_signal)
	if bus.has_signal("game_flow_homestead_shop_requested") and not bus.game_flow_homestead_shop_requested.is_connected(_on_homestead_shop_requested_signal):
		bus.game_flow_homestead_shop_requested.connect(_on_homestead_shop_requested_signal)
	if bus.has_signal("game_flow_world_map_stage_focus_requested") and not bus.game_flow_world_map_stage_focus_requested.is_connected(_on_world_map_stage_focus_requested_signal):
		bus.game_flow_world_map_stage_focus_requested.connect(_on_world_map_stage_focus_requested_signal)
	if bus.has_signal("game_flow_pet_evolution_material_focus_requested") and not bus.game_flow_pet_evolution_material_focus_requested.is_connected(_on_pet_evolution_material_focus_requested_signal):
		bus.game_flow_pet_evolution_material_focus_requested.connect(_on_pet_evolution_material_focus_requested_signal)


func _on_shell_tab_requested_signal(tab_index: int) -> void:
	request_shell_tab(tab_index)


func _on_homestead_shop_requested_signal(shop_type: String) -> void:
	request_homestead_shop(shop_type)


func _on_world_map_stage_focus_requested_signal(stage_id: String) -> void:
	request_world_map_stage_focus(stage_id)


func _on_pet_evolution_material_focus_requested_signal(item_id: String) -> void:
	request_pet_evolution_focus(item_id)


func request_shell_tab(tab: int) -> void:
	_pending_shell_tab = tab


func consume_shell_tab() -> int:
	var t: int = _pending_shell_tab
	_pending_shell_tab = TAB_HOME
	return t


func request_homestead_shop(shop_type: String) -> void:
	_pending_homestead_shop = shop_type


func consume_homestead_shop() -> String:
	var s: String = _pending_homestead_shop
	_pending_homestead_shop = ""
	return s


func request_pet_evolution_focus(material_item_id: String = "") -> void:
	_pending_evolution_material_item_id = material_item_id


func consume_pet_evolution_focus() -> String:
	var item_id: String = _pending_evolution_material_item_id
	_pending_evolution_material_item_id = ""
	return item_id


func request_world_map_stage_focus(stage_id: String) -> void:
	_pending_world_map_stage_id = stage_id


func consume_world_map_stage_focus() -> String:
	var sid: String = _pending_world_map_stage_id
	_pending_world_map_stage_id = ""
	return sid
