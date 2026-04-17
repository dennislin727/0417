extends CanvasLayer
class_name TooltipBubble

@onready var bubble_panel: PanelContainer = %BubblePanel
@onready var message_label: Label = %MessageLabel
@onready var skip_button: Button = %SkipButton

var _anchor: Control

func _ready() -> void:
	skip_button.pressed.connect(queue_free)

func setup(text: String, anchor: Control) -> void:
	message_label.text = text
	_anchor = anchor
	_reposition()

func _process(_delta: float) -> void:
	_reposition()

func _reposition() -> void:
	if _anchor == null:
		return
	var pos := _anchor.get_global_rect().position
	var size := _anchor.get_global_rect().size
	bubble_panel.global_position = pos + Vector2(size.x * 0.5 - bubble_panel.size.x * 0.5, -bubble_panel.size.y - 12.0)
