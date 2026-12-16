class_name PrologueUI
extends CanvasLayer
## Presentation layer: cinematic dialogue, overhead barks, and diegetic smartphone UI.

signal phone_requested
signal panel_closed(panel_id: StringName)
signal dialogue_finished(dialogue_id: StringName)
signal dialogue_line_changed(line: DialogueLine)

@export var tab_focus_style: StyleBox

var _phone_clock_str: String = "21:34"
var _phone_messages_str: String = ""
var _phone_notes_str: String = ""
var _phone_receipt_str: String = ""
var _phone_photo_caption: String = ""
var _active_tab: int = 0
var _backlog_entries: Array[Dictionary] = []
var _backlog_opened_from_pause: bool = false

@onready var _phone_button: Button = $RootControl/PhoneButton
@onready var _objective_panel: PanelContainer = $RootControl/ObjectivePanel
@onready var _objective_label: Label = $RootControl/ObjectivePanel/ObjectiveLabel
@onready var _thought_bark: ThoughtBark = $RootControl/ThoughtBark
@onready var _dialogue_layer: Control = $RootControl/DialogueLayer
@onready var _dialogue_box: DialogueBox = $RootControl/DialogueLayer/DialogueBox
@onready var _modal_host: ColorRect = $RootControl/ModalHost
@onready var _phone_panel: PanelContainer = $RootControl/ModalHost/PhonePanel
@onready var _status_clock: Label = $RootControl/ModalHost/PhonePanel/Margin/Lines/StatusBar/Clock
@onready var _tab_msg: Button = $RootControl/ModalHost/PhonePanel/Margin/Lines/Tabs/TabMessages
@onready var _tab_notes: Button = $RootControl/ModalHost/PhonePanel/Margin/Lines/Tabs/TabNotes
@onready var _tab_receipt: Button = $RootControl/ModalHost/PhonePanel/Margin/Lines/Tabs/TabReceipt
@onready var _tab_photos: Button = $RootControl/ModalHost/PhonePanel/Margin/Lines/Tabs/TabPhotos
@onready var _content_text: Label = $RootControl/ModalHost/PhonePanel/Margin/Lines/ContentScroll/Body/ContentText
@onready var _photo_preview: TextureRect = $RootControl/ModalHost/PhonePanel/Margin/Lines/ContentScroll/Body/PhotoPreview
@onready var _close_button: Button = $RootControl/ModalHost/PhonePanel/Margin/Lines/Close
@onready var _backlog_layer: CanvasLayer = $BacklogLayer
@onready var _backlog_scroll: ScrollContainer = $BacklogLayer/BacklogOverlay/Center/BacklogPanel/Margin/Col/BacklogScroll
@onready var _backlog_empty: Label = $BacklogLayer/BacklogOverlay/Center/BacklogPanel/Margin/Col/BacklogScroll/Entries/BacklogEmpty
@onready var _backlog_text: Label = $BacklogLayer/BacklogOverlay/Center/BacklogPanel/Margin/Col/BacklogScroll/Entries/BacklogText
@onready var _backlog_close: Button = $BacklogLayer/BacklogOverlay/Center/BacklogPanel/Margin/Col/CloseBacklog


var _tab_active_style: StyleBoxFlat
var _tab_inactive_style: StyleBoxFlat


func _ready() -> void:
	_tab_active_style = StyleBoxFlat.new()
	_tab_active_style.bg_color = Color(0.11, 0.24, 0.34, 0.96)
	_tab_active_style.border_width_bottom = 2
	_tab_active_style.border_color = Color(0.45, 0.85, 0.95, 1.0)
	_tab_active_style.set_corner_radius_all(2)
	_tab_active_style.set_content_margin_all(4)

	_tab_inactive_style = StyleBoxFlat.new()
	_tab_inactive_style.bg_color = Color(0.06, 0.09, 0.13, 0.85)
	_tab_inactive_style.border_width_bottom = 1
	_tab_inactive_style.border_color = Color(0.22, 0.30, 0.38, 0.65)
	_tab_inactive_style.set_corner_radius_all(2)
	_tab_inactive_style.set_content_margin_all(4)

	_dialogue_layer.hide()
	_modal_host.hide()
	_phone_button.hide()
	_phone_button.disabled = true
	if is_instance_valid(_objective_panel):
		_objective_panel.hide()
	_phone_button.pressed.connect(_on_phone_pressed)
	_close_button.pressed.connect(close_phone)
	_dialogue_box.dialogue_finished.connect(_on_dialogue_finished)
	_dialogue_box.line_changed.connect(_on_dialogue_line_changed)

	var tabs: Array[Button] = [_tab_msg, _tab_notes, _tab_receipt, _tab_photos]
	for i: int in range(tabs.size()):
		tabs[i].pressed.connect(_select_tab.bind(i))
		if tab_focus_style != null:
			tabs[i].add_theme_stylebox_override("focus", tab_focus_style)
		tabs[i].mouse_entered.connect(_play_hover)
		tabs[i].focus_entered.connect(_play_hover)
	if tab_focus_style != null:
		_close_button.add_theme_stylebox_override("focus", tab_focus_style)
		_backlog_close.add_theme_stylebox_override("focus", tab_focus_style)
	_close_button.mouse_entered.connect(_play_hover)
	_close_button.focus_entered.connect(_play_hover)
	_backlog_close.pressed.connect(close_backlog)
	_backlog_close.mouse_entered.connect(_play_hover)
	_backlog_close.focus_entered.connect(_play_hover)
	_backlog_layer.hide()
	update_phone_state(0, "Mì Cay Hải Sản", "18.000đ", false)


func update_phone_state(
		noodle_state: int,
		flavor_title: String,
		price_text: String,
		receipt_printed: bool,
		clock_str: String = "",
		wallet_vnd: int = 45000,
		receipt_time: String = "21:48"
) -> void:
	var eaten: bool = noodle_state >= PrologueProgress.NoodleState.EATEN
	var prepared: bool = noodle_state >= PrologueProgress.NoodleState.PREPARED
	var paid: bool = noodle_state >= PrologueProgress.NoodleState.PAID
	var unpaid: bool = noodle_state >= PrologueProgress.NoodleState.UNPAID
	if not clock_str.is_empty():
		_phone_clock_str = clock_str
	elif eaten:
		_phone_clock_str = "22:17"
	elif prepared:
		_phone_clock_str = "21:52"
	elif paid:
		_phone_clock_str = "21:48"
	elif unpaid:
		_phone_clock_str = "21:40"
	else:
		_phone_clock_str = "21:34"

	_phone_messages_str = "[20:45] Lâm (Phòng 302):\nMinh, mua gì ăn đi. Khuya căng tin đóng cửa rồi.\n\n[21:05] Mẹ:\nHọc khuya nhớ ăn uống tử tế nha con. Tối đừng uống cà phê.\n\n[21:20] Nhóm Giải tích:\nMọi người nhớ nộp bài tập chương 3 trước 8 giờ sáng mai nha."
	if eaten:
		_phone_messages_str += "\n\n[22:15] Lâm (Phòng 302):\nVề chưa ông? Tôi để cửa phòng khép hờ nha."

	var wallet_str: String = PrologueProgress.format_vnd(wallet_vnd)
	var note_task: String = "• Giải nốt đề Giải tích (hạn 08:00 sáng)\n• Ví còn: %s\n" % wallet_str
	match noodle_state:
		PrologueProgress.NoodleState.NONE:
			note_task += "• Mua một ly mì ở kệ."
		PrologueProgress.NoodleState.UNPAID:
			note_task += "• Mang %s (%s) ra quầy thanh toán." % [flavor_title, price_text]
		PrologueProgress.NoodleState.PAID:
			note_task += "• Ra bình nước nóng trụng mì."
		PrologueProgress.NoodleState.PREPARED:
			note_task += "• Về bàn ăn mì."
		_:
			note_task += "• Đã %s. Thu đồ rồi về." % _phone_clock_str
	_phone_notes_str = "GHI CHÚ TỐI NAY\n--------------------\n%s" % note_task

	if paid or receipt_printed:
		_phone_receipt_str = "VÍ SINH VIÊN: %s\n(Đã trừ %s)\n\nHÓA ĐƠN BÁN LẺ · M24\n--------------------\nMón: %s\nThành tiền: %s\nTrạng thái: ĐÃ THANH TOÁN\nGiờ in: %s" % [wallet_str, price_text, flavor_title, price_text, receipt_time]
	else:
		_phone_receipt_str = "VÍ SINH VIÊN: %s\n--------------------\nChưa có hóa đơn mới tối nay." % wallet_str

	_phone_photo_caption = "Ảnh gần nhất · 21:18\nBàn học cạnh cửa sổ · M24"
	if _modal_host.visible:
		_render_active_tab()


func _select_tab(idx: int) -> void:
	_play_select()
	_active_tab = idx
	var tabs: Array[Button] = [_tab_msg, _tab_notes, _tab_receipt, _tab_photos]
	if idx >= 0 and idx < tabs.size():
		tabs[idx].grab_focus()
	_render_active_tab()


func _render_active_tab() -> void:
	_status_clock.text = _phone_clock_str
	_photo_preview.visible = (_active_tab == 3)
	var tabs: Array[Button] = [_tab_msg, _tab_notes, _tab_receipt, _tab_photos]
	for i: int in range(tabs.size()):
		var is_active: bool = (i == _active_tab)
		var style: StyleBoxFlat = _tab_active_style if is_active else _tab_inactive_style
		tabs[i].add_theme_stylebox_override("normal", style)
		tabs[i].add_theme_stylebox_override("hover", style)
		tabs[i].add_theme_stylebox_override("pressed", style)
		tabs[i].add_theme_color_override("font_color", Color(0.95, 0.98, 1.0, 1.0) if is_active else Color(0.65, 0.72, 0.78, 1.0))
		tabs[i].modulate = Color(1.0, 1.0, 1.0, 1.0) if is_active else Color(0.75, 0.80, 0.86, 1.0)
	match _active_tab:
		0:
			_content_text.text = _phone_messages_str
		1:
			_content_text.text = _phone_notes_str
		2:
			_content_text.text = _phone_receipt_str
		3:
			_content_text.text = _phone_photo_caption


func show_dialogue(sequence: DialogueSequence, npc_entry: NpcChatEntry = null, optional_flavor: bool = false, start_index: int = 0) -> bool:
	if get_tree().paused or is_modal_open():
		return false
	hide_thought_bark()
	set_objective_visible(false)
	if not _dialogue_box.start_dialogue(sequence, npc_entry, optional_flavor, start_index):
		return false
	_dialogue_layer.show()
	return true


func set_objective_visible(vis: bool) -> void:
	if is_instance_valid(_objective_panel):
		_objective_panel.visible = vis and not _objective_label.text.is_empty()
		if _objective_panel.visible:
			_objective_panel.reset_size()


func update_objective_text(
		noodle_state: int,
		ready_to_leave: bool,
		trash_taken: bool = false,
		trash_disposed: bool = false
) -> void:
	if not is_instance_valid(_objective_label):
		return
	var next_txt: String = "Mua một ly mì"
	if ready_to_leave and trash_disposed:
		next_txt = "Ra khỏi cửa hàng"
	elif ready_to_leave and trash_taken:
		next_txt = "Bỏ rác vào thùng"
	elif ready_to_leave:
		next_txt = "Dọn ly mì & lon nước"
	elif noodle_state >= PrologueProgress.NoodleState.EATEN:
		next_txt = "Thu đồ rồi về"
	elif noodle_state == PrologueProgress.NoodleState.PREPARED:
		next_txt = "Về bàn ăn mì"
	elif noodle_state == PrologueProgress.NoodleState.PAID:
		next_txt = "Trụng mì"
	elif noodle_state == PrologueProgress.NoodleState.UNPAID:
		next_txt = "Thanh toán ở quầy"
	_objective_label.text = next_txt
	if is_instance_valid(_objective_panel):
		_objective_panel.reset_size()


func cancel_optional_dialogue() -> void:
	if is_instance_valid(_dialogue_box):
		_dialogue_box.cancel_optional_dialogue()


func has_dialogue_choices() -> bool:
	return is_instance_valid(_dialogue_box) and _dialogue_box.has_active_choices()


func set_dialogue_anchor(anchor: Node2D) -> void:
	_dialogue_box.set_speaker_anchor(anchor)


func set_dialogue_bottom_mode(enabled: bool) -> void:
	_dialogue_box.set_bottom_mode(enabled)


func advance_dialogue(from_player_input: bool = true) -> void:
	_dialogue_box.advance(from_player_input)


func is_dialogue_cinematic() -> bool:
	return is_instance_valid(_dialogue_box) and _dialogue_box.is_cinematic_mode()


func force_close_dialogue() -> void:
	if is_instance_valid(_dialogue_box):
		_dialogue_box.force_close_dialogue()
	if is_instance_valid(_dialogue_layer):
		_dialogue_layer.hide()


func open_phone() -> bool:
	if get_tree().paused or is_modal_open() or _dialogue_box.is_active():
		return false
	hide_thought_bark()
	set_objective_visible(false)
	_render_active_tab()
	_modal_host.show()
	if is_instance_valid(_phone_panel):
		_phone_panel.modulate.a = 0.0
		_phone_panel.offset_left = -202.0
		_phone_panel.offset_right = 2.0
		var tw := create_tween()
		tw.set_parallel(true)
		tw.tween_property(_phone_panel, "modulate:a", 1.0, 0.14)
		tw.tween_property(_phone_panel, "offset_left", -218.0, 0.14)
		tw.tween_property(_phone_panel, "offset_right", -14.0, 0.14)
	add_to_group(&"diegetic_phone_open")
	var tabs: Array[Button] = [_tab_msg, _tab_notes, _tab_receipt, _tab_photos]
	if _active_tab >= 0 and _active_tab < tabs.size():
		tabs[_active_tab].grab_focus()
	else:
		_tab_msg.grab_focus()
	var sm: Node = get_node_or_null("/root/SoundManager")
	if sm != null:
		sm.call("play_sfx", &"phone_unlock", -5.0)
	return true


func show_thought_bark(text: String, anchor: Node2D, duration: float = -1.0, line_id: StringName = &"", speaker_label: String = "Minh (vật thể)") -> void:
	if get_tree().paused or is_modal_open() or _dialogue_box.is_active():
		return
	if is_instance_valid(_thought_bark):
		_thought_bark.show_bark(text, anchor, duration, line_id, speaker_label)


func is_thought_bark_active() -> bool:
	return is_instance_valid(_thought_bark) and _thought_bark.visible


func hide_thought_bark() -> void:
	if is_instance_valid(_thought_bark):
		_thought_bark.hide_bark()


func record_backlog_entry(clock_str: String, speaker: String, text: String) -> void:
	var clean_txt: String = text.strip_edges()
	if clean_txt.is_empty():
		return
	var clean_spk: String = "Minh (nghĩ)" if speaker.is_empty() else speaker
	if not _backlog_entries.is_empty():
		var last: Dictionary = _backlog_entries[_backlog_entries.size() - 1]
		if str(last.get("speaker", "")) == clean_spk and str(last.get("text", "")) == clean_txt:
			return
	_backlog_entries.append({
		"clock": clock_str,
		"speaker": clean_spk,
		"text": clean_txt,
	})
	if _backlog_entries.size() > 200:
		_backlog_entries.remove_at(0)
	if is_instance_valid(_backlog_layer) and _backlog_layer.visible:
		_render_backlog()


func get_backlog_entries() -> Array[Dictionary]:
	return _backlog_entries.duplicate(true)


func restore_backlog_entries(entries: Array) -> void:
	_backlog_entries.clear()
	for item: Variant in entries:
		if item is Dictionary:
			_backlog_entries.append((item as Dictionary).duplicate())
	if is_instance_valid(_backlog_layer) and _backlog_layer.visible:
		_render_backlog()


func open_backlog(from_pause: bool = false) -> bool:
	if is_modal_open() or is_backlog_open():
		return false
	if not from_pause and (get_tree().paused or _dialogue_box.is_active()):
		return false
	_backlog_opened_from_pause = from_pause
	hide_thought_bark()
	set_objective_visible(false)
	_render_backlog()
	_backlog_layer.show()
	add_to_group(&"backlog_open")
	_backlog_close.grab_focus()
	call_deferred("_scroll_backlog_to_bottom")
	_play_select()
	return true


func close_backlog() -> void:
	if not is_backlog_open():
		return
	_play_cancel()
	remove_from_group(&"backlog_open")
	_backlog_layer.hide()
	var was_pause: bool = _backlog_opened_from_pause
	_backlog_opened_from_pause = false
	panel_closed.emit(&"backlog_pause" if was_pause else &"backlog")


func is_backlog_open() -> bool:
	return is_instance_valid(_backlog_layer) and _backlog_layer.visible


func _render_backlog() -> void:
	if _backlog_entries.is_empty():
		_backlog_empty.show()
		_backlog_text.hide()
		_backlog_text.text = ""
		return
	_backlog_empty.hide()
	_backlog_text.show()
	var lines: PackedStringArray = []
	for entry: Dictionary in _backlog_entries:
		lines.append("[%s] %s:\n  %s" % [
			str(entry.get("clock", "21:34")),
			str(entry.get("speaker", "Minh")),
			str(entry.get("text", "")),
		])
	_backlog_text.text = "\n\n".join(lines)


func _scroll_backlog_to_bottom() -> void:
	if not is_instance_valid(_backlog_scroll):
		return
	var vbar: VScrollBar = _backlog_scroll.get_v_scroll_bar()
	if vbar != null:
		_backlog_scroll.scroll_vertical = int(vbar.max_value)


func _input(event: InputEvent) -> void:
	if not is_backlog_open():
		return
	if event.is_action_pressed("pause") or event.is_action_pressed("backlog") or event.is_action_pressed("ui_cancel"):
		get_viewport().set_input_as_handled()
		close_backlog()
		return
	var scroll_step: int = 0
	if event.is_action_pressed("ui_up") or event.is_action_pressed("move_up"):
		scroll_step = -36
	elif event.is_action_pressed("ui_down") or event.is_action_pressed("move_down"):
		scroll_step = 36
	elif event is InputEventKey and event.pressed:
		var kc := (event as InputEventKey).keycode
		if kc == KEY_PAGEUP:
			scroll_step = -110
		elif kc == KEY_PAGEDOWN:
			scroll_step = 110
	if scroll_step != 0:
		get_viewport().set_input_as_handled()
		_backlog_scroll.scroll_vertical = maxi(0, _backlog_scroll.scroll_vertical + scroll_step)


func close_phone() -> void:
	if get_tree().paused or not is_modal_open():
		return
	_play_cancel()
	remove_from_group(&"diegetic_phone_open")
	_modal_host.hide()
	panel_closed.emit(&"phone")


func _exit_tree() -> void:
	if is_in_group(&"diegetic_phone_open"):
		remove_from_group(&"diegetic_phone_open")
	if is_in_group(&"backlog_open"):
		remove_from_group(&"backlog_open")


func is_modal_open() -> bool:
	return _modal_host.visible or is_backlog_open()


func is_dialogue_active() -> bool:
	return _dialogue_box.is_active()


func _on_phone_pressed() -> void:
	phone_requested.emit()


func _on_dialogue_finished(dialogue_id: StringName) -> void:
	_dialogue_layer.hide()
	dialogue_finished.emit(dialogue_id)


func _on_dialogue_line_changed(line: DialogueLine) -> void:
	dialogue_line_changed.emit(line)


func _play_hover() -> void:
	var sm: Node = get_node_or_null("/root/SoundManager")
	if sm != null:
		sm.call("play_ui_hover")


func _play_select() -> void:
	var sm: Node = get_node_or_null("/root/SoundManager")
	if sm != null:
		sm.call("play_ui_select")


func _play_cancel() -> void:
	var sm: Node = get_node_or_null("/root/SoundManager")
	if sm != null:
		sm.call("play_ui_cancel" if sm.has_method("play_ui_cancel") else "play_ui_select")
