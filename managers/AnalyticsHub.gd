extends Node

## 成就／遙測集中入口雛形：只 **connect** `ProgressionSignals`，不在 UI 場景內寫分析邏輯。
## **Release 為完全 no-op**。Debug 建置預設也不印 log；設環境變數 **`MR_ANALYTICS_HUB_LOG=1`** 才會 `print`（供本機／CI 靜音）。

func _ready() -> void:
	_connect_progression_taps()


func _connect_progression_taps() -> void:
	var prog: Node = get_node_or_null("/root/ProgressionSignals")
	if prog == null:
		return
	if prog.has_signal("pet_evolved") and not prog.pet_evolved.is_connected(_on_pet_evolved):
		prog.pet_evolved.connect(_on_pet_evolved)
	if prog.has_signal("pet_star_upgraded") and not prog.pet_star_upgraded.is_connected(_on_pet_star_upgraded):
		prog.pet_star_upgraded.connect(_on_pet_star_upgraded)
	if prog.has_signal("pet_level_changed") and not prog.pet_level_changed.is_connected(_on_pet_level_changed):
		prog.pet_level_changed.connect(_on_pet_level_changed)


func _hub_verbose_log() -> bool:
	return OS.is_debug_build() and String(OS.get_environment("MR_ANALYTICS_HUB_LOG")).strip_edges() == "1"


func _log_line(line: String) -> void:
	if _hub_verbose_log():
		print(line)


func _on_pet_evolved(instance_id: String, from_form_id: String, to_form_id: String, is_special: bool) -> void:
	_log_line(
		"[AnalyticsHub] pet_evolved id=%s %s -> %s special=%s"
		% [instance_id, from_form_id, to_form_id, is_special]
	)


func _on_pet_star_upgraded(instance_id: String, from_star: int, to_star: int) -> void:
	_log_line("[AnalyticsHub] pet_star_upgraded id=%s %d -> %d" % [instance_id, from_star, to_star])


func _on_pet_level_changed(instance_id: String, from_level: int, to_level: int) -> void:
	_log_line("[AnalyticsHub] pet_level_changed id=%s %d -> %d" % [instance_id, from_level, to_level])
