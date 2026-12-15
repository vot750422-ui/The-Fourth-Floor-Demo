class_name DialogueBox
extends PanelContainer
## Presents one sequence. The owning scene routes keys; clicks inside the box advance it.

signal dialogue_finished(dialogue_id: StringName)
signal line_changed(line: DialogueLine)

@export var speech_style: StyleBoxFlat
@export var thought_style: StyleBoxFlat

var _sequence: DialogueSequence
var _line_index: int = -1
var _anchor: Node2D
var _is_thought: bool = false
var _bottom_mode: bool = false
var _bubble_below: bool = false
var _tail_x: float = 150.0

@onready var _speaker: Label = $Margin/Lines/Heading/Speaker
@onready var _counter: Label = $Margin/Lines/Heading/Counter
@onready var _scroll: ScrollContainer = $Margin/Lines/Scroll
@onready var _text: Label = $Margin/Lines/Scroll/Text
@onready var _hint: Label = $Margin/Lines/Hint


func _ready() -> void:
	hide()
	gui_input.connect(_on_gui_input)


func _process(_delta: float) -> void:
	if is_active():
		_update_position()


func _draw() -> void:
	if not is_active() or _bottom_mode:
		return
	var edge_y: float = 0.0 if _bubble_below else size.y
	var direction: float = -1.0 if _bubble_below else 1.0
	if _is_thought:
		draw_circle(Vector2(_tail_x, edge_y + direction * 4.0), 3.0, thought_style.border_color)
		draw_circle(Vector2(_tail_x + 4.0, edge_y + direction * 10.0), 2.0,
			thought_style.border_color)
	else:
		var points := PackedVector2Array([
			Vector2(_tail_x - 6, edge_y), Vector2(_tail_x + 6, edge_y),
			Vector2(_tail_x, edge_y + direction * 9.0),
		])
		draw_colored_polygon(points, speech_style.border_color)


func set_speaker_anchor(anchor: Node2D) -> void:
	_anchor = anchor
	if is_active():
		_update_position()


func set_bottom_mode(enabled: bool) -> void:
	_bottom_mode = enabled
	if is_active():
		_show_line()
		_update_position()


func start_dialogue(sequence: DialogueSequence) -> bool:
	if get_tree().paused or is_active() or sequence == null:
		return false
	var error: String = sequence.get_validation_error()
	if not error.is_empty():
		push_warning(error)
		return false
	_sequence = sequence
	_line_index = 0
	_show_line()
	show()
	_update_position()
	return true


func is_active() -> bool:
	return _sequence != null


func advance() -> void:
	if get_tree().paused or not is_active():
		return
	_line_index += 1
	if _line_index < _sequence.lines.size():
		_show_line()
		return
	var finished_id: StringName = _sequence.dialogue_id
	_sequence = null
	_line_index = -1
	hide()
	dialogue_finished.emit(finished_id)


func _show_line() -> void:
	var line: DialogueLine = _sequence.lines[_line_index]
	var line_is_thought: bool = line.line_type == DialogueLine.LineType.THOUGHT
	_is_thought = line_is_thought and not _bottom_mode
	add_theme_stylebox_override("panel", thought_style if _is_thought else speech_style)
	_speaker.text = line.speaker
	if line_is_thought:
		_speaker.text = "%s (suy nghĩ)" % line.speaker
	elif line.line_type == DialogueLine.LineType.NOTICE:
		_speaker.text = "Thông báo" if line.speaker.is_empty() else line.speaker
	_text.text = line.text
	_scroll.scroll_vertical = 0
	_counter.text = "%d / %d" % [_line_index + 1, _sequence.lines.size()]
	_hint.text = "E / Enter / Click · Tiếp tục"
	if _line_index == _sequence.lines.size() - 1:
		_hint.text = "E / Enter / Click · Đóng"
	line_changed.emit(line)
	queue_redraw()


func _update_position() -> void:
	var viewport_size: Vector2 = get_viewport_rect().size
	var bubble_height: float = clampf(_text.get_minimum_size().y + 64.0, 88.0, 128.0)
	if _bottom_mode:
		size = Vector2(viewport_size.x - 32.0, bubble_height)
		position = Vector2(16.0, viewport_size.y - bubble_height - 12.0).round()
		queue_redraw()
		return
	var anchor_position := Vector2(viewport_size.x * 0.5, viewport_size.y * 0.65)
	if is_instance_valid(_anchor) and _anchor.is_inside_tree():
		# Includes Camera2D, excludes window stretching. UI uses the same viewport units.
		anchor_position = _anchor.get_global_transform_with_canvas().origin
	var ui_parent := get_parent() as CanvasItem
	if ui_parent != null:
		anchor_position = ui_parent.get_global_transform_with_canvas().affine_inverse() * (
			anchor_position
		)
	size = Vector2(minf(300.0, viewport_size.x - 16.0), bubble_height)
	var above_y: float = anchor_position.y - size.y - 12.0
	_bubble_below = above_y < 12.0
	var desired_y: float = anchor_position.y + 66.0 if _bubble_below else above_y
	position = Vector2(
		clampf(anchor_position.x - size.x * 0.5, 8.0, viewport_size.x - size.x - 8.0),
		clampf(desired_y, 12.0, viewport_size.y - size.y - 12.0)
	).round()
	_tail_x = clampf(anchor_position.x - position.x, 16.0, size.x - 16.0)
	queue_redraw()


func _on_gui_input(event: InputEvent) -> void:
	if event is InputEventMouseButton and event.button_index == MOUSE_BUTTON_LEFT \
			and event.pressed and is_active() and not get_tree().paused:
		accept_event()
		advance()
