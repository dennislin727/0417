extends Node

## 戰鬥內演出／遙測訊號（由 `SignalBus` 拆出，手冊 §8.3 第二階段）。

@warning_ignore_start("unused_signal")

signal battle_weather_applied(stage_id: String, weather: String)
signal battle_action_performed(actor_id: String, action_type: String, timestamp_sec: float)
signal ultimate_triggered(caster_id: String, skill_id: String)
signal cc_interrupt_applied(source_id: String, target_id: String, cc_type: String, duration_sec: float)

@warning_ignore_restore("unused_signal")
