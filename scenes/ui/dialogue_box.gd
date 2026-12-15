class_name DialogueBox
extends PanelContainer
## Cinematic subtitle & staff bubble dialogue presenter with typewriter & subtle typing sound.

signal dialogue_finished(dialogue_id: StringName)
signal line_changed(line: DialogueLine)

enum PresentationMode { SPOKEN_BAR, THOUGHT_FLOAT, STAFF_BUBBLE, POV_SUBTITLE, BLACK_NARRATION }

@export var speech_style: StyleBox
@export var thought_style: StyleBox
@export var pov_sub_style: StyleBox

static var _first_hint_shown: bool = false

var _sequence: DialogueSequence
var _playback_mode: DialogueSequence.PlaybackMode = DialogueSequence.PlaybackMode.INTERACTIVE
var _line_index: int = -1
var _anchor: Node2D
var _bottom_mode: bool = false
var _mode: PresentationMode = PresentationMode.SPOKEN_BAR
var _bubble_below: bool = false
var _tail_x: float = 100.0

var _typing: bool = false
var _char_accum: float = 0.0
var _total_chars: int = 0
var _last_blip_char: int = -1
var _non_space_since_blip: int = 0
var _blip_cooldown: float = 0.0
var _auto_advance_timer: float = 0.0
var _pre_pause_left: float = 0.0
var _punct_pause_left: float = 0.0
var _line_hold_extra: float = 0.0
var _speed_mult: float = 1.0
var _shake_intensity: float = 0.0
var _shake_clock: float = 0.0
var _current_speaker_id: StringName = &"minh"
var _current_silent: bool = false
var _npc_entry: NpcChatEntry = null
var _choice_resolved: bool = false
var _optional_flavor: bool = false
var _window_focused: bool = true
var _empty_style := StyleBoxEmpty.new()

var _blip_player: AudioStreamPlayer
var _blip_minh: AudioStreamWAV
var _blip_staff: AudioStreamWAV

@onready var _margin: MarginContainer = $Margin
@onready var _heading: HBoxContainer = $Margin/Lines/Heading
@onready var _speaker: Label = $Margin/Lines/Heading/Speaker
@onready var _counter: Label = $Margin/Lines/Heading/Counter
@onready var _text: Label = $Margin/Lines/Text
@onready var _choice_box: VBoxContainer = $Margin/Lines/ChoiceBox
@onready var _choice_a: Button = $Margin/Lines/ChoiceBox/ChoiceA
@onready var _choice_b: Button = $Margin/Lines/ChoiceBox/ChoiceB
@onready var _hint: Label = $Margin/Lines/Hint


func _ready() -> void:
	hide()
	_counter.hide()
	_choice_box.hide()
	_choice_a.pressed.connect(_pick_choice.bind(0))
	_choice_b.pressed.connect(_pick_choice.bind(1))
	gui_input.connect(_on_gui_input)
	_init_blip_audio()


static func reset_session_hints() -> void:
	_first_hint_shown = false


func _notification(what: int) -> void:
	if what == NOTIFICATION_APPLICATION_FOCUS_OUT:
		_window_focused = false
	elif what == NOTIFICATION_APPLICATION_FOCUS_IN:
		_window_focused = true


func _process(delta: float) -> void:
	if not is_active() or get_tree().paused or not _window_focused:
		return
	_blip_cooldown = maxf(0.0, _blip_cooldown - delta)
	if _pre_pause_left > 0.0:
		_pre_pause_left = maxf(0.0, _pre_pause_left - delta)
	elif _typing:
		if _punct_pause_left > 0.0:
			_punct_pause_left = maxf(0.0, _punct_pause_left - delta)
		else:
			var speed: float = _get_typewriter_speed() * _speed_mult
			_char_accum += delta * speed
			while _char_accum >= 1.0 and _text.visible_characters < _total_chars and _punct_pause_left <= 0.0:
				_char_accum -= 1.0
				var next_count: int = _text.visible_characters + 1
				_text.visible_characters = next_count
				var glyph: String = _text.text.substr(next_count - 1, 1)
				if glyph in [".", "?", "!", "…"]:
					var has_more_dots: bool = next_count < _total_chars and _text.text.substr(next_count, 1) == "."
					if has_more_dots:
						_punct_pause_left = 0.16
						_char_accum = 0.0
					elif next_count < _total_chars:
						_punct_pause_left = 0.24
						_char_accum = 0.0
				elif glyph in [",", ";", ":"]:
					_punct_pause_left = 0.14
					_char_accum = 0.0
				elif glyph not in [" ", "\n", "\t", "\r"] and not _current_silent:
					_non_space_since_blip += 1
					if _non_space_since_blip >= 2 and _blip_cooldown <= 0.0:
						_non_space_since_blip = 0
						_blip_cooldown = 0.085
						_last_blip_char = next_count
						_play_type_blip()
		if _text.visible_characters >= _total_chars:
			_typing = false
			_text.visible_characters = -1
			_auto_advance_timer = 0.0
			_maybe_show_choices()
			queue_redraw()
	elif not has_active_choices() and (_playback_mode != DialogueSequence.PlaybackMode.INTERACTIVE or _is_auto_advance_enabled()):
		_auto_advance_timer += delta
		var hold_dur: float = _compute_hold_duration()
		if _auto_advance_timer >= hold_dur:
			_auto_advance_timer = 0.0
			_advance_internal()
			return
	_update_position()
	if _shake_intensity > 0.05 and _typing:
		_shake_clock += delta
		position.x += roundf(sin(_shake_clock * 46.0) * minf(_shake_intensity, 1.5))


func _draw() -> void:
	if not is_active():
		return
	if _mode == PresentationMode.STAFF_BUBBLE:
		var edge_y: float = 0.0 if _bubble_below else size.y
		var direction: float = -1.0 if _bubble_below else 1.0
		var tip := Vector2(_tail_x, edge_y + direction * 7.0)
		var base_l := Vector2(_tail_x - 5.0, edge_y - direction * 1.0)
		var base_r := Vector2(_tail_x + 5.0, edge_y - direction * 1.0)
		draw_colored_polygon(PackedVector2Array([base_l, base_r, tip]), Color(0.016, 0.028, 0.048, 0.94))
		var border_col := Color(0.36, 0.72, 0.84, 0.92)
		draw_line(Vector2(_tail_x - 5.0, edge_y), tip, border_col, 1.0)
		draw_line(Vector2(_tail_x + 5.0, edge_y), tip, border_col, 1.0)
	if not _typing and not has_active_choices() and not is_cinematic_mode() and _mode in [PresentationMode.STAFF_BUBBLE, PresentationMode.SPOKEN_BAR]:
		var cx: float = size.x - 10.0
		var cy: float = size.y - 7.0
		draw_colored_polygon(
			PackedVector2Array([Vector2(cx - 3.0, cy - 2.0), Vector2(cx + 3.0, cy - 2.0), Vector2(cx, cy + 2.0)]),
			Color(0.58, 0.90, 0.96, 0.88)
		)


func set_speaker_anchor(anchor: Node2D) -> void:
	_anchor = anchor
	if is_active():
		_update_position()


func set_bottom_mode(enabled: bool) -> void:
	_bottom_mode = enabled
	if is_active():
		_show_line()
		_update_position()


func start_dialogue(sequence: DialogueSequence, npc_entry: NpcChatEntry = null, optional_flavor: bool = false) -> bool:
	if get_tree().paused or is_active() or sequence == null:
		return false
	var error: String = sequence.get_validation_error()
	if not error.is_empty():
		push_warning(error)
		return false
	var cloned := DialogueSequence.new()
	cloned.dialogue_id = sequence.dialogue_id
	cloned.playback_mode = sequence.playback_mode
	cloned.lines = sequence.lines.duplicate()
	_sequence = cloned
	_playback_mode = cloned.playback_mode
	_line_index = 0
	_npc_entry = npc_entry
	_choice_resolved = (npc_entry == null or npc_entry.choice_a_label.is_empty())
	_optional_flavor = optional_flavor
	if _optional_flavor:
		add_to_group(&"optional_npc_banter")
	else:
		remove_from_group(&"optional_npc_banter")
	_choice_box.hide()
	_show_line()
	show()
	_update_position()
	return true


func has_active_choices() -> bool:
	return is_instance_valid(_choice_box) and _choice_box.visible


func is_active() -> bool:
	return _sequence != null


func is_typing() -> bool:
	return _typing


func finish_typing() -> void:
	if not _typing:
		return
	_typing = false
	_text.visible_characters = -1
	_maybe_show_choices()


func is_cinematic_mode() -> bool:
	return is_active() and _playback_mode == DialogueSequence.PlaybackMode.CINEMATIC


func get_playback_mode() -> DialogueSequence.PlaybackMode:
	return _playback_mode


func force_close_dialogue() -> void:
	if not is_active():
		return
	_clear_dialogue_state()
	hide()


func cancel_optional_dialogue() -> void:
	if not is_active() or not _optional_flavor:
		return
	var finished_id: StringName = _sequence.dialogue_id
	_clear_dialogue_state()
	hide()
	dialogue_finished.emit(finished_id)


func advance(from_player_input: bool = true) -> void:
	if get_tree().paused or not is_active():
		return
	if from_player_input and is_cinematic_mode():
		return
	_advance_internal()


func _advance_internal() -> void:
	if get_tree().paused or not is_active():
		return
	if _typing:
		finish_typing()
		return
	if has_active_choices():
		if _choice_b.has_focus():
			_pick_choice(1)
		else:
			_pick_choice(0)
		return
	_line_index += 1
	if _line_index < _sequence.lines.size():
		_show_line()
		return
	var finished_id: StringName = _sequence.dialogue_id
	_clear_dialogue_state()
	hide()
	dialogue_finished.emit(finished_id)


func _clear_dialogue_state() -> void:
	_sequence = null
	_playback_mode = DialogueSequence.PlaybackMode.INTERACTIVE
	_line_index = -1
	_typing = false
	_punct_pause_left = 0.0
	_line_hold_extra = 0.0
	_non_space_since_blip = 0
	_npc_entry = null
	_choice_resolved = false
	_optional_flavor = false
	if is_instance_valid(_choice_box):
		_choice_box.hide()
	if is_in_group(&"optional_npc_banter"):
		remove_from_group(&"optional_npc_banter")


func _maybe_show_choices() -> void:
	if _npc_entry == null or _choice_resolved or _npc_entry.choice_a_label.is_empty():
		return
	if _line_index != _sequence.lines.size() - 1:
		return
	_choice_a.text = "1. " + _npc_entry.choice_a_label
	_choice_b.text = "2. " + _npc_entry.choice_b_label
	_choice_b.visible = not _npc_entry.choice_b_label.is_empty()
	_choice_box.show()
	_choice_a.grab_focus()
	_update_position()


func _pick_choice(idx: int) -> void:
	if not is_active() or _npc_entry == null or _choice_resolved:
		return
	_choice_resolved = true
	_choice_box.hide()
	var sm: Node = get_node_or_null("/root/SoundManager")
	if sm != null:
		sm.call("play_ui_select")
	var extra: Array[DialogueLine] = _npc_entry.choice_a_lines if idx == 0 else _npc_entry.choice_b_lines
	for extra_line: DialogueLine in extra:
		_sequence.lines.append(extra_line)
	_line_index += 1
	if _line_index < _sequence.lines.size():
		_show_line()
	else:
		var finished_id: StringName = _sequence.dialogue_id
		_clear_dialogue_state()
		hide()
		dialogue_finished.emit(finished_id)


func _show_line() -> void:
	var line: DialogueLine = _sequence.lines[_line_index]
	var spk_id: StringName = line.speaker_id
	if spk_id.is_empty():
		spk_id = &"minh"
	_current_speaker_id = spk_id
	_current_silent = line.silent_typewriter

	if line.line_type == DialogueLine.LineType.NARRATION:
		_mode = PresentationMode.BLACK_NARRATION
	elif _bottom_mode:
		_mode = PresentationMode.POV_SUBTITLE
	elif spk_id != &"minh":
		_mode = PresentationMode.STAFF_BUBBLE
	elif line.line_type == DialogueLine.LineType.THOUGHT:
		_mode = PresentationMode.THOUGHT_FLOAT
	else:
		_mode = PresentationMode.SPOKEN_BAR

	var font_scale: float = _get_font_scale()
	var body_sz: int = clampi(roundi(12.0 * font_scale), 10, 17)
	var spk_sz: int = clampi(roundi(11.0 * font_scale), 9, 15)
	_text.add_theme_font_size_override("font_size", body_sz)
	_speaker.add_theme_font_size_override("font_size", spk_sz)

	match _mode:
		PresentationMode.BLACK_NARRATION:
			add_theme_stylebox_override("panel", _empty_style)
			_heading.hide()
			_margin.add_theme_constant_override("margin_left", 12)
			_margin.add_theme_constant_override("margin_right", 12)
			_margin.add_theme_constant_override("margin_top", 8)
			_margin.add_theme_constant_override("margin_bottom", 8)
			_text.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
			_text.add_theme_font_size_override("font_size", clampi(roundi(13.0 * font_scale), 11, 18))
			_text.add_theme_color_override("font_color", Color(0.92, 0.94, 0.96, 1.0))
			_text.add_theme_constant_override("outline_size", 0)
		PresentationMode.POV_SUBTITLE:
			add_theme_stylebox_override("panel", pov_sub_style)
			_heading.hide()
			_margin.add_theme_constant_override("margin_left", 14)
			_margin.add_theme_constant_override("margin_right", 14)
			_margin.add_theme_constant_override("margin_top", 4)
			_margin.add_theme_constant_override("margin_bottom", 4)
			_text.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
			_text.add_theme_color_override("font_color", Color(0.95, 0.97, 0.98, 1.0))
			_text.add_theme_constant_override("outline_size", 3)
		PresentationMode.THOUGHT_FLOAT:
			add_theme_stylebox_override("panel", thought_style)
			_heading.hide()
			_margin.add_theme_constant_override("margin_left", 16)
			_margin.add_theme_constant_override("margin_right", 16)
			_margin.add_theme_constant_override("margin_top", 2)
			_margin.add_theme_constant_override("margin_bottom", 4)
			_text.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
			_text.add_theme_color_override("font_color", Color(0.92, 0.97, 1.0, 0.99))
			_text.add_theme_constant_override("outline_size", 4)
		PresentationMode.STAFF_BUBBLE:
			add_theme_stylebox_override("panel", speech_style)
			_heading.show()
			_speaker.text = line.speaker
			_margin.add_theme_constant_override("margin_left", 10)
			_margin.add_theme_constant_override("margin_right", 10)
			_margin.add_theme_constant_override("margin_top", 5)
			_margin.add_theme_constant_override("margin_bottom", 5)
			_text.horizontal_alignment = HORIZONTAL_ALIGNMENT_LEFT
			_text.add_theme_color_override("font_color", Color(0.94, 0.96, 0.98, 1.0))
			_text.add_theme_constant_override("outline_size", 1)
		PresentationMode.SPOKEN_BAR:
			add_theme_stylebox_override("panel", speech_style)
			_heading.visible = not line.speaker.is_empty()
			_speaker.text = line.speaker
			_margin.add_theme_constant_override("margin_left", 14)
			_margin.add_theme_constant_override("margin_right", 14)
			_margin.add_theme_constant_override("margin_top", 6)
			_margin.add_theme_constant_override("margin_bottom", 6)
			_text.horizontal_alignment = HORIZONTAL_ALIGNMENT_LEFT
			_text.add_theme_color_override("font_color", Color(0.94, 0.96, 0.98, 1.0))
			_text.add_theme_constant_override("outline_size", 1)

	_text.text = line.text
	_counter.hide()

	if _playback_mode == DialogueSequence.PlaybackMode.INTERACTIVE and not _first_hint_shown:
		_hint.text = "E / Enter / Click"
		_hint.show()
		_first_hint_shown = true
	else:
		_hint.hide()

	_total_chars = line.text.length()
	_char_accum = 0.0
	_last_blip_char = -1
	_non_space_since_blip = 0
	_auto_advance_timer = 0.0
	_punct_pause_left = 0.0
	_pre_pause_left = maxf(0.0, float(line.pause_before))
	_line_hold_extra = maxf(0.0, float(line.hold_extra))
	_speed_mult = clampf(float(line.speed_mult), 0.35, 2.2)
	_shake_intensity = maxf(0.0, float(line.shake_intensity))
	_shake_clock = 0.0
	if _is_typewriter_enabled() and _total_chars > 0:
		_typing = true
		_text.visible_characters = 0
	else:
		_typing = false
		_text.visible_characters = -1
		_maybe_show_choices()

	line_changed.emit(line)
	_update_position()
	queue_redraw()


func _update_position() -> void:
	var viewport_size: Vector2 = get_viewport_rect().size
	var font: Font = _text.get_theme_font("font")
	var font_sz: int = _text.get_theme_font_size("font_size")
	var font_scale: float = _get_font_scale()

	match _mode:
		PresentationMode.BLACK_NARRATION:
			var w: float = minf(520.0, viewport_size.x - 64.0)
			var text_h: float = _measure_text_height(font, font_sz, _text.text, w - 24.0)
			_text.custom_minimum_size = Vector2(w - 24.0, text_h)
			var h: float = clampf(text_h + 16.0, 32.0, 140.0)
			custom_minimum_size = Vector2(w, h)
			size = Vector2(w, h)
			position = Vector2((viewport_size.x - w) * 0.5, (viewport_size.y - h) * 0.5).round()
		PresentationMode.POV_SUBTITLE:
			var w: float = minf(528.0, viewport_size.x - 40.0)
			var text_h: float = _measure_text_height(font, font_sz, _text.text, w - 28.0)
			_text.custom_minimum_size = Vector2(w - 28.0, text_h)
			var extra_hint: float = _hint.get_combined_minimum_size().y + 3.0 if _hint.visible else 0.0
			var h: float = clampf(text_h + 10.0 + extra_hint, 24.0, 128.0)
			custom_minimum_size = Vector2(w, h)
			size = Vector2(w, h)
			position = Vector2((viewport_size.x - w) * 0.5, viewport_size.y - h - 6.0).round()
		PresentationMode.THOUGHT_FLOAT:
			var w: float = minf(532.0, viewport_size.x - 32.0)
			var text_h: float = _measure_text_height(font, font_sz, _text.text, w - 32.0)
			_text.custom_minimum_size = Vector2(w - 32.0, text_h)
			var extra_hint: float = _hint.get_combined_minimum_size().y + 3.0 if _hint.visible else 0.0
			var h: float = clampf(text_h + 9.0 + extra_hint, 24.0, 128.0)
			custom_minimum_size = Vector2(w, h)
			size = Vector2(w, h)
			position = Vector2((viewport_size.x - w) * 0.5, viewport_size.y - h - 8.0).round()
		PresentationMode.SPOKEN_BAR:
			var w: float = viewport_size.x - 32.0
			var text_h: float = _measure_text_height(font, font_sz, _text.text, w - 28.0)
			_text.custom_minimum_size = Vector2(w - 28.0, text_h)
			var h: float = clampf(text_h + 34.0, 50.0, 140.0)
			custom_minimum_size = Vector2(w, h)
			size = Vector2(w, h)
			position = Vector2(16.0, viewport_size.y - h - 8.0).round()
		PresentationMode.STAFF_BUBBLE:
			var one_line_w: float = font.get_string_size(_text.text, HORIZONTAL_ALIGNMENT_LEFT, -1, font_sz).x
			var spk_font: Font = _speaker.get_theme_font("font")
			var spk_sz: int = _speaker.get_theme_font_size("font_size")
			var spk_w: float = 70.0 if not _heading.visible or spk_font == null else spk_font.get_string_size(_speaker.text, HORIZONTAL_ALIGNMENT_LEFT, -1, spk_sz).x + 28.0
			var min_bw: float = maxf(164.0, spk_w)
			var max_bw: float = clampf(272.0 * maxf(1.0, font_scale * 0.88), 268.0, viewport_size.x - 24.0)
			# Fit single-line or balanced wrap width so short tails like "nhe." never wrap into a 1-word orphan line.
			var single_w: float = ceilf(one_line_w) + 26.0
			var w: float = clampf(single_w, min_bw, max_bw)
			if single_w > max_bw:
				w = max_bw
			var choice_h: float = 0.0
			if has_active_choices():
				var ca_w: float = 0.0 if spk_font == null else font.get_string_size(_choice_a.text, HORIZONTAL_ALIGNMENT_LEFT, -1, 10).x + 30.0
				var cb_w: float = 0.0 if not _choice_b.visible else font.get_string_size(_choice_b.text, HORIZONTAL_ALIGNMENT_LEFT, -1, 10).x + 30.0
				w = clampf(maxf(w, maxf(ca_w, cb_w)), 244.0, clampf(320.0 * maxf(1.0, font_scale * 0.85), 296.0, viewport_size.x - 20.0))
				choice_h = _choice_box.get_combined_minimum_size().y + 3.0
			var inner_w: float = maxf(40.0, w - 20.0)
			var text_h: float = _measure_text_height(font, font_sz, _text.text, inner_w)
			_text.custom_minimum_size = Vector2(inner_w, text_h)
			var heading_h: float = (_heading.get_combined_minimum_size().y + 3.0) if _heading.visible else 0.0
			var hint_h: float = (_hint.get_combined_minimum_size().y + 3.0) if _hint.visible else 0.0
			var h: float = maxf(34.0, ceilf(11.0 + heading_h + text_h + 3.0 + hint_h + choice_h))
			custom_minimum_size = Vector2(w, h)
			size = Vector2(w, h)
			var anchor_pos := Vector2(viewport_size.x * 0.65, viewport_size.y * 0.45)
			if is_instance_valid(_anchor) and _anchor.is_inside_tree():
				anchor_pos = _anchor.get_global_transform_with_canvas().origin
			var ui_parent := get_parent() as CanvasItem
			if ui_parent != null:
				anchor_pos = ui_parent.get_global_transform_with_canvas().affine_inverse() * anchor_pos
			var above_y: float = anchor_pos.y - size.y - 8.0
			_bubble_below = (above_y < 6.0 and anchor_pos.y < 120.0)
			var desired_y: float = anchor_pos.y + 14.0 if _bubble_below else maxf(6.0, above_y)
			position = Vector2(
				clampf(anchor_pos.x - size.x * 0.5, 8.0, viewport_size.x - size.x - 8.0),
				clampf(desired_y, 6.0, viewport_size.y - size.y - 68.0)
			).round()
			_tail_x = clampf(anchor_pos.x - position.x, 14.0, size.x - 14.0)
	queue_redraw()


func _measure_text_height(font: Font, font_sz: int, msg: String, max_w: float) -> float:
	if font == null or msg.is_empty():
		return float(font_sz + 4)
	var m: Vector2 = font.get_multiline_string_size(msg, HORIZONTAL_ALIGNMENT_LEFT, maxf(max_w, 40.0), font_sz)
	return maxf(ceilf(m.y), float(font_sz + 3))


func _get_settings() -> Node:
	return get_node_or_null("/root/GameSettings")


func _is_typewriter_enabled() -> bool:
	var gs: Node = _get_settings()
	return true if gs == null else bool(gs.get("typewriter_enabled"))


func _is_auto_advance_enabled() -> bool:
	var gs: Node = _get_settings()
	return false if gs == null else bool(gs.get("auto_advance_dialogue"))


func _get_typewriter_speed() -> float:
	var gs: Node = _get_settings()
	return 34.0 if gs == null else clampf(float(gs.get("typewriter_speed")), 20.0, 60.0)


func _get_font_scale() -> float:
	var gs: Node = _get_settings()
	return 1.0 if gs == null else clampf(float(gs.get("dialogue_font_scale")), 0.85, 1.55)


func _init_blip_audio() -> void:
	_blip_player = AudioStreamPlayer.new()
	_blip_player.name = "TypeBlipPlayer"
	_blip_player.bus = &"SFX"
	_blip_player.volume_db = -16.0
	add_child(_blip_player)
	_blip_minh = _make_blip_wav(390.0, 0.018)
	_blip_staff = _make_blip_wav(560.0, 0.016)


func _make_blip_wav(freq: float, dur: float) -> AudioStreamWAV:
	var rate: int = 22050
	var count: int = int(rate * dur)
	var data := PackedByteArray()
	data.resize(count * 2)
	for i: int in range(count):
		var t: float = float(i) / float(rate)
		var env: float = sin(PI * float(i) / float(count))
		var sample_val: float = (sin(TAU * freq * t) * 0.7 + sin(TAU * freq * 1.5 * t) * 0.2) * env * 0.35
		var pcm: int = clampi(int(sample_val * 32767.0), -32767, 32767)
		data[i * 2] = pcm & 0xFF
		data[i * 2 + 1] = (pcm >> 8) & 0xFF
	var wav := AudioStreamWAV.new()
	wav.format = AudioStreamWAV.FORMAT_16_BITS
	wav.mix_rate = rate
	wav.stereo = false
	wav.data = data
	return wav


func _play_type_blip() -> void:
	var gs: Node = _get_settings()
	if gs != null and not bool(gs.get("typewriter_sfx_enabled")):
		return
	var sm: Node = get_node_or_null("/root/SoundManager")
	if sm != null and sm.has_method("play_type_blip"):
		sm.call("play_type_blip", _current_speaker_id)
		return
	if not is_instance_valid(_blip_player):
		return
	_blip_player.stream = _blip_staff if _current_speaker_id == &"staff" else _blip_minh
	_blip_player.pitch_scale = randf_range(0.95, 1.05)
	_blip_player.play()


func _compute_hold_duration() -> float:
	if _playback_mode == DialogueSequence.PlaybackMode.INTERACTIVE:
		return clampf(1.1 + float(_total_chars) * 0.025, 1.4, 2.5)
	var txt: String = _text.text
	var punct_bonus: float = 0.0
	for i: int in range(txt.length()):
		var ch: String = txt.substr(i, 1)
		if ch in [",", ";", ":"]:
			punct_bonus += 0.10
		elif ch in [".", "?", "!", "…"]:
			punct_bonus += 0.18
	punct_bonus = minf(punct_bonus, 0.65)
	var pace_mult: float = clampf(34.0 / _get_typewriter_speed(), 0.78, 1.25)
	var base: float = clampf((0.95 + float(_total_chars) * 0.028 + punct_bonus) * pace_mult, 1.15, 2.95)
	return base + _line_hold_extra


func _on_gui_input(event: InputEvent) -> void:
	if event is InputEventMouseButton and event.button_index == MOUSE_BUTTON_LEFT \
			and event.pressed and is_active() and not get_tree().paused:
		accept_event()
		advance(true)
