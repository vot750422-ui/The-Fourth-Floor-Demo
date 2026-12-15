class_name PrologueProgress
extends Node
## Session facts. Prototype steps and store steps use separate IDs.

signal progress_changed

const TABLE_READ: StringName = &"test_table_read"
const BOX_CHECKED: StringName = &"test_box_checked"

const STORE_INTRO_DONE: StringName = &"store_intro_done"
const STORE_NOODLES_TAKEN: StringName = &"store_noodles_taken"
const STORE_PAID: StringName = &"store_paid"
const STORE_PREPARED: StringName = &"store_prepared"
const STORE_EATEN: StringName = &"store_eaten"
const STORE_READY_TO_LEAVE: StringName = &"store_ready_to_leave"
const STORE_EXITED: StringName = &"store_exited"
const STORE_STEPS: Array[StringName] = [
	STORE_INTRO_DONE, STORE_NOODLES_TAKEN, STORE_PAID, STORE_PREPARED,
	STORE_EATEN, STORE_READY_TO_LEAVE, STORE_EXITED,
]

const ELEVATOR_FIVE_SELECTED: StringName = &"elevator_five_selected"
const ELEVATOR_STOPPED_AT_FOUR: StringName = &"elevator_stopped_at_four"
const ELEVATOR_STEPS: Array[StringName] = [
	ELEVATOR_FIVE_SELECTED, ELEVATOR_STOPPED_AT_FOUR,
]

const FOURTH_FLOOR_STAIRS_CHECKED: StringName = &"fourth_floor_stairs_checked"
const PROLOGUE_COMPLETED: StringName = &"prologue_completed"
const CORRIDOR_STEPS: Array[StringName] = [
	FOURTH_FLOOR_STAIRS_CHECKED, PROLOGUE_COMPLETED,
]

enum NoodleState { NONE, UNPAID, PAID, PREPARED, EATEN }

var _completed_steps: Array[StringName] = []
var selected_noodle_flavor: StringName = &"spicy"


func get_flavor_title() -> String:
	return "Mì Gà Nấm Thanh" if selected_noodle_flavor == &"chicken" else "Mì Cay Hải Sản"


func get_flavor_price_text() -> String:
	return "15.000đ" if selected_noodle_flavor == &"chicken" else "18.000đ"


func has_completed(step_id: StringName) -> bool:
	return step_id in _completed_steps


func can_complete(step_id: StringName) -> bool:
	if has_completed(step_id):
		return false
	if step_id == TABLE_READ:
		return true
	var store_index: int = STORE_STEPS.find(step_id)
	if store_index >= 0:
		return store_index == 0 or has_completed(STORE_STEPS[store_index - 1])
	var elevator_index: int = ELEVATOR_STEPS.find(step_id)
	if elevator_index >= 0:
		return (
			has_completed(STORE_EXITED) if elevator_index == 0
			else has_completed(ELEVATOR_STEPS[elevator_index - 1])
		)
	var corridor_index: int = CORRIDOR_STEPS.find(step_id)
	if corridor_index >= 0:
		return (
			has_completed(ELEVATOR_STOPPED_AT_FOUR) if corridor_index == 0
			else has_completed(CORRIDOR_STEPS[corridor_index - 1])
		)
	return step_id == BOX_CHECKED and has_completed(TABLE_READ)


func get_noodle_state() -> NoodleState:
	if has_completed(STORE_EATEN):
		return NoodleState.EATEN
	if has_completed(STORE_PREPARED):
		return NoodleState.PREPARED
	if has_completed(STORE_PAID):
		return NoodleState.PAID
	if has_completed(STORE_NOODLES_TAKEN):
		return NoodleState.UNPAID
	return NoodleState.NONE


func complete_step(step_id: StringName) -> bool:
	if get_tree().paused or not can_complete(step_id):
		return false
	_completed_steps.append(step_id)
	progress_changed.emit()
	return true


func reset() -> void:
	_completed_steps.clear()
	selected_noodle_flavor = &"spicy"
	progress_changed.emit()
