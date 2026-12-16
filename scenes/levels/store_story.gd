class_name StoreStoryDirector
extends StoreSessionBase
## Orchestrates the convenience store narrative beat by beat via dedicated POV, prop, and anomaly controllers.

const STORY_PATH: String = "res://scenes/levels/store_story.tscn"
const STAND_TIME: float = 0.68
const PACK_TIME: float = 1.65
const POUR_LID_DELAY: float = 0.42
const POUR_HOLD_TIME: float = 1.75
const POUR_GRACE_TIME: float = 0.14
const MEAL_DARK_HOLD_TIME: float = 1.50
const PHONE_TABLE_LIT_DELAY: float = 0.55
const POS_SCAN_DURATION: float = 0.50
const TRASH_TOSS_DURATION: float = 1.05
const STAND_UP_TARGET_OFFSET: Vector2 = Vector2(-46.0, 14.0)
const STAFF_ANCHOR_OFFSET: Vector2 = Vector2(0.0, -108.0)

enum OpeningStage {
	NONE, PRE_BLACK, NARRATION, BLACK_PEN, FADE_IN_POV, WRITING_HOLD,
	PEN_STOP_PAUSE, MINH_DIALOGUE, HUNGER_PAUSE, HUNGER_DIALOGUE,
}

enum EatStage {
	NONE,
	START_HOLD,
	INHALE,
	DLG_01,
	BITE_1,
	DLG_02,
	PAUSE_BEFORE_E1,
	WAIT_E1,
	BITE_2,
	DLG_03,
	DLG_04,
	WAIT_E2,
	BITE_3,
	DLG_05,
	FF_DEPART_WAIT,
	FF_DEPART_FADE,
	CL_POS1_SETTLE,
	WAIT_E3,
	BITE_4,
	DLG_06,
	DLG_07,
	CL_DEPART_FADE,
	POST_CL_HOLD,
}

@export var opening_narration_dialogue: DialogueSequence
@export var study_writing_dialogue: DialogueSequence
@export var study_pov_dialogue: DialogueSequence
@export var hunger_dialogue: DialogueSequence
@export var checkout_dialogue: DialogueSequence
@export var departure_dialogue: DialogueSequence

const OPEN_PRE_BLACK: float = 3.00
const OPEN_QUIET_AMB_START: float = 1.60
const OPEN_POST_NARR_BLACK: float = 0.55
const OPEN_PEN_ON_BLACK: float = 1.50
const OPEN_FADE_IN_DUR: float = 4.00
const OPEN_PEN_STOP_PAUSE: float = 0.90
const OPEN_HUNGER_RUMBLE_AT: float = 1.80
const OPEN_HUNGER_WAIT_TOTAL: float = 3.10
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
var _intro_quiet_amb_started: bool = false
var _intro_ambience_started: bool = false
var _intro_writing_phase: int = 0
var _intro_skip_hold: float = 0.0
var _eat_elapsed: float = 0.0
var _eat_stage: EatStage = EatStage.NONE
var _eat_stage_t: float = 0.0
var _eat_flags: Dictionary = {}
var _examined_session_total: int = 0
var _clock_minutes: int = 21 * 60 + 34
var _clock_idle_accum: float = 0.0
var _receipt_time_str: String = "21:48"
var _eat_start_sec: float = 0.0
var _meal_dark_hold_left: float = 0.0
var _post_eat_phone_wait_left: float = 0.0
var _phone_table_lit_timer: float = 0.0
var _examine_counts: Dictionary[StringName, int] = {}
var _npc_talk_counts: Dictionary = {}
var _npc_used_entries: Dictionary = {}
var _pending_npc_banter: Dictionary = {}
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
var _trash_toss_active: bool = false
var _trash_toss_t: float = 0.0
var _trash_toss_sfx_played: bool = false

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
	if study_writing_dialogue == null:
		study_writing_dialogue = load("res://data/dialogues/store_study_writing.tres") as DialogueSequence
	for dialogue: DialogueSequence in [
			opening_narration_dialogue, study_writing_dialogue, study_pov_dialogue, hunger_dialogue, checkout_dialogue, departure_dialogue]:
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
	var dt_init: Node = get_node_or_null("/root/DevTools")
	if dt_init != null:
		if dt_init.has_method("register_story"):
			dt_init.call("register_story", self)
		if bool(dt_init.call("is_dev_enabled")):
			var ov_script: Script = load("res://scripts/dev/dev_debug_overlay.gd") as Script
			if ov_script != null:
				var ov_node: Node2D = ov_script.new() as Node2D
				if ov_node != null:
					ov_node.name = "DevDebugOverlay"
					_store_area.add_child(ov_node)
					ov_node.call("bind", _store_area, _player)
	_measured_timings["start_sec"] = _game_clock
	_begin_opening_timeline()


func _unhandled_input(event: InputEvent) -> void:
	var dt_in: Node = get_node_or_null("/root/DevTools")
	if dt_in != null and (bool(dt_in.call("is_capturing_keyboard")) or bool(dt_in.call("is_frozen"))):
		return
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
		if not event.is_echo():
			if event.is_action_pressed("interact") and is_waiting_eat_bite():
				get_viewport().set_input_as_handled()
				trigger_eat_bite_input()
			elif event.is_action_pressed("interact") or event.is_action_pressed("dialogue_advance"):
				get_viewport().set_input_as_handled()
		return
	super._unhandled_input(event)


func _process(delta: float) -> void:
	var dt_proc: Node = get_node_or_null("/root/DevTools")
	if dt_proc != null and bool(dt_proc.call("is_frozen")):
		return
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
	if _post_eat_phone_wait_left > 0.0 and _presentation == &"departure":
		_post_eat_phone_wait_left = maxf(0.0, _post_eat_phone_wait_left - delta)
		if _post_eat_phone_wait_left <= 0.0:
			_phone_table_lit_timer = _dt_time(&"eat_phone_pickup", PHONE_TABLE_LIT_DELAY)
			_play_sfx(&"phone_vibrate", -5.0)
			_pov_ctrl.set_mode(&"after_eat_phone_lit", _progress.selected_noodle_flavor)
	if _phone_table_lit_timer > 0.0 and _pov_ctrl.mode == &"after_eat_phone_lit":
		_phone_table_lit_timer = maxf(0.0, _phone_table_lit_timer - delta)
		if _phone_table_lit_timer <= 0.0:
			_play_dialogue(PrologueSequence.STORE_DEPARTURE, departure_dialogue)
	if _presentation == &"study":
		_props_ctrl.update_writing_pose(_study_writing, _pose_elapsed)
	_pov_ctrl.process_ambient(_pose_elapsed, _study_writing)
	if _eat_active:
		_process_eat_timeline(delta)
	if _pos_scan_left > 0.0:
		_pos_scan_left = maxf(0.0, _pos_scan_left - delta)
		if _pos_scan_left <= 0.0:
			_pos_badge.hide()
			_play_dialogue(PrologueSequence.STORE_CHECKOUT, _build_dynamic_checkout_dialogue())
	if _pour_active:
		_process_interactive_pour(delta)
	if _trash_toss_active:
		_process_trash_toss(delta)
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
	_opening_stage = OpeningStage.PRE_BLACK
	_intro_active = true
	_intro_elapsed = 0.0
	_intro_stage_t = 0.0
	_intro_pen_started = false
	_intro_page_played = false
	_intro_rumble_played = false
	_intro_quiet_amb_started = false
	_intro_ambience_started = false
	_intro_writing_phase = 0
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
	_router.context = SessionInputRouter.InputContext.SCRIPTED


func can_skip_opening() -> bool:
	var gs: Node = get_node_or_null("/root/GameSettings")
	return gs != null and bool(gs.get("seen_opening_intro"))


func _mark_opening_seen() -> void:
	var gs: Node = get_node_or_null("/root/GameSettings")
	if gs != null and not bool(gs.get("seen_opening_intro")):
		gs.set("seen_opening_intro", true)
		gs.call("save_settings")


func _process_opening_timeline(delta: float) -> void:
	if get_tree().paused:
		return
	_intro_elapsed += delta
	_intro_stage_t += delta
	if can_skip_opening():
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
	else:
		_intro_skip_hold = 0.0

	match _opening_stage:
		OpeningStage.PRE_BLACK:
			if is_instance_valid(_opening_curtain):
				_opening_curtain.color.a = 1.0
				_opening_curtain.show()
			if not _intro_quiet_amb_started and _intro_stage_t >= OPEN_QUIET_AMB_START:
				_intro_quiet_amb_started = true
				var sm_q: Node = get_node_or_null("/root/SoundManager")
				if sm_q != null and sm_q.has_method("start_opening_quiet_ambience"):
					sm_q.call("start_opening_quiet_ambience", 1.4)
			if _intro_stage_t >= _dt_time(&"open_pre_black", OPEN_PRE_BLACK):
				_measured_timings["pre_black_end_sec"] = _game_clock
				_opening_stage = OpeningStage.NARRATION
				_intro_stage_t = 0.0
				_router.context = SessionInputRouter.InputContext.DIALOGUE
				if not _ui.show_dialogue(opening_narration_dialogue):
					_fail_story("Không thể phát lời dẫn mở đầu.")
		OpeningStage.BLACK_PEN:
			if is_instance_valid(_opening_curtain):
				_opening_curtain.color.a = 1.0
				_opening_curtain.show()
			var post_narr_t: float = _dt_time(&"open_post_narr_black", OPEN_POST_NARR_BLACK)
			var pen_black_t: float = _dt_time(&"open_pen_on_black", OPEN_PEN_ON_BLACK)
			if _intro_stage_t >= post_narr_t:
				_study_writing = true
				if not _intro_pen_started:
					_intro_pen_started = true
					_measured_timings["pen_black_start_sec"] = _game_clock
					var sm_pen: Node = get_node_or_null("/root/SoundManager")
					if sm_pen != null:
						sm_pen.call("start_pen_write", -18.0, 0.85)
				if not _intro_ambience_started:
					_intro_ambience_started = true
					var sm_amb: Node = get_node_or_null("/root/SoundManager")
					if sm_amb != null:
						sm_amb.call("start_store_ambience", 2.6)
			if _intro_stage_t >= post_narr_t + pen_black_t:
				_measured_timings["pen_black_end_sec"] = _game_clock
				_opening_stage = OpeningStage.FADE_IN_POV
				_intro_stage_t = 0.0
		OpeningStage.FADE_IN_POV:
			_study_writing = true
			var fade_dur: float = maxf(0.1, _dt_time(&"open_fade_in", OPEN_FADE_IN_DUR))
			var frac: float = clampf(_intro_stage_t / fade_dur, 0.0, 1.0)
			var smooth_s: float = frac * frac * frac * (frac * (frac * 6.0 - 15.0) + 10.0)
			if is_instance_valid(_opening_curtain):
				_opening_curtain.color.a = clampf(1.0 - smooth_s, 0.0, 1.0)
				_opening_curtain.visible = _opening_curtain.color.a > 0.004
			if _intro_stage_t >= fade_dur:
				if is_instance_valid(_opening_curtain):
					_opening_curtain.color.a = 0.0
					_opening_curtain.hide()
				_measured_timings["fade_in_end_sec"] = _game_clock
				_opening_stage = OpeningStage.WRITING_HOLD
				_intro_stage_t = 0.0
				_intro_writing_phase = 0
				_intro_page_played = false
				_router.context = SessionInputRouter.InputContext.DIALOGUE
				if not _ui.show_dialogue(study_writing_dialogue):
					_fail_story("Không thể phát thoại viết bài.")
		OpeningStage.WRITING_HOLD:
			var sm_w: Node = get_node_or_null("/root/SoundManager")
			if _intro_writing_phase == 0 and _intro_stage_t >= 3.50:
				_intro_writing_phase = 1
				_study_writing = false
				if sm_w != null:
					sm_w.call("stop_pen_write", 0.20)
			elif _intro_writing_phase == 1 and _intro_stage_t >= 5.50:
				_intro_writing_phase = 2
				_study_writing = true
				if sm_w != null:
					sm_w.call("start_pen_write", -18.5, 0.25)
			elif _intro_writing_phase == 2 and _intro_stage_t >= 8.00:
				_intro_writing_phase = 3
				_study_writing = false
				if sm_w != null:
					sm_w.call("stop_pen_write", 0.18)
			if not _intro_page_played and _intro_stage_t >= 8.15:
				_intro_page_played = true
				_play_sfx(&"page_turn", -13.0)
			if _intro_writing_phase == 3 and _intro_stage_t >= 9.60:
				_intro_writing_phase = 4
				_study_writing = true
				if sm_w != null:
					sm_w.call("start_pen_write", -18.0, 0.25)
		OpeningStage.PEN_STOP_PAUSE:
			if _intro_stage_t >= _dt_time(&"open_pen_stop", OPEN_PEN_STOP_PAUSE):
				_measured_timings["pen_stop_end_sec"] = _game_clock
				_opening_stage = OpeningStage.MINH_DIALOGUE
				_intro_stage_t = 0.0
				_router.context = SessionInputRouter.InputContext.DIALOGUE
				if not _ui.show_dialogue(study_pov_dialogue):
					_fail_story("Không thể phát suy nghĩ bàn học.")
		OpeningStage.HUNGER_PAUSE:
			if not _intro_rumble_played and _intro_stage_t >= _dt_time(&"open_hunger_rumble", OPEN_HUNGER_RUMBLE_AT):
				_intro_rumble_played = true
				_measured_timings["hunger_rumble_sec"] = _game_clock
				_play_sfx(&"stomach_rumble", -13.0, 0.98)
			if _intro_stage_t >= _dt_time(&"open_hunger_total", OPEN_HUNGER_WAIT_TOTAL):
				_opening_stage = OpeningStage.HUNGER_DIALOGUE
				_intro_stage_t = 0.0
				_router.context = SessionInputRouter.InputContext.DIALOGUE
				if not _ui.show_dialogue(hunger_dialogue):
					_fail_story("Không thể phát nhịp đói.")


func skip_opening_intro() -> void:
	if not _intro_active and _opening_stage == OpeningStage.NONE:
		return
	if is_instance_valid(_ui) and _ui.has_method("record_backlog_entry"):
		for seq: DialogueSequence in [opening_narration_dialogue, study_writing_dialogue, study_pov_dialogue, hunger_dialogue]:
			if seq == null:
				continue
			for ln: DialogueLine in seq.lines:
				var spk_lbl: String = "Lời dẫn" if ln.line_type == DialogueLine.LineType.NARRATION else ln.speaker
				_ui.record_backlog_entry(_get_current_clock_str(), spk_lbl, ln.text)
	_opening_stage = OpeningStage.NONE
	_intro_active = false
	_study_writing = false
	_mark_opening_seen()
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
	_play_cue(PrologueSequence.STORE_STAND, _dt_time(&"stand_time", STAND_TIME))


func get_opening_stage() -> int:
	return int(_opening_stage)


func get_opening_elapsed() -> float:
	return _intro_elapsed


func is_opening_timeline_active() -> bool:
	return _intro_active


func _dt_time(key: StringName, fallback: float) -> float:
	var dt: Node = get_node_or_null("/root/DevTools")
	if dt != null and dt.has_method("get_timing"):
		return float(dt.call("get_timing", key, fallback))
	return fallback


func is_waiting_eat_bite() -> bool:
	return _eat_active and _eat_stage in [EatStage.WAIT_E1, EatStage.WAIT_E2, EatStage.WAIT_E3]


func get_eat_stage() -> int:
	return int(_eat_stage)


func get_eat_stage_name() -> String:
	return str(EatStage.keys()[int(_eat_stage)]) if int(_eat_stage) < EatStage.keys().size() else "UNKNOWN"


func trigger_eat_bite_input() -> bool:
	if not is_waiting_eat_bite():
		return false
	_pov_ctrl.set_bite_hint_visible(false)
	match _eat_stage:
		EatStage.WAIT_E1:
			_enter_eat_stage(EatStage.BITE_2)
			_trigger_auto_eat_bite(2)
		EatStage.WAIT_E2:
			_enter_eat_stage(EatStage.BITE_3)
			_trigger_auto_eat_bite(3)
		EatStage.WAIT_E3:
			_enter_eat_stage(EatStage.BITE_4)
			_trigger_auto_eat_bite(4)
	return true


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
	if _progress.has_completed(PrologueProgress.STORE_TRASH_DISPOSED):
		return "%s — Chuẩn bị ra về" % clk
	if _progress.has_completed(PrologueProgress.STORE_TRASH_TAKEN):
		return "%s — Đang cầm ly mì & lon nước" % clk
	if _progress.has_completed(PrologueProgress.STORE_READY_TO_LEAVE):
		return "%s — Sau khi ăn mì" % clk
	match _progress.get_noodle_state():
		PrologueProgress.NoodleState.UNPAID: return "%s — Đã chọn mì" % clk
		PrologueProgress.NoodleState.PAID: return "%s — Đã thanh toán" % clk
		PrologueProgress.NoodleState.PREPARED: return "%s — Đã trụng mì" % clk
		PrologueProgress.NoodleState.EATEN: return "%s — Đang thu đồ" % clk
		_: return "%s — Đang xem quanh cửa hàng" % clk


func _on_dialogue_finished(dialogue_id: StringName) -> void:
	if _opening_stage == OpeningStage.NARRATION and dialogue_id == &"store_opening_narration":
		_measured_timings["narr_end_sec"] = _game_clock
		_opening_stage = OpeningStage.BLACK_PEN
		_intro_stage_t = 0.0
		_router.context = SessionInputRouter.InputContext.SCRIPTED
		return
	if _opening_stage == OpeningStage.WRITING_HOLD and dialogue_id == &"store_study_writing":
		_measured_timings["writing_end_sec"] = _game_clock
		_study_writing = false
		var sm_pen_stop: Node = get_node_or_null("/root/SoundManager")
		if sm_pen_stop != null:
			sm_pen_stop.call("stop_pen_write", 0.30)
		_opening_stage = OpeningStage.PEN_STOP_PAUSE
		_intro_stage_t = 0.0
		_router.context = SessionInputRouter.InputContext.SCRIPTED
		return
	if _opening_stage == OpeningStage.MINH_DIALOGUE and dialogue_id == &"store_study_pov":
		_measured_timings["thoughts_end_sec"] = _game_clock
		_opening_stage = OpeningStage.HUNGER_PAUSE
		_intro_stage_t = 0.0
		_intro_rumble_played = false
		_router.context = SessionInputRouter.InputContext.SCRIPTED
		return
	if _opening_stage == OpeningStage.HUNGER_DIALOGUE and dialogue_id == &"store_hunger":
		_measured_timings["hunger_dialogue_end_sec"] = _game_clock
		_opening_stage = OpeningStage.NONE
		_intro_active = false
		_mark_opening_seen()
		_start_fade(&"pov_exit_out", true)
		return
	if _eat_active:
		_on_eat_dialogue_finished(dialogue_id)
		_router.context = SessionInputRouter.InputContext.SCRIPTED
		return
	if _active_story_sequence == &"eat_v9_08_seq" and dialogue_id == &"eat_v9_08_seq":
		_active_story_sequence = &""
		_measured_timings["eat_v9_08_end_sec"] = _game_clock
		_post_eat_phone_wait_left = _dt_time(&"eat_phone_wait", 1.80)
		return
	if _active_story_sequence == PrologueSequence.STORE_PICKUP and dialogue_id == &"store_noodle_pick":
		_active_story_sequence = &""
		_clock_minutes = maxi(_clock_minutes + 3, 21 * 60 + 40)
		_commit_and_release(PrologueProgress.STORE_NOODLES_TAKEN)
		return
	if _active_story_sequence == &"store_pour_done" and dialogue_id == &"store_pour_done":
		_active_story_sequence = &""
		_clock_minutes = maxi(_clock_minutes + (4 if _progress.pour_outcome == &"stopped_once" else 3), 21 * 60 + 52)
		_commit_and_release(PrologueProgress.STORE_PREPARED)
		return
	if _active_story_sequence == &"store_pack_thought" and dialogue_id == &"store_pack_thought":
		_active_story_sequence = &""
		_measured_timings["ready_to_leave_sec"] = _game_clock
		_commit_and_release(PrologueProgress.STORE_READY_TO_LEAVE)
		return
	if _active_story_sequence == &"store_trash_pick" and dialogue_id == &"store_trash_pick":
		_active_story_sequence = &""
		save_checkpoint_now()
		_release_story()
		return
	if _active_story_sequence == &"store_trash_done" and dialogue_id == &"store_trash_done":
		_active_story_sequence = &""
		_commit_and_release(PrologueProgress.STORE_TRASH_DISPOSED)
		return
	if _active_story_sequence == &"store_exit_thought" and dialogue_id == &"store_exit_thought":
		_active_story_sequence = &""
		_finish_store_exit_fade()
		return
	if not _pending_npc_banter.is_empty() and dialogue_id == _pending_npc_banter.get("entry_id", &""):
		var pending: Dictionary = _pending_npc_banter.duplicate()
		_pending_npc_banter.clear()
		var dlg_box: Node = _ui.get_node_or_null("RootControl/DialogueLayer/DialogueBox")
		var was_cancelled: bool = (
			is_instance_valid(dlg_box)
			and dlg_box.has_method("was_last_dialogue_cancelled")
			and bool(dlg_box.call("was_last_dialogue_cancelled"))
		)
		if not was_cancelled:
			var p_npc: StringName = pending["npc_id"]
			_npc_talk_counts[p_npc] = int(_npc_talk_counts.get(p_npc, 0)) + 1
			if not bool(pending.get("is_fallback", false)):
				_npc_used_entries[pending["entry_id"]] = true
	super._on_dialogue_finished(dialogue_id)
	if not _ui.is_dialogue_active() and _atmo != null and _atmo.has_method("set_talking_npc"):
		_atmo.call("set_talking_npc", &"")


func apply_checkpoint(data: Dictionary) -> void:
	if data.is_empty():
		return
	_opening_stage = OpeningStage.NONE
	_intro_active = false
	_intro_pen_started = false
	_intro_quiet_amb_started = false
	_intro_writing_phase = 0
	_mark_opening_seen()
	_eat_active = false
	_eat_stage = EatStage.NONE
	_eat_stage_t = 0.0
	_eat_active = false
	_eat_stage = EatStage.NONE
	_eat_stage_t = 0.0
	_eat_elapsed = 0.0
	_eat_flags.clear()
	_post_eat_phone_wait_left = 0.0
	_trash_toss_active = false
	_trash_toss_t = 0.0
	_trash_toss_sfx_played = false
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
	_pending_npc_banter.clear()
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
	_props_ctrl.set_trash_toss_frame(false, 0)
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


func _sync_interaction_permission() -> void:
	super._sync_interaction_permission()
	if _eat_active or _intro_active or _pour_active or _trash_toss_active:
		_sensor.interaction_enabled = false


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
	var trash_taken: bool = _progress.has_completed(PrologueProgress.STORE_TRASH_TAKEN)
	var trash_disposed: bool = _progress.has_completed(PrologueProgress.STORE_TRASH_DISPOSED)
	var cooler_npc_vis: bool = _is_world_npc_visible("Furnishings/NpcCoolerCustomer")
	var fresh_npc_vis: bool = _is_world_npc_visible("Furnishings/NpcFreshFoodCustomer")
	_set_action_label("Noodles", "Chọn mì" if state == PrologueProgress.NoodleState.NONE else "Đã chọn mì")
	_set_action_label("Checkout", "Thanh toán" if state == PrologueProgress.NoodleState.UNPAID else "Nói chuyện")
	_set_action_label("HotWater", "Trụng mì" if state == PrologueProgress.NoodleState.PAID else "Trạm nước nóng")
	var desk_label: String = "Bàn học"
	if state == PrologueProgress.NoodleState.PREPARED:
		desk_label = "Ngồi ăn"
	elif ready and not trash_taken:
		desk_label = "Dọn rác"
	_set_action_label("StudyDesk", desk_label)
	_set_action_label("ExamineTrash", "Bỏ rác" if (trash_taken and not trash_disposed) else "Thùng phân loại")
	_set_action_label("ExamineBarNpc", "Nói chuyện")
	_set_action_label("ExamineCooler", "Nói chuyện" if cooler_npc_vis else "Tủ nước lạnh")
	_set_action_label("ExamineFreshFood", "Nói chuyện" if fresh_npc_vis else "Tủ đồ ăn nhanh")
	_set_action_label("Exit", "Ra ngoài" if trash_disposed else "Kiểm tra cửa")
	if is_instance_valid(_ui) and _ui.has_method("update_objective_text"):
		_ui.call("update_objective_text", int(state), ready, trash_taken, trash_disposed)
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
		PrologueSequence.STORE_STUDY_POV, PrologueSequence.STORE_HUNGER:
			_presentation = &"study"
		PrologueSequence.STORE_STAND, PrologueSequence.STORE_PACK:
			_presentation = &"stand" if sequence_id == PrologueSequence.STORE_STAND else &"pack"
			_stand_from = Vector2(430.0, 315.0)
			_stand_to = _marker(&"StandAfterHunger")
			_stand_scrape_played = false
			_pack_zip_played = false
			if sequence_id == PrologueSequence.STORE_PACK:
				_phone_table_lit_timer = 0.0
				_post_eat_phone_wait_left = 0.0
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
		PrologueSequence.STORE_STUDY_POV:
			_opening_stage = OpeningStage.NONE
			_intro_active = false
			_start_fade(&"pov_exit_out", true)
		PrologueSequence.STORE_HUNGER:
			_play_cue(PrologueSequence.STORE_STAND, _dt_time(&"stand_time", STAND_TIME))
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
			_measured_timings["eat_end_sec"] = _game_clock
			_start_fade(&"silence_enter_out", true)
		PrologueSequence.STORE_PACK:
			_player.global_position = _stand_to
			_standing_sprite.position = NoodleStatePresenter.STANDING_SPRITE_POSITION
			_standing_sprite.play(&"idle_right")
			_play_auto_dialogue_now(&"store_pack_thought", _build_single_thought_seq(
				&"store_pack_thought", &"store_pack_01", "Vở, bút, điện thoại… đủ rồi.", 0.12, 0.92, 0.25
			))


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
			PrologueProgress.STORE_TRASH_TAKEN,
			PrologueProgress.STORE_TRASH_DISPOSED,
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
				_play_cue(PrologueSequence.STORE_STAND, _dt_time(&"stand_time", STAND_TIME))
		&"meal_out":
			if faded_out:
				_anomalies.set_store_customers_visible(_store_area, _pov_ctrl, false)
				if _atmo != null and _atmo.has_method("set_night_stage"):
					_atmo.call("set_night_stage", &"after_2217")
				_pov_ctrl.set_mode(&"after_eat", _progress.selected_noodle_flavor)
				_meal_dark_hold_left = _dt_time(&"eat_dark_hold", MEAL_DARK_HOLD_TIME)
		&"meal_in":
			if not faded_out:
				_fade_purpose = &""
				_presentation = &"departure"
				_clock_minutes = 22 * 60 + 17
				if not _progress.complete_step(PrologueProgress.STORE_EATEN):
					_fail_story("Chưa đủ điều kiện kết thúc bữa ăn.")
					return
				_refresh_store()
				_post_eat_phone_wait_left = 0.0
				_phone_table_lit_timer = 0.0
				_play_auto_dialogue_now(&"eat_v9_08_seq", _build_single_thought_seq(
					&"eat_v9_08_seq", &"eat_v9_08", "No quá.", 0.25, 0.88, 0.45
				))
		&"silence_enter_out":
			if faded_out:
				_phone_table_lit_timer = 0.0
				_post_eat_phone_wait_left = 0.0
				_pov_ctrl.hide_pov()
				_start_fade(&"silence_enter_in", false)
		&"silence_enter_in":
			if not faded_out:
				_fade_purpose = &""
				_measured_timings["pack_start_sec"] = _game_clock
				_play_cue(PrologueSequence.STORE_PACK, _dt_time(&"pack_time", PACK_TIME))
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
	if _eat_active or _intro_active or _pour_active or _trash_toss_active:
		return
	if not _player.movement_enabled or not is_instance_valid(target):
		return
	if target.is_queued_for_deletion() or target != _sensor.get_current_target():
		return
	if not target.can_interact() or _sequence.is_running() or _transition.is_busy():
		return
	if target is TransitionDoor:
		if not target.required_step.is_empty() and not _progress.has_completed(target.required_step):
			_feedback.text = ""
			return
		if target.interact():
			request_area_transition(target.destination_area, target.destination_entry)
		return
	if String(target.interaction_id).begins_with("store_examine_"):
		target.flash_prompt()
		if _progress.get_noodle_state() == PrologueProgress.NoodleState.PREPARED:
			_ui.show_thought_bark("Lại chỗ bàn học ngồi ăn thôi.", _player.get_node("DialogueAnchor"), -1.0, &"bark_block_hot_noodle", "Minh (vật thể)")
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
		if target.interaction_id == &"store_examine_trash" and _progress.can_complete(PrologueProgress.STORE_TRASH_DISPOSED):
			if not target.interact():
				return
			_interactions.record()
			_start_trash_toss()
			return
		_show_store_examine_bark(target.interaction_id)
		return
	var step_id: StringName = &""
	match target.interaction_id:
		&"store_noodles": step_id = PrologueProgress.STORE_NOODLES_TAKEN
		&"store_checkout": step_id = PrologueProgress.STORE_PAID
		&"store_hot_water": step_id = PrologueProgress.STORE_PREPARED
		&"store_desk": step_id = PrologueProgress.STORE_TRASH_TAKEN if _progress.can_complete(PrologueProgress.STORE_TRASH_TAKEN) else PrologueProgress.STORE_EATEN
		&"store_exit": step_id = PrologueProgress.STORE_EXITED
	if not _progress.can_complete(step_id):
		_feedback.text = ""
		target.flash_prompt()
		if target.interaction_id == &"store_exit":
			if _progress.get_noodle_state() == PrologueProgress.NoodleState.UNPAID:
				_ui.show_thought_bark("Chưa trả tiền ly mì.", _player.get_node("DialogueAnchor"), -1.0, &"bark_block_unpaid_exit", "Minh (vật thể)")
				return
			if _progress.has_completed(PrologueProgress.STORE_READY_TO_LEAVE) and not _progress.has_completed(PrologueProgress.STORE_TRASH_TAKEN):
				_ui.show_thought_bark("Còn ly mì với lon nước trên bàn, dọn đã.", _player.get_node("DialogueAnchor"), -1.0, &"bark_block_trash_table", "Minh (vật thể)")
				return
			if _progress.has_completed(PrologueProgress.STORE_TRASH_TAKEN) and not _progress.has_completed(PrologueProgress.STORE_TRASH_DISPOSED):
				_ui.show_thought_bark("Đang cầm rác trên tay, bỏ vào thùng rác đã.", _player.get_node("DialogueAnchor"), -1.0, &"bark_block_trash_holding", "Minh (vật thể)")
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
		PrologueProgress.STORE_TRASH_TAKEN:
			if not _progress.complete_step(PrologueProgress.STORE_TRASH_TAKEN):
				_fail_story("Không thể ghi nhận việc dọn ly mì và lon nước.")
				return
			_playtest_log.record_phase(PrologueProgress.STORE_TRASH_TAKEN, _get_current_clock_str(), _game_clock)
			_refresh_store()
			_play_auto_dialogue_now(&"store_trash_pick", _build_single_thought_seq(
				&"store_trash_pick", &"store_trash_pick_01", "Cầm ly mì với lon nước bỏ vào thùng rác đã.", 0.12, 1.35, 0.28
			))
		PrologueProgress.STORE_EXITED:
			_play_auto_dialogue_now(&"store_exit_thought", _build_single_thought_seq(
				&"store_exit_thought", &"store_exit_01", "Thôi, về ngủ. Mai còn tiết sáng.", 0.10, 0.90, 0.30
			))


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
	if start_dialogue(seq, entry, true):
		_pending_npc_banter = {
			"npc_id": npc_id,
			"entry_id": res["entry_id"],
			"is_fallback": bool(res.get("is_fallback", false)),
		}
	else:
		_pending_npc_banter.clear()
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
		var line_idx: int = prev % lines.size()
		var entry_id: String = str(entry.get("id", String(interaction_id)))
		var bark_line_id := StringName("%s_%02d" % [entry_id, line_idx + 1])
		_ui.show_thought_bark(str(lines[line_idx]), _player.get_node("DialogueAnchor"), -1.0, bark_line_id, "Minh (vật thể)")


func _start_interactive_eat() -> void:
	_lock_story()
	_presentation = &"eat"
	_pose_elapsed = 0.0
	_eat_active = true
	_eat_elapsed = 0.0
	_eat_bites_done = 0
	_eat_flags.clear()
	_post_eat_phone_wait_left = 0.0
	_pov_ctrl.reset_eat_anim()
	_pov_ctrl.set_steam_strength(1.0)
	_pov_ctrl.set_eat_glance_offset(0.0)
	_eat_start_sec = _game_clock
	_measured_timings["eat_start_sec"] = _game_clock
	_player.global_position = _marker(&"EatSeat")
	_set_seated(true)
	_anomalies.set_store_customers_visible(_store_area, _pov_ctrl, true)
	_pov_ctrl.show_pov(&"eat", _progress.selected_noodle_flavor, true)
	_refresh_noodle_cup()
	_pov_ctrl.set_bite_hint_visible(false)
	_play_sfx(&"cup_set_down", -7.0, 0.98)
	if _atmo != null and _atmo.has_method("set_night_stage"):
		_atmo.call("set_night_stage", &"eating")
	_enter_eat_stage(EatStage.START_HOLD)


func _enter_eat_stage(stage: EatStage) -> void:
	_eat_stage = stage
	_eat_stage_t = 0.0
	var wait_for_e: bool = stage in [EatStage.WAIT_E1, EatStage.WAIT_E2, EatStage.WAIT_E3]
	_pov_ctrl.set_bite_hint_visible(wait_for_e)
	if stage in [EatStage.START_HOLD, EatStage.INHALE, EatStage.DLG_01, EatStage.BITE_1, EatStage.DLG_02, EatStage.PAUSE_BEFORE_E1, EatStage.WAIT_E1]:
		_pov_ctrl.set_steam_strength(1.0)
	elif stage in [EatStage.BITE_2, EatStage.DLG_03, EatStage.DLG_04, EatStage.WAIT_E2, EatStage.BITE_3, EatStage.DLG_05, EatStage.FF_DEPART_WAIT, EatStage.FF_DEPART_FADE]:
		_pov_ctrl.set_steam_strength(0.65)
	elif stage in [EatStage.CL_POS1_SETTLE, EatStage.WAIT_E3, EatStage.BITE_4, EatStage.DLG_06, EatStage.DLG_07, EatStage.CL_DEPART_FADE]:
		_pov_ctrl.set_steam_strength(0.28)
	else:
		_pov_ctrl.set_steam_strength(0.0)


func _show_eat_v9_line(ln_id: StringName, txt: String, spk: String = "Minh", spk_id: StringName = &"minh", ltype: int = DialogueLine.LineType.THOUGHT, pre_p: float = 0.14, spd: float = 0.90, hold_ex: float = 0.35) -> void:
	var seq_id := StringName(String(ln_id) + "_seq")
	_show_eat_inline_dialogue(_build_single_thought_seq(seq_id, ln_id, txt, pre_p, spd, hold_ex, spk, spk_id, ltype))


func _process_eat_timeline(delta: float) -> void:
	_eat_elapsed += delta
	_eat_stage_t += delta
	var bite_finished: bool = false
	if _pov_ctrl.is_bite_playing():
		_props_ctrl.update_eat_bob(_pov_ctrl.get_eat_anim_timer())
		bite_finished = _pov_ctrl.step_eat_bite(delta)

	match _eat_stage:
		EatStage.START_HOLD:
			if _eat_stage_t >= _dt_time(&"eat_start_hold", 1.00):
				_enter_eat_stage(EatStage.INHALE)
				_play_sfx(&"inhale", -7.0, 1.0)
		EatStage.INHALE:
			if _eat_stage_t >= _dt_time(&"eat_inhale", 0.90):
				_enter_eat_stage(EatStage.DLG_01)
				_show_eat_v9_line(&"eat_v9_01", "Mùi thơm vãi.")
		EatStage.BITE_1:
			if bite_finished or not _pov_ctrl.is_bite_playing():
				_enter_eat_stage(EatStage.DLG_02)
				_show_eat_v9_line(&"eat_v9_02", "Mình có thể ăn cái này mỗi ngày cũng được.")
		EatStage.PAUSE_BEFORE_E1:
			if _eat_stage_t >= _dt_time(&"eat_pause_before_e1", 1.00):
				_measured_timings["eat_e1_shown_sec"] = _game_clock
				_enter_eat_stage(EatStage.WAIT_E1)
		EatStage.BITE_2:
			if bite_finished or not _pov_ctrl.is_bite_playing():
				_enter_eat_stage(EatStage.DLG_03)
				_show_eat_v9_line(&"eat_v9_03", "Mì mềm vừa.")
		EatStage.BITE_3:
			if bite_finished or not _pov_ctrl.is_bite_playing():
				_anomalies.step_freshfood_to_pos2(_store_area, _pov_ctrl)
				_enter_eat_stage(EatStage.DLG_05)
				_show_eat_v9_line(&"eat_v9_05", "Anh kia chắc sắp về. Trông có vẻ mệt.")
		EatStage.FF_DEPART_WAIT:
			if _eat_stage_t >= _dt_time(&"eat_ff_depart_wait", 1.40):
				var ff_fade: float = _dt_time(&"eat_ff_depart_fade", 1.00)
				_anomalies.depart_freshfood(_store_area, _pov_ctrl, ff_fade)
				_enter_eat_stage(EatStage.FF_DEPART_FADE)
		EatStage.FF_DEPART_FADE:
			if _eat_stage_t >= _dt_time(&"eat_ff_depart_fade", 1.00):
				_anomalies.step_cooler_to_pos1(_store_area, _pov_ctrl)
				_enter_eat_stage(EatStage.CL_POS1_SETTLE)
		EatStage.CL_POS1_SETTLE:
			if _eat_stage_t >= _dt_time(&"eat_cl_pos1_settle", 0.35):
				_measured_timings["eat_e3_shown_sec"] = _game_clock
				_enter_eat_stage(EatStage.WAIT_E3)
		EatStage.BITE_4:
			if bite_finished or not _pov_ctrl.is_bite_playing():
				_enter_eat_stage(EatStage.DLG_06)
				_show_eat_v9_line(&"eat_v9_06", "Còn vài miếng nữa thôi.")
		EatStage.CL_DEPART_FADE:
			if _eat_stage_t >= _dt_time(&"eat_cl_depart_fade", 1.00):
				_enter_eat_stage(EatStage.POST_CL_HOLD)
		EatStage.POST_CL_HOLD:
			if _eat_stage_t >= _dt_time(&"eat_post_cl_hold", 1.00):
				_finish_interactive_eat()


func _on_eat_dialogue_finished(dialogue_id: StringName) -> void:
	match dialogue_id:
		&"eat_v9_01_seq":
			_enter_eat_stage(EatStage.BITE_1)
			_trigger_auto_eat_bite(1)
		&"eat_v9_02_seq":
			_enter_eat_stage(EatStage.PAUSE_BEFORE_E1)
		&"eat_v9_03_seq":
			_anomalies.step_freshfood_to_pos1(_store_area, _pov_ctrl)
			_enter_eat_stage(EatStage.DLG_04)
			_show_eat_v9_line(&"eat_v9_04", "Bài giải kia mai phải xem lại.")
		&"eat_v9_04_seq":
			_measured_timings["eat_e2_shown_sec"] = _game_clock
			_enter_eat_stage(EatStage.WAIT_E2)
		&"eat_v9_05_seq":
			_enter_eat_stage(EatStage.FF_DEPART_WAIT)
		&"eat_v9_06_seq":
			_anomalies.step_cooler_to_pos2(_store_area, _pov_ctrl)
			_enter_eat_stage(EatStage.DLG_07)
			_show_eat_v9_line(&"eat_v9_07", "Chị ơi, tính giúp em chai này.", "Cô gái tóc nâu", &"cooler_girl", DialogueLine.LineType.SPOKEN, 0.16, 0.90, 0.35)
		&"eat_v9_07_seq":
			var cl_fade: float = _dt_time(&"eat_cl_depart_fade", 1.00)
			_anomalies.depart_cooler(_store_area, _pov_ctrl, cl_fade, false)
			_enter_eat_stage(EatStage.CL_DEPART_FADE)


func _trigger_auto_eat_bite(bite_idx: int) -> void:
	_eat_bites_done = maxi(_eat_bites_done, bite_idx)
	_pov_ctrl.start_eat_bite(bite_idx)


func _show_eat_inline_dialogue(seq: DialogueSequence) -> void:
	if seq == null or not _eat_active:
		return
	if is_instance_valid(_ui):
		if _ui.has_method("force_close_dialogue"):
			_ui.force_close_dialogue()
		_ui.show_dialogue(seq)


func _finish_interactive_eat() -> void:
	_eat_active = false
	_eat_stage = EatStage.NONE
	_eat_stage_t = 0.0
	_pov_ctrl.reset_eat_anim()
	_pov_ctrl.set_steam_strength(0.0)
	_pov_ctrl.set_eat_glance_offset(0.0)
	_presentation = &""
	_measured_timings["eat_fade_out_sec"] = _game_clock
	var eat_dur: float = _game_clock - _eat_start_sec
	_progress.eat_pace = &"fast" if eat_dur < 12.0 else &"slow"
	_pov_ctrl.set_bite_hint_visible(false)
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
	_presentation = &"pickup"
	_play_sfx(&"cup_pickup", -5.0)
	_refresh_noodle_cup()
	_play_auto_dialogue_now(PrologueSequence.STORE_PICKUP, _build_noodle_pick_dialogue(flavor))


func _build_single_thought_seq(
		dlg_id: StringName,
		ln_id: StringName,
		txt: String,
		pre_pause: float = 0.15,
		spd_mult: float = 0.92,
		hold_ex: float = 0.25,
		spk: String = "Minh",
		spk_id: StringName = &"minh",
		ltype: int = DialogueLine.LineType.THOUGHT
) -> DialogueSequence:
	var ln := DialogueLine.new()
	ln.line_id = ln_id
	ln.speaker = spk
	ln.speaker_id = spk_id
	ln.text = txt
	ln.line_type = ltype as DialogueLine.LineType
	ln.pause_before = pre_pause
	ln.speed_mult = spd_mult
	ln.hold_extra = hold_ex
	var seq := DialogueSequence.new()
	seq.dialogue_id = dlg_id
	seq.playback_mode = DialogueSequence.PlaybackMode.CINEMATIC
	seq.lines = Array([ln], TYPE_OBJECT, &"Resource", DialogueLine)
	return seq


func _build_noodle_pick_dialogue(flavor: StringName) -> DialogueSequence:
	var txt: String = "Mì Gà Nấm Thanh vậy." if flavor == &"chicken" else "Mì Cay Hải Sản vậy."
	return _build_single_thought_seq(&"store_noodle_pick", &"store_noodle_pick_01", txt, 0.12, 0.92, 0.20)


func _build_customer_farewell_seq() -> DialogueSequence:
	var l1 := DialogueLine.new()
	l1.line_id = &"eat_cust_bye_01"
	l1.speaker = "Khách"
	l1.speaker_id = &"cooler_girl"
	l1.text = "Em về trước nha chị."
	l1.line_type = DialogueLine.LineType.SPOKEN
	l1.pause_before = 0.15
	l1.speed_mult = 0.90
	l1.hold_extra = 0.25
	var l2 := DialogueLine.new()
	l2.line_id = &"eat_cust_bye_02"
	l2.speaker = "Nhân viên"
	l2.speaker_id = &"staff"
	l2.text = "Ừ, về cẩn thận nha em."
	l2.line_type = DialogueLine.LineType.SPOKEN
	l2.pause_before = 0.25
	l2.speed_mult = 0.90
	l2.hold_extra = 0.30
	var seq := DialogueSequence.new()
	seq.dialogue_id = &"eat_customer_farewell"
	seq.playback_mode = DialogueSequence.PlaybackMode.CINEMATIC
	seq.lines = Array([l1, l2], TYPE_OBJECT, &"Resource", DialogueLine)
	return seq


func _play_auto_dialogue_now(seq_tag: StringName, seq: DialogueSequence) -> void:
	_lock_story()
	_active_story_sequence = seq_tag
	_router.context = SessionInputRouter.InputContext.SCRIPTED
	if not _ui.show_dialogue(seq):
		_active_story_sequence = &""
		_fail_story("Không mở được thoại tự động.")


func _finish_store_exit_fade() -> void:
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


func _start_checkout_scan() -> void:
	_lock_story()
	_presentation = &"checkout"
	_pos_badge_lbl.text = "POS · Quét %s (%s)" % [_progress.get_flavor_title(), _progress.get_flavor_price_text()]
	_pos_badge.show()
	_play_sfx(&"barcode_beep", -9.0)
	_pos_scan_left = _dt_time(&"pos_scan_dur", POS_SCAN_DURATION)


func _build_dynamic_checkout_dialogue() -> DialogueSequence:
	var base: DialogueSequence = checkout_dialogue
	var cloned := DialogueSequence.new()
	cloned.dialogue_id = base.dialogue_id
	cloned.playback_mode = base.playback_mode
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
		_pour_progress_val = minf(1.0, _pour_progress_val + delta / maxf(0.15, _dt_time(&"pour_hold_time", POUR_HOLD_TIME)))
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
		_play_auto_dialogue_now(&"store_pour_done", _build_single_thought_seq(
			&"store_pour_done", &"store_pour_done_01", "Đến vạch rồi.", 0.12, 0.92, 0.25
		))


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
	_ui.show_thought_bark("Chưa đầy vạch. Giữ E thêm chút nữa.", _player.get_node("DialogueAnchor"), -1.0, &"bark_pour_incomplete", "Minh (vật thể)")


func _start_trash_toss() -> void:
	_lock_story()
	_presentation = &"trash_toss"
	_trash_toss_active = true
	_trash_toss_t = 0.0
	_trash_toss_sfx_played = false
	_router.context = SessionInputRouter.InputContext.SCRIPTED
	_player.global_position = Vector2(280.0, 326.0)
	_player.facing_dir = &"right"
	_player.get_node("Visuals").scale.x = -1.0
	_props_ctrl.set_trash_toss_frame(true, 0)


func _process_trash_toss(delta: float) -> void:
	_trash_toss_t += delta
	var frm: int = 0
	if _trash_toss_t >= 0.78:
		frm = 3
	elif _trash_toss_t >= 0.52:
		frm = 2
	elif _trash_toss_t >= 0.24:
		frm = 1
	_props_ctrl.set_trash_toss_frame(true, frm)
	if not _trash_toss_sfx_played and _trash_toss_t >= 0.52:
		_trash_toss_sfx_played = true
		_play_sfx(&"trash_toss", -6.0, 1.0)
	if _trash_toss_t >= TRASH_TOSS_DURATION:
		_trash_toss_active = false
		_trash_toss_t = 0.0
		_props_ctrl.set_trash_toss_frame(false, 0)
		_presentation = &""
		_standing_sprite.play(&"idle_right")
		_play_auto_dialogue_now(&"store_trash_done", _build_single_thought_seq(
			&"store_trash_done", &"store_trash_done_01", "Xong. Sạch sẽ rồi.", 0.10, 0.95, 0.25
		))


func _restart_story() -> void:
	if _router.exiting:
		return
	_router.exiting = true
	_opening_stage = OpeningStage.NONE
	_intro_active = false
	_intro_pen_started = false
	_intro_quiet_amb_started = false
	_intro_writing_phase = 0
	_mark_opening_seen()
	_eat_active = false
	_eat_stage = EatStage.NONE
	_eat_stage_t = 0.0
	_eat_active = false
	_eat_stage = EatStage.NONE
	_eat_stage_t = 0.0
	_eat_elapsed = 0.0
	_eat_flags.clear()
	_post_eat_phone_wait_left = 0.0
	_post_eat_phone_wait_left = 0.0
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
	_trash_toss_active = false
	_trash_toss_t = 0.0
	_trash_toss_sfx_played = false
	_props_ctrl.set_trash_toss_frame(false, 0)
	_examine_counts.clear()
	_npc_talk_counts.clear()
	_npc_used_entries.clear()
	_pending_npc_banter.clear()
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
	_trash_toss_active = false
	_trash_toss_t = 0.0
	_props_ctrl.set_trash_toss_frame(false, 0)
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


func dev_get_live_state() -> Dictionary:
	var beat_name: String = "Tự do (" + _build_stage_label() + ")"
	var timer_val: float = _pose_elapsed
	if _intro_active:
		beat_name = "Mở đầu:" + str(OpeningStage.keys()[int(_opening_stage)])
		timer_val = _intro_stage_t
	elif _eat_active:
		beat_name = "Ăn:" + get_eat_stage_name()
		timer_val = _eat_stage_t
	elif _presentation == &"departure":
		beat_name = "Ăn:22:17"
		timer_val = _post_eat_phone_wait_left if _post_eat_phone_wait_left > 0.0 else _phone_table_lit_timer
	elif _trash_toss_active:
		beat_name = "Bỏ rác"
		timer_val = _trash_toss_t
	elif not _active_story_sequence.is_empty():
		beat_name = String(_active_story_sequence)
	var line_id_str: String = "-"
	var dt_n: Node = get_node_or_null("/root/DevTools")
	if dt_n != null:
		var info: Dictionary = dt_n.call("get_current_line_info") as Dictionary
		if is_instance_valid(_ui) and (_ui.is_dialogue_active() or _ui.is_thought_bark_active()):
			line_id_str = str(info.get("line_id", "-"))
	var npc_rows: Array[String] = []
	if is_instance_valid(_store_area):
		var defs: Array[Array] = [
			["Nhân viên", "Furnishings/StaffCounter"],
			["Cô gái tóc nâu", "Furnishings/NpcCoolerCustomer"],
			["Anh trai đeo balo", "Furnishings/NpcFreshFoodCustomer"],
			["Anh bạn đeo tai nghe", "Furnishings/WindowBarCounter/NpcBarStudentBody"],
		]
		for d: Array in defs:
			var n: Node2D = _store_area.get_node_or_null(str(d[1])) as Node2D
			if is_instance_valid(n):
				npc_rows.append("%s: (%.0f, %.0f) %s" % [
					str(d[0]), n.global_position.x, n.global_position.y, "hiện" if n.visible else "ẩn"
				])
	return {
		"beat": beat_name,
		"beat_timer": timer_val,
		"line_id": line_id_str,
		"clock": _get_current_clock_str(),
		"player": "(%.0f, %.0f) z=%d state=%d %s" % [
			_player.global_position.x, _player.global_position.y, _player.z_index,
			int(_progress.get_noodle_state()), String(_progress.selected_noodle_flavor)
		] if is_instance_valid(_player) else "N/A",
		"npcs": npc_rows,
		"pov_ff_idx": _anomalies.get_freshfood_stage(),
		"pov_cl_idx": _anomalies.get_cooler_stage(),
	}


func dev_skip_current_beat() -> void:
	if _router.exiting or get_tree().paused:
		return
	if _ui.is_dialogue_active():
		var dlg_box: Node = _ui.get_node_or_null("RootControl/DialogueLayer/DialogueBox")
		if is_instance_valid(dlg_box) and dlg_box.has_method("dev_skip_current_line"):
			dlg_box.call("dev_skip_current_line")
			return
	if _intro_active:
		match _opening_stage:
			OpeningStage.PRE_BLACK: _intro_stage_t = 999.0
			OpeningStage.BLACK_PEN: _intro_stage_t = 999.0
			OpeningStage.FADE_IN_POV: _intro_stage_t = 999.0
			OpeningStage.PEN_STOP_PAUSE: _intro_stage_t = 999.0
			OpeningStage.HUNGER_PAUSE: _intro_stage_t = 999.0
		return
	if _eat_active:
		if is_waiting_eat_bite():
			trigger_eat_bite_input()
		elif _pov_ctrl.is_bite_playing():
			_pov_ctrl.step_eat_bite(99.0)
		else:
			_eat_stage_t = 999.0
		return
	if _meal_dark_hold_left > 0.0:
		_meal_dark_hold_left = 0.01
		return
	if _post_eat_phone_wait_left > 0.0:
		_post_eat_phone_wait_left = 0.01
		return
	if _phone_table_lit_timer > 0.0:
		_phone_table_lit_timer = 0.01
	if _trash_toss_active:
		_trash_toss_t = TRASH_TOSS_DURATION
		return


func _dev_enter_eat_dialogue(target: EatStage) -> void:
	_pov_ctrl.reset_eat_anim()
	_pov_ctrl.set_bite_hint_visible(false)
	_pov_ctrl.show_pov(&"eat", _progress.selected_noodle_flavor, true)
	var ff_st: int = 0
	var cl_st: int = 0
	match target:
		EatStage.DLG_01, EatStage.DLG_02, EatStage.DLG_03:
			ff_st = 0
			cl_st = 0
		EatStage.DLG_04:
			ff_st = 1
			cl_st = 0
		EatStage.DLG_05:
			ff_st = 2
			cl_st = 0
		EatStage.DLG_06:
			ff_st = 3
			cl_st = 1
		EatStage.DLG_07:
			ff_st = 3
			cl_st = 2
	_anomalies.dev_set_customer_stages(_store_area, _pov_ctrl, ff_st, cl_st)
	_enter_eat_stage(target)
	match target:
		EatStage.DLG_01:
			_show_eat_v9_line(&"eat_v9_01", "Mùi thơm vãi.", "Minh", &"minh", DialogueLine.LineType.THOUGHT, 0.05)
		EatStage.DLG_02:
			_show_eat_v9_line(&"eat_v9_02", "Mình có thể ăn cái này mỗi ngày cũng được.", "Minh", &"minh", DialogueLine.LineType.THOUGHT, 0.05)
		EatStage.DLG_03:
			_show_eat_v9_line(&"eat_v9_03", "Mì mềm vừa.", "Minh", &"minh", DialogueLine.LineType.THOUGHT, 0.05)
		EatStage.DLG_04:
			_show_eat_v9_line(&"eat_v9_04", "Bài giải kia mai phải xem lại.", "Minh", &"minh", DialogueLine.LineType.THOUGHT, 0.05)
		EatStage.DLG_05:
			_show_eat_v9_line(&"eat_v9_05", "Anh kia chắc sắp về. Trông có vẻ mệt.", "Minh", &"minh", DialogueLine.LineType.THOUGHT, 0.05)
		EatStage.DLG_06:
			_show_eat_v9_line(&"eat_v9_06", "Còn vài miếng nữa thôi.", "Minh", &"minh", DialogueLine.LineType.THOUGHT, 0.05)
		EatStage.DLG_07:
			_show_eat_v9_line(&"eat_v9_07", "Chị ơi, tính giúp em chai này.", "Cô gái tóc nâu", &"cooler_girl", DialogueLine.LineType.SPOKEN, 0.05, 0.90, 0.35)


func dev_prev_dialogue() -> bool:
	if _router.exiting or get_tree().paused:
		return false
	if _ui.is_dialogue_active():
		var dlg_box: Node = _ui.get_node_or_null("RootControl/DialogueLayer/DialogueBox")
		if is_instance_valid(dlg_box) and dlg_box.has_method("dev_prev_line") and bool(dlg_box.call("dev_prev_line")):
			return true
	if _intro_active:
		match _opening_stage:
			OpeningStage.HUNGER_DIALOGUE, OpeningStage.HUNGER_PAUSE:
				_ui.force_close_dialogue()
				_opening_stage = OpeningStage.MINH_DIALOGUE
				_intro_stage_t = 0.0
				_intro_rumble_played = false
				_study_writing = false
				_presentation = &"study"
				_pov_ctrl.show_pov(&"study", _progress.selected_noodle_flavor, true)
				if is_instance_valid(_opening_curtain):
					_opening_curtain.color.a = 0.0
					_opening_curtain.hide()
				_router.context = SessionInputRouter.InputContext.DIALOGUE
				return _ui.show_dialogue(study_pov_dialogue, null, false, maxi(0, study_pov_dialogue.lines.size() - 1))
			OpeningStage.MINH_DIALOGUE, OpeningStage.PEN_STOP_PAUSE:
				_ui.force_close_dialogue()
				_opening_stage = OpeningStage.WRITING_HOLD
				_intro_stage_t = 9.7
				_intro_writing_phase = 4
				_intro_page_played = true
				_study_writing = true
				_presentation = &"study"
				_pov_ctrl.show_pov(&"study", _progress.selected_noodle_flavor, true)
				if is_instance_valid(_opening_curtain):
					_opening_curtain.color.a = 0.0
					_opening_curtain.hide()
				_router.context = SessionInputRouter.InputContext.DIALOGUE
				return _ui.show_dialogue(study_writing_dialogue, null, false, maxi(0, study_writing_dialogue.lines.size() - 1))
			OpeningStage.WRITING_HOLD, OpeningStage.FADE_IN_POV, OpeningStage.BLACK_PEN:
				var sm_prev_pen: Node = get_node_or_null("/root/SoundManager")
				if sm_prev_pen != null:
					sm_prev_pen.call("stop_pen_write", 0.05)
				_study_writing = false
				_ui.force_close_dialogue()
				_opening_stage = OpeningStage.NARRATION
				_intro_stage_t = 0.0
				if is_instance_valid(_opening_curtain):
					_opening_curtain.color.a = 1.0
					_opening_curtain.show()
				_router.context = SessionInputRouter.InputContext.DIALOGUE
				return _ui.show_dialogue(opening_narration_dialogue, null, false, maxi(0, opening_narration_dialogue.lines.size() - 1))
		return false
	if _eat_active:
		var prev_stage: EatStage = EatStage.NONE
		match _eat_stage:
			EatStage.POST_CL_HOLD, EatStage.CL_DEPART_FADE:
				prev_stage = EatStage.DLG_07
			EatStage.DLG_07:
				prev_stage = EatStage.DLG_06
			EatStage.DLG_06, EatStage.BITE_4, EatStage.WAIT_E3, EatStage.CL_POS1_SETTLE, EatStage.FF_DEPART_FADE, EatStage.FF_DEPART_WAIT:
				prev_stage = EatStage.DLG_05
			EatStage.DLG_05, EatStage.BITE_3, EatStage.WAIT_E2:
				prev_stage = EatStage.DLG_04
			EatStage.DLG_04:
				prev_stage = EatStage.DLG_03
			EatStage.DLG_03, EatStage.BITE_2, EatStage.WAIT_E1, EatStage.PAUSE_BEFORE_E1:
				prev_stage = EatStage.DLG_02
			EatStage.DLG_02, EatStage.BITE_1:
				prev_stage = EatStage.DLG_01
			_:
				return false
		_ui.force_close_dialogue()
		_dev_enter_eat_dialogue(prev_stage)
		return true
	if _meal_dark_hold_left > 0.0 or _fade_purpose in [&"meal_out", &"meal_in"]:
		_transition.cancel()
		_transition.set_manual_blackout(0.0)
		_fade_purpose = &""
		_meal_dark_hold_left = 0.0
		_progress._completed_steps.erase(PrologueProgress.STORE_EATEN)
		_progress._completed_steps.erase(PrologueProgress.STORE_READY_TO_LEAVE)
		_presentation = &"eat"
		_eat_active = true
		_clock_minutes = 21 * 60 + 55
		_clock.show()
		if _atmo != null and _atmo.has_method("set_night_stage"):
			_atmo.call("set_night_stage", &"eating")
		_refresh_store()
		_dev_enter_eat_dialogue(EatStage.DLG_07)
		return true
	if _presentation == &"departure":
		if _active_story_sequence == &"eat_v9_08_seq":
			_ui.force_close_dialogue()
			_progress._completed_steps.erase(PrologueProgress.STORE_EATEN)
			_progress._completed_steps.erase(PrologueProgress.STORE_READY_TO_LEAVE)
			_active_story_sequence = &""
			_post_eat_phone_wait_left = 0.0
			_phone_table_lit_timer = 0.0
			_presentation = &"eat"
			_eat_active = true
			_clock_minutes = 21 * 60 + 55
			_clock.show()
			if _atmo != null and _atmo.has_method("set_night_stage"):
				_atmo.call("set_night_stage", &"eating")
			_refresh_store()
			_dev_enter_eat_dialogue(EatStage.DLG_07)
			return true
		_sequence.cancel()
		_ui.force_close_dialogue()
		_active_story_sequence = &""
		_post_eat_phone_wait_left = 0.0
		_phone_table_lit_timer = 0.0
		_clock.show()
		_pov_ctrl.show_pov(&"after_eat", _progress.selected_noodle_flavor, true)
		_play_auto_dialogue_now(&"eat_v9_08_seq", _build_single_thought_seq(
			&"eat_v9_08_seq", &"eat_v9_08", "No quá.", 0.05, 0.88, 0.45
		))
		return true
	return false


func _dev_reset_for_jump() -> void:
	_opening_stage = OpeningStage.NONE
	_intro_active = false
	_intro_pen_started = false
	_intro_quiet_amb_started = false
	_intro_ambience_started = true
	_study_writing = false
	_eat_active = false
	_eat_stage = EatStage.NONE
	_eat_stage_t = 0.0
	_eat_elapsed = 0.0
	_eat_flags.clear()
	_pour_active = false
	_pour_progress_val = 0.0
	_pos_scan_left = 0.0
	_meal_dark_hold_left = 0.0
	_post_eat_phone_wait_left = 0.0
	_phone_table_lit_timer = 0.0
	_active_story_sequence = &""
	_fade_purpose = &""
	_presentation = &""
	_pending_npc_banter.clear()
	_ending.hide()
	_ending_menu.hide()
	_pour_hud.hide()
	_pos_badge.hide()
	_noodle_picker.hide()
	remove_from_group(&"noodle_picker_open")
	_transition.cancel()
	_transition.set_manual_blackout(0.0)
	if is_instance_valid(_opening_curtain):
		_opening_curtain.color.a = 0.0
		_opening_curtain.hide()
	_sequence.cancel()
	_ui.hide_thought_bark()
	if is_instance_valid(_ui) and _ui.has_method("force_close_dialogue"):
		_ui.force_close_dialogue()
	_pov_ctrl.reset_eat_anim()
	_pov_ctrl.set_bite_hint_visible(false)
	_pov_ctrl.hide_pov()
	_anomalies.cancel_departures()
	_trash_toss_active = false
	_trash_toss_t = 0.0
	_trash_toss_sfx_played = false
	_props_ctrl.set_trash_toss_frame(false, 0)
	_props_ctrl.set_pour_stream_visible(false)
	_props_ctrl.reset_standing_visual()
	var sm: Node = get_node_or_null("/root/SoundManager")
	if sm != null:
		sm.call("stop_water_pour")
		sm.call("stop_pen_write", 0.05)
		sm.call("start_store_ambience", 0.4)


func _dev_set_steps_through(target_idx: int) -> void:
	_progress.reset()
	var ordered: Array[StringName] = [
		PrologueProgress.STORE_INTRO_DONE,
		PrologueProgress.STORE_NOODLES_TAKEN,
		PrologueProgress.STORE_PAID,
		PrologueProgress.STORE_PREPARED,
		PrologueProgress.STORE_EATEN,
		PrologueProgress.STORE_READY_TO_LEAVE,
		PrologueProgress.STORE_TRASH_TAKEN,
		PrologueProgress.STORE_TRASH_DISPOSED,
	]
	for i: int in range(mini(target_idx + 1, ordered.size())):
		_progress._completed_steps.append(ordered[i])
	_anomalies.receipt_printed = target_idx >= 2
	_progress._noodle_paid_deducted = target_idx >= 2
	_progress.wallet_vnd = (45000 - (15000 if _progress.selected_noodle_flavor == &"chicken" else 18000)) if target_idx >= 2 else 45000


func dev_jump_to(checkpoint_id: StringName) -> void:
	_dev_reset_for_jump()
	if checkpoint_id == &"opening":
		_progress.reset()
		_anomalies.reset()
		_clock_minutes = 21 * 60 + 34
		_player.global_position = _marker(&"StudySeat")
		_set_seated(true)
		set_study_pose(&"sit_study")
		_anomalies.set_store_customers_visible(_store_area, _pov_ctrl, true)
		_refresh_store()
		_begin_opening_timeline()
		return
	if checkpoint_id == &"writing":
		_progress.reset()
		_anomalies.reset()
		_clock_minutes = 21 * 60 + 34
		_player.global_position = _marker(&"StudySeat")
		_set_seated(true)
		set_study_pose(&"sit_study")
		_presentation = &"study"
		_opening_stage = OpeningStage.WRITING_HOLD
		_intro_active = true
		_intro_stage_t = 0.0
		_intro_writing_phase = 0
		_study_writing = true
		_lock_story()
		_pov_ctrl.show_pov(&"study", _progress.selected_noodle_flavor, true)
		_router.context = SessionInputRouter.InputContext.DIALOGUE
		_ui.show_dialogue(study_writing_dialogue)
		return
	match checkpoint_id:
		&"explore":
			_dev_set_steps_through(0)
			_clock_minutes = 21 * 60 + 35
			_anomalies.set_store_customers_visible(_store_area, _pov_ctrl, true)
			_player.global_position = _marker(&"StandAfterHunger")
			_set_seated(false)
			_standing_sprite.play(&"idle_right")
			_release_story()
		&"noodles":
			_dev_set_steps_through(0)
			_clock_minutes = 21 * 60 + 37
			_anomalies.set_store_customers_visible(_store_area, _pov_ctrl, true)
			_player.global_position = Vector2(800.0, 329.0)
			_set_seated(false)
			_standing_sprite.play(&"idle_right")
			_release_story()
			_open_noodle_picker()
		&"checkout":
			_dev_set_steps_through(1)
			_clock_minutes = 21 * 60 + 40
			_anomalies.set_store_customers_visible(_store_area, _pov_ctrl, true)
			_player.global_position = Vector2(1176.0, 329.0)
			_set_seated(false)
			_standing_sprite.play(&"idle_right")
			_release_story()
		&"pour":
			_dev_set_steps_through(2)
			_clock_minutes = 21 * 60 + 48
			_anomalies.set_store_customers_visible(_store_area, _pov_ctrl, true)
			_player.global_position = Vector2(344.0, 329.0)
			_set_seated(false)
			_standing_sprite.play(&"idle_right")
			_release_story()
		&"eat_start":
			_dev_set_steps_through(3)
			_clock_minutes = 21 * 60 + 52
			_start_interactive_eat()
		&"eat_wait_e1", &"eat_wait_e2", &"eat_wait_e3":
			_dev_set_steps_through(3)
			_clock_minutes = 21 * 60 + 52
			_start_interactive_eat()
			if checkpoint_id == &"eat_wait_e1":
				_enter_eat_stage(EatStage.WAIT_E1)
			elif checkpoint_id == &"eat_wait_e2":
				_anomalies.step_freshfood_to_pos1(_store_area, _pov_ctrl)
				_enter_eat_stage(EatStage.WAIT_E2)
			else:
				_anomalies.set_store_customers_visible(_store_area, _pov_ctrl, false)
				_pov_ctrl.show_pov(&"eat", _progress.selected_noodle_flavor, true)
				var cl_spr: Sprite2D = _pov_ctrl.get_customer_sprite(&"cooler")
				if is_instance_valid(cl_spr):
					cl_spr.show()
					cl_spr.modulate.a = 1.0
				_anomalies.step_cooler_to_pos1(_store_area, _pov_ctrl)
				_enter_eat_stage(EatStage.WAIT_E3)
		&"eat_2217":
			_dev_set_steps_through(4)
			_clock_minutes = 22 * 60 + 17
			_anomalies.set_store_customers_visible(_store_area, _pov_ctrl, false)
			_player.global_position = _marker(&"EatSeat")
			_set_seated(true)
			_presentation = &"departure"
			_lock_story()
			_pov_ctrl.show_pov(&"after_eat", _progress.selected_noodle_flavor, true)
			_refresh_store()
			_play_auto_dialogue_now(&"eat_v9_08_seq", _build_single_thought_seq(
				&"eat_v9_08_seq", &"eat_v9_08", "No quá.", 0.15, 0.90, 0.35
			))
		&"pack":
			_dev_set_steps_through(5)
			_clock_minutes = 22 * 60 + 17
			_anomalies.set_store_customers_visible(_store_area, _pov_ctrl, false)
			_player.global_position = _marker(&"StandAfterHunger")
			_set_seated(false)
			_standing_sprite.play(&"idle_right")
			_release_story()
		&"trash_done":
			_dev_set_steps_through(7)
			_clock_minutes = 22 * 60 + 17
			_anomalies.set_store_customers_visible(_store_area, _pov_ctrl, false)
			_player.global_position = Vector2(280.0, 326.0)
			_set_seated(false)
			_standing_sprite.play(&"idle_right")
			_release_story()
