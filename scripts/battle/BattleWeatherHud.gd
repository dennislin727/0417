extends CanvasLayer
class_name BattleWeatherHud

@export var battle_manager_path: NodePath

var _battle_manager: BattleManager
var _label: Label


func _ready() -> void:
	layer = 18
	_battle_manager = get_node_or_null(battle_manager_path) as BattleManager
	_label = Label.new()
	_label.visible = false
	_label.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	_label.custom_minimum_size = Vector2(320.0, 0.0)
	_label.position = Vector2(20.0, 56.0)
	add_child(_label)
	if has_node("/root/BattleSignals"):
		var bus: Node = get_node("/root/BattleSignals")
		if bus.has_signal("battle_weather_applied") and not bus.battle_weather_applied.is_connected(_on_weather):
			bus.battle_weather_applied.connect(_on_weather)


func _on_weather(_stage_id: String, _weather: String) -> void:
	var text: String = ""
	if _battle_manager != null and _battle_manager.has_method("get_weather_hud_line"):
		text = String(_battle_manager.call("get_weather_hud_line"))
	if text.is_empty():
		text = "天氣效果已套用"
	_label.text = text
	_label.modulate = Color(1.0, 1.0, 1.0, 1.0)
	_label.visible = true
	var tw: Tween = create_tween()
	tw.tween_interval(2.0)
	tw.tween_property(_label, "modulate:a", 0.0, 0.35)
	tw.finished.connect(func() -> void:
		_label.visible = false
	)
