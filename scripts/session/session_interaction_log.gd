class_name SessionInteractionLog
extends RefCounted
## Counts accepted world interactions for the current session.
## Used by the feedback overlay and by tests asserting no duplicate pickup.

var count: int = 0


func record() -> int:
	count += 1
	return count


func reset() -> void:
	count = 0
