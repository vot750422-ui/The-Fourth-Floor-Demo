extends CanvasLayer
## Title presentation only. There is no PauseLayer while this menu is active.

signal start_requested
signal quit_requested


func _ready() -> void:
	$RootControl/Center/Lines/Start.pressed.connect(_on_start_pressed)
	$RootControl/Center/Lines/Quit.pressed.connect(_on_quit_pressed)


func _on_start_pressed() -> void:
	start_requested.emit()


func _on_quit_pressed() -> void:
	quit_requested.emit()
