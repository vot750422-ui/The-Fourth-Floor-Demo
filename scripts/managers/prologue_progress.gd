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
const STORE_TRASH_TAKEN: StringName = &"store_trash_taken"
const STORE_TRASH_DISPOSED: StringName = &"store_trash_disposed"
const STORE_EXITED: StringName = &"store_exited"
const STORE_STEPS: Array[StringName] = [
	STORE_INTRO_DONE, STORE_NOODLES_TAKEN, STORE_PAID, STORE_PREPARED,
	STORE_EATEN, STORE_READY_TO_LEAVE, STORE_TRASH_TAKEN, STORE_TRASH_DISPOSED, STORE_EXITED,
]

enum NoodleState { NONE, UNPAID, PAID, PREPARED, EATEN }

const STARTING_WALLET_VND: int = 45000

var _completed_steps: Array[StringName] = []
var selected_noodle_flavor: StringName = &"spicy"
var wallet_vnd: int = STARTING_WALLET_VND
var pour_outcome: StringName = &"clean"
var eat_pace: StringName = &"normal"
var examined_count: int = 0
var _noodle_paid_deducted: bool = false


func get_flavor_title() -> String:
	return "Mì Gà Nấm Thanh" if selected_noodle_flavor == &"chicken" else "Mì Cay Hải Sản"


func get_flavor_price_vnd() -> int:
	return 15000 if selected_noodle_flavor == &"chicken" else 18000


func get_flavor_price_text() -> String:
	return format_vnd(get_flavor_price_vnd())


static func format_vnd(amount: int) -> String:
	var s: String = str(absi(amount))
	var out: String = ""
	var cnt: int = 0
	for i: int in range(s.length() - 1, -1, -1):
		if cnt > 0 and cnt % 3 == 0:
			out = "." + out
		out = s[i] + out
		cnt += 1
	return ("-" if amount < 0 else "") + out + "đ"


func spend_for_noodle() -> void:
	if _noodle_paid_deducted:
		return
	_noodle_paid_deducted = true
	wallet_vnd = maxi(0, wallet_vnd - get_flavor_price_vnd())
	progress_changed.emit()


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
	wallet_vnd = STARTING_WALLET_VND
	pour_outcome = &"clean"
	eat_pace = &"normal"
	examined_count = 0
	_noodle_paid_deducted = false
	progress_changed.emit()
