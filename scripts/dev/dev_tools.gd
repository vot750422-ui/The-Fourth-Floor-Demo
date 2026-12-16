extends Node
## Development-only runtime editor for dialogue overrides, beat timings, checkpoints,
## live telemetry, audio group mix, and diff export. Disabled in regular release builds.

signal active_line_changed(info: Dictionary)
signal active_choices_changed(info: Dictionary)
signal panel_toggled(opened: bool)
signal state_changed

const DATA_DIR_NAME: String = "dev_data"
const TIMING_FILE_NAME: String = "timing_preset.json"
const DIALOGUE_FILE_NAME: String = "dialogue_overrides.json"
const NOTES_FILE_NAME: String = "director_notes.json"

const TIME_SCALES: Array[float] = [0.5, 1.0, 2.0, 4.0]

const TIMING_DEFS: Array[Dictionary] = [
	{"key": &"open_pre_black", "default": 3.00, "min": 0.0, "max": 15.0, "step": 0.1, "label": "Mở: Đen trước lời dẫn"},
	{"key": &"open_post_narr_black", "default": 0.55, "min": 0.0, "max": 10.0, "step": 0.05, "label": "Mở: Đen sau lời dẫn"},
	{"key": &"open_pen_on_black", "default": 1.50, "min": 0.0, "max": 10.0, "step": 0.1, "label": "Mở: Tiếng bút nền đen"},
	{"key": &"open_fade_in", "default": 4.00, "min": 0.2, "max": 12.0, "step": 0.1, "label": "Mở: Fade vào POV bàn học"},
	{"key": &"open_pen_stop", "default": 0.90, "min": 0.0, "max": 8.0, "step": 0.05, "label": "Mở: Dừng viết -> 3 suy nghĩ"},
	{"key": &"open_hunger_rumble", "default": 1.80, "min": 0.0, "max": 10.0, "step": 0.1, "label": "Mở: Mốc sôi bụng"},
	{"key": &"open_hunger_total", "default": 3.10, "min": 0.2, "max": 12.0, "step": 0.1, "label": "Mở: Dừng nhịp đói"},
	{"key": &"stand_time", "default": 0.68, "min": 0.1, "max": 5.0, "step": 0.05, "label": "Mở: Đứng dậy khỏi bàn"},
	{"key": &"pos_scan_dur", "default": 0.50, "min": 0.1, "max": 5.0, "step": 0.05, "label": "Tiệm: Quét mã POS"},
	{"key": &"pour_hold_time", "default": 1.75, "min": 0.2, "max": 8.0, "step": 0.05, "label": "Tiệm: Giữ E rót nước sôi"},
	{"key": &"eat_start_hold", "default": 1.00, "min": 0.0, "max": 10.0, "step": 0.1, "label": "Ăn #1: Hiện ly mì -> hít"},
	{"key": &"eat_inhale", "default": 0.90, "min": 0.1, "max": 5.0, "step": 0.05, "label": "Ăn #2: Tiếng hít vào"},
	{"key": &"eat_bite_dur", "default": 1.72, "min": 0.3, "max": 5.0, "step": 0.05, "label": "Ăn: Thời lượng gắp 1 nĩa"},
	{"key": &"eat_pause_before_e1", "default": 1.00, "min": 0.0, "max": 10.0, "step": 0.1, "label": "Ăn #4: Nghỉ -> hiện [E] #1"},
	{"key": &"eat_ff_depart_wait", "default": 1.40, "min": 0.0, "max": 10.0, "step": 0.1, "label": "Ăn #7: Chờ anh balo về"},
	{"key": &"eat_ff_depart_fade", "default": 1.00, "min": 0.1, "max": 5.0, "step": 0.1, "label": "Ăn #7: Anh trai đeo balo mờ mất"},
	{"key": &"eat_cl_pos1_settle", "default": 0.35, "min": 0.0, "max": 5.0, "step": 0.05, "label": "Ăn #8: Cô gái sang kệ -> [E]"},
	{"key": &"eat_cl_depart_fade", "default": 1.00, "min": 0.1, "max": 5.0, "step": 0.1, "label": "Ăn #10: Cô gái mờ mất"},
	{"key": &"eat_post_cl_hold", "default": 1.00, "min": 0.0, "max": 10.0, "step": 0.1, "label": "Ăn #11: Dừng -> tối màn hình"},
	{"key": &"eat_dark_hold", "default": 1.50, "min": 0.1, "max": 10.0, "step": 0.1, "label": "Ăn #11: Thời gian màn tối"},
	{"key": &"eat_phone_wait", "default": 1.80, "min": 0.0, "max": 10.0, "step": 0.1, "label": "Ăn #12: Chờ sau 'No quá.'"},
	{"key": &"eat_phone_pickup", "default": 0.55, "min": 0.0, "max": 5.0, "step": 0.05, "label": "Ăn #12: ĐT sáng -> 22:17"},
	{"key": &"pack_time", "default": 1.65, "min": 0.2, "max": 8.0, "step": 0.05, "label": "Kết: Thu đồ & kéo balo"},
]

var _test_force_enabled: bool = false
var _dev_dir_override: String = ""
var _timings: Dictionary = {}
var _dialogue_overrides: Dictionary = {}
var _director_notes: Array[Dictionary] = []

var dev_time_scale: float = 1.0
var dev_disable_typewriter: bool = false
var dev_show_debug_overlay: bool = false
var dev_freeze_active: bool = false
var dev_hold_dialogue: bool = false

var _active_story: WeakRef = weakref(null)
var _active_dialogue_box: WeakRef = weakref(null)
var _active_thought_bark: WeakRef = weakref(null)
var _current_line_info: Dictionary = {}
var _current_choices_info: Dictionary = {}
var _panel: CanvasLayer = null


func _ready() -> void:
	process_mode = Node.PROCESS_MODE_ALWAYS
	if not is_dev_enabled():
		return
	reload_all_dev_data()
	_spawn_panel()


func is_dev_enabled() -> bool:
	if _test_force_enabled:
		return true
	if OS.has_feature("dev_build"):
		return true
	var args: PackedStringArray = OS.get_cmdline_args()
	var user_args: PackedStringArray = OS.get_cmdline_user_args()
	return ("--dev" in args) or ("--dev" in user_args)


func set_test_enabled(enabled: bool, dir_override: String = "") -> void:
	_test_force_enabled = enabled
	_dev_dir_override = dir_override
	if enabled:
		reload_all_dev_data()
	else:
		_timings.clear()
		_dialogue_overrides.clear()
		_director_notes.clear()
		dev_time_scale = 1.0
		dev_disable_typewriter = false
		dev_show_debug_overlay = false
		dev_freeze_active = false
		dev_hold_dialogue = false
		Engine.time_scale = 1.0


func _spawn_panel() -> void:
	if is_instance_valid(_panel):
		return
	var script_res: Script = load("res://scripts/dev/dev_panel.gd") as Script
	if script_res == null:
		return
	var node: Node = script_res.new()
	if node is CanvasLayer:
		_panel = node as CanvasLayer
		_panel.name = "DevPanel"
		add_child(_panel)


func get_dev_data_dir() -> String:
	if not _dev_dir_override.is_empty():
		DirAccess.make_dir_recursive_absolute(_dev_dir_override)
		return _dev_dir_override
	if OS.has_feature("standalone"):
		var exe_dir: String = OS.get_executable_path().get_base_dir().path_join(DATA_DIR_NAME)
		if DirAccess.make_dir_recursive_absolute(exe_dir) == OK:
			return exe_dir
	var user_dir: String = ProjectSettings.globalize_path("user://" + DATA_DIR_NAME)
	DirAccess.make_dir_recursive_absolute(user_dir)
	return user_dir


func reload_all_dev_data() -> void:
	load_timing_preset()
	load_dialogue_overrides()
	load_director_notes()


func register_story(story: Node) -> void:
	_active_story = weakref(story)
	state_changed.emit()


func register_dialogue_box(box: Node) -> void:
	_active_dialogue_box = weakref(box)


func register_thought_bark(bark: Node) -> void:
	_active_thought_bark = weakref(bark)


func get_active_story() -> Node:
	return _active_story.get_ref()


func get_active_dialogue_box() -> Node:
	return _active_dialogue_box.get_ref()


func get_active_thought_bark() -> Node:
	return _active_thought_bark.get_ref()


func is_frozen() -> bool:
	return is_dev_enabled() and dev_freeze_active


func is_capturing_keyboard() -> bool:
	if not is_dev_enabled() or not is_instance_valid(_panel):
		return false
	if _panel.has_method("is_text_input_focused"):
		return bool(_panel.call("is_text_input_focused"))
	return false


func get_default_timing(key: StringName) -> float:
	for item: Dictionary in TIMING_DEFS:
		if item["key"] == key:
			return float(item["default"])
	return 1.0


func get_timing(key: StringName, fallback: float = 1.0) -> float:
	if is_dev_enabled() and _timings.has(key):
		return float(_timings[key])
	for item: Dictionary in TIMING_DEFS:
		if item["key"] == key:
			return float(item["default"])
	return fallback


func set_timing(key: StringName, val: float, persist: bool = true) -> void:
	var def_val: float = get_default_timing(key)
	var min_v: float = 0.0
	var max_v: float = 20.0
	for item: Dictionary in TIMING_DEFS:
		if item["key"] == key:
			min_v = float(item["min"])
			max_v = float(item["max"])
			break
	var clamped: float = snappedf(clampf(val, min_v, max_v), 0.01)
	if absf(clamped - def_val) < 0.005:
		_timings.erase(key)
	else:
		_timings[key] = clamped
	if persist:
		save_timing_preset()
	state_changed.emit()


func is_timing_modified(key: StringName) -> bool:
	return _timings.has(key)


func reset_all_timings(persist: bool = true) -> void:
	_timings.clear()
	if persist:
		save_timing_preset()
	state_changed.emit()


func save_timing_preset() -> void:
	var out: Dictionary = {}
	for k: Variant in _timings.keys():
		out[String(k)] = float(_timings[k])
	_write_json_file(get_dev_data_dir().path_join(TIMING_FILE_NAME), {
		"version": 1,
		"timings": out,
	})


func load_timing_preset() -> void:
	_timings.clear()
	var data: Dictionary = _read_json_file(get_dev_data_dir().path_join(TIMING_FILE_NAME))
	var raw: Variant = data.get("timings", {})
	if raw is Dictionary:
		for k: Variant in (raw as Dictionary).keys():
			var sn := StringName(str(k))
			var v: float = float((raw as Dictionary)[k])
			if absf(v - get_default_timing(sn)) >= 0.005:
				_timings[sn] = v


func get_dialogue_text(line_id: StringName, default_text: String) -> String:
	if not is_dev_enabled() or line_id.is_empty():
		return default_text
	var key: String = String(line_id)
	if _dialogue_overrides.has(key):
		var rec: Dictionary = _dialogue_overrides[key] as Dictionary
		return str(rec.get("override", default_text))
	return default_text


func notify_active_line(line_id: StringName, speaker: String, original_text: String, applied_text: String) -> void:
	_current_line_info = {
		"line_id": String(line_id),
		"speaker": speaker,
		"original": original_text,
		"applied": applied_text,
	}
	active_line_changed.emit(_current_line_info.duplicate())


func get_current_line_info() -> Dictionary:
	return _current_line_info.duplicate()


func notify_active_choices(info: Dictionary) -> void:
	_current_choices_info = info.duplicate()
	active_choices_changed.emit(_current_choices_info.duplicate())


func get_current_choices_info() -> Dictionary:
	return _current_choices_info.duplicate()


func has_dialogue_override(line_id: StringName) -> bool:
	return _dialogue_overrides.has(String(line_id))


func get_all_dialogue_overrides() -> Dictionary:
	return _dialogue_overrides.duplicate(true)


func set_dialogue_override(line_id: StringName, speaker: String, original_text: String, new_text: String, apply_live: bool = true) -> void:
	var key: String = String(line_id).strip_edges()
	if key.is_empty():
		return
	var orig: String = original_text
	if _dialogue_overrides.has(key):
		orig = str((_dialogue_overrides[key] as Dictionary).get("original", original_text))
	if new_text == orig:
		_dialogue_overrides.erase(key)
	else:
		_dialogue_overrides[key] = {
			"speaker": speaker,
			"original": orig,
			"override": new_text,
		}
	save_dialogue_overrides()
	if _current_line_info.get("line_id", "") == key:
		_current_line_info["applied"] = new_text
		active_line_changed.emit(_current_line_info.duplicate())
	elif not _current_choices_info.is_empty():
		if key == str(_current_choices_info.get("choice_a_id", "")):
			_current_choices_info["choice_a_applied"] = new_text
			active_choices_changed.emit(_current_choices_info.duplicate())
		elif key == str(_current_choices_info.get("choice_b_id", "")):
			_current_choices_info["choice_b_applied"] = new_text
			active_choices_changed.emit(_current_choices_info.duplicate())
	if apply_live:
		_apply_live_text_to_active_presenter(key, new_text)
	state_changed.emit()


func clear_dialogue_override(line_id: StringName, apply_live: bool = true) -> void:
	var key: String = String(line_id)
	if not _dialogue_overrides.has(key):
		return
	var orig: String = str((_dialogue_overrides[key] as Dictionary).get("original", ""))
	_dialogue_overrides.erase(key)
	save_dialogue_overrides()
	var is_cur_line: bool = _current_line_info.get("line_id", "") == key and not orig.is_empty()
	var is_cur_choice_a: bool = not _current_choices_info.is_empty() and key == str(_current_choices_info.get("choice_a_id", "")) and not orig.is_empty()
	var is_cur_choice_b: bool = not _current_choices_info.is_empty() and key == str(_current_choices_info.get("choice_b_id", "")) and not orig.is_empty()
	if is_cur_line:
		_current_line_info["applied"] = orig
		active_line_changed.emit(_current_line_info.duplicate())
	elif is_cur_choice_a:
		_current_choices_info["choice_a_applied"] = orig
		active_choices_changed.emit(_current_choices_info.duplicate())
	elif is_cur_choice_b:
		_current_choices_info["choice_b_applied"] = orig
		active_choices_changed.emit(_current_choices_info.duplicate())
	if apply_live and (is_cur_line or is_cur_choice_a or is_cur_choice_b):
		_apply_live_text_to_active_presenter(key, orig)
	state_changed.emit()


func _apply_live_text_to_active_presenter(key: String, text_val: String) -> void:
	var box: Node = get_active_dialogue_box()
	if is_instance_valid(box) and bool(box.call("is_active")):
		if box.has_method("apply_live_choice_override") and bool(box.call("apply_live_choice_override", key, text_val)):
			return
		if box.has_method("get_current_line_info"):
			var binfo: Dictionary = box.call("get_current_line_info") as Dictionary
			if str(binfo.get("line_id", "")) == key and box.has_method("apply_live_text_override"):
				box.call("apply_live_text_override", text_val)
				return
	var bark: Node = get_active_thought_bark()
	if is_instance_valid(bark) and bark.has_method("get_current_line_id") and String(bark.call("get_current_line_id")) == key:
		if bark.has_method("apply_live_text_override"):
			bark.call("apply_live_text_override", text_val)


func clear_all_dialogue_overrides() -> void:
	_dialogue_overrides.clear()
	save_dialogue_overrides()
	state_changed.emit()


func save_dialogue_overrides() -> void:
	_write_json_file(get_dev_data_dir().path_join(DIALOGUE_FILE_NAME), {
		"version": 1,
		"overrides": _dialogue_overrides,
	})


func load_dialogue_overrides() -> void:
	_dialogue_overrides.clear()
	var data: Dictionary = _read_json_file(get_dev_data_dir().path_join(DIALOGUE_FILE_NAME))
	var raw: Variant = data.get("overrides", {})
	if raw is Dictionary:
		for k: Variant in (raw as Dictionary).keys():
			var rec: Variant = (raw as Dictionary)[k]
			if rec is Dictionary:
				_dialogue_overrides[str(k)] = (rec as Dictionary).duplicate()


func add_director_note(note_text: String) -> void:
	var clean: String = note_text.strip_edges()
	if clean.is_empty():
		return
	var live: Dictionary = get_live_telemetry()
	_director_notes.append({
		"time": Time.get_datetime_string_from_system(false, true),
		"beat": str(live.get("beat", "unknown")),
		"line_id": str(live.get("line_id", "")),
		"clock": str(live.get("clock", "21:34")),
		"note": clean,
	})
	save_director_notes()
	state_changed.emit()


func get_director_notes() -> Array[Dictionary]:
	return _director_notes.duplicate(true)


func clear_director_notes() -> void:
	_director_notes.clear()
	save_director_notes()
	state_changed.emit()


func save_director_notes() -> void:
	_write_json_file(get_dev_data_dir().path_join(NOTES_FILE_NAME), {
		"version": 1,
		"notes": _director_notes,
	})


func load_director_notes() -> void:
	_director_notes.clear()
	var data: Dictionary = _read_json_file(get_dev_data_dir().path_join(NOTES_FILE_NAME))
	var raw: Variant = data.get("notes", [])
	if raw is Array:
		for item: Variant in raw as Array:
			if item is Dictionary:
				_director_notes.append((item as Dictionary).duplicate())


func set_dev_time_scale(scale: float) -> void:
	dev_time_scale = clampf(scale, 0.25, 4.0)
	Engine.time_scale = dev_time_scale
	state_changed.emit()


func step_time_scale(dir: int) -> float:
	var best_idx: int = 1
	var best_dist: float = 999.0
	for i: int in range(TIME_SCALES.size()):
		var d: float = absf(TIME_SCALES[i] - dev_time_scale)
		if d < best_dist:
			best_dist = d
			best_idx = i
	var next_idx: int = clampi(best_idx + dir, 0, TIME_SCALES.size() - 1)
	set_dev_time_scale(TIME_SCALES[next_idx])
	return dev_time_scale


func set_freeze(enabled: bool) -> void:
	dev_freeze_active = enabled
	state_changed.emit()


func toggle_freeze() -> bool:
	set_freeze(not dev_freeze_active)
	return dev_freeze_active


func toggle_hold_dialogue() -> bool:
	dev_hold_dialogue = not dev_hold_dialogue
	state_changed.emit()
	return dev_hold_dialogue


func should_hold_dialogue_advance() -> bool:
	return is_dev_enabled() and (dev_hold_dialogue or is_capturing_keyboard() or dev_freeze_active)


func advance_held_dialogue() -> void:
	var box: Node = get_active_dialogue_box()
	if is_instance_valid(box) and bool(box.call("is_active")):
		if box.has_method("dev_skip_current_line"):
			box.call("dev_skip_current_line")
			return
	var bark: Node = get_active_thought_bark()
	if is_instance_valid(bark) and bool(bark.call("is_bark_active")):
		if bark.has_method("hide_bark"):
			bark.call("hide_bark")
			return
	skip_current_beat()


func rewind_dialogue() -> bool:
	var box: Node = get_active_dialogue_box()
	if is_instance_valid(box) and bool(box.call("is_active")):
		if box.has_method("dev_prev_line") and bool(box.call("dev_prev_line")):
			return true
	var story: Node = get_active_story()
	if is_instance_valid(story) and story.has_method("dev_prev_dialogue"):
		return bool(story.call("dev_prev_dialogue"))
	return false


func toggle_debug_overlay() -> bool:
	dev_show_debug_overlay = not dev_show_debug_overlay
	state_changed.emit()
	return dev_show_debug_overlay


func toggle_disable_typewriter() -> bool:
	dev_disable_typewriter = not dev_disable_typewriter
	state_changed.emit()
	return dev_disable_typewriter


func replay_active_line() -> void:
	var box: Node = get_active_dialogue_box()
	if is_instance_valid(box) and bool(box.call("is_active")) and box.has_method("replay_current_line"):
		box.call("replay_current_line")
		return
	var bark: Node = get_active_thought_bark()
	if is_instance_valid(bark) and bark.has_method("replay_current_bark"):
		bark.call("replay_current_bark")


func skip_current_beat() -> void:
	var story: Node = get_active_story()
	if is_instance_valid(story) and story.has_method("dev_skip_current_beat"):
		story.call("dev_skip_current_beat")
		return
	var box: Node = get_active_dialogue_box()
	if is_instance_valid(box) and box.has_method("dev_skip_current_line"):
		box.call("dev_skip_current_line")


func jump_to_checkpoint(ckpt_id: StringName) -> void:
	var story: Node = get_active_story()
	if is_instance_valid(story) and story.has_method("dev_jump_to"):
		set_freeze(false)
		story.call("dev_jump_to", ckpt_id)


func trigger_eat_bite() -> void:
	var story: Node = get_active_story()
	if is_instance_valid(story) and story.has_method("trigger_eat_bite_input"):
		story.call("trigger_eat_bite_input")


func get_live_telemetry() -> Dictionary:
	var out: Dictionary = {
		"fps": Engine.get_frames_per_second(),
		"time_scale": dev_time_scale,
		"frozen": dev_freeze_active,
		"hold_dialogue": dev_hold_dialogue,
		"beat": "Menu",
		"beat_timer": 0.0,
		"line_id": str(_current_line_info.get("line_id", "-")),
		"speaker": str(_current_line_info.get("speaker", "-")),
		"clock": "21:34",
		"player": "N/A",
		"npcs": [],
		"pov_ff_idx": -1,
		"pov_cl_idx": -1,
	}
	var story: Node = get_active_story()
	if is_instance_valid(story) and story.has_method("dev_get_live_state"):
		var st: Dictionary = story.call("dev_get_live_state") as Dictionary
		for k: Variant in st.keys():
			out[k] = st[k]
	var box: Node = get_active_dialogue_box()
	if not is_instance_valid(box) or not box.call("is_active"):
		if _current_line_info.get("line_id", "") != "":
			pass
	return out


func build_diff_markdown() -> String:
	var lines: Array[String] = []
	lines.append("# THE FOURTH FLOOR — DEV DIFF EXPORT (V9)")
	lines.append("- Thời điểm xuất: %s" % Time.get_datetime_string_from_system(false, true))
	lines.append("- Thoại đã sửa: %d | Thời lượng beat đã sửa: %d | Ghi chú: %d" % [
		_dialogue_overrides.size(), _timings.size(), _director_notes.size()
	])
	lines.append("")
	lines.append("## 1. THOẠI ĐÃ SỬA")
	if _dialogue_overrides.is_empty():
		lines.append("_Chưa có chỉnh sửa thoại nào._")
	else:
		lines.append("| ID | Người nói | Thoại gốc (V9) | Thoại mới (Minh chỉnh) |")
		lines.append("|---|---|---|---|")
		var keys: Array = _dialogue_overrides.keys()
		keys.sort()
		for k: String in keys:
			var rec: Dictionary = _dialogue_overrides[k] as Dictionary
			var spk: String = str(rec.get("speaker", "")).replace("|", "\\|").replace("\n", " ")
			var orig: String = str(rec.get("original", "")).replace("|", "\\|").replace("\n", " ")
			var nw: String = str(rec.get("override", "")).replace("|", "\\|").replace("\n", " ")
			lines.append("| `%s` | %s | %s | %s |" % [k, spk, orig, nw])
	lines.append("")
	lines.append("## 2. THỜI LƯỢNG BEAT / CẢNH ĐÃ CHỈNH")
	if _timings.is_empty():
		lines.append("_Chưa có chỉnh sửa thời lượng nào (đang giữ 100% mặc định V9)._")
	else:
		lines.append("| Beat Key | Mô tả | Gốc V9 (s) | Mới (s) | Chênh lệch (s) |")
		lines.append("|---|---|---|---|---|")
		for item: Dictionary in TIMING_DEFS:
			var key: StringName = item["key"]
			if _timings.has(key):
				var def_v: float = float(item["default"])
				var new_v: float = float(_timings[key])
				var diff_v: float = new_v - def_v
				lines.append("| `%s` | %s | %.2f | %.2f | %+.2f |" % [
					String(key), str(item["label"]), def_v, new_v, diff_v
				])
	lines.append("")
	lines.append("## 3. GHI CHÚ ĐẠO DIỄN")
	if _director_notes.is_empty():
		lines.append("_Không có ghi chú._")
	else:
		for n: Dictionary in _director_notes:
			lines.append("- `[%s | %s | line=%s]` %s" % [
				str(n.get("clock", "")), str(n.get("beat", "")), str(n.get("line_id", "")), str(n.get("note", ""))
			])
	lines.append("")
	return "\n".join(lines)


func build_diff_txt() -> String:
	var lines: Array[String] = []
	lines.append("THE FOURTH FLOOR — DEV DIFF EXPORT (V9)")
	lines.append("Thoi diem: " + Time.get_datetime_string_from_system(false, true))
	lines.append("========================================")
	lines.append("")
	lines.append("[1] THOAI DA SUA (%d):" % _dialogue_overrides.size())
	if _dialogue_overrides.is_empty():
		lines.append("  (Khong co)")
	else:
		var keys: Array = _dialogue_overrides.keys()
		keys.sort()
		for k: String in keys:
			var rec: Dictionary = _dialogue_overrides[k] as Dictionary
			lines.append("- ID: %s (%s)" % [k, str(rec.get("speaker", ""))])
			lines.append("  GOC: %s" % str(rec.get("original", "")))
			lines.append("  MOI: %s" % str(rec.get("override", "")))
	lines.append("")
	lines.append("[2] THOI LUONG DA CHINH (%d):" % _timings.size())
	if _timings.is_empty():
		lines.append("  (Khong co)")
	else:
		for item: Dictionary in TIMING_DEFS:
			var key: StringName = item["key"]
			if _timings.has(key):
				var def_v: float = float(item["default"])
				var new_v: float = float(_timings[key])
				lines.append("- %s (%s): %.2fs -> %.2fs (%+.2fs)" % [
					String(key), str(item["label"]), def_v, new_v, new_v - def_v
				])
	lines.append("")
	lines.append("[3] GHI CHU DAO DIEN (%d):" % _director_notes.size())
	for n: Dictionary in _director_notes:
		lines.append("- [%s | %s | line=%s] %s" % [
			str(n.get("clock", "")), str(n.get("beat", "")), str(n.get("line_id", "")), str(n.get("note", ""))
		])
	return "\n".join(lines) + "\n"


func export_diff(ext: String = "md") -> String:
	var clean_ext: String = "txt" if ext.to_lower() == "txt" else "md"
	var content: String = build_diff_txt() if clean_ext == "txt" else build_diff_markdown()
	var dir_path: String = get_dev_data_dir()
	var dt: String = Time.get_datetime_string_from_system(false, false).replace(":", "").replace("-", "").replace("T", "_")
	var latest_path: String = dir_path.path_join("dev_diff_latest." + clean_ext)
	var stamped_path: String = dir_path.path_join("dev_diff_%s.%s" % [dt, clean_ext])
	for p: String in [latest_path, stamped_path]:
		var f: FileAccess = FileAccess.open(p, FileAccess.WRITE)
		if f != null:
			f.store_string(content)
			f.close()
	return latest_path


func capture_dev_screenshot() -> String:
	var vp: Viewport = get_viewport()
	if vp == null or vp.get_texture() == null:
		return ""
	var img: Image = vp.get_texture().get_image()
	if img == null:
		return ""
	var shot_dir: String = get_dev_data_dir().path_join("screenshots")
	DirAccess.make_dir_recursive_absolute(shot_dir)
	var live: Dictionary = get_live_telemetry()
	var beat_slug: String = str(live.get("beat", "frame")).replace(" ", "_").replace("/", "-").replace(":", "")
	var dt: String = Time.get_datetime_string_from_system(false, false).replace(":", "").replace("-", "").replace("T", "_")
	var out_path: String = shot_dir.path_join("shot_%s_%s.png" % [beat_slug, dt])
	if img.save_png(out_path) == OK:
		return out_path
	return ""


func _write_json_file(path: String, payload: Dictionary) -> void:
	var f: FileAccess = FileAccess.open(path, FileAccess.WRITE)
	if f != null:
		f.store_string(JSON.stringify(payload, "  "))
		f.close()


func _read_json_file(path: String) -> Dictionary:
	if not FileAccess.file_exists(path):
		return {}
	var txt: String = FileAccess.get_file_as_string(path)
	if txt.is_empty():
		return {}
	var parsed: Variant = JSON.parse_string(txt)
	return parsed as Dictionary if parsed is Dictionary else {}
