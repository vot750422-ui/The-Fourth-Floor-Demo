class_name ThoughtBark
extends PanelContainer
## Non-blocking overhead thought bubble anchored to a character's world DialogueAnchor.

const MAX_TEXT_WIDTH: float = 204.0
const PAD_X: float = 18.0
const PAD_Y: float = 11.0
const FADE_IN_TIME: float = 0.12
const FADE_OUT_TIME: float = 0.30
const TAIL_COLOR := Color(0.58, 0.78, 0.85, 0.92)

var _anchor: Node2D
var _elapsed: float = 0.0
var _duration: float = 3.2
var _bubble_below: bool = false
var _tail_x: float = 48.0
var _target_size := Vector2(80.0, 26.0)

@onready var _text: Label = $Text


func _ready() -> void:
	hide()


func _process(delta: float) -> void:
	if not visible:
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
	if not visible:
		return
	var edge_y: float = 0.0 if _bubble_below else size.y
	var direction: float = -1.0 if _bubble_below else 1.0
	draw_circle(Vector2(_tail_x, edge_y + direction * 4.5), 2.3, TAIL_COLOR)
	draw_circle(Vector2(_tail_x + 3.0, edge_y + direction * 9.5), 1.4, TAIL_COLOR)


func show_bark(text: String, anchor: Node2D, duration: float = -1.0) -> void:
	if text.is_empty():
		hide_bark()
		return
	_anchor = anchor
	_elapsed = 0.0
	_duration = duration if duration > 0.0 else clampf(2.4 + float(text.length()) * 0.032, 2.8, 4.4)

	# Measure exact wrapped text height deterministically via Font (avoids 0-width hidden Label wrap bugs!)
	var font: Font = _text.get_theme_font("font")
	var font_size: int = _text.get_theme_font_size("font_size")
	var one_line: Vector2 = font.get_string_size(text, HORIZONTAL_ALIGNMENT_LEFT, -1, font_size)
	var text_w: float = minf(ceilf(one_line.x), MAX_TEXT_WIDTH)
	var wrapped: Vector2 = font.get_multiline_string_size(
		text, HORIZONTAL_ALIGNMENT_CENTER, text_w, font_size
	)
	var text_h: float = maxf(ceilf(wrapped.y), ceilf(one_line.y))

	_text.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART if one_line.x > MAX_TEXT_WIDTH else TextServer.AUTOWRAP_OFF
	_text.custom_minimum_size = Vector2(text_w, text_h)
	_text.text = text
	_target_size = Vector2(text_w + PAD_X, text_h + PAD_Y)
	custom_minimum_size = _target_size
	size = _target_size
	modulate.a = 0.30
	show()
	_update_position()


func hide_bark() -> void:
	_anchor = null
	_elapsed = 0.0
	hide()


func _update_position() -> void:
	size = _target_size
	var viewport_size: Vector2 = get_viewport_rect().size
	var anchor_pos := Vector2(viewport_size.x * 0.5, viewport_size.y * 0.5)
	if is_instance_valid(_anchor) and _anchor.is_inside_tree():
		anchor_pos = _anchor.get_global_transform_with_canvas().origin
	var ui_parent := get_parent() as CanvasItem
	if ui_parent != null:
		anchor_pos = ui_parent.get_global_transform_with_canvas().affine_inverse() * anchor_pos
	# Place bark cleanly above Minh's head & every object's floating keycap prompt!
	var above_y: float = anchor_pos.y - size.y - 84.0
	_bubble_below = above_y < 14.0
	var desired_y: float = anchor_pos.y + 44.0 if _bubble_below else above_y
	var clamped_x: float = clampf(anchor_pos.x - size.x * 0.5, 8.0, viewport_size.x - size.x - 8.0)
	var clamped_y: float = clampf(desired_y, 12.0, viewport_size.y - size.y - 12.0)
	position = Vector2(clamped_x, clamped_y).round()
	_tail_x = clampf(anchor_pos.x - position.x, 12.0, size.x - 12.0)
	queue_redraw()
