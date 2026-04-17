extends Node

## 寵物養成／進化／家園展示刷新（由 `SignalBus` 拆出，手冊 §8.3 第三階段）。

@warning_ignore_start("unused_signal")

signal pet_star_upgraded(pet_instance_id: String, from_star: int, to_star: int)
signal pet_level_changed(pet_instance_id: String, from_level: int, to_level: int)
signal pet_evolved(pet_instance_id: String, from_form_id: String, to_form_id: String, is_special: bool)
signal homestead_pet_refresh_requested(pet_instance_id: String)

@warning_ignore_restore("unused_signal")
