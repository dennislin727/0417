extends Control
class_name SettingsManager

@onready var bgm_slider: HSlider = %BgmSlider
@onready var sfx_slider: HSlider = %SfxSlider
@onready var language_option: OptionButton = %LanguageOption
@onready var push_toggle: CheckBox = %PushToggle
@onready var reset_tutorial_button: Button = %ResetTutorialButton
@onready var delete_save_button: Button = %DeleteSaveButton
@onready var confirm_dialog: ConfirmationDialog = %DeleteSaveConfirmDialog
@onready var back_button: Button = %BackButton
@onready var about_button: Button = %AboutButton

func _ready() -> void:
	_init_language_options()
	_load_from_settings()
	_bind_signals()

func _init_language_options() -> void:
	language_option.clear()
	language_option.add_item("繁體中文", 0)
	language_option.add_item("English", 1)

func _load_from_settings() -> void:
	if not has_node("/root/SaveManager"):
		return
	var save_manager: Node = get_node("/root/SaveManager")
	bgm_slider.value = float(save_manager.get_setting("bgm", 80))
	sfx_slider.value = float(save_manager.get_setting("sfx", 80))
	push_toggle.button_pressed = bool(save_manager.get_setting("push_enabled", true))
	var lang := str(save_manager.get_setting("language", "zh_TW"))
	language_option.selected = 1 if lang == "en" else 0

func _bind_signals() -> void:
	bgm_slider.value_changed.connect(_on_bgm_changed)
	sfx_slider.value_changed.connect(_on_sfx_changed)
	language_option.item_selected.connect(_on_language_changed)
	push_toggle.toggled.connect(_on_push_toggled)
	reset_tutorial_button.pressed.connect(_on_reset_tutorial_pressed)
	delete_save_button.pressed.connect(func(): confirm_dialog.popup_centered())
	confirm_dialog.confirmed.connect(_on_delete_save_confirmed)
	back_button.pressed.connect(_on_back_pressed)
	about_button.pressed.connect(_on_about_pressed)


func _on_about_pressed() -> void:
	var dlg: AcceptDialog = AcceptDialog.new()
	dlg.title = "關於"
	dlg.dialog_text = "《怪物之路》序章（Godot 4）\n\n工程契約與任務：見專案根目錄 MonsterRoad_最終任務書.md\n視覺／動效：Gemini 協作請附 AI_PROJECT_MAP.md"
	add_child(dlg)
	dlg.popup_centered()
	dlg.confirmed.connect(dlg.queue_free)


func _on_back_pressed() -> void:
	var cs: Node = get_tree().current_scene
	if cs is MainShellScene:
		(cs as MainShellScene).pop_to_home()
		return
	var shell_path: String = "res://scenes/MainShell.tscn"
	if ResourceLoader.exists(shell_path):
		get_tree().change_scene_to_file(shell_path)
	else:
		get_tree().change_scene_to_file("res://scenes/MainMenuScene.tscn")

func _on_bgm_changed(value: float) -> void:
	_set_setting("bgm", int(value))

func _on_sfx_changed(value: float) -> void:
	_set_setting("sfx", int(value))

func _on_language_changed(index: int) -> void:
	var lang := "en" if index == 1 else "zh_TW"
	_set_setting("language", lang)

func _on_push_toggled(enabled: bool) -> void:
	_set_setting("push_enabled", enabled)

func _on_reset_tutorial_pressed() -> void:
	if has_node("/root/TutorialManager"):
		var tutorial_manager: Node = get_node("/root/TutorialManager")
		tutorial_manager.reset_all_tutorials()

func _on_delete_save_confirmed() -> void:
	if has_node("/root/SaveManager"):
		var save_manager: Node = get_node("/root/SaveManager")
		save_manager.delete_all_save_data()
		save_manager.save_now("delete_all_save")

func _set_setting(key: String, value: Variant) -> void:
	if has_node("/root/SaveManager"):
		var save_manager: Node = get_node("/root/SaveManager")
		save_manager.set_setting(key, value)
