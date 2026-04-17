extends CanvasLayer


func _ready() -> void:
	layer = PresentationDirector.LAYER_TOAST
	if not has_node("/root/StageSignals"):
		return
	var bus: Node = get_node("/root/StageSignals")
	if bus.has_signal("stamina_insufficient") and not bus.stamina_insufficient.is_connected(_on_stamina_insufficient):
		bus.stamina_insufficient.connect(_on_stamina_insufficient)


func _on_stamina_insufficient(required: int, current: int, _stage_id: String) -> void:
	var label: Label = Label.new()
	label.text = "體力不足（%d / %d）" % [current, required]
	label.position = Vector2(12.0, 120.0)
	label.modulate = Color(1.0, 0.82, 0.72, 0.0)
	add_child(label)
	var tw: Tween = label.create_tween()
	tw.tween_property(label, "modulate:a", 1.0, 0.12)
	tw.tween_interval(1.4)
	tw.tween_property(label, "modulate:a", 0.0, 0.25)
	tw.finished.connect(label.queue_free)
