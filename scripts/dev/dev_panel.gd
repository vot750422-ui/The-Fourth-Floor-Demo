extends CanvasLayer
## Dev-only compact floating inspector/editor panel (F1 or ` to toggle).
## Anchored in upper portion (y <= 246) so bottom DialogueBox / POV subtitles stay unobstructed.

enum PanelViewMode { BADGE, COMPACT_BAR, EXPANDED }

const CHECKPOINTS: Array[Dictionary] = [
	{"id": &"opening", "label": "Mở đầu"},
	{"id": &"writing", "label": "Viết bài POV"},
	{"id": &"explore", "label": "Đứng dậy (Tự do)"},
	{"id": &"noodles", "label": "Chọn mì"},
	{"id": &"checkout", "label": "Thanh toán"},
	{"id": &"pour", "label": "Trụng nước"},
	{"id": &"eat_start", "label": "Ăn mì — Đầu"},
	{"id": &"eat_wait_e1", "label": "Ăn — Chờ [E] #1"},
	{"id": &"eat_wait_e2", "label": "Ăn — Chờ [E] #2"},
	{"id": &"eat_wait_e3", "label": "Ăn — Chờ [E] #3"},
	{"id": &"eat_2217", "label": "Ăn — 22:17"},
	{"id": &"pack", "label": "Thu đồ (Bàn)"},
	{"id": &"trash_done", "label": "Bỏ rác xong"},
]

var _view_mode: PanelViewMode = PanelViewMode.BADGE
var _dock_right: bool = true
var _active_tab: int = 0
var _status_flash_t: float = 0.0
var _telemetry_accum: float = 0.0
var _editing_dirty: bool = false
var _last_loaded_line_id: String = ""
var _choice_a_dirty: bool = false
var _choice_b_dirty: bool = false
var _last_loaded_choice_entry: String = ""
var _dragging_panel: Control = null
var _drag_offset: Vector2 = Vector2.ZERO
var _has_custom_main_pos: bool = false
var _custom_main_pos: Vector2 = Vector2(332.0, 4.0)
var _has_custom_compact_pos: bool = false
var _custom_compact_pos: Vector2 = Vector2(162.0, 4.0)

var _root: Control
var _badge_btn: Button
var _compact_panel: PanelContainer
var _compact_lbl: Label
var _main_panel: PanelContainer
var _header_lbl: Label
var _dock_btn: Button
var _tab_buttons: Array[Button] = []
var _tab_bodies: Array[Control] = []
var _status_lbl: Label

# Tab 0: Dialogue live editor
var _dlg_id_lbl: Label
var _dlg_orig_lbl: Label
var _dlg_edit: TextEdit
var _choices_box: VBoxContainer
var _choice_a_edit: LineEdit
var _choice_b_row: HBoxContainer
var _choice_b_edit: LineEdit
var _dlg_note_edit: LineEdit
var _dlg_overrides_box: VBoxContainer

# Tab 1: Timing editor
var _timing_spins: Dictionary = {}
var _timing_marks: Dictionary = {}
var _syncing_spins: bool = false

# Tab 2: Jump & Playback
var _speed_buttons: Array[Button] = []
var _freeze_btn: Button
var _quick_hold_btn: Button
var _quick_freeze_btn: Button
var _compact_hold_btn: Button

# Tab 3: Inspect & Audio Mix
var _chk_overlay: CheckBox
var _chk_no_tw: CheckBox
var _audio_sliders: Dictionary = {}
var _audio_mutes: Dictionary = {}
var _syncing_audio: bool = false
var _telemetry_lbl: Label

# Tab 4: Export Diff
var _export_summary_lbl: Label
var _export_preview: TextEdit


func _ready() -> void:
	layer = 100
	process_mode = Node.PROCESS_MODE_ALWAYS
	_build_ui()
	var dt: Node = _dt()
	if dt != null:
		dt.active_line_changed.connect(_on_active_line_changed)
		dt.active_choices_changed.connect(_on_active_choices_changed)
		dt.state_changed.connect(_refresh_controls_from_state)
	_apply_view_mode(PanelViewMode.BADGE)
	_refresh_controls_from_state()


func _dt() -> Node:
	return get_node_or_null("/root/DevTools")


func is_text_input_focused() -> bool:
	if _view_mode != PanelViewMode.EXPANDED:
		return false
	var fo: Control = get_viewport().gui_get_focus_owner()
	if not is_instance_valid(fo):
		return false
	return _main_panel.is_ancestor_of(fo) and (fo is TextEdit or fo is LineEdit)


func _release_text_focus() -> void:
	if not is_text_input_focused():
		return
	var fo: Control = get_viewport().gui_get_focus_owner()
	if is_instance_valid(fo):
		fo.release_focus()


func _input(event: InputEvent) -> void:
	var dt: Node = _dt()
	if dt == null or not bool(dt.call("is_dev_enabled")):
		return
	if event is InputEventMouseButton and (event as InputEventMouseButton).pressed and is_text_input_focused():
		var fo_m: Control = get_viewport().gui_get_focus_owner()
		if is_instance_valid(fo_m) and not fo_m.get_global_rect().has_point(get_viewport().get_mouse_position()):
			fo_m.release_focus()
	if _dragging_panel != null and is_instance_valid(_dragging_panel):
		if event is InputEventMouseMotion:
			get_viewport().set_input_as_handled()
			_set_panel_drag_position(_dragging_panel, get_viewport().get_mouse_position() - _drag_offset)
			return
		if event is InputEventMouseButton and (event as InputEventMouseButton).button_index == MOUSE_BUTTON_LEFT and not (event as InputEventMouseButton).pressed:
			get_viewport().set_input_as_handled()
			_dragging_panel = null
			return
	if event is InputEventKey and event.pressed and not event.is_echo():
		var ke := event as InputEventKey
		var in_text: bool = is_text_input_focused()
		if ke.keycode == KEY_F1 or (ke.keycode == KEY_QUOTELEFT and not in_text):
			get_viewport().set_input_as_handled()
			_toggle_open_close()
			return
		if in_text and ke.keycode == KEY_ESCAPE:
			get_viewport().set_input_as_handled()
			var fo: Control = get_viewport().gui_get_focus_owner()
			if is_instance_valid(fo):
				fo.release_focus()
			return
		match ke.keycode:
			KEY_F2:
				get_viewport().set_input_as_handled()
				var s2: float = float(dt.call("step_time_scale", -1))
				_flash_status("Tốc độ: %.1fx" % s2)
			KEY_F3:
				get_viewport().set_input_as_handled()
				var s3: float = float(dt.call("step_time_scale", 1))
				_flash_status("Tốc độ: %.1fx" % s3)
			KEY_F4:
				get_viewport().set_input_as_handled()
				var on4: bool = bool(dt.call("toggle_debug_overlay"))
				_flash_status("Overlay Collision: %s" % ("BẬT" if on4 else "TẮT"))
			KEY_F5:
				get_viewport().set_input_as_handled()
				var on5: bool = bool(dt.call("toggle_disable_typewriter"))
				_flash_status("Typewriter: %s" % ("TẮT (hiện ngay)" if on5 else "BẬT"))
			KEY_F6:
				get_viewport().set_input_as_handled()
				if ke.shift_pressed:
					var ok_prev: bool = bool(dt.call("rewind_dialogue"))
					_flash_status("◀ Lùi câu trước" if ok_prev else "Đã ở câu đầu / không có câu trước")
				else:
					dt.call("skip_current_beat")
					_flash_status("Đã skip beat hiện tại")
			KEY_F7:
				get_viewport().set_input_as_handled()
				var fr7: bool = bool(dt.call("toggle_freeze"))
				_flash_status("Đóng băng nhịp: %s" % ("BẬT" if fr7 else "TẮT"))
			KEY_F8:
				get_viewport().set_input_as_handled()
				dt.call("replay_active_line")
				_flash_status("Phát lại câu hiện tại")
			KEY_F9:
				get_viewport().set_input_as_handled()
				var shot: String = str(dt.call("capture_dev_screenshot"))
				_flash_status("Ảnh: " + shot.get_file() if not shot.is_empty() else "Không chụp được ảnh")
			KEY_F10:
				get_viewport().set_input_as_handled()
				var hd10: bool = bool(dt.call("toggle_hold_dialogue"))
				_flash_status("Giữ thoại: %s (Space/F6 để sang câu)" % ("BẬT" if hd10 else "TẮT"))
			KEY_SPACE:
				if not in_text and bool(dt.get("dev_hold_dialogue")):
					var box_sp: Node = dt.call("get_active_dialogue_box")
					if is_instance_valid(box_sp) and bool(box_sp.call("is_active")) and not bool(box_sp.call("has_active_choices")):
						get_viewport().set_input_as_handled()
						dt.call("advance_held_dialogue")
						_flash_status("Sang câu tiếp")
					else:
						var bark_sp: Node = dt.call("get_active_thought_bark")
						if is_instance_valid(bark_sp) and bool(bark_sp.call("is_bark_active")):
							get_viewport().set_input_as_handled()
							dt.call("advance_held_dialogue")
							_flash_status("Đã đóng thoại vật thể")
			KEY_BACKSPACE:
				if not in_text:
					var ok_bs: bool = bool(dt.call("rewind_dialogue"))
					if ok_bs:
						get_viewport().set_input_as_handled()
						_flash_status("◀ Lùi câu trước")
					elif bool(dt.get("dev_hold_dialogue")):
						get_viewport().set_input_as_handled()
						_flash_status("Đã ở câu đầu / không có câu trước")


func _process(delta: float) -> void:
	if _status_flash_t > 0.0:
		_status_flash_t = maxf(0.0, _status_flash_t - delta)
		if _status_flash_t <= 0.0 and is_instance_valid(_status_lbl):
			_status_lbl.text = "F1/` mở · F10 giữ · Backspace lùi · Space/F6 tiếp · F7 dừng · F8 lặp"
	_telemetry_accum += delta
	if _telemetry_accum >= 0.12:
		_telemetry_accum = 0.0
		_update_telemetry()


func _toggle_open_close() -> void:
	if _view_mode == PanelViewMode.BADGE:
		_apply_view_mode(PanelViewMode.EXPANDED)
	elif _view_mode == PanelViewMode.COMPACT_BAR:
		_apply_view_mode(PanelViewMode.EXPANDED)
	else:
		_apply_view_mode(PanelViewMode.BADGE)
	var dt: Node = _dt()
	if dt != null:
		dt.panel_toggled.emit(_view_mode == PanelViewMode.EXPANDED)


func _apply_view_mode(vm: PanelViewMode) -> void:
	_view_mode = vm
	if vm != PanelViewMode.EXPANDED:
		_release_text_focus()
	_badge_btn.visible = (vm == PanelViewMode.BADGE)
	_compact_panel.visible = (vm == PanelViewMode.COMPACT_BAR)
	_main_panel.visible = (vm == PanelViewMode.EXPANDED)
	_reposition_dock()
	if vm == PanelViewMode.EXPANDED:
		_refresh_controls_from_state()
		_update_telemetry()


func _reposition_dock() -> void:
	if is_instance_valid(_badge_btn):
		_badge_btn.position = Vector2(566.0, 4.0) if _dock_right else Vector2(4.0, 4.0)
	if is_instance_valid(_compact_panel):
		_compact_panel.size = Vector2(474.0, 22.0)
		_compact_panel.position = _custom_compact_pos if _has_custom_compact_pos else (Vector2(162.0, 4.0) if _dock_right else Vector2(4.0, 4.0))
		_clamp_panel_to_viewport(_compact_panel)
	if is_instance_valid(_main_panel):
		_main_panel.size = Vector2(304.0, 248.0)
		_main_panel.position = _custom_main_pos if _has_custom_main_pos else (Vector2(332.0, 4.0) if _dock_right else Vector2(4.0, 4.0))
		_clamp_panel_to_viewport(_main_panel)
	if is_instance_valid(_dock_btn):
		_dock_btn.text = "◀ Trái" if _dock_right else "Phải ▶"


func _clamp_panel_to_viewport(panel: Control) -> void:
	if not is_instance_valid(panel):
		return
	if panel == _main_panel:
		panel.size = Vector2(304.0, clampf(panel.size.y, 248.0, 352.0))
	elif panel == _compact_panel:
		panel.size = Vector2(474.0, 22.0)
	var vp_size: Vector2 = Vector2(640.0, 360.0)
	if get_viewport() != null:
		var vr: Vector2 = get_viewport().get_visible_rect().size
		if vr.x > 0.0 and vr.y > 0.0:
			vp_size = vr
	var max_x: float = maxf(0.0, vp_size.x - panel.size.x)
	var max_y: float = maxf(0.0, vp_size.y - panel.size.y)
	panel.position = Vector2(clampf(panel.position.x, 0.0, max_x), clampf(panel.position.y, 0.0, max_y)).round()


func _set_panel_drag_position(panel: Control, raw_pos: Vector2) -> void:
	panel.position = raw_pos
	_clamp_panel_to_viewport(panel)
	if panel == _main_panel:
		_has_custom_main_pos = true
		_custom_main_pos = panel.position
	elif panel == _compact_panel:
		_has_custom_compact_pos = true
		_custom_compact_pos = panel.position


func _on_drag_handle_gui_input(event: InputEvent, target_panel: Control) -> void:
	if event is InputEventMouseButton and (event as InputEventMouseButton).button_index == MOUSE_BUTTON_LEFT:
		var mb := event as InputEventMouseButton
		if mb.pressed:
			_dragging_panel = target_panel
			_drag_offset = get_viewport().get_mouse_position() - target_panel.position
			get_viewport().set_input_as_handled()
		elif _dragging_panel == target_panel:
			_dragging_panel = null
			get_viewport().set_input_as_handled()


func dev_drag_panel_to(pos: Vector2) -> Vector2:
	_set_panel_drag_position(_main_panel, pos)
	return _main_panel.position


func _build_ui() -> void:
	_root = Control.new()
	_root.set_anchors_preset(Control.PRESET_FULL_RECT)
	_root.mouse_filter = Control.MOUSE_FILTER_IGNORE
	var theme_res: Theme = load("res://assets/ui/demo_theme.tres") as Theme
	if theme_res != null:
		_root.theme = theme_res
	add_child(_root)

	var panel_sb := StyleBoxFlat.new()
	panel_sb.bg_color = Color(0.05, 0.07, 0.10, 0.92)
	panel_sb.border_width_left = 1
	panel_sb.border_width_top = 1
	panel_sb.border_width_right = 1
	panel_sb.border_width_bottom = 1
	panel_sb.border_color = Color(0.32, 0.72, 0.84, 0.85)
	panel_sb.set_corner_radius_all(2)
	panel_sb.set_content_margin_all(5)

	var badge_sb := StyleBoxFlat.new()
	badge_sb.bg_color = Color(0.06, 0.09, 0.13, 0.82)
	badge_sb.border_width_left = 1
	badge_sb.border_width_top = 1
	badge_sb.border_width_right = 1
	badge_sb.border_width_bottom = 1
	badge_sb.border_color = Color(0.95, 0.74, 0.25, 0.85)
	badge_sb.set_corner_radius_all(2)
	badge_sb.set_content_margin_all(3)

	_badge_btn = Button.new()
	_badge_btn.text = "DEV [F1]"
	_badge_btn.size = Vector2(70.0, 20.0)
	_badge_btn.focus_mode = Control.FOCUS_NONE
	_badge_btn.add_theme_font_size_override("font_size", 9)
	_badge_btn.add_theme_color_override("font_color", Color(0.98, 0.84, 0.35, 1.0))
	_badge_btn.add_theme_stylebox_override("normal", badge_sb)
	_badge_btn.add_theme_stylebox_override("hover", panel_sb)
	_badge_btn.pressed.connect(func() -> void: _apply_view_mode(PanelViewMode.EXPANDED))
	_root.add_child(_badge_btn)

	# Compact bar (when collapsed to strip)
	_compact_panel = PanelContainer.new()
	_compact_panel.custom_minimum_size = Vector2(474.0, 22.0)
	_compact_panel.size = Vector2(474.0, 22.0)
	_compact_panel.clip_contents = true
	_compact_panel.add_theme_stylebox_override("panel", panel_sb)
	var crow := HBoxContainer.new()
	crow.add_theme_constant_override("separation", 4)
	_compact_panel.add_child(crow)
	_compact_lbl = Label.new()
	_compact_lbl.custom_minimum_size = Vector2(40.0, 0.0)
	_compact_lbl.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_compact_lbl.clip_text = true
	_compact_lbl.text_overrun_behavior = TextServer.OVERRUN_TRIM_ELLIPSIS
	_compact_lbl.mouse_filter = Control.MOUSE_FILTER_STOP
	_compact_lbl.mouse_default_cursor_shape = Control.CURSOR_MOVE
	_compact_lbl.gui_input.connect(_on_drag_handle_gui_input.bind(_compact_panel))
	_compact_lbl.add_theme_font_size_override("font_size", 9)
	_compact_lbl.add_theme_color_override("font_color", Color(0.90, 0.96, 1.0))
	crow.add_child(_compact_lbl)
	var expand_btn := _mk_btn("Mở [F1]", func() -> void: _apply_view_mode(PanelViewMode.EXPANDED))
	_compact_hold_btn = _mk_btn("Giữ [F10]", func() -> void:
		var dt_c: Node = _dt()
		if dt_c != null:
			dt_c.call("toggle_hold_dialogue")
	)
	var compact_prev_btn := _mk_btn("◀ Trước", func() -> void:
		var dt_p: Node = _dt()
		if dt_p != null:
			var ok_cp: bool = bool(dt_p.call("rewind_dialogue"))
			_flash_status("◀ Lùi câu trước" if ok_cp else "Đã ở câu đầu / không có câu trước")
	)
	var compact_next_btn := _mk_btn("Tiếp ▶", func() -> void:
		var dt_n: Node = _dt()
		if dt_n != null:
			dt_n.call("advance_held_dialogue")
	)
	var hide_btn := _mk_btn("Ẩn", func() -> void: _apply_view_mode(PanelViewMode.BADGE))
	crow.add_child(_compact_hold_btn)
	crow.add_child(compact_prev_btn)
	crow.add_child(compact_next_btn)
	crow.add_child(expand_btn)
	crow.add_child(hide_btn)
	_root.add_child(_compact_panel)

	# Expanded main panel: 304x248 so bottom 108px is always free for DialogueBox
	_main_panel = PanelContainer.new()
	_main_panel.custom_minimum_size = Vector2(304.0, 248.0)
	_main_panel.size = Vector2(304.0, 248.0)
	_main_panel.clip_contents = true
	_main_panel.add_theme_stylebox_override("panel", panel_sb)
	_root.add_child(_main_panel)

	var vbox := VBoxContainer.new()
	vbox.add_theme_constant_override("separation", 3)
	_main_panel.add_child(vbox)

	# Header bar (draggable)
	var hdr := HBoxContainer.new()
	hdr.add_theme_constant_override("separation", 3)
	hdr.mouse_filter = Control.MOUSE_FILTER_STOP
	hdr.mouse_default_cursor_shape = Control.CURSOR_MOVE
	hdr.gui_input.connect(_on_drag_handle_gui_input.bind(_main_panel))
	vbox.add_child(hdr)
	_header_lbl = Label.new()
	_header_lbl.custom_minimum_size = Vector2(40.0, 0.0)
	_header_lbl.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_header_lbl.clip_text = true
	_header_lbl.text_overrun_behavior = TextServer.OVERRUN_TRIM_ELLIPSIS
	_header_lbl.mouse_filter = Control.MOUSE_FILTER_STOP
	_header_lbl.mouse_default_cursor_shape = Control.CURSOR_MOVE
	_header_lbl.gui_input.connect(_on_drag_handle_gui_input.bind(_main_panel))
	_header_lbl.add_theme_font_size_override("font_size", 9)
	_header_lbl.add_theme_color_override("font_color", Color(0.98, 0.84, 0.35, 1.0))
	_header_lbl.text = "⠿ DEV V9 | ..."
	hdr.add_child(_header_lbl)
	_dock_btn = _mk_btn("◀ Trái", func() -> void:
		_dock_right = not _dock_right
		_has_custom_main_pos = false
		_has_custom_compact_pos = false
		_reposition_dock()
	)
	var min_btn := _mk_btn("Thu", func() -> void: _apply_view_mode(PanelViewMode.COMPACT_BAR))
	var close_btn := _mk_btn("×", func() -> void: _apply_view_mode(PanelViewMode.BADGE))
	hdr.add_child(_dock_btn)
	hdr.add_child(min_btn)
	hdr.add_child(close_btn)

	# Persistent quick-pause bar (Hold dialogue / Prev / Next / Freeze)
	var qrow := HBoxContainer.new()
	qrow.add_theme_constant_override("separation", 3)
	vbox.add_child(qrow)
	_quick_hold_btn = _mk_btn("Giữ [F10]", func() -> void:
		var dt_qh: Node = _dt()
		if dt_qh != null:
			var on_qh: bool = bool(dt_qh.call("toggle_hold_dialogue"))
			_flash_status("Giữ thoại: %s" % ("BẬT" if on_qh else "TẮT"))
	)
	_quick_hold_btn.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	var qprev := _mk_btn("◀ Trước", func() -> void:
		_release_text_focus()
		var dt_qp: Node = _dt()
		if dt_qp != null:
			var ok_qp: bool = bool(dt_qp.call("rewind_dialogue"))
			_flash_status("◀ Lùi câu trước" if ok_qp else "Đã ở câu đầu / không có câu trước")
	)
	qprev.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	var qnext := _mk_btn("Tiếp ▶", func() -> void:
		_release_text_focus()
		var dt_qn: Node = _dt()
		if dt_qn != null:
			dt_qn.call("advance_held_dialogue")
	)
	qnext.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_quick_freeze_btn = _mk_btn("Dừng [F7]", func() -> void:
		var dt_qf: Node = _dt()
		if dt_qf != null:
			var on_qf: bool = bool(dt_qf.call("toggle_freeze"))
			_flash_status("Đóng băng: %s" % ("BẬT" if on_qf else "TẮT"))
	)
	_quick_freeze_btn.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	qrow.add_child(_quick_hold_btn)
	qrow.add_child(qprev)
	qrow.add_child(qnext)
	qrow.add_child(_quick_freeze_btn)

	# Tabs row
	var tabs := HBoxContainer.new()
	tabs.add_theme_constant_override("separation", 2)
	vbox.add_child(tabs)
	var tab_names: Array[String] = ["Thoại", "Nhịp", "Nhảy", "Kiểm tra", "Xuất"]
	for i: int in range(tab_names.size()):
		var b := _mk_btn(tab_names[i], _select_tab.bind(i))
		b.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		tabs.add_child(b)
		_tab_buttons.append(b)

	# Body host
	var body_host := MarginContainer.new()
	body_host.size_flags_vertical = Control.SIZE_EXPAND_FILL
	vbox.add_child(body_host)

	_tab_bodies.append(_build_tab_dialogue())
	_tab_bodies.append(_build_tab_timings())
	_tab_bodies.append(_build_tab_jump())
	_tab_bodies.append(_build_tab_inspect())
	_tab_bodies.append(_build_tab_export())
	for tb: Control in _tab_bodies:
		tb.size_flags_vertical = Control.SIZE_EXPAND_FILL
		body_host.add_child(tb)

	_status_lbl = Label.new()
	_status_lbl.custom_minimum_size = Vector2(40.0, 0.0)
	_status_lbl.clip_text = true
	_status_lbl.text_overrun_behavior = TextServer.OVERRUN_TRIM_ELLIPSIS
	_status_lbl.add_theme_font_size_override("font_size", 8)
	_status_lbl.add_theme_color_override("font_color", Color(0.62, 0.80, 0.86, 0.95))
	_status_lbl.text = "F1/` mở · F10 giữ · Backspace lùi · Space/F6 tiếp · F7 dừng · F8 lặp"
	vbox.add_child(_status_lbl)

	_select_tab(0)


func _select_tab(idx: int) -> void:
	_release_text_focus()
	_active_tab = idx
	for i: int in range(_tab_bodies.size()):
		_tab_bodies[i].visible = (i == idx)
		var b: Button = _tab_buttons[i]
		b.add_theme_color_override("font_color", Color(0.45, 0.92, 1.0) if i == idx else Color(0.82, 0.86, 0.90))
	if idx == 4:
		_refresh_export_preview()


func _build_tab_dialogue() -> Control:
	var v := VBoxContainer.new()
	v.add_theme_constant_override("separation", 3)

	_dlg_id_lbl = Label.new()
	_dlg_id_lbl.custom_minimum_size = Vector2(40.0, 0.0)
	_dlg_id_lbl.clip_text = true
	_dlg_id_lbl.text_overrun_behavior = TextServer.OVERRUN_TRIM_ELLIPSIS
	_dlg_id_lbl.add_theme_font_size_override("font_size", 9)
	_dlg_id_lbl.add_theme_color_override("font_color", Color(0.70, 0.94, 0.82))
	_dlg_id_lbl.text = "ID: (chưa có thoại đang chạy)"
	v.add_child(_dlg_id_lbl)

	_dlg_orig_lbl = Label.new()
	_dlg_orig_lbl.custom_minimum_size = Vector2(40.0, 0.0)
	_dlg_orig_lbl.add_theme_font_size_override("font_size", 8)
	_dlg_orig_lbl.add_theme_color_override("font_color", Color(0.75, 0.78, 0.82))
	_dlg_orig_lbl.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	_dlg_orig_lbl.text = "Gốc: -"
	v.add_child(_dlg_orig_lbl)

	_dlg_edit = TextEdit.new()
	_dlg_edit.custom_minimum_size = Vector2(0.0, 36.0)
	_dlg_edit.wrap_mode = TextEdit.LINE_WRAPPING_BOUNDARY
	_dlg_edit.add_theme_font_size_override("font_size", 10)
	_dlg_edit.text_changed.connect(func() -> void: _editing_dirty = true)
	v.add_child(_dlg_edit)

	_choices_box = VBoxContainer.new()
	_choices_box.add_theme_constant_override("separation", 2)
	_choices_box.hide()
	var ch_hdr := Label.new()
	ch_hdr.add_theme_font_size_override("font_size", 8)
	ch_hdr.add_theme_color_override("font_color", Color(0.98, 0.84, 0.35))
	ch_hdr.text = "Sửa lựa chọn (tự lưu vào Diff):"
	_choices_box.add_child(ch_hdr)
	var row_a := HBoxContainer.new()
	row_a.add_theme_constant_override("separation", 3)
	var lbl_a := Label.new()
	lbl_a.add_theme_font_size_override("font_size", 8)
	lbl_a.text = "A:"
	_choice_a_edit = LineEdit.new()
	_choice_a_edit.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_choice_a_edit.add_theme_font_size_override("font_size", 9)
	_choice_a_edit.text_changed.connect(func(_t: String) -> void: _choice_a_dirty = true)
	row_a.add_child(lbl_a)
	row_a.add_child(_choice_a_edit)
	row_a.add_child(_mk_btn("Lưu A", _on_apply_choice_pressed.bind("a")))
	_choices_box.add_child(row_a)
	_choice_b_row = HBoxContainer.new()
	_choice_b_row.add_theme_constant_override("separation", 3)
	var lbl_b := Label.new()
	lbl_b.add_theme_font_size_override("font_size", 8)
	lbl_b.text = "B:"
	_choice_b_edit = LineEdit.new()
	_choice_b_edit.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_choice_b_edit.add_theme_font_size_override("font_size", 9)
	_choice_b_edit.text_changed.connect(func(_t: String) -> void: _choice_b_dirty = true)
	_choice_b_row.add_child(lbl_b)
	_choice_b_row.add_child(_choice_b_edit)
	_choice_b_row.add_child(_mk_btn("Lưu B", _on_apply_choice_pressed.bind("b")))
	_choices_box.add_child(_choice_b_row)
	v.add_child(_choices_box)

	var row := HBoxContainer.new()
	row.add_theme_constant_override("separation", 3)
	row.add_child(_mk_btn("Áp dụng", _on_apply_dialogue_pressed))
	row.add_child(_mk_btn("◀ Trước", func() -> void:
		_release_text_focus()
		var dt_dp: Node = _dt()
		if dt_dp != null:
			var ok_dp: bool = bool(dt_dp.call("rewind_dialogue"))
			_flash_status("◀ Lùi câu trước" if ok_dp else "Đã ở câu đầu / không có câu trước")
	))
	row.add_child(_mk_btn("Tiếp ▶", func() -> void:
		_release_text_focus()
		var dt: Node = _dt()
		if dt != null:
			dt.call("advance_held_dialogue")
	))
	row.add_child(_mk_btn("Lặp (F8)", func() -> void:
		_release_text_focus()
		var dt: Node = _dt()
		if dt != null:
			dt.call("replay_active_line")
	))
	row.add_child(_mk_btn("Gốc", _on_revert_dialogue_pressed))
	v.add_child(row)

	var note_row := HBoxContainer.new()
	note_row.add_theme_constant_override("separation", 3)
	_dlg_note_edit = LineEdit.new()
	_dlg_note_edit.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_dlg_note_edit.placeholder_text = "Ghi chú đạo diễn tại mốc này..."
	_dlg_note_edit.add_theme_font_size_override("font_size", 9)
	note_row.add_child(_dlg_note_edit)
	note_row.add_child(_mk_btn("+Note", _on_add_note_pressed))
	v.add_child(note_row)

	var list_hdr := Label.new()
	list_hdr.add_theme_font_size_override("font_size", 8)
	list_hdr.add_theme_color_override("font_color", Color(0.92, 0.82, 0.45))
	list_hdr.text = "Danh sách thoại đã sửa (override):"
	v.add_child(list_hdr)

	var sc := ScrollContainer.new()
	sc.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	sc.size_flags_vertical = Control.SIZE_EXPAND_FILL
	v.add_child(sc)
	_dlg_overrides_box = VBoxContainer.new()
	_dlg_overrides_box.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_dlg_overrides_box.add_theme_constant_override("separation", 2)
	sc.add_child(_dlg_overrides_box)

	return v


func _build_tab_timings() -> Control:
	var v := VBoxContainer.new()
	v.add_theme_constant_override("separation", 3)

	var top := HBoxContainer.new()
	top.add_theme_constant_override("separation", 3)
	var info := Label.new()
	info.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	info.add_theme_font_size_override("font_size", 8)
	info.text = "Áp dụng cho beat kế tiếp & tự lưu JSON:"
	top.add_child(info)
	top.add_child(_mk_btn("Reset V9", func() -> void:
		var dt: Node = _dt()
		if dt != null:
			dt.call("reset_all_timings")
			_flash_status("Đã reset toàn bộ thời lượng về V9")
	))
	v.add_child(top)

	var sc := ScrollContainer.new()
	sc.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	sc.size_flags_vertical = Control.SIZE_EXPAND_FILL
	v.add_child(sc)
	var list := VBoxContainer.new()
	list.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	list.add_theme_constant_override("separation", 2)
	sc.add_child(list)

	var dt: Node = _dt()
	for item: Dictionary in dt.TIMING_DEFS:
		var key: StringName = item["key"]
		var r := HBoxContainer.new()
		r.add_theme_constant_override("separation", 2)

		var lbl := Label.new()
		lbl.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		lbl.add_theme_font_size_override("font_size", 8)
		lbl.text = str(item["label"])
		r.add_child(lbl)
		_timing_marks[key] = lbl

		var minus_b := _mk_btn("-", _nudge_timing.bind(key, -0.20))
		minus_b.custom_minimum_size = Vector2(14.0, 16.0)
		r.add_child(minus_b)

		var sp := SpinBox.new()
		sp.min_value = float(item["min"])
		sp.max_value = float(item["max"])
		sp.step = 0.05
		sp.custom_minimum_size = Vector2(56.0, 16.0)
		sp.get_line_edit().add_theme_font_size_override("font_size", 8)
		sp.value = float(dt.call("get_timing", key, float(item["default"])))
		sp.value_changed.connect(func(nv: float) -> void:
			if _syncing_spins:
				return
			dt.call("set_timing", key, nv)
		)
		r.add_child(sp)
		_timing_spins[key] = sp

		var plus_b := _mk_btn("+", _nudge_timing.bind(key, 0.20))
		plus_b.custom_minimum_size = Vector2(14.0, 16.0)
		r.add_child(plus_b)

		list.add_child(r)

	return v


func _build_tab_jump() -> Control:
	var v := VBoxContainer.new()
	v.add_theme_constant_override("separation", 4)

	var ctrl_row := HBoxContainer.new()
	ctrl_row.add_theme_constant_override("separation", 3)
	ctrl_row.add_child(_mk_btn("Skip Beat (F6)", func() -> void:
		_release_text_focus()
		var dt: Node = _dt()
		if dt != null:
			dt.call("skip_current_beat")
	))
	ctrl_row.add_child(_mk_btn("Gắp mì [E]", func() -> void:
		_release_text_focus()
		var dt: Node = _dt()
		if dt != null:
			dt.call("trigger_eat_bite")
	))
	_freeze_btn = _mk_btn("Đóng băng (F7)", func() -> void:
		var dt: Node = _dt()
		if dt != null:
			dt.call("toggle_freeze")
	)
	ctrl_row.add_child(_freeze_btn)
	v.add_child(ctrl_row)

	var spd_row := HBoxContainer.new()
	spd_row.add_theme_constant_override("separation", 3)
	var sp_lbl := Label.new()
	sp_lbl.add_theme_font_size_override("font_size", 9)
	sp_lbl.text = "Tốc độ:"
	spd_row.add_child(sp_lbl)
	for s: float in [0.5, 1.0, 2.0, 4.0]:
		var sb := _mk_btn("%.1fx" % s if s < 1.0 else "%dx" % int(s), func() -> void:
			var dt: Node = _dt()
			if dt != null:
				dt.call("set_dev_time_scale", s)
		)
		sb.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		spd_row.add_child(sb)
		_speed_buttons.append(sb)
	v.add_child(spd_row)

	var j_lbl := Label.new()
	j_lbl.add_theme_font_size_override("font_size", 9)
	j_lbl.add_theme_color_override("font_color", Color(0.90, 0.90, 0.65))
	j_lbl.text = "Nhảy thẳng tới phân cảnh / checkpoint:"
	v.add_child(j_lbl)

	var grid := GridContainer.new()
	grid.columns = 2
	grid.size_flags_vertical = Control.SIZE_EXPAND_FILL
	grid.add_theme_constant_override("h_separation", 4)
	grid.add_theme_constant_override("v_separation", 3)
	for ck: Dictionary in CHECKPOINTS:
		var ck_id: StringName = ck["id"]
		var jb := _mk_btn(str(ck["label"]), func() -> void:
			var dt: Node = _dt()
			if dt != null:
				dt.call("jump_to_checkpoint", ck_id)
				_flash_status("Nhảy tới: " + str(ck["label"]))
		)
		jb.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		grid.add_child(jb)
	v.add_child(grid)

	return v


func _build_tab_inspect() -> Control:
	var v := VBoxContainer.new()
	v.add_theme_constant_override("separation", 3)

	var chk_row := HBoxContainer.new()
	chk_row.add_theme_constant_override("separation", 6)
	_chk_overlay = CheckBox.new()
	_chk_overlay.text = "Collision + Vùng [F4]"
	_chk_overlay.focus_mode = Control.FOCUS_NONE
	_chk_overlay.add_theme_font_size_override("font_size", 8)
	_chk_overlay.toggled.connect(func(on: bool) -> void:
		var dt: Node = _dt()
		if dt != null:
			dt.set("dev_show_debug_overlay", on)
			dt.state_changed.emit()
	)
	chk_row.add_child(_chk_overlay)

	_chk_no_tw = CheckBox.new()
	_chk_no_tw.text = "Tắt Typewriter [F5]"
	_chk_no_tw.focus_mode = Control.FOCUS_NONE
	_chk_no_tw.add_theme_font_size_override("font_size", 8)
	_chk_no_tw.toggled.connect(func(on: bool) -> void:
		var dt: Node = _dt()
		if dt != null:
			dt.set("dev_disable_typewriter", on)
			dt.state_changed.emit()
	)
	chk_row.add_child(_chk_no_tw)
	v.add_child(chk_row)

	var mix_hdr := HBoxContainer.new()
	var mh_lbl := Label.new()
	mh_lbl.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	mh_lbl.add_theme_font_size_override("font_size", 8)
	mh_lbl.add_theme_color_override("font_color", Color(0.75, 0.90, 0.95))
	mh_lbl.text = "Âm lượng nhóm (dB offset / Mute):"
	mix_hdr.add_child(mh_lbl)
	mix_hdr.add_child(_mk_btn("Reset Mix", func() -> void:
		var sm: Node = get_node_or_null("/root/SoundManager")
		if sm != null and sm.has_method("reset_dev_mix"):
			sm.call("reset_dev_mix")
		_sync_audio_controls()
	))
	v.add_child(mix_hdr)

	var groups: Array[Array] = [
		[&"ambience", "Ambience"],
		[&"speaker", "Nhạc loa"],
		[&"sfx", "SFX"],
		[&"type", "Sound chữ"],
	]
	for g: Array in groups:
		var gk: StringName = g[0]
		var r := HBoxContainer.new()
		r.add_theme_constant_override("separation", 3)
		var l := Label.new()
		l.custom_minimum_size = Vector2(54.0, 0.0)
		l.add_theme_font_size_override("font_size", 8)
		l.text = str(g[1])
		r.add_child(l)
		var sl := HSlider.new()
		sl.min_value = -24.0
		sl.max_value = 9.0
		sl.step = 1.0
		sl.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		sl.focus_mode = Control.FOCUS_NONE
		sl.value_changed.connect(func(val: float) -> void:
			if _syncing_audio:
				return
			var sm: Node = get_node_or_null("/root/SoundManager")
			var mb: CheckBox = _audio_mutes[gk] as CheckBox
			if sm != null:
				sm.call("set_dev_group_mix", gk, val, mb.button_pressed)
		)
		r.add_child(sl)
		_audio_sliders[gk] = sl
		var cb := CheckBox.new()
		cb.text = "M"
		cb.focus_mode = Control.FOCUS_NONE
		cb.add_theme_font_size_override("font_size", 8)
		cb.toggled.connect(func(m: bool) -> void:
			if _syncing_audio:
				return
			var sm: Node = get_node_or_null("/root/SoundManager")
			var sl2: HSlider = _audio_sliders[gk] as HSlider
			if sm != null:
				sm.call("set_dev_group_mix", gk, sl2.value, m)
		)
		r.add_child(cb)
		_audio_mutes[gk] = cb
		v.add_child(r)

	var sc := ScrollContainer.new()
	sc.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	sc.size_flags_vertical = Control.SIZE_EXPAND_FILL
	v.add_child(sc)
	_telemetry_lbl = Label.new()
	_telemetry_lbl.custom_minimum_size = Vector2(40.0, 0.0)
	_telemetry_lbl.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_telemetry_lbl.add_theme_font_size_override("font_size", 8)
	_telemetry_lbl.add_theme_color_override("font_color", Color(0.86, 0.92, 0.96))
	_telemetry_lbl.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	sc.add_child(_telemetry_lbl)

	return v


func _build_tab_export() -> Control:
	var v := VBoxContainer.new()
	v.add_theme_constant_override("separation", 3)

	_export_summary_lbl = Label.new()
	_export_summary_lbl.add_theme_font_size_override("font_size", 8)
	_export_summary_lbl.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	_export_summary_lbl.add_theme_color_override("font_color", Color(0.80, 0.95, 0.85))
	v.add_child(_export_summary_lbl)

	var row1 := HBoxContainer.new()
	row1.add_theme_constant_override("separation", 3)
	row1.add_child(_mk_btn("Xuất .md", func() -> void:
		var dt: Node = _dt()
		if dt != null:
			var p: String = str(dt.call("export_diff", "md"))
			_flash_status("Đã xuất: " + p.get_file())
			_refresh_export_preview()
	))
	row1.add_child(_mk_btn("Xuất .txt", func() -> void:
		var dt: Node = _dt()
		if dt != null:
			var p: String = str(dt.call("export_diff", "txt"))
			_flash_status("Đã xuất: " + p.get_file())
			_refresh_export_preview()
	))
	row1.add_child(_mk_btn("Copy", func() -> void:
		var dt: Node = _dt()
		if dt != null:
			DisplayServer.clipboard_set(str(dt.call("build_diff_markdown")))
			_flash_status("Đã copy Diff Markdown vào clipboard")
	))
	row1.add_child(_mk_btn("Ảnh F9", func() -> void:
		var dt: Node = _dt()
		if dt != null:
			var sp: String = str(dt.call("capture_dev_screenshot"))
			_flash_status("Ảnh: " + sp.get_file() if not sp.is_empty() else "Lỗi chụp ảnh")
	))
	row1.add_child(_mk_btn("Mở thư mục", func() -> void:
		var dt: Node = _dt()
		if dt != null:
			OS.shell_open(str(dt.call("get_dev_data_dir")))
	))
	v.add_child(row1)

	_export_preview = TextEdit.new()
	_export_preview.editable = false
	_export_preview.size_flags_vertical = Control.SIZE_EXPAND_FILL
	_export_preview.add_theme_font_size_override("font_size", 8)
	v.add_child(_export_preview)

	return v


func _mk_btn(label_txt: String, cb: Callable) -> Button:
	var b := Button.new()
	b.text = label_txt
	b.focus_mode = Control.FOCUS_NONE
	b.add_theme_font_size_override("font_size", 8)
	b.pressed.connect(cb)
	return b


func _flash_status(msg: String) -> void:
	_status_flash_t = 2.6
	if is_instance_valid(_status_lbl):
		_status_lbl.text = msg


func _on_active_line_changed(info: Dictionary) -> void:
	var lid: String = str(info.get("line_id", ""))
	if lid != _last_loaded_line_id:
		_editing_dirty = false
		_last_loaded_line_id = lid
	if is_instance_valid(_dlg_id_lbl):
		_dlg_id_lbl.text = "ID: %s | %s" % [lid if not lid.is_empty() else "-", str(info.get("speaker", "-"))]
	if is_instance_valid(_dlg_orig_lbl):
		_dlg_orig_lbl.text = "Gốc: " + str(info.get("original", "-"))
	if is_instance_valid(_dlg_edit) and not _editing_dirty:
		_dlg_edit.text = str(info.get("applied", ""))


func _on_active_choices_changed(info: Dictionary) -> void:
	if not is_instance_valid(_choices_box):
		return
	var entry_id: String = str(info.get("entry_id", ""))
	if entry_id.is_empty():
		_choices_box.hide()
		_last_loaded_choice_entry = ""
		_choice_a_dirty = false
		_choice_b_dirty = false
		return
	if entry_id != _last_loaded_choice_entry:
		_last_loaded_choice_entry = entry_id
		_choice_a_dirty = false
		_choice_b_dirty = false
	_choices_box.show()
	if is_instance_valid(_choice_a_edit) and not _choice_a_dirty:
		_choice_a_edit.text = str(info.get("choice_a_applied", ""))
	var bid: String = str(info.get("choice_b_id", ""))
	if is_instance_valid(_choice_b_row):
		_choice_b_row.visible = not bid.is_empty()
	if is_instance_valid(_choice_b_edit) and not _choice_b_dirty and not bid.is_empty():
		_choice_b_edit.text = str(info.get("choice_b_applied", ""))


func _on_apply_choice_pressed(which: String) -> void:
	var dt: Node = _dt()
	if dt == null:
		return
	var cinfo: Dictionary = dt.call("get_current_choices_info") as Dictionary
	if cinfo.is_empty():
		_flash_status("Không có lựa chọn nào đang hiện")
		return
	var entry_id: String = str(cinfo.get("entry_id", ""))
	var cid: String = str(cinfo.get("choice_%s_id" % which, ""))
	var orig: String = str(cinfo.get("choice_%s_orig" % which, ""))
	if cid.is_empty():
		return
	var new_txt: String = (_choice_a_edit.text if which == "a" else _choice_b_edit.text).strip_edges()
	if new_txt.is_empty():
		new_txt = orig
	if which == "a":
		_choice_a_dirty = false
	else:
		_choice_b_dirty = false
	dt.call(
		"set_dialogue_override",
		StringName(cid),
		"Lựa chọn %s (%s)" % [which.to_upper(), entry_id],
		orig,
		new_txt,
		true
	)
	_release_text_focus()
	_flash_status("Đã lưu lựa chọn %s: %s" % [which.to_upper(), cid])


func _on_apply_dialogue_pressed() -> void:
	var dt: Node = _dt()
	if dt == null:
		return
	var applied_any: bool = false
	var info: Dictionary = dt.call("get_current_line_info") as Dictionary
	var lid: String = str(info.get("line_id", ""))
	if not lid.is_empty():
		_editing_dirty = false
		dt.call(
			"set_dialogue_override",
			StringName(lid),
			str(info.get("speaker", "")),
			str(info.get("original", "")),
			_dlg_edit.text,
			true
		)
		applied_any = true
	if is_instance_valid(_choices_box) and _choices_box.visible:
		var cinfo: Dictionary = dt.call("get_current_choices_info") as Dictionary
		if not cinfo.is_empty():
			if _choice_a_dirty or (is_instance_valid(_choice_a_edit) and _choice_a_edit.text != str(cinfo.get("choice_a_applied", ""))):
				_on_apply_choice_pressed("a")
				applied_any = true
			if is_instance_valid(_choice_b_row) and _choice_b_row.visible and (_choice_b_dirty or (is_instance_valid(_choice_b_edit) and _choice_b_edit.text != str(cinfo.get("choice_b_applied", "")))):
				_on_apply_choice_pressed("b")
				applied_any = true
	if applied_any and not lid.is_empty():
		_flash_status("Đã áp & lưu thoại: " + lid)
	elif not applied_any:
		_flash_status("Không có dòng thoại nào đang chạy để sửa")
	_release_text_focus()


func _on_revert_dialogue_pressed() -> void:
	var dt: Node = _dt()
	if dt == null:
		return
	var info: Dictionary = dt.call("get_current_line_info") as Dictionary
	var lid: String = str(info.get("line_id", ""))
	if lid.is_empty():
		_release_text_focus()
		return
	_editing_dirty = false
	dt.call("clear_dialogue_override", StringName(lid), true)
	_dlg_edit.text = str(info.get("original", ""))
	_release_text_focus()
	_flash_status("Đã hoàn tác câu gốc: " + lid)


func _on_add_note_pressed() -> void:
	var dt: Node = _dt()
	if dt == null or not is_instance_valid(_dlg_note_edit):
		return
	var txt: String = _dlg_note_edit.text.strip_edges()
	if txt.is_empty():
		_release_text_focus()
		return
	dt.call("add_director_note", txt)
	_dlg_note_edit.clear()
	_release_text_focus()
	_flash_status("Đã lưu ghi chú đạo diễn")


func _nudge_timing(key: StringName, delta_sec: float) -> void:
	var dt: Node = _dt()
	if dt == null:
		return
	var cur: float = float(dt.call("get_timing", key, 1.0))
	dt.call("set_timing", key, cur + delta_sec)


func _refresh_controls_from_state() -> void:
	var dt: Node = _dt()
	if dt == null:
		return
	var info: Dictionary = dt.call("get_current_line_info") as Dictionary
	if not info.is_empty():
		_on_active_line_changed(info)
	if dt.has_method("get_current_choices_info"):
		_on_active_choices_changed(dt.call("get_current_choices_info") as Dictionary)
	if is_instance_valid(_dlg_overrides_box):
		for ch: Node in _dlg_overrides_box.get_children():
			ch.queue_free()
		var ov: Dictionary = dt.call("get_all_dialogue_overrides") as Dictionary
		if ov.is_empty():
			var empty_l := Label.new()
			empty_l.add_theme_font_size_override("font_size", 8)
			empty_l.text = "(Chưa có thoại nào được sửa)"
			_dlg_overrides_box.add_child(empty_l)
		else:
			var keys: Array = ov.keys()
			keys.sort()
			for k: String in keys:
				var rec: Dictionary = ov[k] as Dictionary
				var row := HBoxContainer.new()
				var lb := Label.new()
				lb.custom_minimum_size = Vector2(40.0, 0.0)
				lb.clip_text = true
				lb.text_overrun_behavior = TextServer.OVERRUN_TRIM_ELLIPSIS
				lb.size_flags_horizontal = Control.SIZE_EXPAND_FILL
				lb.add_theme_font_size_override("font_size", 8)
				lb.text = "%s -> %s" % [k, str(rec.get("override", "")).left(32)]
				row.add_child(lb)
				row.add_child(_mk_btn("Gốc", func() -> void:
					dt.call("clear_dialogue_override", StringName(k), true)
				))
				_dlg_overrides_box.add_child(row)

	_syncing_spins = true
	for item: Dictionary in dt.TIMING_DEFS:
		var k: StringName = item["key"]
		if _timing_spins.has(k):
			var sp: SpinBox = _timing_spins[k] as SpinBox
			sp.value = float(dt.call("get_timing", k, float(item["default"])))
		if _timing_marks.has(k):
			var lbl: Label = _timing_marks[k] as Label
			var mod: bool = bool(dt.call("is_timing_modified", k))
			lbl.add_theme_color_override("font_color", Color(0.98, 0.84, 0.35) if mod else Color(0.86, 0.90, 0.94))
	_syncing_spins = false

	var cur_scale: float = float(dt.get("dev_time_scale"))
	var scales: Array[float] = [0.5, 1.0, 2.0, 4.0]
	for i: int in range(mini(_speed_buttons.size(), scales.size())):
		var act: bool = absf(scales[i] - cur_scale) < 0.05
		_speed_buttons[i].add_theme_color_override("font_color", Color(0.45, 0.95, 1.0) if act else Color(0.85, 0.88, 0.92))

	var fr: bool = bool(dt.get("dev_freeze_active"))
	var hd: bool = bool(dt.get("dev_hold_dialogue"))
	if is_instance_valid(_freeze_btn):
		_freeze_btn.text = "Tiếp tục (F7)" if fr else "Đóng băng (F7)"
		_freeze_btn.add_theme_color_override("font_color", Color(1.0, 0.48, 0.42) if fr else Color(0.88, 0.90, 0.94))
	if is_instance_valid(_quick_freeze_btn):
		_quick_freeze_btn.text = "ĐANG DỪNG [F7]" if fr else "Dừng [F7]"
		_quick_freeze_btn.add_theme_color_override("font_color", Color(1.0, 0.48, 0.42) if fr else Color(0.88, 0.90, 0.94))
	if is_instance_valid(_quick_hold_btn):
		_quick_hold_btn.text = "ĐANG GIỮ [F10]" if hd else "Giữ [F10]"
		_quick_hold_btn.add_theme_color_override("font_color", Color(0.98, 0.84, 0.35) if hd else Color(0.88, 0.90, 0.94))
	if is_instance_valid(_compact_hold_btn):
		_compact_hold_btn.text = "GIỮ [F10]" if hd else "Giữ [F10]"
		_compact_hold_btn.add_theme_color_override("font_color", Color(0.98, 0.84, 0.35) if hd else Color(0.88, 0.90, 0.94))
	if is_instance_valid(_badge_btn):
		_badge_btn.text = "DEV·DỪNG" if fr else ("DEV·GIỮ" if hd else "DEV [F1]")

	if is_instance_valid(_chk_overlay):
		_chk_overlay.button_pressed = bool(dt.get("dev_show_debug_overlay"))
	if is_instance_valid(_chk_no_tw):
		_chk_no_tw.button_pressed = bool(dt.get("dev_disable_typewriter"))
	_sync_audio_controls()
	if _active_tab == 4:
		_refresh_export_preview()


func _sync_audio_controls() -> void:
	var sm: Node = get_node_or_null("/root/SoundManager")
	if sm == null or not sm.has_method("get_dev_mix_snapshot"):
		return
	_syncing_audio = true
	var snap: Dictionary = sm.call("get_dev_mix_snapshot") as Dictionary
	for gk: StringName in [&"ambience", &"speaker", &"sfx", &"type"]:
		var s_key: String = String(gk)
		if _audio_sliders.has(gk):
			(_audio_sliders[gk] as HSlider).value = float(snap.get(s_key + "_db", 0.0))
		if _audio_mutes.has(gk):
			(_audio_mutes[gk] as CheckBox).button_pressed = bool(snap.get(s_key + "_muted", false))
	_syncing_audio = false


func _refresh_export_preview() -> void:
	var dt: Node = _dt()
	if dt == null:
		return
	if is_instance_valid(_export_summary_lbl):
		_export_summary_lbl.text = "Thư mục lưu: %s" % str(dt.call("get_dev_data_dir"))
	if is_instance_valid(_export_preview):
		_export_preview.text = str(dt.call("build_diff_markdown"))


func _update_telemetry() -> void:
	var dt: Node = _dt()
	if dt == null:
		return
	var tel: Dictionary = dt.call("get_live_telemetry") as Dictionary
	var summary_line: String = "%s | %s | %.1fs | %dFPS | %.1fx%s" % [
		str(tel.get("beat", "-")),
		str(tel.get("line_id", "-")),
		float(tel.get("beat_timer", 0.0)),
		int(tel.get("fps", 0)),
		float(tel.get("time_scale", 1.0)),
		" [ĐÓNG BĂNG]" if bool(tel.get("frozen", false)) else "",
	]
	if is_instance_valid(_compact_lbl) and _compact_panel.visible:
		_compact_lbl.text = "⠿ " + summary_line
		_clamp_panel_to_viewport(_compact_panel)
	if is_instance_valid(_header_lbl) and _main_panel.visible:
		_header_lbl.text = "⠿ " + summary_line
		_clamp_panel_to_viewport(_main_panel)
	if is_instance_valid(_telemetry_lbl) and _main_panel.visible and _active_tab == 3:
		var lines: Array[String] = []
		lines.append("Beat: %s (t=%.2fs) | Clock: %s | Line: %s" % [
			str(tel.get("beat", "-")), float(tel.get("beat_timer", 0.0)),
			str(tel.get("clock", "-")), str(tel.get("line_id", "-"))
		])
		lines.append("Minh: %s" % str(tel.get("player", "-")))
		lines.append("POV Index -> Anh trai đeo balo: stage=%d | Cô gái tóc nâu: stage=%d" % [
			int(tel.get("pov_ff_idx", -1)), int(tel.get("pov_cl_idx", -1))
		])
		var npcs: Variant = tel.get("npcs", [])
		if npcs is Array:
			for row_s: Variant in npcs as Array:
				lines.append("  • " + str(row_s))
		_telemetry_lbl.text = "\n".join(lines)
