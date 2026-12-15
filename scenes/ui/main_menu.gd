extends CanvasLayer
## Title screen with close-up elevator POV backdrop, 5-frame flicker animation, compact menu & Continue.

signal start_requested
signal continue_requested
signal quit_requested

const TITLE_ELEVATOR_FRAMES: Array[Texture2D] = [
	preload("res://assets/sprites/ui/title_elevator_frame_1_on.png"),
	preload("res://assets/sprites/ui/title_elevator_frame_2_dim.png"),
	preload("res://assets/sprites/ui/title_elevator_frame_3_off.png"),
	preload("res://assets/sprites/ui/title_elevator_frame_4_glitch.png"),
	preload("res://assets/sprites/ui/title_elevator_frame_5_surge.png"),
]

@export var focus_style: StyleBox

var _base_labels: Dictionary = {}
var _last_menu_btn: Button = null
var _flicker_frame_idx: int = 0
var _flicker_timer: float = 2.75
var _flicker_paused: bool = false

@onready var _keyart_backdrop: TextureRect = $RootControl/KeyArtBackdrop
@onready var _flicker_mask: ColorRect = $RootControl/LedFlickerMask
@onready var _menu_panel: PanelContainer = $RootControl/MenuPanel
@onready var _left_dock: VBoxContainer = $RootControl/MenuPanel/Margin/LeftDock
@onready var _continue_btn: Button = $RootControl/MenuPanel/Margin/LeftDock/Continue
@onready var _start_btn: Button = $RootControl/MenuPanel/Margin/LeftDock/Start
@onready var _settings_btn: Button = $RootControl/MenuPanel/Margin/LeftDock/Settings
@onready var _controls_btn: Button = $RootControl/MenuPanel/Margin/LeftDock/Controls
@onready var _credits_btn: Button = $RootControl/MenuPanel/Margin/LeftDock/Credits
@onready var _quit_btn: Button = $RootControl/MenuPanel/Margin/LeftDock/Quit
@onready var _modal_backdrop: ColorRect = $RootControl/ModalBackdrop
@onready var _settings_host: PanelContainer = $RootControl/ModalBackdrop/SettingsHost
@onready var _settings_panel: SettingsPanel = $RootControl/ModalBackdrop/SettingsHost/Margin/SettingsPanel
@onready var _info_host: PanelContainer = $RootControl/ModalBackdrop/InfoHost
@onready var _info_title: Label = $RootControl/ModalBackdrop/InfoHost/Margin/Box/Title
@onready var _info_body: Label = $RootControl/ModalBackdrop/InfoHost/Margin/Box/Body
@onready var _info_back: Button = $RootControl/ModalBackdrop/InfoHost/Margin/Box/Back
@onready var _warning_overlay: ColorRect = $RootControl/WarningOverlay
@onready var _warn_normal_btn: Button = $RootControl/WarningOverlay/Panel/Margin/Col/Buttons/AcceptNormal
@onready var _warn_reduce_btn: Button = $RootControl/WarningOverlay/Panel/Margin/Col/Buttons/AcceptReduceFlicker


func _ready() -> void:
	_base_labels[_continue_btn] = "Tiếp tục"
	_base_labels[_start_btn] = "Bắt đầu"
	_base_labels[_settings_btn] = "Cài đặt"
	_base_labels[_controls_btn] = "Điều khiển"
	_base_labels[_credits_btn] = "Credits"
	_base_labels[_quit_btn] = "Thoát"

	_continue_btn.pressed.connect(_on_continue_pressed)
	_start_btn.pressed.connect(_on_start_pressed)
	_settings_btn.pressed.connect(_open_settings)
	_controls_btn.pressed.connect(_open_controls)
	_credits_btn.pressed.connect(_open_credits)
	_quit_btn.pressed.connect(_on_quit_pressed)
	_settings_panel.back_requested.connect(_close_modals)
	_info_back.pressed.connect(_close_modals)
	_warn_normal_btn.pressed.connect(_on_warning_accepted.bind(false))
	_warn_reduce_btn.pressed.connect(_on_warning_accepted.bind(true))

	for btn: Button in [_continue_btn, _start_btn, _settings_btn, _controls_btn, _credits_btn, _quit_btn]:
		if focus_style != null:
			btn.add_theme_stylebox_override("focus", focus_style)
		btn.mouse_entered.connect(_on_menu_btn_mouse_entered.bind(btn))
		btn.focus_entered.connect(_on_menu_btn_focused.bind(btn))
		btn.focus_exited.connect(_update_menu_cursors)

	for modal_btn: Button in [_info_back, _warn_normal_btn, _warn_reduce_btn]:
		if focus_style != null:
			modal_btn.add_theme_stylebox_override("focus", focus_style)
		modal_btn.mouse_entered.connect(_play_hover)
		modal_btn.focus_entered.connect(_play_hover)

	var gs: Node = get_node_or_null("/root/GameSettings")
	if gs != null and not gs.settings_changed.is_connected(_on_settings_changed):
		gs.settings_changed.connect(_on_settings_changed)

	visibility_changed.connect(_on_visibility_changed)
	_on_visibility_changed()


func _process(delta: float) -> void:
	if not visible:
		return
	if is_instance_valid(_flicker_mask):
		_flicker_mask.color.a = 0.0
	if _is_reduce_flicker_enabled():
		if not _flicker_paused or _flicker_frame_idx != 0:
			_apply_flicker_frame(0)
			_flicker_paused = true
		return
	_flicker_paused = false
	_flicker_timer -= delta
	if _flicker_timer <= 0.0:
		_advance_flicker_frame()


func _unhandled_input(event: InputEvent) -> void:
	if not visible:
		return
	if event.is_action_pressed("pause") and not event.is_echo():
		if _modal_backdrop.visible:
			get_viewport().set_input_as_handled()
			_close_modals()


func _on_visibility_changed() -> void:
	if visible:
		_reset_flicker_cycle(true)
		refresh_menu_state()
		var sm: Node = get_node_or_null("/root/SoundManager")
		if sm != null:
			sm.call("start_title_ambience")


func _on_settings_changed() -> void:
	if _is_reduce_flicker_enabled():
		_apply_flicker_frame(0)
		_flicker_paused = true
	else:
		_flicker_paused = false


func _is_reduce_flicker_enabled() -> bool:
	var gs: Node = get_node_or_null("/root/GameSettings")
	return false if gs == null else bool(gs.get("reduce_flicker"))


func _reset_flicker_cycle(is_initial: bool = false) -> void:
	_apply_flicker_frame(0)
	_flicker_paused = _is_reduce_flicker_enabled()
	_flicker_timer = 2.75 if is_initial else randf_range(2.60, 3.20)


func _advance_flicker_frame() -> void:
	var next_idx: int = (_flicker_frame_idx + 1) % TITLE_ELEVATOR_FRAMES.size()
	_apply_flicker_frame(next_idx)
	match next_idx:
		0:
			_flicker_timer = randf_range(2.60, 3.20)
		1:
			_flicker_timer = randf_range(0.10, 0.14)
			if not (is_instance_valid(_warning_overlay) and _warning_overlay.visible):
				_play_title_flicker_buzz()
		2:
			_flicker_timer = randf_range(0.07, 0.10)
		3:
			_flicker_timer = randf_range(0.09, 0.13)
		4:
			_flicker_timer = randf_range(0.14, 0.18)


func _apply_flicker_frame(idx: int) -> void:
	var clamped_idx: int = clampi(idx, 0, TITLE_ELEVATOR_FRAMES.size() - 1)
	_flicker_frame_idx = clamped_idx
	if is_instance_valid(_keyart_backdrop):
		_keyart_backdrop.texture = TITLE_ELEVATOR_FRAMES[clamped_idx]


func _play_title_flicker_buzz() -> void:
	var sm: Node = get_node_or_null("/root/SoundManager")
	if sm != null and sm.has_method("play_title_flicker_buzz"):
		sm.call("play_title_flicker_buzz")


func get_title_flicker_frame() -> int:
	return _flicker_frame_idx + 1


func is_title_flicker_paused() -> bool:
	return _flicker_paused


func set_title_flicker_frame_for_test(frame_num: int) -> void:
	var clamped: int = clampi(frame_num, 1, TITLE_ELEVATOR_FRAMES.size())
	_apply_flicker_frame(clamped - 1)


func refresh_menu_state() -> void:
	var has_ckpt: bool = CheckpointManager.has_checkpoint()
	_continue_btn.visible = has_ckpt
	if has_ckpt:
		var lbl: String = CheckpointManager.get_continue_label()
		_base_labels[_continue_btn] = ("Tiếp tục · " + lbl) if not lbl.is_empty() else "Tiếp tục"
	else:
		_base_labels[_continue_btn] = "Tiếp tục"

	_modal_backdrop.hide()
	_settings_host.hide()
	_info_host.hide()
	_last_menu_btn = _continue_btn if has_ckpt else _start_btn

	var gs: Node = get_node_or_null("/root/GameSettings")
	var seen_warn: bool = true if gs == null else bool(gs.get("seen_epilepsy_warning"))
	if not seen_warn:
		_warning_overlay.show()
		_warn_normal_btn.grab_focus()
	else:
		_warning_overlay.hide()
		_last_menu_btn.grab_focus()
	_update_menu_cursors()
	if is_instance_valid(_menu_panel) and is_instance_valid(_left_dock):
		_left_dock.reset_size()
		_menu_panel.reset_size()


func _on_menu_btn_mouse_entered(btn: Button) -> void:
	if not btn.has_focus():
		btn.grab_focus()


func _on_menu_btn_focused(btn: Button) -> void:
	_last_menu_btn = btn
	_update_menu_cursors()
	_play_hover()


func _update_menu_cursors() -> void:
	for btn: Button in [_continue_btn, _start_btn, _settings_btn, _controls_btn, _credits_btn, _quit_btn]:
		var raw: String = str(_base_labels.get(btn, btn.text.strip_edges()))
		if btn.has_focus():
			btn.text = "▸ " + raw
		else:
			btn.text = "  " + raw
	if is_instance_valid(_menu_panel):
		_menu_panel.reset_size()


func _on_warning_accepted(enable_reduce_flicker: bool) -> void:
	_play_select()
	var gs: Node = get_node_or_null("/root/GameSettings")
	if gs != null:
		gs.set("seen_epilepsy_warning", true)
		if enable_reduce_flicker:
			gs.set("reduce_flicker", true)
		gs.call("save_settings")
		gs.emit_signal("settings_changed")
	_warning_overlay.hide()
	var target: Button = _continue_btn if _continue_btn.visible else _start_btn
	_last_menu_btn = target
	target.grab_focus()
	_update_menu_cursors()


func _open_settings() -> void:
	_last_menu_btn = _settings_btn
	_play_select()
	_modal_backdrop.show()
	_info_host.hide()
	_settings_host.show()
	_settings_panel.open_settings()
	_center_modal(_settings_host)
	call_deferred("_center_modal", _settings_host)


func _open_controls() -> void:
	_last_menu_btn = _controls_btn
	_play_select()
	_modal_backdrop.show()
	_settings_host.hide()
	_info_host.show()
	_info_title.text = "ĐIỀU KHIỂN"
	_info_body.text = "BÀN PHÍM & CHUỘT\n• W A S D / Mũi tên: Di chuyển\n• E / Enter / Chuột trái: Tương tác / Qua thoại\n• Tab / F: Mở điện thoại\n• L: Nhật ký thoại\n• Esc: Tạm dừng / Đóng hộp thoại"
	_center_modal(_info_host)
	call_deferred("_center_modal", _info_host)
	_info_back.grab_focus()


func _open_credits() -> void:
	_last_menu_btn = _credits_btn
	_play_select()
	_modal_backdrop.show()
	_settings_host.hide()
	_info_host.show()
	_info_title.text = "CREDITS"
	_info_body.text = "THE FOURTH FLOOR — PROLOGUE DEMO\n\n• Thiết kế, Kịch bản, Pixel Art: Trong Minh\n• Font chữ: IBM Plex Sans & IBM Plex Mono (SIL OFL 1.1)\n• Âm thanh cửa hàng: zebragrrl (Door Chime, CC BY 4.0 — từ 'Door Chime 3' của Taira Komori), Freesound CC0 (Breviceps, macdaddyno1, Qvantor, fthgurdy) & ZapSplat (https://www.zapsplat.com)\n• Giao diện, Foley & Nhạc nền: Kenney (CC0), OpenGameArt (rubberduck, CC0), blip hơi thở (Muse) & nhạc lo-fi dự án (CC0)"
	_center_modal(_info_host)
	call_deferred("_center_modal", _info_host)
	_info_back.grab_focus()


func _center_modal(panel: PanelContainer) -> void:
	if not is_instance_valid(panel):
		return
	panel.reset_size()
	var sz: Vector2 = panel.get_combined_minimum_size().max(panel.size)
	var vp: Vector2 = _modal_backdrop.size if _modal_backdrop.size.x > 10.0 else Vector2(640.0, 360.0)
	panel.position = ((vp - sz) * 0.5).round()


func _close_modals() -> void:
	_play_cancel()
	_modal_backdrop.hide()
	_settings_host.hide()
	_info_host.hide()
	var restore: Button = _last_menu_btn if is_instance_valid(_last_menu_btn) and _last_menu_btn.visible else (_continue_btn if _continue_btn.visible else _start_btn)
	restore.grab_focus()
	_update_menu_cursors()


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


func _on_start_pressed() -> void:
	_play_select()
	start_requested.emit()


func _on_continue_pressed() -> void:
	_play_select()
	continue_requested.emit()


func _on_quit_pressed() -> void:
	_play_select()
	quit_requested.emit()
