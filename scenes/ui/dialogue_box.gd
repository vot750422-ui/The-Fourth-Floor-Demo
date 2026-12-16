class_name DialogueBox
extends PanelContainer
## Traditional pixel-RPG bottom dialogue presenter with typewriter, breath blips & floating choices.

signal dialogue_finished(dialogue_id: StringName)
signal line_changed(line: DialogueLine)

enum PresentationMode { SPOKEN_BAR, THOUGHT_FLOAT, STAFF_BUBBLE, POV_SUBTITLE, BLACK_NARRATION }

@export var speech_style: StyleBox
@export var thought_style: StyleBox
@export var pov_sub_style: StyleBox

var _sequence: DialogueSequence
var _playback_mode: DialogueSequence.PlaybackMode = DialogueSequence.PlaybackMode.INTERACTIVE
var _line_index: int = -1
var _base_line_count: int = 0
var _anchor: Node2D
var _bottom_mode: bool = false
var _mode: PresentationMode = PresentationMode.SPOKEN_BAR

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
var _blink_t: float = 0.0
var _current_speaker_id: StringName = &"minh"
var _current_silent: bool = false
var _npc_entry: NpcChatEntry = null
var _choice_resolved: bool = false
var _optional_flavor: bool = false
var _window_focused: bool = true
var _empty_style := StyleBoxEmpty.new()
var _choice_a_raw: String = ""
var _choice_b_raw: String = ""
var _choice_a_orig: String = ""
var _choice_b_orig: String = ""
var _choice_a_id: StringName = &""
var _choice_b_id: StringName = &""
var _last_dialogue_was_cancelled: bool = false
var _current_line_id: StringName = &""
var _current_speaker_name: String = ""
var _current_original_text: String = ""

var _blip_player: AudioStreamPlayer
var _blip_fallback: AudioStream

@onready var _margin: MarginContainer = $Margin
@onready var _heading: HBoxContainer = $Margin/Lines/Heading
@onready var _speaker: Label = $Margin/Lines/Heading/Speaker
@onready var _counter: Label = $Margin/Lines/Heading/Counter
@onready var _text: Label = $Margin/Lines/Text
@onready var _choice_panel: PanelContainer = $ChoicePanel
@onready var _choice_box: VBoxContainer = $ChoicePanel/Margin/ChoiceBox
@onready var _choice_a: Button = $ChoicePanel/Margin/ChoiceBox/ChoiceA
@onready var _choice_b: Button = $ChoicePanel/Margin/ChoiceBox/ChoiceB
@onready var _hint: Label = $Margin/Lines/Hint


func _ready() -> void:
	hide()
	_counter.hide()
	_hint.hide()
	_choice_panel.hide()
	_choice_a.pressed.connect(_pick_choice.bind(0))
	_choice_b.pressed.connect(_pick_choice.bind(1))
	for btn: Button in [_choice_a, _choice_b]:
		btn.mouse_entered.connect(_on_choice_mouse_entered.bind(btn))
		btn.focus_entered.connect(_on_choice_focused)
		btn.focus_exited.connect(_refresh_choice_cursors)
	gui_input.connect(_on_gui_input)
	visibility_changed.connect(func() -> void:
		if not visible and is_instance_valid(_choice_panel):
			_choice_panel.hide()
	)
	_init_blip_audio()
	var dt_node: Node = get_node_or_null("/root/DevTools")
	if dt_node != null and dt_node.has_method("register_dialogue_box"):
		dt_node.call("register_dialogue_box", self)


static func reset_session_hints() -> void:
	pass


func _notification(what: int) -> void:
	if what == NOTIFICATION_APPLICATION_FOCUS_OUT:
		_window_focused = false
	elif what == NOTIFICATION_APPLICATION_FOCUS_IN:
		_window_focused = true


func _input(event: InputEvent) -> void:
	var dt_in: Node = get_node_or_null("/root/DevTools")
	if dt_in != null and bool(dt_in.call("is_capturing_keyboard")):
		return
	if not is_active() or not has_active_choices() or get_tree().paused:
		return
	if event.is_echo():
		return
	if event.is_action_pressed("move_up") or event.is_action_pressed("ui_up"):
		get_viewport().set_input_as_handled()
		if _choice_a.visible and not _choice_a.has_focus():
			_choice_a.grab_focus()
	elif event.is_action_pressed("move_down") or event.is_action_pressed("ui_down"):
		get_viewport().set_input_as_handled()
		if _choice_b.visible and not _choice_b.has_focus():
			_choice_b.grab_focus()


func _process(delta: float) -> void:
	var dt_proc: Node = get_node_or_null("/root/DevTools")
	if dt_proc != null and bool(dt_proc.call("is_frozen")):
		return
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
				elif glyph in [",", ";", ":"] and next_count < _total_chars:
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
			_blink_t = 0.0
			_maybe_show_choices()
			queue_redraw()
	elif not has_active_choices() and (_playback_mode != DialogueSequence.PlaybackMode.INTERACTIVE or _is_auto_advance_enabled()):
		var dt_hold: Node = get_node_or_null("/root/DevTools")
		if dt_hold != null and dt_hold.has_method("should_hold_dialogue_advance") and bool(dt_hold.call("should_hold_dialogue_advance")):
			pass
		else:
			_auto_advance_timer += delta
			var hold_dur: float = _compute_hold_duration()
			if _auto_advance_timer >= hold_dur:
				_auto_advance_timer = 0.0
				_advance_internal()
				return
	if not _typing and not has_active_choices() and not is_cinematic_mode():
		_blink_t += delta
		queue_redraw()
	_update_position()
	if _shake_intensity > 0.05 and _typing:
		_shake_clock += delta
		position.x += roundf(sin(_shake_clock * 46.0) * minf(_shake_intensity, 1.5))


func _draw() -> void:
	if not is_active():
		return
	if not _typing and not has_active_choices() and not is_cinematic_mode() and _mode in [PresentationMode.STAFF_BUBBLE, PresentationMode.SPOKEN_BAR]:
		var pulse_a: float = 0.42 + 0.48 * (0.5 + 0.5 * sin(_blink_t * 5.0))
		var cx: float = size.x - 10.0
		var cy: float = size.y - 7.0
		draw_colored_polygon(
			PackedVector2Array([Vector2(cx - 3.0, cy - 2.0), Vector2(cx + 3.0, cy - 2.0), Vector2(cx, cy + 2.0)]),
			Color(0.60, 0.90, 0.98, pulse_a)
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


func start_dialogue(sequence: DialogueSequence, npc_entry: NpcChatEntry = null, optional_flavor: bool = false, start_index: int = 0) -> bool:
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
	_base_line_count = cloned.lines.size()
	_line_index = clampi(start_index, 0, maxi(0, _base_line_count - 1))
	_npc_entry = npc_entry
	_choice_resolved = (npc_entry == null or npc_entry.choice_a_label.is_empty())
	_last_dialogue_was_cancelled = false
	_choice_a_orig = ""
	_choice_b_orig = ""
	_choice_a_id = &""
	_choice_b_id = &""
	_optional_flavor = optional_flavor
	if _optional_flavor:
		add_to_group(&"optional_npc_banter")
	else:
		remove_from_group(&"optional_npc_banter")
	_choice_panel.hide()
	if _playback_mode != DialogueSequence.PlaybackMode.CINEMATIC:
		_set_dialogue_ducked_safe(true)
	_show_line()
	show()
	_update_position()
	return true


func has_active_choices() -> bool:
	return is_instance_valid(_choice_panel) and _choice_panel.visible


func get_choice_button(idx: int) -> Button:
	return _choice_a if idx == 0 else _choice_b


func is_active() -> bool:
	return _sequence != null


func is_typing() -> bool:
	return _typing


func finish_typing() -> void:
	if not _typing:
		return
	_typing = false
	_text.visible_characters = -1
	_blink_t = 0.0
	_maybe_show_choices()


func is_cinematic_mode() -> bool:
	return is_active() and _playback_mode == DialogueSequence.PlaybackMode.CINEMATIC


func get_playback_mode() -> DialogueSequence.PlaybackMode:
	return _playback_mode


func get_punct_pause_left() -> float:
	return _punct_pause_left


func force_close_dialogue() -> void:
	if not is_active():
		if is_instance_valid(_choice_panel):
			_choice_panel.hide()
		return
	_clear_dialogue_state()
	hide()


func cancel_optional_dialogue() -> void:
	if not is_active() or not _optional_flavor:
		return
	var finished_id: StringName = _sequence.dialogue_id
	_last_dialogue_was_cancelled = true
	_clear_dialogue_state()
	hide()
	dialogue_finished.emit(finished_id)


func was_last_dialogue_cancelled() -> bool:
	return _last_dialogue_was_cancelled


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
	_base_line_count = 0
	_typing = false
	_punct_pause_left = 0.0
	_line_hold_extra = 0.0
	_non_space_since_blip = 0
	_npc_entry = null
	_choice_resolved = false
	_optional_flavor = false
	_choice_a_orig = ""
	_choice_b_orig = ""
	_choice_a_id = &""
	_choice_b_id = &""
	if is_instance_valid(_choice_panel):
		_choice_panel.hide()
	var dt_clr: Node = get_node_or_null("/root/DevTools")
	if dt_clr != null and dt_clr.has_method("notify_active_choices"):
		dt_clr.call("notify_active_choices", {})
	if is_in_group(&"optional_npc_banter"):
		remove_from_group(&"optional_npc_banter")
	_set_dialogue_ducked_safe(false)


func _exit_tree() -> void:
	_set_dialogue_ducked_safe(false)


func _set_dialogue_ducked_safe(ducked: bool) -> void:
	var sm: Node = get_node_or_null("/root/SoundManager")
	if sm != null and sm.has_method("set_dialogue_ducked"):
		sm.call("set_dialogue_ducked", ducked)


func _maybe_show_choices() -> void:
	if _npc_entry == null or _choice_resolved or _npc_entry.choice_a_label.is_empty():
		return
	if _line_index != _sequence.lines.size() - 1:
		return
	_choice_a_orig = _npc_entry.choice_a_label
	_choice_b_orig = _npc_entry.choice_b_label
	_choice_a_id = StringName("%s_choice_a" % String(_npc_entry.entry_id)) if not _choice_a_orig.is_empty() else &""
	_choice_b_id = StringName("%s_choice_b" % String(_npc_entry.entry_id)) if not _choice_b_orig.is_empty() else &""
	_choice_a_raw = _choice_a_orig
	_choice_b_raw = _choice_b_orig
	var dt_ch: Node = get_node_or_null("/root/DevTools")
	if dt_ch != null and dt_ch.has_method("get_dialogue_text"):
		if not _choice_a_id.is_empty():
			_choice_a_raw = str(dt_ch.call("get_dialogue_text", _choice_a_id, _choice_a_orig))
		if not _choice_b_id.is_empty():
			_choice_b_raw = str(dt_ch.call("get_dialogue_text", _choice_b_id, _choice_b_orig))
	_choice_b.visible = not _choice_b_raw.is_empty()
	_choice_panel.show()
	_choice_a.grab_focus()
	_refresh_choice_cursors()
	_update_position()
	if dt_ch != null and dt_ch.has_method("notify_active_choices"):
		dt_ch.call("notify_active_choices", get_active_choices_info())


func get_active_choices_info() -> Dictionary:
	if not has_active_choices() or _npc_entry == null:
		return {}
	return {
		"entry_id": String(_npc_entry.entry_id),
		"choice_a_id": String(_choice_a_id),
		"choice_a_orig": _choice_a_orig,
		"choice_a_applied": _choice_a_raw,
		"choice_b_id": String(_choice_b_id),
		"choice_b_orig": _choice_b_orig,
		"choice_b_applied": _choice_b_raw,
	}


func apply_live_choice_override(choice_id: String, new_text: String) -> bool:
	if not has_active_choices():
		return false
	if not _choice_a_id.is_empty() and choice_id == String(_choice_a_id):
		_choice_a_raw = new_text
		_refresh_choice_cursors()
		_update_position()
		return true
	if not _choice_b_id.is_empty() and choice_id == String(_choice_b_id):
		_choice_b_raw = new_text
		_refresh_choice_cursors()
		_update_position()
		return true
	return false


func _on_choice_mouse_entered(btn: Button) -> void:
	if has_active_choices() and not btn.has_focus():
		btn.grab_focus()


func _on_choice_focused() -> void:
	_refresh_choice_cursors()
	if has_active_choices():
		var sm: Node = get_node_or_null("/root/SoundManager")
		if sm != null:
			sm.call("play_ui_hover")


func _refresh_choice_cursors() -> void:
	if is_instance_valid(_choice_a):
		_choice_a.text = ("▸ " if _choice_a.has_focus() else "  ") + _choice_a_raw
	if is_instance_valid(_choice_b) and _choice_b.visible:
		_choice_b.text = ("▸ " if _choice_b.has_focus() else "  ") + _choice_b_raw


func _pick_choice(idx: int) -> void:
	if not is_active() or _npc_entry == null or _choice_resolved:
		return
	_choice_resolved = true
	_choice_panel.hide()
	var dt_pk: Node = get_node_or_null("/root/DevTools")
	if dt_pk != null and dt_pk.has_method("notify_active_choices"):
		dt_pk.call("notify_active_choices", {})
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
	var body_sz: int = clampi(roundi(11.5 * font_scale), 10, 17)
	var spk_sz: int = clampi(roundi(10.0 * font_scale), 9, 14)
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
			var show_pov_spk: bool = line.line_type == DialogueLine.LineType.SPOKEN and not line.speaker.is_empty()
			_heading.visible = show_pov_spk
			if show_pov_spk:
				_speaker.text = line.speaker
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
			_text.add_theme_constant_override("outline_size", 3)
		PresentationMode.STAFF_BUBBLE, PresentationMode.SPOKEN_BAR:
			add_theme_stylebox_override("panel", speech_style)
			_heading.visible = not line.speaker.is_empty()
			_speaker.text = line.speaker
			_margin.add_theme_constant_override("margin_left", 12)
			_margin.add_theme_constant_override("margin_right", 16)
			_margin.add_theme_constant_override("margin_top", 6)
			_margin.add_theme_constant_override("margin_bottom", 7)
			_text.horizontal_alignment = HORIZONTAL_ALIGNMENT_LEFT
			_text.add_theme_color_override("font_color", Color(0.95, 0.97, 0.99, 1.0))
			_text.add_theme_constant_override("outline_size", 1)

	_current_line_id = line.line_id
	_current_speaker_name = line.speaker
	_current_original_text = line.text
	var display_text: String = line.text
	var dt_txt: Node = get_node_or_null("/root/DevTools")
	if dt_txt != null and dt_txt.has_method("get_dialogue_text"):
		display_text = str(dt_txt.call("get_dialogue_text", line.line_id, line.text))

	_text.text = display_text
	_counter.hide()
	_hint.hide()
	_choice_panel.hide()
	if dt_txt != null and dt_txt.has_method("notify_active_choices"):
		dt_txt.call("notify_active_choices", {})

	_total_chars = display_text.length()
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
	_blink_t = 0.0
	if dt_txt != null and dt_txt.has_method("notify_active_line"):
		dt_txt.call("notify_active_line", _current_line_id, _current_speaker_name, _current_original_text, display_text)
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
			var heading_h: float = (_heading.get_combined_minimum_size().y + 3.0) if _heading.visible else 0.0
			var h: float = clampf(text_h + heading_h + 10.0, 24.0, 140.0)
			custom_minimum_size = Vector2(w, h)
			size = Vector2(w, h)
			position = Vector2((viewport_size.x - w) * 0.5, viewport_size.y - h - 6.0).round()
		PresentationMode.THOUGHT_FLOAT:
			var w: float = minf(532.0, viewport_size.x - 32.0)
			var text_h: float = _measure_text_height(font, font_sz, _text.text, w - 32.0)
			_text.custom_minimum_size = Vector2(w - 32.0, text_h)
			var h: float = clampf(text_h + 9.0, 24.0, 128.0)
			custom_minimum_size = Vector2(w, h)
			size = Vector2(w, h)
			position = Vector2((viewport_size.x - w) * 0.5, viewport_size.y - h - 8.0).round()
		PresentationMode.SPOKEN_BAR, PresentationMode.STAFF_BUBBLE:
			var w: float = minf(560.0, viewport_size.x - 48.0)
			var inner_w: float = maxf(80.0, w - 28.0)
			var text_h: float = _measure_text_height(font, font_sz, _text.text, inner_w)
			_text.custom_minimum_size = Vector2(inner_w, text_h)
			var heading_h: float = (_heading.get_combined_minimum_size().y + 3.0) if _heading.visible else 0.0
			var h: float = clampf(ceilf(14.0 + heading_h + text_h + 4.0), 46.0, 148.0)
			custom_minimum_size = Vector2(w, h)
			size = Vector2(w, h)
			position = Vector2((viewport_size.x - w) * 0.5, viewport_size.y - h - 10.0).round()

	if has_active_choices():
		var c_font: Font = _choice_a.get_theme_font("font")
		var c_sz: int = _choice_a.get_theme_font_size("font_size")
		var max_cw: float = 128.0
		if c_font != null:
			max_cw = maxf(max_cw, c_font.get_string_size("▸ " + _choice_a_raw, HORIZONTAL_ALIGNMENT_LEFT, -1, c_sz).x)
			if _choice_b.visible:
				max_cw = maxf(max_cw, c_font.get_string_size("▸ " + _choice_b_raw, HORIZONTAL_ALIGNMENT_LEFT, -1, c_sz).x)
		var cw: float = clampf(ceilf(max_cw) + 28.0, 148.0, minf(280.0, viewport_size.x - 32.0))
		_choice_panel.custom_minimum_size = Vector2(cw, 0.0)
		_choice_panel.reset_size()
		var ch: float = _choice_panel.size.y
		_choice_panel.global_position = Vector2(
			clampf(position.x + size.x - cw, 16.0, viewport_size.x - cw - 16.0),
			maxf(8.0, position.y - ch - 6.0)
		).round()

	queue_redraw()


func _measure_text_height(font: Font, font_sz: int, msg: String, max_w: float) -> float:
	if font == null or msg.is_empty():
		return float(font_sz + 4)
	var m: Vector2 = font.get_multiline_string_size(msg, HORIZONTAL_ALIGNMENT_LEFT, maxf(max_w, 40.0), font_sz)
	return maxf(ceilf(m.y), float(font_sz + 3))


func _get_settings() -> Node:
	return get_node_or_null("/root/GameSettings")


func _is_typewriter_enabled() -> bool:
	var dt_tw: Node = get_node_or_null("/root/DevTools")
	if dt_tw != null and bool(dt_tw.call("is_dev_enabled")) and bool(dt_tw.get("dev_disable_typewriter")):
		return false
	return true


func apply_live_text_override(new_text: String) -> void:
	if not is_active():
		return
	_text.text = new_text
	_total_chars = new_text.length()
	_typing = false
	_text.visible_characters = -1
	_auto_advance_timer = 0.0
	_punct_pause_left = 0.0
	_pre_pause_left = 0.0
	_maybe_show_choices()
	_update_position()
	queue_redraw()


func replay_current_line() -> void:
	if not is_active() or _line_index < 0 or _line_index >= _sequence.lines.size():
		return
	_show_line()


func get_current_line_info() -> Dictionary:
	return {
		"active": is_active(),
		"line_id": String(_current_line_id),
		"speaker": _current_speaker_name,
		"original": _current_original_text,
		"applied": _text.text if is_instance_valid(_text) else "",
	}


func dev_skip_current_line() -> void:
	if not is_active():
		return
	if _typing:
		finish_typing()
	_advance_internal()


func can_dev_prev_line() -> bool:
	return is_active() and _line_index > 0


func dev_prev_line() -> bool:
	if not is_active() or _line_index <= 0:
		return false
	_line_index -= 1
	if _choice_resolved and _npc_entry != null and not _npc_entry.choice_a_label.is_empty() and _line_index < _base_line_count:
		var trimmed: Array[DialogueLine] = []
		for i: int in range(mini(_base_line_count, _sequence.lines.size())):
			trimmed.append(_sequence.lines[i])
		_sequence.lines = trimmed
		_choice_resolved = false
	_show_line()
	_pre_pause_left = 0.0
	return true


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
	_blip_player.volume_db = -8.0
	add_child(_blip_player)
	_blip_fallback = load("res://assets/audio/sfx/sfx_text_blip_breath.wav") as AudioStream


func _play_type_blip() -> void:
	var gs: Node = _get_settings()
	if gs != null:
		if not bool(gs.get("typewriter_sfx_enabled")):
			return
		var v_var: Variant = gs.get("typewriter_sfx_volume")
		if v_var != null and float(v_var) <= 0.0:
			return
	var sm: Node = get_node_or_null("/root/SoundManager")
	if sm != null and sm.has_method("play_type_blip"):
		sm.call("play_type_blip", _current_speaker_id)
		return
	if not is_instance_valid(_blip_player) or _blip_fallback == null:
		return
	_blip_player.stream = _blip_fallback
	_blip_player.pitch_scale = randf_range(0.97, 1.03)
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
