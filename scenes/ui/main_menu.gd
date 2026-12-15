extends CanvasLayer
## Title presentation only. There is no PauseLayer while this menu is active.

signal start_requested
signal quit_requested


func _ready() -> void:
	var start_btn: Button = $RootControl/Center/Lines/Start
	var quit_btn: Button = $RootControl/Center/Lines/Quit
	start_btn.pressed.connect(_on_start_pressed)
	quit_btn.pressed.connect(_on_quit_pressed)
	for btn: Button in [start_btn, quit_btn]:
		btn.mouse_entered.connect(_play_hover)
		btn.focus_entered.connect(_play_hover)
	visibility_changed.connect(_on_visibility_changed)
	_on_visibility_changed()


func _on_visibility_changed() -> void:
	if visible:
		var sm: Node = get_node_or_null("/root/SoundManager")
		if sm != null:
			sm.call("start_title_ambience")


func _play_hover() -> void:
	var sm: Node = get_node_or_null("/root/SoundManager")
	if sm != null:
		sm.call("play_ui_hover")


func _on_start_pressed() -> void:
	var sm: Node = get_node_or_null("/root/SoundManager")
	if sm != null:
		sm.call("play_ui_select")
	start_requested.emit()


func _on_quit_pressed() -> void:
	var sm: Node = get_node_or_null("/root/SoundManager")
	if sm != null:
		sm.call("play_ui_select")
	quit_requested.emit()
