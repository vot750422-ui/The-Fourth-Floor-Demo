extends "res://scenes/levels/player_test.gd"
## Standalone P7.1 review session. All movement/input/UI still belong to P1–P6.


func _ready() -> void:
	super._ready()
	_feedback.text = "Graybox: đi xem bố cục; E kiểm tra mốc. Chưa có nhiệm vụ hoặc đường ra."


func _on_interaction_requested(target: Interactable) -> void:
	var count_before: int = get_interaction_count()
	super._on_interaction_requested(target)
	if get_interaction_count() > count_before:
		_feedback.text = str(target.get_meta(&"graybox_note", "Mốc bố cục P7.1."))
