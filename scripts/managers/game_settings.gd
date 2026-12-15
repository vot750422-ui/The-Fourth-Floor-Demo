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
var typewriter_speed: float = 34.0
var reduce_flicker: bool = false
var dialogue_font_scale: float = 1.0
var seen_epilepsy_warning: bool = false
var keybinds: Dictionary = {}

const REBINDABLE_ACTIONS: Array[String] = [
	"move_left", "move_right", "move_up", "move_down", "interact", "phone"
]
const DEFAULT_KEYCODES: Dictionary = {
	"move_left": KEY_A,
	"move_right": KEY_D,
	"move_up": KEY_W,
	"move_down": KEY_S,
	"interact": KEY_E,
	"phone": KEY_TAB,
}


func _ready() -> void:
	load_settings()
	apply_all()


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
	typewriter_enabled = bool(cfg.get_value("dialogue", "typewriter_enabled", true))
	typewriter_speed = clampf(float(cfg.get_value("dialogue", "typewriter_speed", 34.0)), 20.0, 60.0)
	dialogue_font_scale = clampf(float(cfg.get_value("dialogue", "font_scale", 1.0)), 0.85, 1.35)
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
	cfg.set_value("dialogue", "typewriter_enabled", typewriter_enabled)
	cfg.set_value("dialogue", "typewriter_speed", typewriter_speed)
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
	save_settings()
	settings_changed.emit()
