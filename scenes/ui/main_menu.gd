extends CanvasLayer
## Title screen with close-up elevator POV backdrop, V3 7-step flicker, 8-step door crack & 2-frame ghost flash.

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

const TITLE_V3_FRAMES: Dictionary = {
	&"f06": preload("res://assets/sprites/ui/title_elevator_f06_steady_100.png"),
	&"f07": preload("res://assets/sprites/ui/title_elevator_f07_dip_93.png"),
	&"f08": preload("res://assets/sprites/ui/title_elevator_f08_dip_84.png"),
	&"f09": preload("res://assets/sprites/ui/title_elevator_f09_off_72.png"),
	&"f10": preload("res://assets/sprites/ui/title_elevator_f10_recover_88.png"),
	&"f11": preload("res://assets/sprites/ui/title_elevator_f11_surge_glitch_106.png"),
	&"f12": preload("res://assets/sprites/ui/title_elevator_f12_settle_100.png"),
	&"f13": preload("res://assets/sprites/ui/title_elevator_f13_gap_02.png"),
	&"f14": preload("res://assets/sprites/ui/title_elevator_f14_gap_05.png"),
	&"f15": preload("res://assets/sprites/ui/title_elevator_f15_gap_11.png"),
	&"f16": preload("res://assets/sprites/ui/title_elevator_f16_gap_19.png"),
	&"f17": preload("res://assets/sprites/ui/title_elevator_f17_gap_31.png"),
	&"f18": preload("res://assets/sprites/ui/title_elevator_f18_gap_48.png"),
	&"f19": preload("res://assets/sprites/ui/title_elevator_f19_gap_69.png"),
	&"f20": preload("res://assets/sprites/ui/title_elevator_f20_gap_93.png"),
	&"f20_ghost_1": preload("res://assets/sprites/ui/title_elevator_f20_ghost_1.png"),
	&"f20_dim_mid": preload("res://assets/sprites/ui/title_elevator_f20_dim_mid.png"),
	&"f20_ghost_2": preload("res://assets/sprites/ui/title_elevator_f20_ghost_2.png"),
}

const FLICKER_HOLD_SEC: float = 2.45
const FLICKER_SEQ: Array[StringName] = [&"f06", &"f07", &"f08", &"f09", &"f10", &"f11", &"f12"]
const DOOR_OPEN_SEQ: Array[StringName] = [&"f13", &"f14", &"f15", &"f16", &"f17", &"f18", &"f19"]
const DOOR_OPEN_DURS: Array[float] = [0.26, 0.24, 0.24, 0.26, 0.30, 0.34, 0.42]
const DOOR_CLOSE_SEQ: Array[StringName] = [&"f19", &"f18", &"f17", &"f16", &"f15", &"f14", &"f13"]
const DOOR_CLOSE_DURS: Array[float] = [0.22, 0.20, 0.18, 0.16, 0.14, 0.13, 0.14]

@export var focus_style: StyleBox

var _base_labels: Dictionary = {}
var _last_menu_btn: Button = null
var _flicker_frame_idx: int = 0
var _flicker_timer: float = FLICKER_HOLD_SEC
var _flicker_paused: bool = false
var _v3_stage: StringName = &"flicker"
var _v3_substep: int = 0
var _v3_frame_id: StringName = &"f06"
var _flicker_cycles_remaining: int = 3
var _ambience_ducked: bool = false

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
		if not _flicker_paused or _v3_frame_id != &"f06":
			_lock_reduce_flicker()
		return
	_flicker_paused = false
	_step_title_anim(delta)


func _step_title_anim(delta: float) -> void:
	_flicker_timer -= delta
	var guard: int = 0
	while _flicker_timer <= 0.0 and guard < 16:
		_advance_v3_state()
		guard += 1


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
	else:
		_set_title_ambience_ducked(false, 0.2)


func _on_settings_changed() -> void:
	if _is_reduce_flicker_enabled():
		_lock_reduce_flicker()
	else:
		_flicker_paused = false


func _is_reduce_flicker_enabled() -> bool:
	var gs: Node = get_node_or_null("/root/GameSettings")
	return false if gs == null else bool(gs.get("reduce_flicker"))


func _lock_reduce_flicker() -> void:
	_v3_stage = &"flicker"
	_v3_substep = 0
	_flicker_cycles_remaining = 3
	_apply_v3_frame(&"f06")
	_flicker_paused = true
	_set_title_ambience_ducked(false, 0.4)


func _reset_flicker_cycle(_is_initial: bool = false) -> void:
	_v3_stage = &"flicker"
	_v3_substep = 0
	_flicker_cycles_remaining = 3
	_apply_v3_frame(&"f06")
	_flicker_paused = _is_reduce_flicker_enabled()
	_flicker_timer = FLICKER_HOLD_SEC
	_set_title_ambience_ducked(false, 0.4)


func _advance_v3_state() -> void:
	match _v3_stage:
		&"flicker":
			_v3_substep += 1
			if _v3_substep <= 5:
				var fid: StringName = FLICKER_SEQ[_v3_substep]
				_apply_v3_frame(fid)
				match _v3_substep:
					1:  # f07 dip 93%
						_flicker_timer += 0.09
						if not _is_warning_open():
							_play_title_flicker_buzz()
					2:  # f08 dip 84%
						_flicker_timer += 0.08
					3:  # f09 off 72%
						_flicker_timer += 0.09
					4:  # f10 recover 88%
						_flicker_timer += 0.07
					5:  # f11 surge+glitch 106%
						_flicker_timer += 0.11
			elif _v3_substep == 6:
				_flicker_cycles_remaining -= 1
				if _flicker_cycles_remaining > 0:
					_v3_substep = 0
					_apply_v3_frame(&"f06")
					_flicker_timer += FLICKER_HOLD_SEC
				else:
					_apply_v3_frame(&"f12")
					_flicker_timer += 0.45
			else:
				_v3_stage = &"door_open"
				_v3_substep = 0
				_apply_v3_frame(DOOR_OPEN_SEQ[0])
				_flicker_timer += DOOR_OPEN_DURS[0]
				if not _is_warning_open():
					_play_title_door_slide(false)
		&"door_open":
			_v3_substep += 1
			if _v3_substep < DOOR_OPEN_SEQ.size():
				_apply_v3_frame(DOOR_OPEN_SEQ[_v3_substep])
				_flicker_timer += DOOR_OPEN_DURS[_v3_substep]
			else:
				_v3_stage = &"void_hold"
				_v3_substep = 0
				_apply_v3_frame(&"f20")
				_flicker_timer += 3.00
				if not _is_warning_open():
					_play_title_door_stop()
				_set_title_ambience_ducked(true, 1.2)
		&"void_hold":
			_v3_stage = &"ghost_flash"
			_v3_substep = 0
			_apply_v3_frame(&"f20_ghost_1")
			_flicker_timer += 0.09
			if not _is_warning_open():
				_play_title_flicker_buzz()
		&"ghost_flash":
			_v3_substep += 1
			if _v3_substep == 1:
				_apply_v3_frame(&"f20_dim_mid")
				_flicker_timer += 0.07
			elif _v3_substep == 2:
				_apply_v3_frame(&"f20_ghost_2")
				_flicker_timer += 0.07
			else:
				_v3_stage = &"void_aftermath"
				_v3_substep = 0
				_apply_v3_frame(&"f20")
				_flicker_timer += 1.50
		&"void_aftermath":
			_v3_stage = &"door_close"
			_v3_substep = 0
			_apply_v3_frame(DOOR_CLOSE_SEQ[0])
			_flicker_timer += DOOR_CLOSE_DURS[0]
			if not _is_warning_open():
				_play_title_door_slide(true)
		&"door_close":
			_v3_substep += 1
			if _v3_substep < DOOR_CLOSE_SEQ.size():
				_apply_v3_frame(DOOR_CLOSE_SEQ[_v3_substep])
				_flicker_timer += DOOR_CLOSE_DURS[_v3_substep]
			else:
				_v3_stage = &"flicker"
				_v3_substep = 0
				_flicker_cycles_remaining = 3
				_apply_v3_frame(&"f06")
				_flicker_timer += FLICKER_HOLD_SEC
				_set_title_ambience_ducked(false, 1.4)


func _apply_v3_frame(frame_id: StringName) -> void:
	_v3_frame_id = frame_id
	match frame_id:
		&"f06", &"f12":
			_flicker_frame_idx = 0
		&"f07", &"f08", &"f10":
			_flicker_frame_idx = 1
		&"f09":
			_flicker_frame_idx = 2
		&"f11":
			_flicker_frame_idx = 3
		_:
			_flicker_frame_idx = 0
	var tex: Texture2D = TITLE_V3_FRAMES.get(frame_id, null) as Texture2D
	if tex != null and is_instance_valid(_keyart_backdrop):
		_keyart_backdrop.texture = tex


func _is_warning_open() -> bool:
	return is_instance_valid(_warning_overlay) and _warning_overlay.visible


func _play_title_flicker_buzz() -> void:
	var sm: Node = get_node_or_null("/root/SoundManager")
	if sm != null and sm.has_method("play_title_flicker_buzz"):
		sm.call("play_title_flicker_buzz")


func _play_title_door_slide(closing: bool) -> void:
	var sm: Node = get_node_or_null("/root/SoundManager")
	if sm != null and sm.has_method("play_title_door_slide"):
		sm.call("play_title_door_slide", closing)


func _play_title_door_stop() -> void:
	var sm: Node = get_node_or_null("/root/SoundManager")
	if sm != null and sm.has_method("play_title_door_stop"):
		sm.call("play_title_door_stop")


func _set_title_ambience_ducked(ducked: bool, fade_sec: float) -> void:
	if _ambience_ducked == ducked:
		return
	_ambience_ducked = ducked
	var sm: Node = get_node_or_null("/root/SoundManager")
	if sm != null and sm.has_method("set_title_ambience_ducked"):
		sm.call("set_title_ambience_ducked", ducked, fade_sec)


func get_title_flicker_frame() -> int:
	return _flicker_frame_idx + 1


func is_title_flicker_paused() -> bool:
	return _flicker_paused


func set_title_flicker_frame_for_test(frame_num: int) -> void:
	var clamped: int = clampi(frame_num, 1, TITLE_ELEVATOR_FRAMES.size())
	_flicker_frame_idx = clamped - 1
	if is_instance_valid(_keyart_backdrop):
		_keyart_backdrop.texture = TITLE_ELEVATOR_FRAMES[_flicker_frame_idx]


func get_title_v3_stage() -> StringName:
	return _v3_stage


func get_title_v3_frame_id() -> StringName:
	return _v3_frame_id


func set_title_v3_frame_for_test(frame_id: StringName) -> void:
	_apply_v3_frame(frame_id)


func advance_title_anim_for_test(delta_sec: float) -> void:
	if _is_reduce_flicker_enabled():
		_lock_reduce_flicker()
		return
	var rem: float = maxf(delta_sec, 0.0)
	while rem > 0.0:
		var dt: float = minf(rem, 0.02)
		_step_title_anim(dt)
		rem -= dt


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
	_info_body.text = "THE FOURTH FLOOR — PROLOGUE DEMO\n\n• Thiết kế, Kịch bản, Pixel Art: Trong Minh\n• Font chữ: IBM Plex Sans & IBM Plex Mono (SIL OFL 1.1)\n• Âm thanh cửa hàng: zebragrrl (Door Chime, CC BY 4.0 — từ 'Door Chime 3' của Taira Komori), Freesound CC0 (Breviceps, macdaddyno1, Qvantor, fthgurdy) & ZapSplat (https://www.zapsplat.com)\n• Giao diện & Foley: Kenney (CC0), OpenGameArt (rubberduck, CC0), blip hơi thở (Muse)\n• Nhạc Title & Loa cửa hàng (bản nộp Đồ án 2 nội bộ): \"Classical 7\" — Jonny S. (Mixkit); \"Sweet September\" — Arulo (Mixkit)"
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
	var sm: Node = get_node_or_null("/root/SoundManager")
	if sm != null and sm.has_method("fade_out_title_music"):
		sm.call("fade_out_title_music", 1.6)
	start_requested.emit()


func _on_continue_pressed() -> void:
	_play_select()
	var sm: Node = get_node_or_null("/root/SoundManager")
	if sm != null and sm.has_method("fade_out_title_music"):
		sm.call("fade_out_title_music", 0.8)
	continue_requested.emit()


func _on_quit_pressed() -> void:
	_play_select()
	quit_requested.emit()
