extends RefCounted
class_name CheckpointManager
## Saves and restores demo progress milestones (checkout paid, meal eaten) in user://checkpoint.cfg.

const DEFAULT_PATH: String = "user://checkpoint.cfg"
static var cfg_path: String = DEFAULT_PATH


static func has_checkpoint() -> bool:
	var cfg := ConfigFile.new()
	if cfg.load(cfg_path) != OK:
		return false
	return bool(cfg.get_value("checkpoint", "valid", false))


static func save_checkpoint(data: Dictionary) -> Error:
	var cfg := ConfigFile.new()
	cfg.set_value("checkpoint", "valid", true)
	for key: String in data.keys():
		cfg.set_value("checkpoint", key, data[key])
	return cfg.save(cfg_path)


static func load_checkpoint() -> Dictionary:
	var cfg := ConfigFile.new()
	if cfg.load(cfg_path) != OK or not bool(cfg.get_value("checkpoint", "valid", false)):
		return {}
	var out: Dictionary = {}
	for key: String in cfg.get_section_keys("checkpoint"):
		out[key] = cfg.get_value("checkpoint", key)
	return out


static func get_continue_label() -> String:
	var cfg := ConfigFile.new()
	if cfg.load(cfg_path) != OK or not bool(cfg.get_value("checkpoint", "valid", false)):
		return ""
	return str(cfg.get_value("checkpoint", "stage_label", ""))


static func clear_checkpoint() -> void:
	if FileAccess.file_exists(cfg_path):
		DirAccess.remove_absolute(ProjectSettings.globalize_path(cfg_path))
