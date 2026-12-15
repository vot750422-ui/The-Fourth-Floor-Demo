class_name StoreStoryDirector
extends StoreSessionBase
## Orchestrates the convenience store narrative beat by beat via dedicated POV, prop, and anomaly controllers.

const STORY_PATH: String = "res://scenes/levels/store_story.tscn"
const STAND_TIME: float = 0.68
const PACK_TIME: float = 1.65
const POUR_LID_DELAY: float = 0.42
const POUR_HOLD_TIME: float = 1.75
const POUR_GRACE_TIME: float = 0.14
const REQUIRED_EAT_BITES: int = 5
const MEAL_DARK_HOLD_TIME: float = 1.15
const PHONE_TABLE_LIT_DELAY: float = 0.50
const POS_SCAN_DURATION: float = 0.50
const PICKUP_CUE_DURATION: float = 0.50
const STAND_UP_TARGET_OFFSET: Vector2 = Vector2(-46.0, 14.0)
const STAFF_ANCHOR_OFFSET: Vector2 = Vector2(0.0, -108.0)

enum OpeningStage { NONE, NARRATION, BLACK_PEN, FADE_IN_POV, WRITING_HOLD, PEN_STOP_PAUSE, MINH_DIALOGUE }

@export var opening_narration_dialogue: DialogueSequence
@export var study_dialogue: DialogueSequence
@export var study_pov_dialogue: DialogueSequence
@export var hunger_dialogue: DialogueSequence
@export var checkout_dialogue: DialogueSequence
@export var departure_dialogue: DialogueSequence

const OPEN_POST_NARR_BLACK: float = 0.55
const OPEN_PEN_BEFORE_FADE: float = 1.35
const OPEN_FADE_IN_DUR: float = 1.90
const OPEN_WRITING_HOLD: float = 2.40
const OPEN_PAGE_TURN_IN_HOLD: float = 1.25
const OPEN_PEN_STOP_PAUSE: float = 0.25
const OPEN_SKIP_HOLD_TIME: float = 0.65

var _pov_ctrl: PovController = PovController.new()
var _props_ctrl: NoodleStatePresenter = NoodleStatePresenter.new()
var _anomalies: AnomalyController = AnomalyController.new()
var _npc_db: NpcChatDatabase = NpcChatDatabase.new()
var _playtest_log: PlaytestLog = PlaytestLog.new()

var _store_area: PrologueArea
var _atmo: Node = null
var _active_story_sequence: StringName = &""
var _fade_purpose: StringName = &""
var _presentation: StringName = &""
var _pose_elapsed: float = 0.0
var _stand_from: Vector2
var _stand_to: Vector2
var _study_writing: bool = false
var _opening_stage: OpeningStage = OpeningStage.NONE
var _intro_active: bool = false
var _intro_elapsed: float = 0.0
var _intro_stage_t: float = 0.0
var _intro_pen_started: bool = false
var _intro_page_played: bool = false
var _intro_rumble_played: bool = false
var _intro_ambience_started: bool = false
var _intro_skip_hold: float = 0.0
var _examined_session_total: int = 0
var _clock_minutes: int = 21 * 60 + 34
var _clock_idle_accum: float = 0.0
var _receipt_time_str: String = "21:48"
var _eat_start_sec: float = 0.0
var _meal_dark_hold_left: float = 0.0
var _phone_table_lit_timer: float = 0.0
var _examine_counts: Dictionary[StringName, int] = {}
var _npc_talk_counts: Dictionary = {}
var _npc_used_entries: Dictionary = {}
var _eat_active: bool = false
var _eat_bites_done: int = 0
var _game_clock: float = 0.0
var _measured_timings: Dictionary = {}
var _pour_active: bool = false
var _pour_elapsed: float = 0.0
var _pour_progress_val: float = 0.0
var _pour_hold_test_override: bool = false
var _lid_opened_this_pour: bool = false
var _pour_lid_delay_left: float = 0.0
var _pour_stream_started: bool = false
var _pack_zip_played: bool = false
var _stand_scrape_played: bool = false
var _pos_scan_left: float = 0.0

@onready var _standing_sprite: AnimatedSprite2D = $Player/Visuals/Sprite2D
@onready var _pose_note: Label = $Player/PoseNote
@onready var _staff_anchor: Marker2D = $StaffDialogueAnchor
@onready var _clock: Label = $StoryOverlay/Clock
@onready var _pov: Control = $PovLayer/RootControl
@onready var _opening_curtain: ColorRect = $OpeningCurtainLayer/OpeningCurtain
@onready var _noodle_picker: ColorRect = $InteractionHudLayer/NoodlePickerHost
@onready var _spicy_btn: Button = $InteractionHudLayer/NoodlePickerHost/ChoiceCenter/SpicyBtn
@onready var _chicken_btn: Button = $InteractionHudLayer/NoodlePickerHost/ChoiceCenter/ChickenBtn
@onready var _pour_hud: PanelContainer = $InteractionHudLayer/PourHudPanel
@onready var _pour_bar: ProgressBar = $InteractionHudLayer/PourHudPanel/Margin/Col/Bar
@onready var _pos_badge: PanelContainer = $InteractionHudLayer/PosBadge
@onready var _pos_badge_lbl: Label = $InteractionHudLayer/PosBadge/Label
@onready var _hook_image: TextureRect = $CompletionLayer/RootControl/HookImage
@onready var _hook_msg: Label = $CompletionLayer/RootControl/HookMessage
@onready var _ending_menu: CenterContainer = $CompletionLayer/RootControl/Center
@onready var _ending: Control = $CompletionLayer/RootControl
@onready var _ending_title: Label = $CompletionLayer/RootControl/Center/Lines/Title
@onready var _ending_text: Label = $CompletionLayer/RootControl/Center/Lines/Text


func _ready() -> void:
	super._ready()
	DialogueBox.reset_session_hints()
	Interactable.reset_session_categories()
	_pov_ctrl.bind(_pov, _ui)
	_props_ctrl.bind(self)
	_pose_note.hide()
	_clock.hide()
	_spicy_btn.pressed.connect(_on_flavor_chosen.bind(&"spicy"))
	_chicken_btn.pressed.connect(_on_flavor_chosen.bind(&"chicken"))
	for pb: Button in [_spicy_btn, _chicken_btn]:
		pb.mouse_entered.connect(_on_picker_btn_mouse_entered.bind(pb))
		pb.focus_entered.connect(_on_picker_btn_focused)
		pb.focus_exited.connect(_update_noodle_picker_cursors)
	_update_noodle_picker_cursors()
	_store_area = _transition.current_area
	_standing_sprite.animation_changed.connect(_refresh_noodle_cup)
	_transition.fade_finished.connect(_on_story_fade_finished)
	_ui.dialogue_line_changed.connect(_on_story_line_changed)
	_pause_menu.backlog_requested.connect(_on_pause_backlog_requested)
	$CompletionLayer/RootControl/Center/Lines/Restart.pressed.connect(_restart_story)
	$CompletionLayer/RootControl/Center/Lines/BackToTitle.pressed.connect(_on_title_requested)
	if _store_area == null or _store_area.area_id != &"store":
		_fail_story("Không tìm thấy khu vực cửa hàng.")
		return
	for dialogue: DialogueSequence in [
			opening_narration_dialogue, study_dialogue, study_pov_dialogue, hunger_dialogue, checkout_dialogue, departure_dialogue]:
		if dialogue == null or not dialogue.get_validation_error().is_empty():
			_fail_story("Dữ liệu hội thoại bị thiếu hoặc không hợp lệ.")
			return
	_player.global_position = _marker(&"StudySeat")
	_study_writing = false
	_set_seated(true)
	set_study_pose(&"sit_study")
	_refresh_store()
	_atmo = _store_area.get_node_or_null("Atmosphere")
	if _atmo != null and _atmo.has_method("set_player_ref"):
		_atmo.call("set_player_ref", _player)
	_measured_timings["start_sec"] = _game_clock
	_begin_opening_timeline()


func _unhandled_input(event: InputEvent) -> void:
	if is_instance_valid(_noodle_picker) and _noodle_picker.visible and not _router.exiting and not get_tree().paused:
		if event.is_action_pressed("pause"):
			get_viewport().set_input_as_handled()
			_close_noodle_picker()
			return
		if not event.is_echo():
			if event.is_action_pressed("move_up") or event.is_action_pressed("ui_up"):
				get_viewport().set_input_as_handled()
				if not _spicy_btn.has_focus():
					_spicy_btn.grab_focus()
				return
			if event.is_action_pressed("move_down") or event.is_action_pressed("ui_down"):
				get_viewport().set_input_as_handled()
				if not _chicken_btn.has_focus():
					_chicken_btn.grab_focus()
				return
			if event.is_action_pressed("interact"):
				get_viewport().set_input_as_handled()
				if _chicken_btn.has_focus():
					_on_flavor_chosen(&"chicken")
				else:
					_on_flavor_chosen(&"spicy")
				return
	if _eat_active and not _router.exiting and not get_tree().paused:
		var bite_pressed: bool = (
			event.is_action_pressed("interact")
			or event.is_action_pressed("dialogue_advance")
			or (event is InputEventMouseButton and event.pressed and event.button_index == MOUSE_BUTTON_LEFT)
		)
		if bite_pressed and not event.is_echo():
			get_viewport().set_input_as_handled()
			_try_start_eat_bite()
			return
	super._unhandled_input(event)


func _process(delta: float) -> void:
	_game_clock += delta
	_pose_elapsed += delta
	if _intro_active:
		_process_opening_timeline(delta)
	if _router.is_explore() and is_instance_valid(_player) and _player.movement_enabled:
		var has_mv: bool = absf(Input.get_axis("move_left", "move_right")) > 0.1 or absf(Input.get_axis("move_up", "move_down")) > 0.1
		_playtest_log.step_movement_monitor(delta, has_mv, _player.global_position, _get_current_clock_str())
		if not _progress.has_completed(PrologueProgress.STORE_EATEN):
			_clock_idle_accum += delta
			if _clock_idle_accum >= 25.0:
				_clock_idle_accum = 0.0
				_clock_minutes = mini(_clock_minutes + 1, 21 * 60 + 58)
				_refresh_store()
	if _meal_dark_hold_left > 0.0 and _fade_purpose == &"meal_out":
		_meal_dark_hold_left = maxf(0.0, _meal_dark_hold_left - delta)
		if _meal_dark_hold_left <= 0.0 and not _transition.is_busy():
			_start_fade(&"meal_in", false)
	if _phone_table_lit_timer > 0.0 and _pov_ctrl.mode == &"after_eat":
		_phone_table_lit_timer = maxf(0.0, _phone_table_lit_timer - delta)
		if _phone_table_lit_timer <= 0.0:
			_pov_ctrl.set_mode(&"after_eat_phone_lit", _progress.selected_noodle_flavor)
	if _presentation == &"study":
		_props_ctrl.update_writing_pose(_study_writing, _pose_elapsed)
	_pov_ctrl.process_ambient(_pose_elapsed, _study_writing)
	if _eat_active:
		if _pov_ctrl.is_bite_playing():
			_props_ctrl.update_eat_bob(_pov_ctrl.get_eat_anim_timer())
			if _pov_ctrl.step_eat_bite(delta):
				if _eat_bites_done >= REQUIRED_EAT_BITES:
					_finish_interactive_eat()
				elif _eat_bites_done < 2:
					_pov_ctrl.set_bite_hint_visible(true)
		elif Input.is_action_pressed("interact") or Input.is_action_pressed("dialogue_advance"):
			_try_start_eat_bite()
	if _pos_scan_left > 0.0:
		_pos_scan_left = maxf(0.0, _pos_scan_left - delta)
		if _pos_scan_left <= 0.0:
			_pos_badge.hide()
			_play_dialogue(PrologueSequence.STORE_CHECKOUT, _build_dynamic_checkout_dialogue())
	if _pour_active:
		_process_interactive_pour(delta)
	if is_instance_valid(_player):
		var sm_lis: Node = get_node_or_null("/root/SoundManager")
		if sm_lis != null and sm_lis.has_method("update_store_listener_x"):
			sm_lis.call("update_store_listener_x", _player.global_position.x, _eat_active, delta)
	if _router.is_explore() and is_instance_valid(_player):
		_anomalies.check_crossing_beats(_player.global_position.x, _progress, _store_area)
	if _pour_active or _presentation == &"pour":
		_props_ctrl.update_pour_stream_anim(_game_clock)
	if is_instance_valid(_store_area) and _store_area.area_id == &"store":
		_props_ctrl.sync_facing_overlays(_progress, _presentation, _fade_purpose)
	if _presentation in [&"stand", &"pack", &"pack_equipped"]:
		if not _stand_scrape_played and _pose_elapsed >= 0.08:
			_stand_scrape_played = true
			_play_sfx(&"chair_scrape", -11.0 if _presentation == &"stand" else -13.0, 1.0 if _presentation == &"stand" else 0.97)
		if _pose_elapsed < 0.32:
			_player.global_position = _stand_from
		elif _pose_elapsed <= 0.64:
			var step_frac: float = clampf((_pose_elapsed - 0.32) / 0.32, 0.0, 1.0)
			_player.global_position = _stand_from.lerp(_stand_to, step_frac)
		else:
			_player.global_position = _stand_to
		if _presentation == &"pack" and not _pack_zip_played and _pose_elapsed >= 0.78:
			_pack_zip_played = true
			_presentation = &"pack_equipped"
			_play_sfx(&"backpack_zip_close", -8.0, 1.0)
			_refresh_noodle_cup()
	super._process(delta)


func _begin_opening_timeline() -> void:
	_opening_stage = OpeningStage.NARRATION
	_intro_active = true
	_intro_elapsed = 0.0
	_intro_stage_t = 0.0
	_intro_pen_started = false
	_intro_page_played = false
	_intro_rumble_played = false
	_intro_ambience_started = false
	_intro_skip_hold = 0.0
	_study_writing = false
	_presentation = &"study"
	_lock_story()
	var pb := _ui.get_node_or_null("RootControl/PhoneButton") as Control
	if pb != null:
		pb.hide()
	_transition.set_manual_blackout(0.0)
	if is_instance_valid(_opening_curtain):
		_opening_curtain.color.a = 1.0
		_opening_curtain.show()
	_pov_ctrl.show_pov(&"study", _progress.selected_noodle_flavor, true)
	_router.context = SessionInputRouter.InputContext.DIALOGUE
	if not _ui.show_dialogue(opening_narration_dialogue):
		_fail_story("Không thể phát lời dẫn mở đầu.")


func _process_opening_timeline(delta: float) -> void:
	if get_tree().paused:
		return
	_intro_elapsed += delta
	_intro_stage_t += delta
	var hold_skip: bool = (
		Input.is_action_pressed("interact")
		or Input.is_action_pressed("dialogue_advance")
		or Input.is_mouse_button_pressed(MOUSE_BUTTON_LEFT)
	)
	if hold_skip and _intro_elapsed >= 0.25:
		_intro_skip_hold += delta
		if _intro_skip_hold >= OPEN_SKIP_HOLD_TIME:
			skip_opening_intro()
			return
	else:
		_intro_skip_hold = 0.0

	match _opening_stage:
		OpeningStage.BLACK_PEN:
			if is_instance_valid(_opening_curtain):
				_opening_curtain.color.a = 1.0
				_opening_curtain.show()
			if _intro_stage_t >= OPEN_POST_NARR_BLACK:
				_study_writing = true
				if not _intro_pen_started:
					_intro_pen_started = true
					var sm_pen: Node = get_node_or_null("/root/SoundManager")
					if sm_pen != null:
						sm_pen.call("start_pen_write", -18.0, 1.20)
				if not _intro_ambience_started:
					_intro_ambience_started = true
					var sm_amb: Node = get_node_or_null("/root/SoundManager")
					if sm_amb != null:
						sm_amb.call("start_store_ambience", 2.6)
			if _intro_stage_t >= OPEN_PEN_BEFORE_FADE:
				_opening_stage = OpeningStage.FADE_IN_POV
				_intro_stage_t = 0.0
		OpeningStage.FADE_IN_POV:
			var frac: float = clampf(_intro_stage_t / OPEN_FADE_IN_DUR, 0.0, 1.0)
			if is_instance_valid(_opening_curtain):
				_opening_curtain.color.a = pow(1.0 - frac, 0.78)
				_opening_curtain.visible = _opening_curtain.color.a > 0.005
			if _intro_stage_t >= OPEN_FADE_IN_DUR:
				if is_instance_valid(_opening_curtain):
					_opening_curtain.color.a = 0.0
					_opening_curtain.hide()
				_opening_stage = OpeningStage.WRITING_HOLD
				_intro_stage_t = 0.0
		OpeningStage.WRITING_HOLD:
			if not _intro_page_played and _intro_stage_t >= OPEN_PAGE_TURN_IN_HOLD:
				_intro_page_played = true
				_play_sfx(&"page_turn", -13.0)
			if _intro_stage_t >= OPEN_WRITING_HOLD:
				_study_writing = false
				var sm_pen_stop: Node = get_node_or_null("/root/SoundManager")
				if sm_pen_stop != null:
					sm_pen_stop.call("stop_pen_write", 0.30)
				_opening_stage = OpeningStage.PEN_STOP_PAUSE
				_intro_stage_t = 0.0
		OpeningStage.PEN_STOP_PAUSE:
			if _intro_stage_t >= OPEN_PEN_STOP_PAUSE:
				_opening_stage = OpeningStage.MINH_DIALOGUE
				_intro_stage_t = 0.0
				_play_dialogue(PrologueSequence.STORE_STUDY_POV, study_pov_dialogue)


func skip_opening_intro() -> void:
	if not _intro_active and _opening_stage == OpeningStage.NONE:
		return
	if is_instance_valid(_ui) and _ui.has_method("record_backlog_entry"):
		for seq: DialogueSequence in [opening_narration_dialogue, study_pov_dialogue]:
			if seq == null:
				continue
			for ln: DialogueLine in seq.lines:
				var spk_lbl: String = "Lời dẫn" if ln.line_type == DialogueLine.LineType.NARRATION else ln.speaker
				_ui.record_backlog_entry(_get_current_clock_str(), spk_lbl, ln.text)
	_opening_stage = OpeningStage.NONE
	_intro_active = false
	_study_writing = false
	var sm_skip: Node = get_node_or_null("/root/SoundManager")
	if sm_skip != null:
		sm_skip.call("stop_pen_write", 0.18)
		if not _intro_ambience_started:
			_intro_ambience_started = true
			sm_skip.call("start_store_ambience", 1.2)
	_transition.set_manual_blackout(0.0)
	if is_instance_valid(_opening_curtain):
		_opening_curtain.color.a = 0.0
		_opening_curtain.hide()
	if is_instance_valid(_ui) and _ui.has_method("force_close_dialogue"):
		_ui.force_close_dialogue()
	_sequence.cancel()
	_pov_ctrl.hide_pov()
	_play_cue(PrologueSequence.STORE_STAND, STAND_TIME)


func get_opening_stage() -> int:
	return int(_opening_stage)


func get_opening_elapsed() -> float:
	return _intro_elapsed


func is_opening_timeline_active() -> bool:
	return _intro_active


func set_study_pose(pose: StringName) -> void:
	_props_ctrl.set_study_pose(pose)


func set_pour_test_hold(enabled: bool) -> void:
	_pour_hold_test_override = enabled


func is_eating_active() -> bool:
	return _eat_active


func get_measured_timings() -> Dictionary:
	return _measured_timings.duplicate()


func get_npc_chat_database() -> NpcChatDatabase:
	return _npc_db


func get_playtest_log() -> Dictionary:
	return _playtest_log.get_summary()


func _on_pause_backlog_requested() -> void:
	if is_instance_valid(_ui) and _ui.has_method("open_backlog"):
		_ui.open_backlog(true)


func _get_current_clock_str() -> String:
	var hh: int = (_clock_minutes / 60) % 24
	var mm: int = _clock_minutes % 60
	return "%02d:%02d" % [hh, mm]


func _build_action_tags() -> Array[StringName]:
	var tags: Array[StringName] = []
	if _progress.has_completed(PrologueProgress.STORE_PREPARED):
		tags.append(&"pour_stopped" if _progress.pour_outcome == &"stopped_once" else &"pour_clean")
	if _progress.has_completed(PrologueProgress.STORE_EATEN):
		tags.append(&"eat_fast" if _progress.eat_pace == &"fast" else &"eat_slow")
	return tags


func _build_stage_label() -> String:
	var clk: String = _get_current_clock_str()
	if _progress.has_completed(PrologueProgress.STORE_READY_TO_LEAVE):
		return "%s — Sau khi ăn mì" % clk
	match _progress.get_noodle_state():
		PrologueProgress.NoodleState.UNPAID: return "%s — Đã chọn ly mì" % clk
		PrologueProgress.NoodleState.PAID: return "%s — Đã thanh toán" % clk
		PrologueProgress.NoodleState.PREPARED: return "%s — Đã trụng mì" % clk
		PrologueProgress.NoodleState.EATEN: return "%s — Đang thu đồ" % clk
		_: return "%s — Đang dạo cửa hàng" % clk


func _on_dialogue_finished(dialogue_id: StringName) -> void:
	if _opening_stage == OpeningStage.NARRATION and dialogue_id == &"store_opening_narration":
		_opening_stage = OpeningStage.BLACK_PEN
		_intro_stage_t = 0.0
		_router.context = SessionInputRouter.InputContext.SCRIPTED
		return
	super._on_dialogue_finished(dialogue_id)
	if not _ui.is_dialogue_active() and _atmo != null and _atmo.has_method("set_talking_npc"):
		_atmo.call("set_talking_npc", &"")


func apply_checkpoint(data: Dictionary) -> void:
	if data.is_empty():
		return
	_opening_stage = OpeningStage.NONE
	_intro_active = false
	_intro_pen_started = false
	_intro_ambience_started = true
	_transition.set_manual_blackout(0.0)
	if is_instance_valid(_opening_curtain):
		_opening_curtain.color.a = 0.0
		_opening_curtain.hide()
	var sm_ckpt: Node = get_node_or_null("/root/SoundManager")
	if sm_ckpt != null:
		sm_ckpt.call("stop_pen_write", 0.05)
		sm_ckpt.call("start_store_ambience", 1.2)
	_active_story_sequence = &""
	_fade_purpose = &""
	_presentation = &""
	_study_writing = false
	_sequence.cancel()
	_transition.cancel()
	if is_instance_valid(_ui) and _ui.has_method("force_close_dialogue"):
		_ui.force_close_dialogue()
	_progress.reset()
	var steps_var: Variant = data.get("steps", [])
	if steps_var is Array:
		for s: Variant in steps_var as Array:
			_progress._completed_steps.append(StringName(str(s)))
	_progress.selected_noodle_flavor = StringName(str(data.get("flavor", "spicy")))
	_anomalies.receipt_printed = bool(data.get("receipt_printed", data.get("receipt_2217", false)))
	_clock_minutes = int(data.get("clock_minutes", 21 * 60 + 34))
	_receipt_time_str = str(data.get("receipt_time_str", "21:48"))
	_progress.wallet_vnd = int(data.get("wallet_vnd", PrologueProgress.STARTING_WALLET_VND))
	_progress._noodle_paid_deducted = _progress.has_completed(PrologueProgress.STORE_PAID)
	_progress.pour_outcome = StringName(str(data.get("pour_outcome", "clean")))
	_progress.eat_pace = StringName(str(data.get("eat_pace", "normal")))
	_progress.examined_count = int(data.get("examined_count", 0))
	var talks_var: Variant = data.get("npc_talk_counts", {})
	if talks_var is Dictionary:
		_npc_talk_counts.clear()
		for k: Variant in (talks_var as Dictionary).keys():
			_npc_talk_counts[StringName(str(k))] = int((talks_var as Dictionary)[k])
	var used_var: Variant = data.get("npc_used_entries", [])
	if used_var is Array:
		_npc_used_entries.clear()
		for u: Variant in used_var as Array:
			_npc_used_entries[StringName(str(u))] = true
	var ex_var: Variant = data.get("examine_counts", {})
	if ex_var is Dictionary:
		_examine_counts.clear()
		for ek: Variant in (ex_var as Dictionary).keys():
			_examine_counts[StringName(str(ek))] = int((ex_var as Dictionary)[ek])
	var b_var: Variant = data.get("backlog_entries", [])
	if b_var is Array and is_instance_valid(_ui) and _ui.has_method("restore_backlog_entries"):
		_ui.restore_backlog_entries(b_var as Array)
	_pov_ctrl.hide_pov()
	_set_seated(false)
	_props_ctrl.reset_standing_visual()
	_standing_sprite.play(&"idle_right")
	_player.global_position = Vector2(float(data.get("player_x", 544.0)), float(data.get("player_y", 329.0)))
	snap_camera_to_player()
	if _progress.has_completed(PrologueProgress.STORE_EATEN):
		_anomalies.set_store_customers_visible(_store_area, _pov_ctrl, false)
		if _atmo != null and _atmo.has_method("set_night_stage"):
			_atmo.call("set_night_stage", &"after_2217")
	_progress.progress_changed.emit()
	_release_story()


func save_checkpoint_now() -> void:
	var steps_str: Array[String] = []
	for s: StringName in _progress._completed_steps:
		steps_str.append(String(s))
	var talks_out: Dictionary = {}
	for k: Variant in _npc_talk_counts.keys():
		talks_out[String(k)] = int(_npc_talk_counts[k])
	var used_out: Array[String] = []
	for u: Variant in _npc_used_entries.keys():
		used_out.append(String(u))
	var ex_out: Dictionary = {}
	for ek: Variant in _examine_counts.keys():
		ex_out[String(ek)] = int(_examine_counts[ek])
	var backlog_out: Array = [] if not is_instance_valid(_ui) else _ui.get_backlog_entries()
	CheckpointManager.save_checkpoint({
		"steps": steps_str,
		"flavor": String(_progress.selected_noodle_flavor),
		"receipt_printed": _anomalies.receipt_printed,
		"player_x": _player.global_position.x,
		"player_y": _player.global_position.y,
		"stage_label": _build_stage_label(),
		"clock_str": _get_current_clock_str(),
		"clock_minutes": _clock_minutes,
		"receipt_time_str": _receipt_time_str,
		"wallet_vnd": _progress.wallet_vnd,
		"pour_outcome": String(_progress.pour_outcome),
		"eat_pace": String(_progress.eat_pace),
		"examined_count": _progress.examined_count,
		"npc_talk_counts": talks_out,
		"npc_used_entries": used_out,
		"examine_counts": ex_out,
		"backlog_entries": backlog_out,
	})


func _marker(marker_name: StringName) -> Vector2:
	return _store_area.get_node("NarrativeMarkers/" + String(marker_name)).global_position


func _lock_story() -> void:
	_ui.hide_thought_bark()
	if _router.is_explore():
		_begin_ui_context(SessionInputRouter.InputContext.SCRIPTED)
	else:
		_router.context = SessionInputRouter.InputContext.SCRIPTED
		_player.movement_enabled = false
		_player.velocity = Vector2.ZERO
		_sync_interaction_permission()
	_ui.get_node("RootControl/PhoneButton").disabled = true
	if _ui.has_method("set_objective_visible"):
		_ui.call("set_objective_visible", false)


func _release_story() -> void:
	_presentation = &""
	_pose_note.hide()
	_props_ctrl.set_pour_stream_visible(false)
	_props_ctrl.reset_standing_visual()
	_restore_exploration()
	var pb := _ui.get_node_or_null("RootControl/PhoneButton") as Button
	if pb != null:
		pb.hide()
		pb.disabled = true
	if is_instance_valid(_store_area) and _store_area.area_id == &"store":
		_refresh_store()
	if _ui.has_method("set_objective_visible"):
		_ui.call("set_objective_visible", true)


func _restore_exploration() -> void:
	super._restore_exploration()
	if _router.is_explore() and is_instance_valid(_player) and _player.movement_enabled \
			and not _intro_active and not _eat_active and not _pour_active \
			and (not is_instance_valid(_noodle_picker) or not _noodle_picker.visible):
		if is_instance_valid(_ui) and _ui.has_method("set_objective_visible"):
			_ui.call("set_objective_visible", true)


func _set_seated(seated: bool) -> void:
	_props_ctrl.set_seated(seated)


func _refresh_noodle_cup() -> void:
	_props_ctrl.refresh_cup_and_belongings(_store_area, _progress, _presentation, _fade_purpose)


func _refresh_store() -> void:
	var state: PrologueProgress.NoodleState = _progress.get_noodle_state()
	_refresh_noodle_cup()
	var ready: bool = _progress.has_completed(PrologueProgress.STORE_READY_TO_LEAVE)
	var cooler_npc_vis: bool = _is_world_npc_visible("Furnishings/NpcCoolerCustomer")
	var fresh_npc_vis: bool = _is_world_npc_visible("Furnishings/NpcFreshFoodCustomer")
	_set_action_label("Noodles", "Chọn mì" if state == PrologueProgress.NoodleState.NONE else "Đã chọn mì")
	_set_action_label("Checkout", "Thanh toán" if state == PrologueProgress.NoodleState.UNPAID else "Nói chuyện")
	_set_action_label("HotWater", "Trụng mì" if state == PrologueProgress.NoodleState.PAID else "Trạm nước nóng")
	_set_action_label("StudyDesk", "Ngồi ăn" if state == PrologueProgress.NoodleState.PREPARED else "Bàn học")
	_set_action_label("ExamineBarNpc", "Nói chuyện")
	_set_action_label("ExamineCooler", "Nói chuyện" if cooler_npc_vis else "Tủ nước lạnh")
	_set_action_label("ExamineFreshFood", "Nói chuyện" if fresh_npc_vis else "Tủ đồ ăn nhanh")
	_set_action_label("Exit", "Ra ngoài" if ready else "Kiểm tra cửa")
	if is_instance_valid(_ui) and _ui.has_method("update_objective_text"):
		_ui.call("update_objective_text", int(state), ready)
	if is_instance_valid(_ui) and _ui.has_method("update_phone_state"):
		_ui.update_phone_state(
			int(state),
			_progress.get_flavor_title(),
			_progress.get_flavor_price_text(),
			_anomalies.receipt_printed,
			_get_current_clock_str(),
			_progress.wallet_vnd,
			_receipt_time_str
		)
	if _router.is_explore():
		_feedback.text = ""


func _set_action_label(node_name: String, text: String) -> void:
	var target: Interactable = _store_area.get_node("Interactables/" + node_name)
	target.action_label = text
	if target == _focused_target:
		target.set_focused(true)


func _play_dialogue(sequence_id: StringName, dialogue: DialogueSequence) -> void:
	_active_story_sequence = sequence_id
	if not _sequence.try_start(sequence_id, dialogue):
		_fail_story("Không thể bắt đầu hội thoại cửa hàng.")


func _play_cue(sequence_id: StringName, duration: float) -> void:
	_active_story_sequence = sequence_id
	if not _sequence.try_start_cue(sequence_id, duration):
		_fail_story("Không thể chuyển trạng thái cửa hàng.")


func _on_sequence_started(sequence_id: StringName) -> void:
	_lock_story()
	_pose_elapsed = 0.0
	match sequence_id:
		PrologueSequence.STORE_STUDY, PrologueSequence.STORE_STUDY_POV, PrologueSequence.STORE_HUNGER:
			_presentation = &"study"
		PrologueSequence.STORE_STAND, PrologueSequence.STORE_PACK:
			_presentation = &"stand" if sequence_id == PrologueSequence.STORE_STAND else &"pack"
			_stand_from = Vector2(430.0, 315.0)
			_stand_to = _marker(&"StandAfterHunger")
			_stand_scrape_played = false
			_pack_zip_played = false
			if sequence_id == PrologueSequence.STORE_PACK:
				_phone_table_lit_timer = 0.0
				_pov_ctrl.hide_pov()
			_player.global_position = _stand_from
			_set_seated(false)
			_standing_sprite.position = NoodleStatePresenter.STANDING_SPRITE_POSITION
			_player.play_stand_up()
		PrologueSequence.STORE_PICKUP:
			_presentation = &"pickup"
			_play_sfx(&"cup_pickup", -5.0)
		PrologueSequence.STORE_CHECKOUT:
			_presentation = &"checkout"
		PrologueSequence.STORE_POUR:
			_presentation = &"pour"
			_props_ctrl.set_pour_stream_visible(false)
			_play_sfx(&"cup_lid_open", -9.0)
			var tw_pour_cue := create_tween()
			tw_pour_cue.tween_interval(POUR_LID_DELAY)
			tw_pour_cue.tween_callback(func() -> void:
				if _presentation != &"pour":
					return
				_props_ctrl.set_pour_stream_visible(true)
				var sm_pour: Node = get_node_or_null("/root/SoundManager")
				if sm_pour != null:
					sm_pour.call("start_water_pour")
			)
		PrologueSequence.STORE_EAT:
			_presentation = &"eat"
			_player.global_position = _marker(&"EatSeat")
			_set_seated(true)
			_pov_ctrl.show_pov(&"eat", _progress.selected_noodle_flavor, true)
		PrologueSequence.STORE_DEPARTURE:
			_presentation = &"departure"
	_feedback.text = ""
	_refresh_noodle_cup()


func _on_sequence_dialogue_requested(dialogue: DialogueSequence) -> void:
	_pose_note.hide()
	super._on_sequence_dialogue_requested(dialogue)
	if _ui.is_dialogue_active():
		_feedback.text = ""
	else:
		_fail_story("Không mở được thoại cửa hàng.")


func _on_story_line_changed(line: DialogueLine) -> void:
	if line == null:
		return
	if is_instance_valid(_ui) and _ui.has_method("record_backlog_entry"):
		var spk_label: String = "Lời dẫn" if line.line_type == DialogueLine.LineType.NARRATION else line.speaker
		_ui.record_backlog_entry(_get_current_clock_str(), spk_label, line.text)
	if _active_story_sequence == PrologueSequence.STORE_STUDY_POV and line.line_id == &"store_study_pov_04" and not _intro_rumble_played:
		_intro_rumble_played = true
		_play_sfx(&"stomach_rumble", -13.0, 0.98)
	if _active_story_sequence == PrologueSequence.STORE_STUDY:
		if line.line_id == &"store_study_01":
			_study_writing = false
			set_study_pose(&"sit_frustrated")
		elif line.line_id == &"store_study_02":
			_study_writing = true
			set_study_pose(&"sit_study")
	if line.speaker_id == &"staff":
		_staff_anchor.global_position = _marker(&"StaffPosition") + STAFF_ANCHOR_OFFSET
		_ui.set_dialogue_anchor(_staff_anchor)
	elif line.speaker_id == &"minh":
		_ui.set_dialogue_anchor(_player.get_node("DialogueAnchor"))
	if _active_story_sequence == PrologueSequence.STORE_CHECKOUT:
		if line.line_id == &"store_checkout_03":
			_play_sfx(&"cash_coins", -8.0)
			var tw_rec := create_tween()
			tw_rec.tween_interval(0.24)
			tw_rec.tween_callback(func() -> void:
				_play_sfx(&"receipt_print", -9.0)
			)
	if _active_story_sequence == PrologueSequence.STORE_DEPARTURE and line.line_id == &"store_departure_phone":
		_phone_table_lit_timer = 0.0
		_clock.hide()
		_play_sfx(&"phone_unlock", -5.0)
		_pov_ctrl.set_mode(&"phone_2217", _progress.selected_noodle_flavor)


func _on_sequence_finished(sequence_id: StringName) -> void:
	if _router.exiting or get_tree().paused or _ui.is_dialogue_active() or _sequence.is_running():
		return
	if sequence_id != _active_story_sequence:
		return
	_active_story_sequence = &""
	match sequence_id:
		PrologueSequence.STORE_STUDY:
			_study_writing = false
			_start_fade(&"pov_enter_out", true)
		PrologueSequence.STORE_STUDY_POV:
			_opening_stage = OpeningStage.NONE
			_intro_active = false
			_start_fade(&"pov_exit_out", true)
		PrologueSequence.STORE_HUNGER:
			_play_cue(PrologueSequence.STORE_STAND, STAND_TIME)
		PrologueSequence.STORE_STAND:
			_player.global_position = _stand_to
			_standing_sprite.position = NoodleStatePresenter.STANDING_SPRITE_POSITION
			_standing_sprite.play(&"idle_right")
			_measured_timings["explore_sec"] = _game_clock
			_commit_and_release(PrologueProgress.STORE_INTRO_DONE)
		PrologueSequence.STORE_PICKUP:
			_clock_minutes = maxi(_clock_minutes + 3, 21 * 60 + 40)
			_commit_and_release(PrologueProgress.STORE_NOODLES_TAKEN)
		PrologueSequence.STORE_CHECKOUT:
			_anomalies.receipt_printed = true
			_clock_minutes = maxi(_clock_minutes + 4, 21 * 60 + 48)
			_receipt_time_str = _get_current_clock_str()
			_progress.spend_for_noodle()
			_commit_and_release(PrologueProgress.STORE_PAID)
		PrologueSequence.STORE_POUR:
			var sm_stop: Node = get_node_or_null("/root/SoundManager")
			if sm_stop != null:
				sm_stop.call("stop_water_pour")
			_clock_minutes = maxi(_clock_minutes + (4 if _progress.pour_outcome == &"stopped_once" else 3), 21 * 60 + 52)
			_commit_and_release(PrologueProgress.STORE_PREPARED)
		PrologueSequence.STORE_DEPARTURE:
			_start_fade(&"silence_enter_out", true)
		PrologueSequence.STORE_PACK:
			_player.global_position = _stand_to
			_standing_sprite.position = NoodleStatePresenter.STANDING_SPRITE_POSITION
			_standing_sprite.play(&"idle_right")
			_measured_timings["ready_to_leave_sec"] = _game_clock
			_commit_and_release(PrologueProgress.STORE_READY_TO_LEAVE)


func _commit_and_release(step_id: StringName) -> void:
	if not _progress.complete_step(step_id):
		_fail_story("Sự kiện không khớp tiến trình cửa hàng.")
		return
	_playtest_log.record_phase(step_id, _get_current_clock_str(), _game_clock)
	if step_id in [
			PrologueProgress.STORE_INTRO_DONE,
			PrologueProgress.STORE_NOODLES_TAKEN,
			PrologueProgress.STORE_PAID,
			PrologueProgress.STORE_PREPARED,
			PrologueProgress.STORE_READY_TO_LEAVE,
	]:
		save_checkpoint_now()
	_release_story()


func _start_fade(purpose: StringName, fade_out: bool) -> void:
	_ui.hide_thought_bark()
	_lock_story()
	_fade_purpose = purpose
	if not _transition.fade_in_place(fade_out):
		_fail_story("Không thể chuyển sáng tối trong cửa hàng.")


func _on_story_fade_finished(faded_out: bool) -> void:
	if _router.exiting or get_tree().paused or _transition.is_busy():
		return
	match _fade_purpose:
		&"pov_enter_out":
			if faded_out:
				_pov_ctrl.show_pov(&"study", _progress.selected_noodle_flavor, true)
				_play_sfx(&"page_turn", -7.0)
				_start_fade(&"pov_enter_in", false)
		&"pov_enter_in":
			if not faded_out:
				_fade_purpose = &""
				_play_dialogue(PrologueSequence.STORE_STUDY_POV, study_pov_dialogue)
		&"pov_exit_out":
			if faded_out:
				_pov_ctrl.hide_pov()
				_start_fade(&"pov_exit_in", false)
		&"pov_exit_in":
			if not faded_out:
				_fade_purpose = &""
				_play_cue(PrologueSequence.STORE_STAND, STAND_TIME)
		&"meal_out":
			if faded_out:
				_anomalies.set_store_customers_visible(_store_area, _pov_ctrl, false)
				if _atmo != null and _atmo.has_method("set_night_stage"):
					_atmo.call("set_night_stage", &"after_2217")
				_pov_ctrl.set_mode(&"after_eat", _progress.selected_noodle_flavor)
				_meal_dark_hold_left = MEAL_DARK_HOLD_TIME
		&"meal_in":
			if not faded_out:
				_fade_purpose = &""
				_clock_minutes = 22 * 60 + 17
				if not _progress.complete_step(PrologueProgress.STORE_EATEN):
					_fail_story("Chưa đủ điều kiện kết thúc bữa ăn.")
					return
				_refresh_store()
				_phone_table_lit_timer = PHONE_TABLE_LIT_DELAY
				_play_sfx(&"phone_vibrate", -5.0)
				_play_dialogue(PrologueSequence.STORE_DEPARTURE, departure_dialogue)
		&"silence_enter_out":
			if faded_out:
				_phone_table_lit_timer = 0.0
				_pov_ctrl.hide_pov()
				_start_fade(&"silence_enter_in", false)
		&"silence_enter_in":
			if not faded_out:
				_fade_purpose = &""
				_measured_timings["pack_start_sec"] = _game_clock
				_play_cue(PrologueSequence.STORE_PACK, PACK_TIME)
		&"demo_end_out":
			if faded_out:
				_fade_purpose = &""
				_clock.hide()
				_hook_image.hide()
				_hook_msg.hide()
				_ending_title.text = "THE FOURTH FLOOR"
				_ending_text.text = "22:17 · Hết bản demo cửa hàng"
				_ending_text.show()
				_ending_menu.show()
				_ending.show()
				var rb: Button = _ending_menu.get_node_or_null("Lines/Restart") as Button
				if rb != null:
					rb.grab_focus()


func _on_interaction_requested(target: Interactable) -> void:
	if _router.exiting or get_tree().paused or not _router.is_explore():
		return
	if not _player.movement_enabled or not is_instance_valid(target):
		return
	if target.is_queued_for_deletion() or target != _sensor.get_current_target():
		return
	if not target.can_interact() or _sequence.is_running() or _transition.is_busy():
		return
	if target is TransitionDoor:
		if not target.required_step.is_empty() and not _progress.has_completed(target.required_step):
			_feedback.text = "Minh chưa thể đi tiếp."
			return
		if target.interact():
			request_area_transition(target.destination_area, target.destination_entry)
		return
	if String(target.interaction_id).begins_with("store_examine_"):
		target.flash_prompt()
		if _progress.get_noodle_state() == PrologueProgress.NoodleState.PREPARED:
			_ui.show_thought_bark("Tay đang bưng ly mì nóng, để về bàn ăn trước đã.", _player.get_node("DialogueAnchor"))
			return
		if target.interaction_id == &"store_examine_bar_npc":
			_start_npc_banter(&"bar_student", target)
			return
		if target.interaction_id == &"store_examine_cooler" and _is_world_npc_visible("Furnishings/NpcCoolerCustomer"):
			_start_npc_banter(&"cooler_girl", target)
			return
		if target.interaction_id == &"store_examine_freshfood" and _is_world_npc_visible("Furnishings/NpcFreshFoodCustomer"):
			_start_npc_banter(&"backpack_guy", target)
			return
		_show_store_examine_bark(target.interaction_id)
		return
	var step_id: StringName = &""
	match target.interaction_id:
		&"store_noodles": step_id = PrologueProgress.STORE_NOODLES_TAKEN
		&"store_checkout": step_id = PrologueProgress.STORE_PAID
		&"store_hot_water": step_id = PrologueProgress.STORE_PREPARED
		&"store_desk": step_id = PrologueProgress.STORE_EATEN
		&"store_exit": step_id = PrologueProgress.STORE_EXITED
	if not _progress.can_complete(step_id):
		_feedback.text = ""
		target.flash_prompt()
		if target.interaction_id == &"store_exit" and _progress.get_noodle_state() == PrologueProgress.NoodleState.UNPAID:
			_ui.show_thought_bark("Chưa tính tiền ly mì trên tay mà.", _player.get_node("DialogueAnchor"))
			return
		if target.interaction_id == &"store_checkout":
			_start_npc_banter(&"staff", target)
			return
		_show_store_examine_bark(target.interaction_id)
		return
	if not target.interact():
		return
	_interactions.record()
	match step_id:
		PrologueProgress.STORE_NOODLES_TAKEN:
			_open_noodle_picker()
		PrologueProgress.STORE_PAID:
			_start_checkout_scan()
		PrologueProgress.STORE_PREPARED:
			_start_interactive_pour()
		PrologueProgress.STORE_EATEN:
			_start_interactive_eat()
		PrologueProgress.STORE_EXITED:
			if not _progress.complete_step(PrologueProgress.STORE_EXITED):
				_fail_story("Không thể ghi nhận việc rời cửa hàng.")
				return
			var sm_exit_door: Node = get_node_or_null("/root/SoundManager")
			if sm_exit_door != null:
				sm_exit_door.call("play_door_chime", -10.0, -14.0, 0.05)
			var sm_exit_fade: Node = get_node_or_null("/root/SoundManager")
			if sm_exit_fade != null:
				sm_exit_fade.call("fade_out_store_exit")
			_start_fade(&"demo_end_out", true)


func _on_progress_changed() -> void:
	if is_instance_valid(_store_area) and _store_area.area_id == &"store" and not _router.exiting:
		_refresh_store()


func _is_world_npc_visible(rel_path: String) -> bool:
	if not is_instance_valid(_store_area):
		return false
	var npc: Node = _store_area.get_node_or_null(rel_path)
	return npc is CanvasItem and (npc as CanvasItem).visible


func _start_npc_banter(npc_id: StringName, _target: Interactable) -> void:
	var state: int = int(_progress.get_noodle_state())
	var held_item: StringName = &"noodle_cup" if state in [
		PrologueProgress.NoodleState.UNPAID,
		PrologueProgress.NoodleState.PAID,
		PrologueProgress.NoodleState.PREPARED,
	] else &""
	var talk_cnt: int = int(_npc_talk_counts.get(npc_id, 0))
	var res: Dictionary = _npc_db.query_next_chat(
		npc_id, state, held_item, _progress.selected_noodle_flavor, talk_cnt, _npc_used_entries, _build_action_tags()
	)
	if res.is_empty():
		return
	_npc_talk_counts[npc_id] = talk_cnt + 1
	if not bool(res.get("is_fallback", false)):
		_npc_used_entries[res["entry_id"]] = true

	var anchor_pos: Vector2 = _marker(&"StaffPosition") + STAFF_ANCHOR_OFFSET
	match npc_id:
		&"cooler_girl":
			var c_node: Node2D = _store_area.get_node_or_null("Furnishings/NpcCoolerCustomer") as Node2D
			if is_instance_valid(c_node):
				anchor_pos = c_node.global_position + Vector2(0.0, -56.0)
		&"backpack_guy":
			var f_node: Node2D = _store_area.get_node_or_null("Furnishings/NpcFreshFoodCustomer") as Node2D
			if is_instance_valid(f_node):
				anchor_pos = f_node.global_position + Vector2(0.0, -56.0)
		&"bar_student":
			var b_node: Node2D = _store_area.get_node_or_null("Furnishings/WindowBarCounter/NpcBarStudentBody") as Node2D
			if is_instance_valid(b_node):
				anchor_pos = b_node.global_position + Vector2(0.0, -76.0)

	var p_vis := _player.get_node_or_null("Visuals") as Node2D
	if is_instance_valid(p_vis):
		p_vis.scale.x = 1.0 if anchor_pos.x >= _player.global_position.x else -1.0

	if _atmo != null and _atmo.has_method("set_talking_npc"):
		_atmo.call("set_talking_npc", npc_id)
	_staff_anchor.global_position = anchor_pos
	_ui.set_dialogue_anchor(_staff_anchor)
	var seq := res.get("sequence") as DialogueSequence
	var entry := res.get("entry") as NpcChatEntry
	if not start_dialogue(seq, entry, true):
		if _atmo != null and _atmo.has_method("set_talking_npc"):
			_atmo.call("set_talking_npc", &"")


func _show_store_examine_bark(interaction_id: StringName) -> void:
	var state: int = int(_progress.get_noodle_state())
	var prev: int = int(_examine_counts.get(interaction_id, 0))
	var visit: int = prev + 1
	_examine_counts[interaction_id] = visit
	_progress.examined_count += 1
	_examined_session_total += 1
	if _examined_session_total % 2 == 1 and not _progress.has_completed(PrologueProgress.STORE_EATEN):
		_clock_minutes = mini(_clock_minutes + 1, 21 * 60 + 58)
		_refresh_store()
	var entry: Dictionary = ExamineBarkDatabase.query_entry(
		interaction_id, state, visit, _progress.selected_noodle_flavor
	)
	if entry.is_empty():
		return
	var effect: StringName = entry.get("world_effect", &"")
	_anomalies.apply_world_effect(effect, _atmo)
	var lines_var: Variant = entry.get("lines", [])
	if lines_var is Array and not (lines_var as Array).is_empty():
		var lines: Array = lines_var as Array
		_ui.show_thought_bark(str(lines[prev % lines.size()]), _player.get_node("DialogueAnchor"))


func _start_interactive_eat() -> void:
	_lock_story()
	_presentation = &"eat"
	_pose_elapsed = 0.0
	_eat_active = true
	_eat_bites_done = 0
	_pov_ctrl.reset_eat_anim()
	_eat_start_sec = _game_clock
	_measured_timings["eat_start_sec"] = _game_clock
	_player.global_position = _marker(&"EatSeat")
	_set_seated(true)
	_anomalies.set_store_customers_visible(_store_area, _pov_ctrl, true)
	_pov_ctrl.show_pov(&"eat", _progress.selected_noodle_flavor, true)
	_refresh_noodle_cup()
	_pov_ctrl.set_bite_hint_visible(true)
	if _atmo != null and _atmo.has_method("set_night_stage"):
		_atmo.call("set_night_stage", &"eating")


func _try_start_eat_bite() -> void:
	if not _eat_active or _pov_ctrl.is_bite_playing() or _eat_bites_done >= REQUIRED_EAT_BITES:
		return
	_eat_bites_done += 1
	_pov_ctrl.start_eat_bite(_eat_bites_done)
	_anomalies.handle_eat_bite_departure(_eat_bites_done, _store_area, _pov_ctrl, _atmo)


func _finish_interactive_eat() -> void:
	_eat_active = false
	_pov_ctrl.reset_eat_anim()
	_presentation = &""
	_measured_timings["eat_end_sec"] = _game_clock
	var eat_dur: float = _game_clock - _eat_start_sec
	_progress.eat_pace = &"fast" if eat_dur < 12.0 else &"slow"
	_pov_ctrl.set_bite_hint_visible(false)
	_play_sfx(&"cup_set_down", -4.0)
	_start_fade(&"meal_out", true)


func _open_noodle_picker() -> void:
	_ui.hide_thought_bark()
	if _ui.has_method("set_objective_visible"):
		_ui.call("set_objective_visible", false)
	_begin_ui_context(SessionInputRouter.InputContext.MODAL)
	add_to_group(&"noodle_picker_open")
	_noodle_picker.show()
	_spicy_btn.grab_focus()
	_update_noodle_picker_cursors()


func _on_picker_btn_mouse_entered(btn: Button) -> void:
	if is_instance_valid(_noodle_picker) and _noodle_picker.visible and not btn.has_focus():
		btn.grab_focus()


func _on_picker_btn_focused() -> void:
	_update_noodle_picker_cursors()
	_play_ui_hover()


func _update_noodle_picker_cursors() -> void:
	if is_instance_valid(_spicy_btn):
		_spicy_btn.text = ("▸ " if _spicy_btn.has_focus() else "  ") + "Mì Cay Hải Sản — 18.000đ"
	if is_instance_valid(_chicken_btn):
		_chicken_btn.text = ("▸ " if _chicken_btn.has_focus() else "  ") + "Mì Gà Nấm Thanh — 15.000đ"


func _close_noodle_picker() -> void:
	remove_from_group(&"noodle_picker_open")
	if is_instance_valid(_noodle_picker):
		_noodle_picker.hide()
	_play_sfx(&"ui_cancel", -13.0, 0.94)
	_restore_exploration()
	if _ui.has_method("set_objective_visible"):
		_ui.call("set_objective_visible", true)


func _on_flavor_chosen(flavor: StringName) -> void:
	remove_from_group(&"noodle_picker_open")
	_progress.selected_noodle_flavor = flavor
	_play_sfx(&"ui_select", -11.5, 0.97)
	_noodle_picker.hide()
	_restore_exploration()
	_play_cue(PrologueSequence.STORE_PICKUP, PICKUP_CUE_DURATION)


func _start_checkout_scan() -> void:
	_lock_story()
	_presentation = &"checkout"
	_pos_badge_lbl.text = "POS · Quét %s (%s)" % [_progress.get_flavor_title(), _progress.get_flavor_price_text()]
	_pos_badge.show()
	_play_sfx(&"barcode_beep", -9.0)
	_pos_scan_left = POS_SCAN_DURATION


func _build_dynamic_checkout_dialogue() -> DialogueSequence:
	var base: DialogueSequence = checkout_dialogue
	var cloned := DialogueSequence.new()
	cloned.dialogue_id = base.dialogue_id
	var new_lines: Array[DialogueLine] = []
	for line: DialogueLine in base.lines:
		var nl := line.duplicate() as DialogueLine
		if nl.line_id == &"store_checkout_02":
			nl.text = "%s, %s em nhé." % [_progress.get_flavor_title(), _progress.get_flavor_price_text()]
		new_lines.append(nl)
	cloned.lines = new_lines
	return cloned


func _start_interactive_pour() -> void:
	_lock_story()
	_presentation = &"pour"
	_pose_elapsed = 0.0
	_pour_active = true
	_pour_elapsed = 0.0
	_pour_bar.value = _pour_progress_val * 100.0
	_pour_hud.show()
	if not _lid_opened_this_pour:
		_lid_opened_this_pour = true
		_pour_lid_delay_left = POUR_LID_DELAY
		_pour_stream_started = false
		_props_ctrl.set_pour_stream_visible(false)
		_play_sfx(&"cup_lid_open", -9.0, randf_range(0.98, 1.02))
	else:
		_pour_lid_delay_left = 0.0
		_pour_stream_started = true
		_props_ctrl.set_pour_stream_visible(true)
		var sm: Node = get_node_or_null("/root/SoundManager")
		if sm != null:
			sm.call("start_water_pour")
	_refresh_noodle_cup()


func _process_interactive_pour(delta: float) -> void:
	_pour_elapsed += delta
	var holding: bool = (
		_pour_hold_test_override
		or Input.is_action_pressed("interact")
		or Input.is_action_pressed("dialogue_advance")
		or Input.is_mouse_button_pressed(MOUSE_BUTTON_LEFT)
	)
	if not holding and _pour_elapsed >= POUR_GRACE_TIME:
		_cancel_incomplete_pour()
		return
	if _pour_lid_delay_left > 0.0:
		_pour_lid_delay_left = maxf(0.0, _pour_lid_delay_left - delta)
		if _pour_lid_delay_left <= 0.0 and not _pour_stream_started:
			_pour_stream_started = true
			_props_ctrl.set_pour_stream_visible(true)
			var sm_start: Node = get_node_or_null("/root/SoundManager")
			if sm_start != null:
				sm_start.call("start_water_pour")
		return
	if holding and _pour_stream_started:
		_pour_progress_val = minf(1.0, _pour_progress_val + delta / POUR_HOLD_TIME)
		_pour_bar.value = _pour_progress_val * 100.0
		var sm: Node = get_node_or_null("/root/SoundManager")
		if sm != null:
			sm.call("set_water_pour_progress", _pour_progress_val)
	if _pour_progress_val >= 1.0:
		_pour_active = false
		_lid_opened_this_pour = false
		_pour_stream_started = false
		_pour_lid_delay_left = 0.0
		_pour_hud.hide()
		_props_ctrl.set_pour_stream_visible(false)
		_pour_progress_val = 0.0
		var sm_done: Node = get_node_or_null("/root/SoundManager")
		if sm_done != null:
			sm_done.call("stop_water_pour")
		_clock_minutes = maxi(_clock_minutes + (4 if _progress.pour_outcome == &"stopped_once" else 3), 21 * 60 + 52)
		_commit_and_release(PrologueProgress.STORE_PREPARED)


func _cancel_incomplete_pour() -> void:
	_progress.pour_outcome = &"stopped_once"
	_pour_active = false
	_pour_stream_started = false
	_pour_lid_delay_left = 0.0
	_pour_hud.hide()
	_props_ctrl.set_pour_stream_visible(false)
	var sm: Node = get_node_or_null("/root/SoundManager")
	if sm != null:
		sm.call("stop_water_pour")
	_play_sfx(&"interact_fail", -5.0)
	_release_story()
	_ui.show_thought_bark("Chưa đủ nước sôi... giữ E thêm chút nữa.", _player.get_node("DialogueAnchor"))


func _restart_story() -> void:
	if _router.exiting:
		return
	_router.exiting = true
	_opening_stage = OpeningStage.NONE
	_intro_active = false
	_intro_pen_started = false
	_transition.set_manual_blackout(0.0)
	if is_instance_valid(_opening_curtain):
		_opening_curtain.color.a = 0.0
		_opening_curtain.hide()
	if is_instance_valid(_ui) and _ui.has_method("force_close_dialogue"):
		_ui.force_close_dialogue()
	CheckpointManager.clear_checkpoint()
	_eat_active = false
	_pov_ctrl.reset_eat_anim()
	_clock_minutes = 21 * 60 + 34
	_clock_idle_accum = 0.0
	_receipt_time_str = "21:48"
	_examined_session_total = 0
	_pour_active = false
	_pour_elapsed = 0.0
	_pour_progress_val = 0.0
	_lid_opened_this_pour = false
	_pour_lid_delay_left = 0.0
	_pour_stream_started = false
	_pack_zip_played = false
	_pos_scan_left = 0.0
	if is_instance_valid(_noodle_picker):
		_noodle_picker.hide()
	if is_instance_valid(_pour_hud):
		_pour_hud.hide()
	if is_instance_valid(_pos_badge):
		_pos_badge.hide()
	_meal_dark_hold_left = 0.0
	_phone_table_lit_timer = 0.0
	_examine_counts.clear()
	_npc_talk_counts.clear()
	_npc_used_entries.clear()
	_anomalies.reset()
	_ui.hide_thought_bark()
	_pov_ctrl.hide_pov()
	var sm_rst: Node = get_node_or_null("/root/SoundManager")
	if sm_rst != null:
		sm_rst.call("stop_water_pour")
		sm_rst.call("stop_pen_write", 0.15)
	_sequence.cancel()
	_transition.cancel()
	_pause_menu.shutdown()
	get_tree().paused = false
	process_mode = Node.PROCESS_MODE_DISABLED
	if not replay_requested.get_connections().is_empty():
		replay_requested.emit()
		return
	get_tree().call_deferred("change_scene_to_file", STORY_PATH)


func _fail_story(reason: String) -> void:
	_active_story_sequence = &""
	_fade_purpose = &""
	_eat_active = false
	_sequence.cancel()
	_transition.cancel()
	_lock_story()
	_hook_image.hide()
	_hook_msg.hide()
	_ending_menu.show()
	_ending_title.text = "Chưa thể tiếp tục phân cảnh"
	_ending_text.text = reason + "\nChơi lại hoặc nhấn Esc để về tiêu đề."
	_ending_text.show()
	_ending.show()


func _on_title_requested() -> void:
	if not _router.exiting:
		if _progress.has_completed(PrologueProgress.STORE_EXITED):
			CheckpointManager.clear_checkpoint()
		elif _progress.has_completed(PrologueProgress.STORE_INTRO_DONE):
			save_checkpoint_now()
	super._on_title_requested()


func _exit_tree() -> void:
	var sm_exit: Node = get_node_or_null("/root/SoundManager")
	if sm_exit != null:
		sm_exit.call("stop_pen_write", 0.05)
		sm_exit.call("stop_all_ambience")


func _play_sfx(sfx_name: StringName, volume_db: float = -4.0, pitch: float = 1.0) -> void:
	var sm: Node = get_node_or_null("/root/SoundManager")
	if sm != null:
		sm.call("play_sfx", sfx_name, volume_db, pitch)


func _play_ui_hover() -> void:
	var sm: Node = get_node_or_null("/root/SoundManager")
	if sm != null:
		sm.call("play_ui_hover")
