class_name PrologueUI
extends CanvasLayer
## P3 presentation only: one dialogue or one mouse-operated test panel, never both.

signal phone_requested
signal panel_closed(panel_id: StringName)
signal dialogue_finished(dialogue_id: StringName)
signal dialogue_line_changed(line: DialogueLine)

@onready var _phone_button: Button = $RootControl/PhoneButton
@onready var _thought_bark: ThoughtBark = $RootControl/ThoughtBark
@onready var _dialogue_layer: Control = $RootControl/DialogueLayer
@onready var _dialogue_box: DialogueBox = $RootControl/DialogueLayer/DialogueBox
@onready var _modal_host: ColorRect = $RootControl/ModalHost
@onready var _close_button: Button = $RootControl/ModalHost/PhonePanel/Margin/Lines/Close


func _ready() -> void:
	_dialogue_layer.hide()
	_modal_host.hide()
	_phone_button.pressed.connect(_on_phone_pressed)
	_close_button.pressed.connect(close_phone)
	_dialogue_box.dialogue_finished.connect(_on_dialogue_finished)
	_dialogue_box.line_changed.connect(_on_dialogue_line_changed)


func show_dialogue(sequence: DialogueSequence) -> bool:
	if get_tree().paused or is_modal_open():
		return false
	hide_thought_bark()
	if not _dialogue_box.start_dialogue(sequence):
		return false
	_dialogue_layer.show()
	_phone_button.disabled = true
	return true


func set_dialogue_anchor(anchor: Node2D) -> void:
	_dialogue_box.set_speaker_anchor(anchor)


func set_dialogue_bottom_mode(enabled: bool) -> void:
	_dialogue_box.set_bottom_mode(enabled)


func advance_dialogue() -> void:
	_dialogue_box.advance()


func open_phone() -> bool:
	if get_tree().paused or is_modal_open() or _dialogue_box.is_active():
		return false
	hide_thought_bark()
	_modal_host.show()
	_phone_button.disabled = true
	return true


func show_thought_bark(text: String, anchor: Node2D, duration: float = -1.0) -> void:
	if get_tree().paused or is_modal_open() or _dialogue_box.is_active():
		return
	if is_instance_valid(_thought_bark):
		_thought_bark.show_bark(text, anchor, duration)


func hide_thought_bark() -> void:
	if is_instance_valid(_thought_bark):
		_thought_bark.hide_bark()


func close_phone() -> void:
	if get_tree().paused or not is_modal_open():
		return
	_modal_host.hide()
	_phone_button.disabled = false
	panel_closed.emit(&"test_phone")


func is_modal_open() -> bool:
	return _modal_host.visible


func is_dialogue_active() -> bool:
	return _dialogue_box.is_active()


func _on_phone_pressed() -> void:
	phone_requested.emit()


func _on_dialogue_finished(dialogue_id: StringName) -> void:
	_dialogue_layer.hide()
	_phone_button.disabled = false
	dialogue_finished.emit(dialogue_id)


func _on_dialogue_line_changed(line: DialogueLine) -> void:
	dialogue_line_changed.emit(line)
