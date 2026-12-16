class_name ThoughtBark
extends PanelContainer
## Non-blocking overhead thought bubble anchored to a character's world DialogueAnchor.

const MAX_TEXT_WIDTH: float = 460.0
const PAD_X: float = 20.0
const PAD_Y: float = 8.0
const FADE_IN_TIME: float = 0.12
const FADE_OUT_TIME: float = 0.30
const TAIL_COLOR := Color(0.58, 0.78, 0.85, 0.92)

var _anchor: Node2D
var _elapsed: float = 0.0
var _duration: float = 3.2
var _bubble_below: bool = false
var _tail_x: float = 48.0
var _target_size := Vector2(80.0, 26.0)
var _current_line_id: StringName = &""
var _current_original_text: String = ""
var _current_speaker_name: String = "Minh (vật thể)"
var _last_anchor: Node2D = null
var _last_duration: float = -1.0

@onready var _text: Label = $Text


func _ready() -> void:
	hide()
	var dt: Node = get_node_or_null("/root/DevTools")
	if dt != null and dt.has_method("register_thought_bark"):
		dt.call("register_thought_bark", self)


func _process(delta: float) -> void:
	if not visible:
		return
	var dt: Node = get_node_or_null("/root/DevTools")
	if dt != null and dt.has_method("should_hold_dialogue_advance") and bool(dt.call("should_hold_dialogue_advance")):
		_elapsed = minf(_elapsed + delta, FADE_IN_TIME)
		modulate.a = clampf(_elapsed / FADE_IN_TIME, 0.30, 1.0)
		_update_position()
		return
	_elapsed += delta
	if _elapsed >= _duration:
		hide_bark()
		return
	var fade_in_alpha: float = clampf(_elapsed / FADE_IN_TIME, 0.30, 1.0)
	var fade_out_start: float = maxf(FADE_IN_TIME, _duration - FADE_OUT_TIME)
	var fade_out_alpha: float = 1.0
	if _elapsed > fade_out_start:
		fade_out_alpha = clampf((_duration - _elapsed) / FADE_OUT_TIME, 0.0, 1.0)
	modulate.a = minf(fade_in_alpha, fade_out_alpha)
	_update_position()


func _draw() -> void:
	# Slim bottom subtitle strip — no floating dots obstructing wall props.
	pass


func _layout_bark_text(display_text: String) -> void:
	if not is_instance_valid(_text):
		return
	# Measure exact wrapped text height deterministically via Font (avoids 0-width hidden Label wrap bugs!)
	var font: Font = _text.get_theme_font("font")
	var font_size: int = _text.get_theme_font_size("font_size")
	var one_line: Vector2 = font.get_string_size(display_text, HORIZONTAL_ALIGNMENT_LEFT, -1, font_size)
	var text_w: float = minf(ceilf(one_line.x), MAX_TEXT_WIDTH)
	var wrapped: Vector2 = font.get_multiline_string_size(
		display_text, HORIZONTAL_ALIGNMENT_CENTER, text_w, font_size
	)
	var text_h: float = maxf(ceilf(wrapped.y), ceilf(one_line.y))

	_text.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART if one_line.x > MAX_TEXT_WIDTH else TextServer.AUTOWRAP_OFF
	_text.custom_minimum_size = Vector2(text_w, text_h)
	_text.text = display_text
	_target_size = Vector2(text_w + PAD_X, text_h + PAD_Y)
	custom_minimum_size = _target_size
	size = _target_size


func show_bark(text: String, anchor: Node2D, duration: float = -1.0, line_id: StringName = &"", speaker_label: String = "Minh (vật thể)") -> void:
	if text.is_empty():
		hide_bark()
		return
	_anchor = anchor
	_last_anchor = anchor
	_last_duration = duration
	_current_line_id = line_id
	_current_original_text = text
	_current_speaker_name = speaker_label
	var display_text: String = text
	var dt: Node = get_node_or_null("/root/DevTools")
	if not line_id.is_empty() and dt != null and dt.has_method("get_dialogue_text"):
		display_text = str(dt.call("get_dialogue_text", line_id, text))
	_elapsed = 0.0
	_duration = duration if duration > 0.0 else clampf(2.4 + float(display_text.length()) * 0.032, 2.8, 4.4)
	_layout_bark_text(display_text)
	if not line_id.is_empty() and dt != null and dt.has_method("notify_active_line"):
		dt.call("notify_active_line", line_id, speaker_label, text, display_text)
	modulate.a = 0.30
	show()
	_update_position()


func get_current_line_id() -> StringName:
	return _current_line_id


func is_bark_active() -> bool:
	return visible


func apply_live_text_override(new_text: String) -> void:
	if new_text.is_empty():
		return
	_duration = _last_duration if _last_duration > 0.0 else clampf(2.4 + float(new_text.length()) * 0.032, 2.8, 4.4)
	_layout_bark_text(new_text)
	_elapsed = FADE_IN_TIME
	modulate.a = 1.0
	show()
	_update_position()


func replay_current_bark() -> void:
	if not _current_original_text.is_empty():
		show_bark(_current_original_text, _last_anchor, _last_duration, _current_line_id, _current_speaker_name)


func hide_bark() -> void:
	_anchor = null
	_elapsed = 0.0
	hide()


func _update_position() -> void:
	size = _target_size
	var viewport_size: Vector2 = get_viewport_rect().size
	var clamped_x: float = clampf((viewport_size.x - size.x) * 0.5, 16.0, viewport_size.x - size.x - 16.0)
	var clamped_y: float = clampf(viewport_size.y - size.y - 10.0, 12.0, viewport_size.y - size.y - 8.0)
	position = Vector2(clamped_x, clamped_y).round()
