class_name SettingsPanel
extends VBoxContainer
## Reusable persistent Settings widget shared by Title Screen and Pause Menu.

signal back_requested

@export var focus_style: StyleBox

var _listening_action: String = ""

@onready var _master: HSlider = $Scroll/Rows/Master/Slider
@onready var _music: HSlider = $Scroll/Rows/Music/Slider
@onready var _sfx: HSlider = $Scroll/Rows/Sfx/Slider
@onready var _display_mode: OptionButton = $Scroll/Rows/DisplayMode/Mode
@onready var _type_toggle: CheckButton = $Scroll/Rows/Typewriter/Toggle
@onready var _type_speed: HSlider = $Scroll/Rows/TypeSpeed/Slider
@onready var _type_sfx_toggle: CheckButton = $Scroll/Rows/TypeSfx/Toggle
@onready var _auto_advance_toggle: CheckButton = $Scroll/Rows/AutoAdvance/Toggle
@onready var _flicker_toggle: CheckButton = $Scroll/Rows/ReduceFlicker/Toggle
@onready var _font_scale_opt: OptionButton = $Scroll/Rows/FontScale/Option
@onready var _bind_interact: Button = $Scroll/Rows/BindInteract/Btn
@onready var _bind_phone: Button = $Scroll/Rows/BindPhone/Btn
@onready var _reset_keys_btn: Button = $Scroll/Rows/ResetKeys
@onready var _hint: Label = $Hint
@onready var _back_btn: Button = $Back


func _ready() -> void:
	_master.value_changed.connect(_on_vol_changed.bind(&"Master", _master))
	_music.value_changed.connect(_on_vol_changed.bind(&"Music", _music))
	_sfx.value_changed.connect(_on_vol_changed.bind(&"SFX", _sfx))
	_display_mode.item_selected.connect(_on_display_selected)
	_type_toggle.toggled.connect(_on_type_toggled)
	_type_speed.value_changed.connect(_on_speed_changed)
	_type_sfx_toggle.toggled.connect(_on_type_sfx_toggled)
	_auto_advance_toggle.toggled.connect(_on_auto_advance_toggled)
	_flicker_toggle.toggled.connect(_on_flicker_toggled)
	_font_scale_opt.item_selected.connect(_on_font_scale_selected)
	_bind_interact.pressed.connect(_start_rebind.bind("interact", _bind_interact))
	_bind_phone.pressed.connect(_start_rebind.bind("phone", _bind_phone))
	_reset_keys_btn.pressed.connect(_on_reset_keys)
	_back_btn.pressed.connect(_on_back_pressed)

	for ctrl: Control in [
			_display_mode, _type_toggle, _type_sfx_toggle, _auto_advance_toggle, _flicker_toggle, _font_scale_opt,
			_bind_interact, _bind_phone, _reset_keys_btn, _back_btn]:
		if focus_style != null and ctrl is Button:
			(ctrl as Button).add_theme_stylebox_override("focus", focus_style)
		ctrl.mouse_entered.connect(_play_hover)
		ctrl.focus_entered.connect(_play_hover)
		if ctrl is BaseButton:
			(ctrl as BaseButton).pressed.connect(_play_select)


func open_settings() -> void:
	_listening_action = ""
	sync_from_settings()
	_back_btn.grab_focus()


func sync_from_settings() -> void:
	var gs: Node = get_node_or_null("/root/GameSettings")
	if gs == null:
		return
	_master.set_value_no_signal(float(gs.get("master_volume")))
	_music.set_value_no_signal(float(gs.get("music_volume")))
	_sfx.set_value_no_signal(float(gs.get("sfx_volume")))

	var fullscreen: bool = bool(gs.get("fullscreen"))
	_display_mode.select(0 if fullscreen else 1)
	_display_mode.set_item_disabled(0, Engine.is_embedded_in_editor())

	var tw_on: bool = bool(gs.get("typewriter_enabled"))
	_type_toggle.set_pressed_no_signal(tw_on)
	_type_toggle.text = "Bật" if tw_on else "Tắt"
	_type_speed.set_value_no_signal(float(gs.get("typewriter_speed")))
	var sfx_tw_on: bool = bool(gs.get("typewriter_sfx_enabled"))
	_type_sfx_toggle.set_pressed_no_signal(sfx_tw_on)
	_type_sfx_toggle.text = "Bật" if sfx_tw_on else "Tắt"

	var aa_on: bool = bool(gs.get("auto_advance_dialogue"))
	_auto_advance_toggle.set_pressed_no_signal(aa_on)
	_auto_advance_toggle.text = "Bật" if aa_on else "Tắt"

	var rf_on: bool = bool(gs.get("reduce_flicker"))
	_flicker_toggle.set_pressed_no_signal(rf_on)
	_flicker_toggle.text = "Bật" if rf_on else "Tắt"

	var fscale: float = float(gs.get("dialogue_font_scale"))
	if fscale < 0.95:
		_font_scale_opt.select(0)
	elif fscale < 1.10:
		_font_scale_opt.select(1)
	elif fscale < 1.28:
		_font_scale_opt.select(2)
	elif fscale < 1.45:
		_font_scale_opt.select(3)
	else:
		_font_scale_opt.select(4)

	_bind_interact.text = gs.call("get_action_key_label", "interact")
	_bind_phone.text = gs.call("get_action_key_label", "phone")
	_hint.text = "Tự động lưu · Áp dụng ngay"


func _input(event: InputEvent) -> void:
	if _listening_action.is_empty():
		return
	if event is InputEventKey and event.pressed and not event.is_echo():
		var k := event as InputEventKey
		var code: int = int(k.physical_keycode if k.physical_keycode != KEY_NONE else k.keycode)
		get_viewport().set_input_as_handled()
		if code == KEY_ESCAPE:
			_listening_action = ""
			sync_from_settings()
			return
		var gs: Node = get_node_or_null("/root/GameSettings")
		if gs != null:
			gs.call("rebind_action", _listening_action, code)
		_listening_action = ""
		sync_from_settings()


func _start_rebind(action: String, btn: Button) -> void:
	_listening_action = action
	btn.text = "Nhấn phím..."
	_hint.text = "Nhấn phím mới (Esc để hủy)"


func _on_reset_keys() -> void:
	var gs: Node = get_node_or_null("/root/GameSettings")
	if gs != null:
		gs.call("reset_controls_to_default")
	sync_from_settings()


func _on_vol_changed(val: float, bus: StringName, _slider: HSlider) -> void:
	var gs: Node = get_node_or_null("/root/GameSettings")
	if gs != null:
		match bus:
			&"Master": gs.set("master_volume", val)
			&"Music": gs.set("music_volume", val)
			&"SFX": gs.set("sfx_volume", val)
		gs.call("apply_audio")
		gs.call("save_settings")


func _on_display_selected(idx: int) -> void:
	var gs: Node = get_node_or_null("/root/GameSettings")
	if gs != null:
		gs.set("fullscreen", idx == 0)
		gs.call("apply_display")
		gs.call("save_settings")


func _on_type_toggled(on: bool) -> void:
	_type_toggle.text = "Bật" if on else "Tắt"
	var gs: Node = get_node_or_null("/root/GameSettings")
	if gs != null:
		gs.set("typewriter_enabled", on)
		gs.call("save_settings")
		gs.emit_signal("settings_changed")


func _on_speed_changed(val: float) -> void:
	var gs: Node = get_node_or_null("/root/GameSettings")
	if gs != null:
		gs.set("typewriter_speed", val)
		gs.call("save_settings")
		gs.emit_signal("settings_changed")


func _on_type_sfx_toggled(on: bool) -> void:
	_type_sfx_toggle.text = "Bật" if on else "Tắt"
	var gs: Node = get_node_or_null("/root/GameSettings")
	if gs != null:
		gs.set("typewriter_sfx_enabled", on)
		gs.call("save_settings")
		gs.emit_signal("settings_changed")


func _on_auto_advance_toggled(on: bool) -> void:
	_auto_advance_toggle.text = "Bật" if on else "Tắt"
	var gs: Node = get_node_or_null("/root/GameSettings")
	if gs != null:
		gs.set("auto_advance_dialogue", on)
		gs.call("save_settings")
		gs.emit_signal("settings_changed")


func _on_flicker_toggled(on: bool) -> void:
	_flicker_toggle.text = "Bật" if on else "Tắt"
	var gs: Node = get_node_or_null("/root/GameSettings")
	if gs != null:
		gs.set("reduce_flicker", on)
		gs.call("save_settings")
		gs.emit_signal("settings_changed")


func _on_font_scale_selected(idx: int) -> void:
	const SCALES: Array[float] = [0.90, 1.00, 1.20, 1.35, 1.55]
	var scale_val: float = SCALES[clampi(idx, 0, SCALES.size() - 1)]
	var gs: Node = get_node_or_null("/root/GameSettings")
	if gs != null:
		gs.set("dialogue_font_scale", scale_val)
		gs.call("save_settings")
		gs.emit_signal("settings_changed")


func _on_back_pressed() -> void:
	_listening_action = ""
	back_requested.emit()


func _play_hover() -> void:
	var sm: Node = get_node_or_null("/root/SoundManager")
	if sm != null:
		sm.call("play_ui_hover")


func _play_select() -> void:
	var sm: Node = get_node_or_null("/root/SoundManager")
	if sm != null:
		sm.call("play_ui_select")
