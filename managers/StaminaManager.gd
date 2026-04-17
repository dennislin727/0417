extends Node

const DEFAULT_MAX_STAMINA: int = 45
const DEFAULT_RECOVER_INTERVAL_SEC: int = 300
const RECOVER_TICK_SEC: float = 1.0

var _current_stamina: int = DEFAULT_MAX_STAMINA
var _max_stamina: int = DEFAULT_MAX_STAMINA
var _recover_interval_sec: int = DEFAULT_RECOVER_INTERVAL_SEC
var _last_recover_unix: int = 0
var _recover_timer: Timer

func _ready() -> void:
	if has_node("/root/SaveManager"):
		var save_manager = get_node("/root/SaveManager")
		initialize_from_save(save_manager.get_stamina_snapshot())
	else:
		initialize_from_save({})
	_start_recover_timer()

func initialize_from_save(snapshot: Dictionary) -> void:
	_max_stamina = int(snapshot.get("max_stamina", DEFAULT_MAX_STAMINA))
	_current_stamina = clampi(int(snapshot.get("current_stamina", _max_stamina)), 0, _max_stamina)
	_recover_interval_sec = int(snapshot.get("recover_interval_sec", DEFAULT_RECOVER_INTERVAL_SEC))
	_last_recover_unix = int(snapshot.get("last_recover_unix", Time.get_unix_time_from_system()))
	_emit_stamina_changed()


func refresh_max_from_save_snapshot(snapshot: Dictionary) -> void:
	var new_max: int = maxi(int(snapshot.get("max_stamina", DEFAULT_MAX_STAMINA)), 1)
	var old_max: int = _max_stamina
	_max_stamina = new_max
	if new_max > old_max:
		_current_stamina = mini(_current_stamina + (new_max - old_max), new_max)
	else:
		_current_stamina = mini(_current_stamina, new_max)
	_emit_stamina_changed()
	request_persist("stamina_max_from_account_level")

func get_current_stamina() -> int:
	return _current_stamina

func get_max_stamina() -> int:
	return _max_stamina

func can_consume(cost: int) -> bool:
	return _current_stamina >= maxi(cost, 0)

func consume_for_stage(stage_id: String, cost: int) -> bool:
	var final_cost: int = maxi(cost, 0)
	if not can_consume(final_cost):
		_notify_stamina_insufficient(final_cost, stage_id)
		return false

	_current_stamina -= final_cost
	_emit_stamina_spent(final_cost, "stage_start", stage_id)
	_emit_stamina_changed()
	request_persist("stamina_spent")
	return true

func recover_by_time(now_unix: int = int(Time.get_unix_time_from_system())) -> void:
	if _current_stamina >= _max_stamina:
		_last_recover_unix = now_unix
		return

	var elapsed: int = maxi(now_unix - _last_recover_unix, 0)
	if elapsed < _recover_interval_sec:
		return

	var points: int = floori(float(elapsed) / float(_recover_interval_sec))
	_current_stamina = clampi(_current_stamina + points, 0, _max_stamina)
	_last_recover_unix += points * _recover_interval_sec
	_emit_stamina_changed()

func export_snapshot() -> Dictionary:
	return {
		"current_stamina": _current_stamina,
		"max_stamina": _max_stamina,
		"recover_interval_sec": _recover_interval_sec,
		"last_recover_unix": _last_recover_unix
	}

func request_persist(reason: String = "stamina_update") -> void:
	# 優先走 SaveManager 公開 API，避免跨系統直接操作內部細節。
	if has_node("/root/SaveManager"):
		var save_manager = get_node("/root/SaveManager")
		if save_manager.has_method("request_save_stamina_snapshot"):
			save_manager.request_save_stamina_snapshot(export_snapshot(), reason)
			return
		save_manager.set_stamina_snapshot(export_snapshot())
	if has_node("/root/SignalBus"):
		var signal_bus := get_node("/root/SignalBus")
		signal_bus.emit_signal("save_requested", reason)

func refill_to_full(reason: String = "stamina_debug_refill") -> void:
	_current_stamina = _max_stamina
	_last_recover_unix = int(Time.get_unix_time_from_system())
	_emit_stamina_changed()
	request_persist(reason)

func _start_recover_timer() -> void:
	_recover_timer = Timer.new()
	_recover_timer.wait_time = RECOVER_TICK_SEC
	_recover_timer.one_shot = false
	_recover_timer.autostart = true
	add_child(_recover_timer)
	_recover_timer.timeout.connect(_on_recover_tick)

func _on_recover_tick() -> void:
	var before := _current_stamina
	recover_by_time()
	if _current_stamina != before:
		request_persist("stamina_recovered")

func _emit_stamina_changed() -> void:
	if has_node("/root/StageSignals"):
		var st := get_node("/root/StageSignals")
		st.emit_signal("stamina_changed", _current_stamina, _max_stamina)

func _emit_stamina_spent(amount: int, reason: String, stage_id: String) -> void:
	if has_node("/root/StageSignals"):
		var st := get_node("/root/StageSignals")
		st.emit_signal("stamina_spent", amount, reason, stage_id)

func _notify_stamina_insufficient(required: int, stage_id: String) -> void:
	if has_node("/root/StageSignals"):
		var st := get_node("/root/StageSignals")
		st.emit_signal("stamina_insufficient", required, _current_stamina, stage_id)
