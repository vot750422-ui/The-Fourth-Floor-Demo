class_name PlaytestLog
extends RefCounted
## Tracks phase durations and movement stalls during playtesting or automated runs.

const STUCK_SPEED_THRESHOLD: float = 4.0
const STUCK_HOLD_DURATION: float = 1.5

var phase_events: Array[Dictionary] = []
var stuck_events: Array[Dictionary] = []
var _hold_sec: float = 0.0
var _hold_start_pos: Vector2 = Vector2.ZERO
var _was_stuck_logged: bool = false


func reset() -> void:
	phase_events.clear()
	stuck_events.clear()
	_hold_sec = 0.0
	_was_stuck_logged = false


func record_phase(phase_id: StringName, clock_str: String, elapsed_sec: float) -> void:
	phase_events.append({
		"phase": String(phase_id),
		"clock": clock_str,
		"elapsed_sec": snappedf(elapsed_sec, 0.01),
	})


func step_movement_monitor(delta: float, has_move_input: bool, current_pos: Vector2, clock_str: String) -> void:
	if not has_move_input:
		_hold_sec = 0.0
		_was_stuck_logged = false
		return
	if _hold_sec <= 0.0:
		_hold_start_pos = current_pos
	_hold_sec += delta
	if current_pos.distance_to(_hold_start_pos) >= STUCK_SPEED_THRESHOLD:
		_hold_sec = 0.0
		_hold_start_pos = current_pos
		_was_stuck_logged = false
		return
	if _hold_sec >= STUCK_HOLD_DURATION and not _was_stuck_logged:
		_was_stuck_logged = true
		stuck_events.append({
			"clock": clock_str,
			"x": roundf(current_pos.x),
			"y": roundf(current_pos.y),
		})


func get_summary() -> Dictionary:
	return {
		"phases": phase_events.duplicate(true),
		"stuck_events": stuck_events.duplicate(true),
	}
