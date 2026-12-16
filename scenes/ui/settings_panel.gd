class_name SettingsPanel
extends VBoxContainer
## Reusable persistent Settings widget shared by Title Screen and Pause Menu.

signal back_requested

@export var focus_style: StyleBox

@onready var _master: HSlider = $Rows/Master/Slider
@onready var _music: HSlider = $Rows/Music/Slider
@onready var _sfx: HSlider = $Rows/Sfx/Slider
@onready var _display_mode: OptionButton = $Rows/DisplayMode/Mode
@onready var _type_speed: HSlider = $Rows/TypeSpeed/Slider
@onready var _type_sfx_slider: HSlider = $Rows/TypeSfx/Slider
@onready var _auto_advance_toggle: CheckButton = $Rows/AutoAdvance/Toggle
@onready var _back_btn: Button = $Back


func _ready() -> void:
	_master.value_changed.connect(_on_vol_changed.bind(&"Master", _master))
	_music.value_changed.connect(_on_vol_changed.bind(&"Music", _music))
	_sfx.value_changed.connect(_on_vol_changed.bind(&"SFX", _sfx))
	_display_mode.item_selected.connect(_on_display_selected)
	_type_speed.value_changed.connect(_on_speed_changed)
	_type_sfx_slider.value_changed.connect(_on_type_sfx_vol_changed)
	_auto_advance_toggle.toggled.connect(_on_auto_advance_toggled)
	_back_btn.pressed.connect(_on_back_pressed)

	for ctrl: Control in [
			_display_mode, _auto_advance_toggle, _back_btn]:
		if focus_style != null and ctrl is Button:
			(ctrl as Button).add_theme_stylebox_override("focus", focus_style)
		ctrl.mouse_entered.connect(_play_hover)
		ctrl.focus_entered.connect(_play_hover)
		if ctrl is BaseButton and ctrl != _back_btn:
			(ctrl as BaseButton).pressed.connect(_play_select)


func open_settings() -> void:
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

	_type_speed.set_value_no_signal(float(gs.get("typewriter_speed")))
	var sfx_vol: float = float(gs.get("typewriter_sfx_volume"))
	_type_sfx_slider.set_value_no_signal(sfx_vol)

	var aa_on: bool = bool(gs.get("auto_advance_dialogue"))
	_auto_advance_toggle.set_pressed_no_signal(aa_on)
	_auto_advance_toggle.text = "Bật" if aa_on else "Tắt"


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


func _on_speed_changed(val: float) -> void:
	var gs: Node = get_node_or_null("/root/GameSettings")
	if gs != null:
		gs.set("typewriter_speed", val)
		gs.call("save_settings")
		gs.emit_signal("settings_changed")


func _on_type_sfx_vol_changed(val: float) -> void:
	var gs: Node = get_node_or_null("/root/GameSettings")
	if gs != null:
		gs.set("typewriter_sfx_volume", val)
		gs.set("typewriter_sfx_enabled", val > 0.0)
		gs.call("save_settings")
		gs.emit_signal("settings_changed")


func _on_auto_advance_toggled(on: bool) -> void:
	_auto_advance_toggle.text = "Bật" if on else "Tắt"
	var gs: Node = get_node_or_null("/root/GameSettings")
	if gs != null:
		gs.set("auto_advance_dialogue", on)
		gs.call("save_settings")
		gs.emit_signal("settings_changed")


func _on_back_pressed() -> void:
	_play_cancel()
	back_requested.emit()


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
