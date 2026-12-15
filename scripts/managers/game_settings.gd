extends Node
## Persistent user settings stored in user://settings.cfg.

signal settings_changed

const DEFAULT_CFG_PATH: String = "user://settings.cfg"

var cfg_path: String = DEFAULT_CFG_PATH
var master_volume: float = 85.0
var music_volume: float = 75.0
var sfx_volume: float = 85.0
var fullscreen: bool = false
var typewriter_enabled: bool = true
var typewriter_sfx_enabled: bool = true
var typewriter_sfx_volume: float = 80.0
var typewriter_speed: float = 34.0
var auto_advance_dialogue: bool = false
var reduce_flicker: bool = false
var dialogue_font_scale: float = 1.0
var seen_epilepsy_warning: bool = false
var keybinds: Dictionary = {}

const REBINDABLE_ACTIONS: Array[String] = [
	"move_left", "move_right", "move_up", "move_down", "interact", "phone", "backlog"
]
const DEFAULT_KEYCODES: Dictionary = {
	"move_left": KEY_A,
	"move_right": KEY_D,
	"move_up": KEY_W,
	"move_down": KEY_S,
	"interact": KEY_E,
	"phone": KEY_TAB,
	"backlog": KEY_L,
}


func _ready() -> void:
	_ensure_custom_actions()
	_ensure_joypad_bindings()
	load_settings()
	apply_all()


func _ensure_custom_actions() -> void:
	if not InputMap.has_action("backlog"):
		InputMap.add_action("backlog")
		var kev := InputEventKey.new()
		kev.physical_keycode = KEY_L
		InputMap.action_add_event("backlog", kev)


func _ensure_joypad_bindings() -> void:
	_add_joy_axis("move_left", JOY_AXIS_LEFT_X, -1.0)
	_add_joy_axis("move_right", JOY_AXIS_LEFT_X, 1.0)
	_add_joy_axis("move_up", JOY_AXIS_LEFT_Y, -1.0)
	_add_joy_axis("move_down", JOY_AXIS_LEFT_Y, 1.0)
	_add_joy_btn("move_left", JOY_BUTTON_DPAD_LEFT)
	_add_joy_btn("move_right", JOY_BUTTON_DPAD_RIGHT)
	_add_joy_btn("move_up", JOY_BUTTON_DPAD_UP)
	_add_joy_btn("move_down", JOY_BUTTON_DPAD_DOWN)
	_add_joy_btn("interact", JOY_BUTTON_A)
	_add_joy_btn("dialogue_advance", JOY_BUTTON_A)
	_add_joy_btn("pause", JOY_BUTTON_START)
	_add_joy_btn("phone", JOY_BUTTON_Y)
	_add_joy_btn("backlog", JOY_BUTTON_BACK)
	_add_joy_btn("ui_accept", JOY_BUTTON_A)
	_add_joy_btn("ui_cancel", JOY_BUTTON_B)
	_add_joy_btn("ui_up", JOY_BUTTON_DPAD_UP)
	_add_joy_btn("ui_down", JOY_BUTTON_DPAD_DOWN)
	_add_joy_btn("ui_left", JOY_BUTTON_DPAD_LEFT)
	_add_joy_btn("ui_right", JOY_BUTTON_DPAD_RIGHT)
	_add_joy_axis("ui_up", JOY_AXIS_LEFT_Y, -1.0)
	_add_joy_axis("ui_down", JOY_AXIS_LEFT_Y, 1.0)


func _add_joy_btn(action: String, btn: JoyButton) -> void:
	if not InputMap.has_action(action):
		return
	for ev: InputEvent in InputMap.action_get_events(action):
		if ev is InputEventJoypadButton and (ev as InputEventJoypadButton).button_index == btn:
			return
	var j := InputEventJoypadButton.new()
	j.button_index = btn
	InputMap.action_add_event(action, j)


func _add_joy_axis(action: String, axis: JoyAxis, axis_val: float) -> void:
	if not InputMap.has_action(action):
		return
	for ev: InputEvent in InputMap.action_get_events(action):
		if ev is InputEventJoypadMotion:
			var jm := ev as InputEventJoypadMotion
			if jm.axis == axis and signf(jm.axis_value) == signf(axis_val):
				return
	var m := InputEventJoypadMotion.new()
	m.axis = axis
	m.axis_value = axis_val
	InputMap.action_add_event(action, m)


func load_settings(path_override: String = "") -> void:
	if not path_override.is_empty():
		cfg_path = path_override
	var cfg := ConfigFile.new()
	if cfg.load(cfg_path) != OK:
		return
	master_volume = float(cfg.get_value("audio", "master_volume", 85.0))
	music_volume = float(cfg.get_value("audio", "music_volume", 75.0))
	sfx_volume = float(cfg.get_value("audio", "sfx_volume", 85.0))
	fullscreen = bool(cfg.get_value("display", "fullscreen", false))
	typewriter_enabled = true
	var has_sfx_vol: bool = cfg.has_section_key("dialogue", "typewriter_sfx_volume")
	typewriter_sfx_volume = clampf(float(cfg.get_value("dialogue", "typewriter_sfx_volume", 80.0)), 0.0, 100.0)
	var loaded_sfx_on: bool = bool(cfg.get_value("dialogue", "typewriter_sfx_enabled", true))
	if not has_sfx_vol and not loaded_sfx_on:
		typewriter_sfx_volume = 0.0
	typewriter_sfx_enabled = loaded_sfx_on and typewriter_sfx_volume > 0.0
	typewriter_speed = clampf(float(cfg.get_value("dialogue", "typewriter_speed", 34.0)), 20.0, 60.0)
	auto_advance_dialogue = bool(cfg.get_value("dialogue", "auto_advance", false))
	dialogue_font_scale = clampf(float(cfg.get_value("dialogue", "font_scale", 1.0)), 0.85, 1.55)
	reduce_flicker = bool(cfg.get_value("accessibility", "reduce_flicker", false))
	seen_epilepsy_warning = bool(cfg.get_value("accessibility", "seen_epilepsy_warning", false))
	var loaded_keys: Variant = cfg.get_value("controls", "keybinds", {})
	if loaded_keys is Dictionary:
		keybinds = (loaded_keys as Dictionary).duplicate()


func save_settings() -> Error:
	var cfg := ConfigFile.new()
	cfg.set_value("audio", "master_volume", master_volume)
	cfg.set_value("audio", "music_volume", music_volume)
	cfg.set_value("audio", "sfx_volume", sfx_volume)
	cfg.set_value("display", "fullscreen", fullscreen)
	cfg.set_value("dialogue", "typewriter_enabled", true)
	cfg.set_value("dialogue", "typewriter_sfx_enabled", typewriter_sfx_enabled and typewriter_sfx_volume > 0.0)
	cfg.set_value("dialogue", "typewriter_sfx_volume", typewriter_sfx_volume)
	cfg.set_value("dialogue", "typewriter_speed", typewriter_speed)
	cfg.set_value("dialogue", "auto_advance", auto_advance_dialogue)
	cfg.set_value("dialogue", "font_scale", dialogue_font_scale)
	cfg.set_value("accessibility", "reduce_flicker", reduce_flicker)
	cfg.set_value("accessibility", "seen_epilepsy_warning", seen_epilepsy_warning)
	cfg.set_value("controls", "keybinds", keybinds)
	return cfg.save(cfg_path)


func apply_all() -> void:
	apply_audio()
	apply_display()
	apply_keybinds()
	settings_changed.emit()


func apply_audio() -> void:
	_set_bus(&"Master", master_volume)
	_set_bus(&"Music", music_volume)
	_set_bus(&"SFX", sfx_volume)


func _set_bus(bus_name: StringName, val: float) -> void:
	var idx: int = AudioServer.get_bus_index(bus_name)
	if idx < 0:
		return
	var clamped: float = clampf(val, 0.0, 100.0)
	AudioServer.set_bus_mute(idx, clamped <= 0.0)
	AudioServer.set_bus_volume_db(idx, linear_to_db(maxf(clamped / 100.0, 0.001)))


func apply_display() -> void:
	var win: Window = get_window()
	if win == null or Engine.is_embedded_in_editor():
		return
	if DisplayServer.get_name() == "headless":
		return
	PrototypeDisplay.set_fullscreen(win, fullscreen)


func apply_keybinds() -> void:
	for action: String in REBINDABLE_ACTIONS:
		if not InputMap.has_action(action):
			continue
		if not keybinds.has(action):
			continue
		var code: int = int(keybinds[action])
		if code <= 0:
			continue
		var kept: Array[InputEvent] = []
		for ev: InputEvent in InputMap.action_get_events(action):
			if not (ev is InputEventKey):
				kept.append(ev)
		InputMap.action_erase_events(action)
		var primary := InputEventKey.new()
		primary.physical_keycode = code as Key
		InputMap.action_add_event(action, primary)
		# Preserve arrow / secondary non-primary keys if helpful, or re-add joypad events
		for ev: InputEvent in kept:
			InputMap.action_add_event(action, ev)
		if action == "interact" and InputMap.has_action("dialogue_advance"):
			_sync_dialogue_advance_key(code as Key)


func _sync_dialogue_advance_key(code: Key) -> void:
	var kept: Array[InputEvent] = []
	for ev: InputEvent in InputMap.action_get_events("dialogue_advance"):
		if ev is InputEventKey:
			var k := ev as InputEventKey
			if k.keycode == KEY_ENTER or k.keycode == KEY_KP_ENTER:
				kept.append(ev)
		else:
			kept.append(ev)
	InputMap.action_erase_events("dialogue_advance")
	var k_ev := InputEventKey.new()
	k_ev.physical_keycode = code
	InputMap.action_add_event("dialogue_advance", k_ev)
	for ev: InputEvent in kept:
		InputMap.action_add_event("dialogue_advance", ev)


func rebind_action(action: String, physical_keycode: int) -> void:
	keybinds[action] = physical_keycode
	apply_keybinds()
	save_settings()
	settings_changed.emit()


func reset_controls_to_default() -> void:
	keybinds.clear()
	for action: String in REBINDABLE_ACTIONS:
		keybinds[action] = int(DEFAULT_KEYCODES.get(action, 0))
	apply_keybinds()
	_ensure_joypad_bindings()
	save_settings()
	settings_changed.emit()


func get_action_key_label(action: String) -> String:
	if keybinds.has(action) and int(keybinds[action]) > 0:
		return OS.get_keycode_string(int(keybinds[action]) as Key)
	if InputMap.has_action(action):
		for ev: InputEvent in InputMap.action_get_events(action):
			if ev is InputEventKey:
				var k := ev as InputEventKey
				var kc: Key = k.physical_keycode if k.physical_keycode != KEY_NONE else k.keycode
				if kc != KEY_NONE:
					return OS.get_keycode_string(kc)
	var def_k: int = int(DEFAULT_KEYCODES.get(action, 0))
	return OS.get_keycode_string(def_k as Key) if def_k > 0 else "?"
