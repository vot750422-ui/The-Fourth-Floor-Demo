class_name PrologueSequence
extends Node
## Fixed prototype/store sequences, driven by a pausable cue and optional dialogue.

signal sequence_started(sequence_id: StringName)
signal dialogue_requested(sequence: DialogueSequence)
signal sequence_finished(sequence_id: StringName)

enum Phase { IDLE, CUE, DIALOGUE }

const STORE_STUDY: StringName = &"store_study"
const STORE_STUDY_POV: StringName = &"store_study_pov"
const STORE_HUNGER: StringName = &"store_hunger"
const STORE_STAND: StringName = &"store_stand"
const STORE_PICKUP: StringName = &"store_pickup"
const STORE_CHECKOUT: StringName = &"store_checkout"
const STORE_POUR: StringName = &"store_pour"
const STORE_EAT: StringName = &"store_eat"
const STORE_DEPARTURE: StringName = &"store_departure"
const STORE_SILENCE_HOLD: StringName = &"store_silence_hold"
const STORE_PACK: StringName = &"store_pack"
const ELEVATOR_INTRO: StringName = &"elevator_intro"
const ELEVATOR_CLOSE: StringName = &"elevator_close"
const ELEVATOR_ASCEND: StringName = &"elevator_ascend"
const ELEVATOR_SURPRISE: StringName = &"elevator_surprise"
const ELEVATOR_OPEN: StringName = &"elevator_open"
const CORRIDOR_STAIRS: StringName = &"corridor_stairs"
const CORRIDOR_WOMAN: StringName = &"corridor_woman"
const CORRIDOR_KNOCKS: StringName = &"corridor_knocks"
const CORRIDOR_FLICKER: StringName = &"corridor_flicker"
const CORRIDOR_REACTION: StringName = &"corridor_reaction"
const STORE_SEQUENCES: Array[StringName] = [
	STORE_STUDY, STORE_STUDY_POV, STORE_HUNGER, STORE_STAND, STORE_PICKUP, STORE_CHECKOUT,
	STORE_POUR, STORE_EAT, STORE_DEPARTURE, STORE_SILENCE_HOLD, STORE_PACK,
	ELEVATOR_INTRO, ELEVATOR_CLOSE, ELEVATOR_ASCEND, ELEVATOR_SURPRISE, ELEVATOR_OPEN,
	CORRIDOR_STAIRS, CORRIDOR_WOMAN, CORRIDOR_KNOCKS, CORRIDOR_FLICKER, CORRIDOR_REACTION,
]

@export_range(0.1, 5.0, 0.1) var cue_duration: float = 0.75

var _phase: Phase = Phase.IDLE
var _active_id: StringName = &""
var _dialogue: DialogueSequence

@onready var _timer: Timer = $CueTimer


func _ready() -> void:
	_timer.timeout.connect(_on_cue_timeout)


func try_start(sequence_id: StringName, dialogue: DialogueSequence) -> bool:
	if get_tree().paused or is_running() or dialogue == null:
		return false
	if sequence_id not in [PrologueProgress.TABLE_READ, PrologueProgress.BOX_CHECKED] \
			and sequence_id not in STORE_SEQUENCES:
		return false
	if not dialogue.get_validation_error().is_empty():
		return false
	_active_id = sequence_id
	_dialogue = dialogue
	_phase = Phase.CUE
	_timer.start(cue_duration)
	sequence_started.emit(_active_id)
	return true


func try_start_cue(sequence_id: StringName, duration: float) -> bool:
	if get_tree().paused or is_running() or duration <= 0.0:
		return false
	if sequence_id not in STORE_SEQUENCES:
		return false
	_active_id = sequence_id
	_dialogue = null
	_phase = Phase.CUE
	_timer.start(duration)
	sequence_started.emit(_active_id)
	return true


func is_running() -> bool:
	return _phase != Phase.IDLE


func accept_dialogue_finished(dialogue_id: StringName) -> bool:
	if get_tree().paused or _phase != Phase.DIALOGUE or _dialogue == null:
		return false
	if dialogue_id != _dialogue.dialogue_id:
		return false
	var finished_id: StringName = _active_id
	cancel()
	sequence_finished.emit(finished_id)
	return true


func cancel() -> void:
	_timer.stop()
	_phase = Phase.IDLE
	_active_id = &""
	_dialogue = null


func _on_cue_timeout() -> void:
	if get_tree().paused or _phase != Phase.CUE:
		return
	if _dialogue == null:
		var finished_id: StringName = _active_id
		cancel()
		sequence_finished.emit(finished_id)
		return
	_phase = Phase.DIALOGUE
	dialogue_requested.emit(_dialogue)
