extends Node

## 體力、關卡流程、掃蕩相關訊號（由 `SignalBus` 拆出，手冊 §8.3）。

@warning_ignore_start("unused_signal")

signal stamina_changed(current: int, max_value: int)
signal stamina_spent(amount: int, reason: String, stage_id: String)
signal stamina_insufficient(required: int, current: int, stage_id: String)

signal stage_started(stage_id: String, is_sweep: bool)
signal stage_cleared(stage_id: String, stars: int, rewards: Array)
## 關卡經驗結算完成（供結算 UI 顯示；在 stage_cleared 處理後 deferred 發出）
signal stage_progression_applied(stage_id: String, summary: Dictionary)
signal stage_failed(stage_id: String)

signal sweep_requested(stage_id: String, count: int)
signal sweep_resolved(stage_id: String, count: int, rewards: Array)

@warning_ignore_restore("unused_signal")
