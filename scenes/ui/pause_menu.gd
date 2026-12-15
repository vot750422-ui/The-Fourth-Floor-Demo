class_name PauseMenu
extends CanvasLayer
## Always receives Esc; only the menu branch runs while gameplay is paused.

signal title_requested

@onready var _root: Control = $RootControl
@onready var _menu: VBoxContainer = $RootControl/Center/Panel/Margin/Pages/Menu
@onready var _settings: VBoxContainer = $RootControl/Center/Panel/Margin/Pages/Settings
@onready var _confirm: VBoxContainer = $RootControl/Center/Panel/Margin/Pages/Confirm
@onready var _master: HSlider = $RootControl/Center/Panel/Margin/Pages/Settings/Master/Slider
@onready var _music: HSlider = $RootControl/Center/Panel/Margin/Pages/Settings/Music/Slider
@onready var _sfx: HSlider = $RootControl/Center/Panel/Margin/Pages/Settings/Sfx/Slider
@onready var _display_mode: OptionButton = (
	$RootControl/Center/Panel/Margin/Pages/Settings/DisplayMode/Mode
)
@onready var _type_toggle: CheckButton = (
	$RootControl/Center/Panel/Margin/Pages/Settings/Typewriter/Toggle
)
@onready var _type_speed: HSlider = (
	$RootControl/Center/Panel/Margin/Pages/Settings/TypeSpeed/Slider
)
@onready var _settings_hint: Label = $RootControl/Center/Panel/Margin/Pages/Settings/Hint


func _ready() -> void:
	_root.hide()
	_menu.get_node("Resume").pressed.connect(resume_game)
	_menu.get_node("Settings").pressed.connect(_show_settings)
	_menu.get_node("Title").pressed.connect(_show_confirm)
	_settings.get_node("Back").pressed.connect(_show_menu)
	_confirm.get_node("Cancel").pressed.connect(_show_menu)
	_confirm.get_node("Accept").pressed.connect(_on_title_confirmed)
	_master.value_changed.connect(_on_volume_changed.bind(&"Master", _master))
	_music.value_changed.connect(_on_volume_changed.bind(&"Music", _music))
	_sfx.value_changed.connect(_on_volume_changed.bind(&"SFX", _sfx))
	_display_mode.item_selected.connect(_on_display_mode_selected)
	if is_instance_valid(_type_toggle):
		_type_toggle.toggled.connect(_on_typewriter_toggled)
	if is_instance_valid(_type_speed):
		_type_speed.value_changed.connect(_on_typewriter_speed_changed)
	for btn: BaseButton in [
			_menu.get_node("Resume"), _menu.get_node("Settings"), _menu.get_node("Title"),
			_settings.get_node("Back"), _confirm.get_node("Cancel"), _confirm.get_node("Accept"),
			_display_mode, _type_toggle]:
		if is_instance_valid(btn):
			btn.mouse_entered.connect(_play_hover)
			btn.focus_entered.connect(_play_hover)
			btn.pressed.connect(_play_select)


func _input(event: InputEvent) -> void:
	if not event.is_action_pressed("pause") or event.is_echo():
		return
	get_viewport().set_input_as_handled()
	if not _root.visible:
		open_pause()
	elif not _menu.visible:
		_show_menu()
	else:
		resume_game()


func open_pause() -> void:
	if _root.visible:
		return
	_root.show()
	_show_menu()
	get_tree().paused = true


func resume_game() -> void:
	_root.hide()
	get_tree().paused = false


func shutdown() -> void:
	_root.hide()
	set_process_input(false)
	process_mode = Node.PROCESS_MODE_DISABLED


func _show_menu() -> void:
	_menu.show()
	_settings.hide()
	_confirm.hide()


func _show_settings() -> void:
	_menu.hide()
	_settings.show()
	_confirm.hide()
	for pair: Array in [[_master, &"Master"], [_music, &"Music"], [_sfx, &"SFX"]]:
		var slider: HSlider = pair[0]
		var bus: int = AudioServer.get_bus_index(pair[1])
		var value: float = 0.0 if AudioServer.is_bus_mute(bus) else (
			db_to_linear(AudioServer.get_bus_volume_db(bus)) * 100.0
		)
		slider.set_value_no_signal(value)
		slider.tooltip_text = "%d%%" % roundi(value)
	var gs: Node = get_node_or_null("/root/GameSettings")
	if gs != null:
		if is_instance_valid(_type_toggle):
			var on: bool = bool(gs.get("typewriter_enabled"))
			_type_toggle.set_pressed_no_signal(on)
			_type_toggle.text = "Bật" if on else "Tắt"
		if is_instance_valid(_type_speed):
			var spd: float = float(gs.get("typewriter_speed"))
			_type_speed.set_value_no_signal(spd)
			_type_speed.tooltip_text = "%d ký tự/giây" % roundi(spd)
	_sync_display_mode()


func _sync_display_mode() -> void:
	var fullscreen: bool = get_window().mode in [
		Window.MODE_FULLSCREEN, Window.MODE_EXCLUSIVE_FULLSCREEN
	]
	_display_mode.select(0 if fullscreen else 1)
	# Godot's embedded Game view cannot change the OS window mode.
	_display_mode.set_item_disabled(0, Engine.is_embedded_in_editor())
	_settings_hint.text = "Áp dụng ngay · Tự động lưu"
	if Engine.is_embedded_in_editor():
		_settings_hint.text = (
			"Đang chạy nhúng trong Godot. Tắt Embed Game on Next Play để đổi chế độ."
		)


func _show_confirm() -> void:
	_menu.hide()
	_settings.hide()
	_confirm.show()


func _on_volume_changed(value: float, bus_name: StringName, slider: HSlider) -> void:
	var gs: Node = get_node_or_null("/root/GameSettings")
	if gs != null:
		match bus_name:
			&"Master": gs.set("master_volume", value)
			&"Music": gs.set("music_volume", value)
			&"SFX": gs.set("sfx_volume", value)
		gs.call("apply_audio")
		gs.call("save_settings")
	else:
		var bus: int = AudioServer.get_bus_index(bus_name)
		AudioServer.set_bus_mute(bus, value <= 0.0)
		AudioServer.set_bus_volume_db(bus, linear_to_db(maxf(value / 100.0, 0.001)))
	slider.tooltip_text = "%d%%" % roundi(value)


func _on_typewriter_toggled(on: bool) -> void:
	_type_toggle.text = "Bật" if on else "Tắt"
	var gs: Node = get_node_or_null("/root/GameSettings")
	if gs != null:
		gs.set("typewriter_enabled", on)
		gs.call("save_settings")
		gs.emit_signal("settings_changed")


func _on_typewriter_speed_changed(val: float) -> void:
	_type_speed.tooltip_text = "%d ký tự/giây" % roundi(val)
	var gs: Node = get_node_or_null("/root/GameSettings")
	if gs != null:
		gs.set("typewriter_speed", val)
		gs.call("save_settings")
		gs.emit_signal("settings_changed")


func _on_display_mode_selected(index: int) -> void:
	# Let the native dropdown close before changing its parent OS window.
	_apply_display_mode.call_deferred(index)


func _apply_display_mode(index: int) -> void:
	var fullscreen: bool = index == 0
	PrototypeDisplay.set_fullscreen(get_window(), fullscreen)
	var gs: Node = get_node_or_null("/root/GameSettings")
	if gs != null:
		if is_instance_valid(_type_toggle):
			var on: bool = bool(gs.get("typewriter_enabled"))
			_type_toggle.set_pressed_no_signal(on)
			_type_toggle.text = "Bật" if on else "Tắt"
		if is_instance_valid(_type_speed):
			var spd: float = float(gs.get("typewriter_speed"))
			_type_speed.set_value_no_signal(spd)
			_type_speed.tooltip_text = "%d ký tự/giây" % roundi(spd)
	_sync_display_mode()


func _on_title_confirmed() -> void:
	title_requested.emit()


func _play_hover() -> void:
	var sm: Node = get_node_or_null("/root/SoundManager")
	if sm != null:
		sm.call("play_ui_hover")


func _play_select() -> void:
	var sm: Node = get_node_or_null("/root/SoundManager")
	if sm != null:
		sm.call("play_ui_select")
