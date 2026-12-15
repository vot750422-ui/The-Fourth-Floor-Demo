extends CanvasLayer
## Atmospheric late-night Title screen with live store backdrop, warning, settings & Continue.

signal start_requested
signal continue_requested
signal quit_requested

@export var focus_style: StyleBox

var _flicker_t: float = 0.0

@onready var _vp_container: SubViewportContainer = $RootControl/BackdropViewportContainer
@onready var _flicker_mask: ColorRect = $RootControl/LedFlickerMask
@onready var _menu_pill_bg: ColorRect = $RootControl/MenuPillBg
@onready var _left_dock: VBoxContainer = $RootControl/LeftDock
@onready var _continue_btn: Button = $RootControl/LeftDock/Continue
@onready var _start_btn: Button = $RootControl/LeftDock/Start
@onready var _settings_btn: Button = $RootControl/LeftDock/Settings
@onready var _controls_btn: Button = $RootControl/LeftDock/Controls
@onready var _credits_btn: Button = $RootControl/LeftDock/Credits
@onready var _quit_btn: Button = $RootControl/LeftDock/Quit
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

	for btn: Button in [
			_continue_btn, _start_btn, _settings_btn, _controls_btn,
			_credits_btn, _quit_btn, _info_back, _warn_normal_btn, _warn_reduce_btn]:
		if focus_style != null:
			btn.add_theme_stylebox_override("focus", focus_style)
		btn.mouse_entered.connect(_play_hover)
		btn.focus_entered.connect(_play_hover)

	visibility_changed.connect(_on_visibility_changed)
	_on_visibility_changed()


func _process(_delta: float) -> void:
	if not visible:
		return
	# Steady normal fluorescent lighting on Title screen — no horror flicker
	if is_instance_valid(_flicker_mask):
		_flicker_mask.color.a = 0.0


func _unhandled_input(event: InputEvent) -> void:
	if not visible:
		return
	if event.is_action_pressed("pause") and not event.is_echo():
		if _modal_backdrop.visible:
			get_viewport().set_input_as_handled()
			_close_modals()


func _on_visibility_changed() -> void:
	if is_instance_valid(_vp_container):
		_vp_container.visible = visible
		var vp := _vp_container.get_node_or_null("BackdropViewport") as SubViewport
		if vp != null:
			vp.render_target_update_mode = SubViewport.UPDATE_ALWAYS if visible else SubViewport.UPDATE_DISABLED
	if visible:
		refresh_menu_state()
		var sm: Node = get_node_or_null("/root/SoundManager")
		if sm != null:
			sm.call("start_title_ambience")


func refresh_menu_state() -> void:
	var has_ckpt: bool = CheckpointManager.has_checkpoint()
	_continue_btn.visible = has_ckpt
	if has_ckpt:
		var lbl: String = CheckpointManager.get_continue_label()
		_continue_btn.text = ("Tiếp tục · " + lbl) if not lbl.is_empty() else "Tiếp tục"
	else:
		_continue_btn.text = "Tiếp tục"
	if is_instance_valid(_menu_pill_bg) and is_instance_valid(_left_dock):
		_left_dock.reset_size()
		var dock_w: float = maxf(126.0, _left_dock.get_combined_minimum_size().x)
		_left_dock.offset_right = 20.0 + dock_w
		_menu_pill_bg.offset_right = 20.0 + dock_w + 8.0
	_modal_backdrop.hide()
	_settings_host.hide()
	_info_host.hide()

	var gs: Node = get_node_or_null("/root/GameSettings")
	var seen_warn: bool = true if gs == null else bool(gs.get("seen_epilepsy_warning"))
	if not seen_warn:
		_warning_overlay.show()
		_warn_normal_btn.grab_focus()
	else:
		_warning_overlay.hide()
		(_continue_btn if has_ckpt else _start_btn).grab_focus()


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
	(_continue_btn if _continue_btn.visible else _start_btn).grab_focus()


func _open_settings() -> void:
	_play_select()
	_modal_backdrop.show()
	_info_host.hide()
	_settings_host.show()
	_settings_panel.open_settings()


func _open_controls() -> void:
	_play_select()
	_modal_backdrop.show()
	_settings_host.hide()
	_info_host.show()
	_info_title.text = "ĐIỀU KHIỂN"
	var gs: Node = get_node_or_null("/root/GameSettings")
	var int_key: String = "E" if gs == null else str(gs.call("get_action_key_label", "interact"))
	var phn_key: String = "Tab" if gs == null else str(gs.call("get_action_key_label", "phone"))
	_info_body.text = "BÀN PHÍM & CHUỘT\n• W A S D / Mũi tên: Di chuyển\n• %s / Enter / Chuột trái: Tương tác / Qua thoại\n• %s / F: Mở điện thoại\n• Esc: Tạm dừng\n\nTAY CẦM (GAMEPAD)\n• Cần trái / D-Pad: Di chuyển\n• Nút A: Tương tác / Qua thoại / Xác nhận\n• Nút Y: Mở điện thoại\n• Start: Tạm dừng" % [int_key, phn_key]
	_info_back.grab_focus()


func _open_credits() -> void:
	_play_select()
	_modal_backdrop.show()
	_settings_host.hide()
	_info_host.show()
	_info_title.text = "CREDITS & LICENSE"
	_info_body.text = "THE FOURTH FLOOR — PROLOGUE DEMO\nĐồ án 2 · Godot 4.7.2\n\n• Thiết kế, Kịch bản, Pixel Art: Team The Fourth Floor\n• Font: IBM Plex Sans & Mono (SIL OFL 1.1 · assets/fonts/OFL.txt)\n• SFX Cửa hàng: zebragrrl (Door Chime, CC BY 4.0 — dựa trên 'Door Chime 3' của Taira Komori), Freesound CC0 (Breviceps, macdaddyno1, Qvantor, fthgurdy) & ZapSplat Standard License (https://www.zapsplat.com)\n• Nhạc loa & UI/Foley khác: Kenney Interface/RPG, OpenGameArt 100 CC0 SFX (rubberduck), blip hơi thở do Muse tổng hợp (16/12/2026), nhạc lo-fi dự án (CC0 1.0)\n• Ambience: Placeholder thủ tục CC0 1.0 (chi tiết từng file tại assets/audio/AUDIO_LICENSE.txt)"
	_info_back.grab_focus()


func _close_modals() -> void:
	_play_select()
	_modal_backdrop.hide()
	_settings_host.hide()
	_info_host.hide()
	(_continue_btn if _continue_btn.visible else _start_btn).grab_focus()


func _play_hover() -> void:
	var sm: Node = get_node_or_null("/root/SoundManager")
	if sm != null:
		sm.call("play_ui_hover")


func _play_select() -> void:
	var sm: Node = get_node_or_null("/root/SoundManager")
	if sm != null:
		sm.call("play_ui_select")


func _on_start_pressed() -> void:
	_play_select()
	start_requested.emit()


func _on_continue_pressed() -> void:
	_play_select()
	continue_requested.emit()


func _on_quit_pressed() -> void:
	_play_select()
	quit_requested.emit()
