extends Node

## 經濟／背包相關訊號（由 `SignalBus` 拆出，手冊 §8.3）。
## 新功能請優先連到此節點，避免 `SignalBus` 持續膨脹。

@warning_ignore_start("unused_signal")

signal item_granted(item_id: String, amount: int, source: String)
signal item_consumed(item_id: String, amount: int, source: String)
signal currency_changed(currency_id: String, new_value: int)

@warning_ignore_restore("unused_signal")
