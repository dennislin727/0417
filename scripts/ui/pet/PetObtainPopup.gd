extends PopupPanel
class_name PetObtainPopup

signal destination_chosen(screen: String, sub: String)

@onready var _hint: Label = $Margin/VBox/HintLabel
@onready var _list: VBoxContainer = $Margin/VBox/Scroll/DestList
@onready var _close_btn: Button = $Margin/VBox/CloseBtn


func _ready() -> void:
	_close_btn.pressed.connect(hide)


func present(entries: Array[Dictionary], hint_text: String = "") -> void:
	for c in _list.get_children():
		c.queue_free()
	_hint.text = hint_text if not hint_text.is_empty() else "請選擇要前往的地點："
	if entries.is_empty():
		var empty_lbl := Label.new()
		empty_lbl.text = "暫無可前往的地點。"
		_list.add_child(empty_lbl)
	else:
		for e in entries:
			if not (e is Dictionary):
				continue
			var entry_title: String = String(e.get("title", ""))
			if entry_title.is_empty():
				continue
			var b := Button.new()
			b.text = entry_title
			var screen: String = String(e.get("screen", ""))
			var sub: String = String(e.get("sub", ""))
			b.pressed.connect(_on_pick.bind(screen, sub))
			_list.add_child(b)
	var h: int = clampi(140 + entries.size() * 48, 220, 440)
	var sz := Vector2i(320, h)
	min_size = sz
	size = sz
	popup_centered()


func _on_pick(screen: String, sub: String) -> void:
	hide()
	destination_chosen.emit(screen, sub)
