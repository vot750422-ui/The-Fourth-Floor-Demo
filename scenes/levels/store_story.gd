extends "res://scenes/levels/player_test.gd"
## P7.2 store events. The inherited P6 router still owns all gameplay key input.

const CUP_CLOSED: Texture2D = preload("res://assets/props/noodle_cup_closed.png")
const CUP_OPEN: Texture2D = preload("res://assets/props/noodle_cup_open.png")
const CUP_EMPTY: Texture2D = preload("res://assets/props/noodle_cup_empty_2d.png")
const STUDY_IDLE_TEX: Texture2D = preload("res://assets/sprites/characters/minh_sit_study.png")
const STUDY_WRITE2_TEX: Texture2D = preload("res://assets/sprites/characters/minh_sit_study_write2.png")
const POV_HAND_BASE := Vector2(346.6667, 200.0)
const POV_HAND_FRAMES: Array[int] = [0, 1, 2, 3]
const REQUIRED_EAT_BITES: int = 5
const EAT_BITE_DURATION: float = 1.72
const EAT_FRAME_DURATIONS: Array[float] = [0.29, 0.26, 0.32, 0.33, 0.26, 0.26]
const EAT_CYCLE_TIME: float = 1.72
const MEAL_DARK_HOLD_TIME: float = 1.15
const SILENCE_HOLD_TIME: float = 6.0
const PHONE_TABLE_LIT_DELAY: float = 0.50
const PHONE_2217_BREATH_TIME: float = 0.95

const STORY_PATH: String = "res://scenes/levels/store_story.tscn"
const STAND_TIME: float = 0.45
const STAND_UP_START_OFFSET_X: float = -46.0
const STAND_UP_TARGET_OFFSET := Vector2(-46.0, 14.0)
const STANDING_SPRITE_POSITION := Vector2(0, -59)
const PACK_TIME: float = 1.2
const POUR_HOLD_TIME: float = 1.90
const POUR_GRACE_TIME: float = 0.14

@export var study_dialogue: DialogueSequence
@export var study_pov_dialogue: DialogueSequence
@export var hunger_dialogue: DialogueSequence
@export var checkout_dialogue: DialogueSequence
@export var departure_dialogue: DialogueSequence

var _store_area: PrologueArea
var _active_story_sequence: StringName = &""
var _fade_purpose: StringName = &""
var _presentation: StringName = &""
var _pose_elapsed: float = 0.0
var _stand_from: Vector2
var _stand_to: Vector2
var _study_writing: bool = false
var _pov_scale_active: bool = false
var _saved_scale_mode: Window.ContentScaleMode = Window.CONTENT_SCALE_MODE_VIEWPORT
var _pov_mode: StringName = &"off"
var _meal_dark_hold_left: float = 0.0
var _phone_table_lit_timer: float = 0.0
var _examine_counts: Dictionary[StringName, int] = {}
var _last_pen_sfx_t: float = -10.0
var _last_slurp_cycle: int = -1
var _eat_active: bool = false
var _eat_bites_done: int = 0
var _eat_anim_playing: bool = false
var _eat_anim_timer: float = 0.0
var _silence_hold_left: float = 0.0
var _hook_stage: int = -1
var _hook_timer: float = 0.0
var _receipt_2217_printed: bool = false
var _crossing_car_done: bool = false
var _phantom_door_done: bool = false
var _staff_repeat_dialogue: DialogueSequence
var _atmo: Node = null
var _game_clock: float = 0.0
var _measured_timings: Dictionary = {}
var _pour_active: bool = false
var _pour_elapsed: float = 0.0
var _pour_progress_val: float = 0.0
var _pour_hold_test_override: bool = false
var _pos_scan_left: float = 0.0

@onready var _pov_eat_hint: Label = $PovLayer/RootControl/EatBiteHint
@onready var _pov_chicken_overlay: Sprite2D = $PovLayer/RootControl/EatChickenOverlay
@onready var _noodle_picker: ColorRect = $InteractionHudLayer/NoodlePickerHost
@onready var _spicy_btn: Button = $InteractionHudLayer/NoodlePickerHost/Panel/Margin/Lines/SpicyBtn
@onready var _chicken_btn: Button = $InteractionHudLayer/NoodlePickerHost/Panel/Margin/Lines/ChickenBtn
@onready var _cancel_picker_btn: Button = $InteractionHudLayer/NoodlePickerHost/Panel/Margin/Lines/CancelBtn
@onready var _pour_hud: PanelContainer = $InteractionHudLayer/PourHudPanel
@onready var _pour_bar: ProgressBar = $InteractionHudLayer/PourHudPanel/Margin/Col/Bar
@onready var _pos_badge: PanelContainer = $InteractionHudLayer/PosBadge
@onready var _pos_badge_lbl: Label = $InteractionHudLayer/PosBadge/Label
@onready var _hook_image: TextureRect = $CompletionLayer/RootControl/HookImage
@onready var _hook_msg: Label = $CompletionLayer/RootControl/HookMessage
@onready var _ending_menu: CenterContainer = $CompletionLayer/RootControl/Center

@onready var _standing_sprite: AnimatedSprite2D = $Player/Visuals/Sprite2D
@onready var _seated_pose: Node2D = $Player/Visuals/SeatedPose
@onready var _study_sprite: Sprite2D = $Player/Visuals/SeatedPose/StudySprite
@onready var _frustrated_sprite: Sprite2D = $Player/Visuals/SeatedPose/FrustratedSprite
@onready var _arm: Polygon2D = $Player/Visuals/SeatedPose/Arm
@onready var _cup: Sprite2D = $Player/Visuals/NoodleCup
@onready var _backpack: Polygon2D = $Player/Visuals/Backpack
@onready var _pour_stream: Line2D = $Player/Visuals/PourStream
@onready var _pose_note: Label = $Player/PoseNote
@onready var _staff_anchor: Marker2D = $StaffDialogueAnchor
@onready var _clock: Label = $StoryOverlay/Clock
@onready var _pov: Control = $PovLayer/RootControl
@onready var _pov_study_bg: TextureRect = $PovLayer/RootControl/DeskBackground
@onready var _pov_eat_bg: TextureRect = $PovLayer/RootControl/EatBackground
@onready var _pov_freshfood_npc: Sprite2D = $PovLayer/RootControl/NpcFreshFoodCustomerPov
@onready var _pov_cooler_npc: Sprite2D = $PovLayer/RootControl/NpcCoolerCustomerPov
@onready var _pov_hand: Sprite2D = $PovLayer/RootControl/WritingHand
@onready var _pov_phone_table: TextureRect = $PovLayer/RootControl/PhoneOnTablePov
@onready var _pov_phone_table_lit: TextureRect = $PovLayer/RootControl/PhoneOnTableLit2217Pov
@onready var _pov_empty_cup: TextureRect = $PovLayer/RootControl/EmptyCupPov
@onready var _pov_eat_hands: Sprite2D = $PovLayer/RootControl/EatHandsPov
@onready var _pov_phone_2217_hand: Sprite2D = $PovLayer/RootControl/Phone2217HandPov
@onready var _pov_flicker: ColorRect = $PovLayer/RootControl/CoolerFlicker
@onready var _ending: Control = $CompletionLayer/RootControl
@onready var _ending_title: Label = $CompletionLayer/RootControl/Center/Lines/Title
@onready var _ending_text: Label = $CompletionLayer/RootControl/Center/Lines/Text


func _ready() -> void:
	super._ready()
	DialogueBox.reset_session_hints()
	Interactable.reset_session_categories()
	_pose_note.hide()
	_clock.hide()
	_spicy_btn.pressed.connect(_on_flavor_chosen.bind(&"spicy"))
	_chicken_btn.pressed.connect(_on_flavor_chosen.bind(&"chicken"))
	_cancel_picker_btn.pressed.connect(_close_noodle_picker)
	for pb: Button in [_spicy_btn, _chicken_btn, _cancel_picker_btn]:
		pb.mouse_entered.connect(_play_ui_hover)
		pb.focus_entered.connect(_play_ui_hover)
	_store_area = _transition.current_area
	_standing_sprite.animation_changed.connect(_refresh_noodle_cup)
	_transition.fade_finished.connect(_on_story_fade_finished)
	_ui.dialogue_line_changed.connect(_on_story_line_changed)
	$CompletionLayer/RootControl/Center/Lines/Restart.pressed.connect(_restart_story)
	$CompletionLayer/RootControl/Center/Lines/BackToTitle.pressed.connect(_on_title_requested)
	if _store_area == null or _store_area.area_id != &"store":
		_fail_story("Không tìm thấy khu vực cửa hàng.")
		return
	for dialogue: DialogueSequence in [
			study_dialogue, study_pov_dialogue, hunger_dialogue, checkout_dialogue,
			departure_dialogue]:
		if dialogue == null or not dialogue.get_validation_error().is_empty():
			_fail_story("Dữ liệu hội thoại bị thiếu hoặc không hợp lệ.")
			return
	_player.global_position = _marker(&"StudySeat")
	_study_writing = true
	_set_seated(true)
	set_study_pose(&"sit_study")
	_refresh_store()
	_atmo = _store_area.get_node_or_null("Atmosphere")
	if _atmo != null and _atmo.has_method("set_player_ref"):
		_atmo.call("set_player_ref", _player)
	_build_staff_repeat_dialogue()
	_measured_timings["start_sec"] = _game_clock
	var sm: Node = get_node_or_null("/root/SoundManager")
	if sm != null:
		sm.call("start_store_ambience")
	_play_dialogue(PrologueSequence.STORE_STUDY, study_dialogue)


func _unhandled_input(event: InputEvent) -> void:
	if is_instance_valid(_noodle_picker) and _noodle_picker.visible and not _router.exiting and not get_tree().paused:
		if event.is_action_pressed("pause"):
			get_viewport().set_input_as_handled()
			_close_noodle_picker()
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
	if _meal_dark_hold_left > 0.0 and _fade_purpose == &"meal_out":
		_meal_dark_hold_left = maxf(0.0, _meal_dark_hold_left - delta)
		if _meal_dark_hold_left <= 0.0 and not _transition.is_busy():
			_start_fade(&"meal_in", false)
	if _phone_table_lit_timer > 0.0 and _pov_mode == &"after_eat":
		_phone_table_lit_timer = maxf(0.0, _phone_table_lit_timer - delta)
		if _phone_table_lit_timer <= 0.0:
			_set_pov_mode(&"after_eat_phone_lit")
	if _presentation == &"study" and _study_sprite.visible:
		var write_tick: bool = _study_writing and int(_pose_elapsed * 3.8) % 2 == 1
		_study_sprite.texture = STUDY_WRITE2_TEX if write_tick else STUDY_IDLE_TEX
		if write_tick and _pose_elapsed - _last_pen_sfx_t >= 0.65:
			_last_pen_sfx_t = _pose_elapsed
			_play_sfx(&"pen_write", -11.0, randf_range(0.92, 1.08))
	if _pov.visible:
		if is_instance_valid(_pov_hand) and _pov_hand.visible:
			_pov_hand.position = POV_HAND_BASE
			_pov_hand.frame = POV_HAND_FRAMES[int(_pose_elapsed * 3.8) % POV_HAND_FRAMES.size()]
		if is_instance_valid(_pov_phone_2217_hand) and _pov_phone_2217_hand.visible:
			_pov_phone_2217_hand.frame = int(_pose_elapsed / PHONE_2217_BREATH_TIME) % 2
		if is_instance_valid(_pov_cooler_npc) and _pov_cooler_npc.visible:
			var npc_t: float = fposmod(_pose_elapsed, 5.6)
			if npc_t < 1.30:
				_pov_cooler_npc.frame = 0
			elif npc_t < 2.25:
				_pov_cooler_npc.frame = 1
			elif npc_t < 3.25:
				_pov_cooler_npc.frame = 0
			elif npc_t < 4.55:
				_pov_cooler_npc.frame = 2
			else:
				_pov_cooler_npc.frame = 0
		if is_instance_valid(_pov_freshfood_npc) and _pov_freshfood_npc.visible:
			var ff_t: float = fposmod(_pose_elapsed + 2.4, 6.4)
			if ff_t < 1.60:
				_pov_freshfood_npc.frame = 0
			elif ff_t < 2.65:
				_pov_freshfood_npc.frame = 1
			elif ff_t < 3.70:
				_pov_freshfood_npc.frame = 0
			elif ff_t < 5.20:
				_pov_freshfood_npc.frame = 2
			else:
				_pov_freshfood_npc.frame = 0
		if is_instance_valid(_pov_flicker):
			var gs_f: Node = get_node_or_null("/root/GameSettings")
			var red_f: bool = false if gs_f == null else bool(gs_f.get("reduce_flicker"))
			var cycle: float = fmod(_pose_elapsed, 4.6)
			var flicker_alpha: float = 0.015 if red_f else (0.015 + 0.015 * sin(_pose_elapsed * 2.4))
			if not red_f and cycle > 4.35 and cycle < 4.48:
				flicker_alpha = 0.075
			_pov_flicker.color.a = flicker_alpha
	if _eat_active:
		if _eat_anim_playing:
			_eat_anim_timer += delta
			var eat_t: float = minf(_eat_anim_timer, EAT_BITE_DURATION)
			var acc: float = 0.0
			var frame_idx: int = 0
			for idx: int in range(EAT_FRAME_DURATIONS.size()):
				acc += EAT_FRAME_DURATIONS[idx]
				if eat_t < acc:
					frame_idx = idx
					break
			if is_instance_valid(_pov_eat_hands):
				_pov_eat_hands.frame = frame_idx
			if is_instance_valid(_pov_chicken_overlay) and _pov_chicken_overlay.visible:
				_pov_chicken_overlay.frame = frame_idx
			_arm.position.y = roundf(sin(_eat_anim_timer * 6.0) * 2.0)
			if _eat_anim_timer >= EAT_BITE_DURATION:
				_eat_anim_playing = false
				_eat_anim_timer = 0.0
				if is_instance_valid(_pov_eat_hands):
					_pov_eat_hands.frame = 0
				if _eat_bites_done >= REQUIRED_EAT_BITES:
					_finish_interactive_eat()
				elif _eat_bites_done < 2 and is_instance_valid(_pov_eat_hint):
					_pov_eat_hint.show()
		elif Input.is_action_pressed("interact") or Input.is_action_pressed("dialogue_advance"):
			_try_start_eat_bite()
	if _presentation == &"silence_hold" and _silence_hold_left > 0.0:
		_silence_hold_left = maxf(0.0, _silence_hold_left - delta)
		if _silence_hold_left <= 0.0:
			_measured_timings["silence_end_sec"] = _game_clock
			_presentation = &""
			_play_cue(PrologueSequence.STORE_PACK, PACK_TIME)
	if _hook_stage >= 0:
		_process_ending_hook(delta)
	if _pos_scan_left > 0.0:
		_pos_scan_left = maxf(0.0, _pos_scan_left - delta)
		if _pos_scan_left <= 0.0:
			_pos_badge.hide()
			_play_dialogue(PrologueSequence.STORE_CHECKOUT, _build_dynamic_checkout_dialogue())
	if _pour_active:
		_process_interactive_pour(delta)
	if _router.is_explore() and is_instance_valid(_player):
		_check_crossing_beats(_player.global_position.x)
	if _presentation == &"pour":
		_pour_stream.modulate.a = 0.65 + sin(_pose_elapsed * 8.0) * 0.25
	if _presentation == &"stand":
		var stand_frac: float = clampf(_pose_elapsed / STAND_TIME, 0.0, 1.0)
		_standing_sprite.position = STANDING_SPRITE_POSITION + Vector2(
			STAND_UP_TARGET_OFFSET.x,
			STAND_UP_TARGET_OFFSET.y * stand_frac
		)
	if _presentation == &"pack":
		var fraction: float = clampf(_pose_elapsed / PACK_TIME, 0.0, 1.0)
		_player.global_position = _stand_from.lerp(_stand_to, fraction)
	super._process(delta)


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


func _release_story() -> void:
	_presentation = &""
	_pose_note.hide()
	_pour_stream.hide()
	_standing_sprite.scale = Vector2.ONE
	_standing_sprite.position = STANDING_SPRITE_POSITION
	_restore_exploration()
	_ui.get_node("RootControl/PhoneButton").disabled = false
	if is_instance_valid(_store_area) and _store_area.area_id == &"store":
		_refresh_store()


func _set_seated(seated: bool) -> void:
	_seated_pose.visible = seated
	_standing_sprite.visible = not seated
	_study_sprite.hide()
	_frustrated_sprite.hide()
	for child: Node in _seated_pose.get_children():
		if child is Polygon2D:
			child.visible = seated
	_player.get_node("DialogueAnchor").position = Vector2(0, -44.0 if seated else -54.0)
	_player.get_node("Visuals").scale.x = 1.0


func set_study_pose(pose: StringName) -> void:
	if pose not in [&"sit_study", &"sit_frustrated"] or not _seated_pose.visible:
		return
	_study_sprite.texture = STUDY_IDLE_TEX
	_study_sprite.visible = pose == &"sit_study"
	_frustrated_sprite.visible = pose == &"sit_frustrated"
	for child: Node in _seated_pose.get_children():
		if child is Polygon2D:
			child.hide()
	_player.get_node("DialogueAnchor").position = Vector2(-46, -112)


func _play_dialogue(sequence_id: StringName, dialogue: DialogueSequence) -> void:
	_active_story_sequence = sequence_id
	if not _sequence.try_start(sequence_id, dialogue):
		_fail_story("Không thể bắt đầu hội thoại cửa hàng.")


func _play_cue(sequence_id: StringName, duration: float) -> void:
	_active_story_sequence = sequence_id
	if not _sequence.try_start_cue(sequence_id, duration):
		_fail_story("Không thể bắt đầu sự kiện cửa hàng.")


func _on_sequence_started(sequence_id: StringName) -> void:
	_lock_story()
	_pose_elapsed = 0.0
	_pour_stream.hide()
	_pose_note.hide()
	match sequence_id:
		PrologueSequence.STORE_STUDY:
			_presentation = &"study"
		PrologueSequence.STORE_STUDY_POV:
			_presentation = &"study_pov"
		PrologueSequence.STORE_HUNGER:
			_presentation = &"hunger"
		PrologueSequence.STORE_STAND, PrologueSequence.STORE_PACK:
			_presentation = &"stand" if sequence_id == PrologueSequence.STORE_STAND else &"pack"
			_stand_from = _player.global_position
			_stand_to = _stand_from + STAND_UP_TARGET_OFFSET \
				if _presentation == &"stand" else _marker(&"PackBelongings")
			if sequence_id == PrologueSequence.STORE_PACK:
				_phone_table_lit_timer = 0.0
				_set_pov_mode(&"off")
				_pov.hide()
				_set_pov_high_res_scaling(false)
				_ui.set_dialogue_bottom_mode(false)
			_set_seated(false)
			if sequence_id == PrologueSequence.STORE_STAND:
				_standing_sprite.position = STANDING_SPRITE_POSITION + Vector2(
					STAND_UP_TARGET_OFFSET.x, 0)
				_player.play_stand_up()
				_play_sfx(&"chair_scrape", -6.0)
			else:
				_play_sfx(&"chair_scrape", -8.0)
		PrologueSequence.STORE_PICKUP:
			_presentation = &"pickup"
			_play_sfx(&"cup_pickup", -5.0)
		PrologueSequence.STORE_CHECKOUT:
			_presentation = &"checkout"
		PrologueSequence.STORE_POUR:
			_presentation = &"pour"
			_pour_stream.show()
			_play_sfx(&"cup_lid_open", -6.0)
			var sm_pour: Node = get_node_or_null("/root/SoundManager")
			if sm_pour != null:
				sm_pour.call("start_water_pour")
		PrologueSequence.STORE_EAT:
			_presentation = &"eat"
			_last_slurp_cycle = -1
			_player.global_position = _marker(&"EatSeat")
			_set_seated(true)
			_set_pov_high_res_scaling(true)
			_set_pov_mode(&"eat")
			_pov.show()
			_ui.set_dialogue_bottom_mode(true)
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
		_fail_story("Không thể hiển thị hội thoại cửa hàng.")


func _on_story_line_changed(line: DialogueLine) -> void:
	if _router.exiting or get_tree().paused:
		return
	if _active_story_sequence == PrologueSequence.STORE_STUDY:
		if line.line_id == &"store_study_01":
			_study_writing = false
			set_study_pose(&"sit_frustrated")
		elif line.line_id == &"store_study_02":
			_study_writing = true
			set_study_pose(&"sit_study")
	if line.speaker_id == &"staff" or line.speaker == "Nhân viên":
		_staff_anchor.global_position = _marker(&"StaffPosition") + Vector2(118, -112)
		_ui.set_dialogue_anchor(_staff_anchor)
	else:
		_ui.set_dialogue_anchor(_player.get_node("DialogueAnchor"))
	if _active_story_sequence == PrologueSequence.STORE_CHECKOUT:
		if line.line_id == &"store_checkout_02":
			_play_sfx(&"barcode_beep", -5.0)
		elif line.line_id == &"store_checkout_03":
			_play_sfx(&"cash_coins", -5.0)
		elif line.line_id == &"store_checkout_04":
			_play_sfx(&"receipt_print", -5.0)
	if _active_story_sequence == PrologueSequence.STORE_DEPARTURE \
			and line.line_id == &"store_departure_phone":
		_phone_table_lit_timer = 0.0
		_clock.hide()
		_play_sfx(&"phone_unlock", -5.0)
		_set_pov_mode(&"phone_2217")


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
			_start_fade(&"pov_exit_out", true)
		PrologueSequence.STORE_HUNGER:
			_play_cue(PrologueSequence.STORE_STAND, STAND_TIME)
		PrologueSequence.STORE_STAND:
			_player.global_position = _stand_to
			_standing_sprite.position = STANDING_SPRITE_POSITION
			_standing_sprite.play(&"idle_right")
			_measured_timings["explore_sec"] = _game_clock
			_commit_and_release(PrologueProgress.STORE_INTRO_DONE)
		PrologueSequence.STORE_PICKUP:
			_commit_and_release(PrologueProgress.STORE_NOODLES_TAKEN)
		PrologueSequence.STORE_CHECKOUT:
			_receipt_2217_printed = true
			_commit_and_release(PrologueProgress.STORE_PAID)
		PrologueSequence.STORE_POUR:
			var sm_stop_pour: Node = get_node_or_null("/root/SoundManager")
			if sm_stop_pour != null:
				sm_stop_pour.call("stop_water_pour")
			_commit_and_release(PrologueProgress.STORE_PREPARED)
		PrologueSequence.STORE_DEPARTURE:
			_start_fade(&"silence_enter_out", true)
		PrologueSequence.STORE_PACK:
			_player.global_position = _stand_to
			_commit_and_release(PrologueProgress.STORE_READY_TO_LEAVE)


func _commit_and_release(step_id: StringName) -> void:
	if not _progress.complete_step(step_id):
		_fail_story("Sự kiện không khớp tiến trình cửa hàng.")
		return
	if step_id in [PrologueProgress.STORE_PAID, PrologueProgress.STORE_READY_TO_LEAVE]:
		save_checkpoint_now()
	_release_story()


func save_checkpoint_now() -> void:
	var steps_str: Array[String] = []
	for s: StringName in _progress._completed_steps:
		steps_str.append(String(s))
	var effects: Array[String] = []
	if _atmo != null and _atmo.has_method("get_world_effects_list"):
		effects = _atmo.call("get_world_effects_list")
	CheckpointManager.save_checkpoint({
		"steps": steps_str,
		"flavor": String(_progress.selected_noodle_flavor),
		"receipt_2217": _receipt_2217_printed,
		"player_x": _player.global_position.x,
		"player_y": _player.global_position.y,
	})


func apply_checkpoint(data: Dictionary) -> void:
	if data.is_empty():
		return
	_active_story_sequence = &""
	_fade_purpose = &""
	_presentation = &""
	_study_writing = false
	_sequence.cancel()
	_transition.cancel()
	if _ui.is_dialogue_active():
		while _ui.is_dialogue_active():
			_ui._dialogue_box.finish_typing()
			_ui.advance_dialogue()
	_progress.reset()
	var steps_var: Variant = data.get("steps", [])
	if steps_var is Array:
		for s: Variant in steps_var as Array:
			_progress._completed_steps.append(StringName(str(s)))
	_progress.selected_noodle_flavor = StringName(str(data.get("flavor", "spicy")))
	_receipt_2217_printed = bool(data.get("receipt_2217", false))
	_set_pov_mode(&"off")
	_pov.hide()
	_set_pov_high_res_scaling(false)
	_ui.set_dialogue_bottom_mode(false)
	_set_seated(false)
	_standing_sprite.position = STANDING_SPRITE_POSITION
	_standing_sprite.play(&"idle_right")
	_player.global_position = Vector2(float(data.get("player_x", 544.0)), float(data.get("player_y", 329.0)))
	if _progress.has_completed(PrologueProgress.STORE_EATEN):
		_set_late_night_customers_visible(false)
		if _atmo != null:
			if _atmo.has_method("kill_led_panel"):
				_atmo.call("kill_led_panel", 4, false)
			if _atmo.has_method("set_night_stage"):
				_atmo.call("set_night_stage", &"after_2217")
		var sm: Node = get_node_or_null("/root/SoundManager")
		if sm != null:
			sm.call("drop_fridge_hum", 0.4)
	_progress.progress_changed.emit()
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
				_set_pov_high_res_scaling(true)
				_set_pov_mode(&"study")
				_pov.show()
				_play_sfx(&"page_turn", -7.0)
				_ui.set_dialogue_bottom_mode(true)
				_start_fade(&"pov_enter_in", false)
		&"pov_enter_in":
			if not faded_out:
				_fade_purpose = &""
				_play_dialogue(PrologueSequence.STORE_STUDY_POV, study_pov_dialogue)
		&"pov_exit_out":
			if faded_out:
				_set_pov_mode(&"off")
				_pov.hide()
				_set_pov_high_res_scaling(false)
				_ui.set_dialogue_bottom_mode(false)
				_start_fade(&"pov_exit_in", false)
		&"pov_exit_in":
			if not faded_out:
				_fade_purpose = &""
				_play_dialogue(PrologueSequence.STORE_HUNGER, hunger_dialogue)
		&"meal_out":
			if faded_out:
				_set_late_night_customers_visible(false)
				if _atmo != null and _atmo.has_method("set_night_stage"):
					_atmo.call("set_night_stage", &"after_2217")
				_set_pov_mode(&"after_eat")
				var sm_drop: Node = get_node_or_null("/root/SoundManager")
				if sm_drop != null:
					sm_drop.call("drop_fridge_hum", 1.2)
				_meal_dark_hold_left = MEAL_DARK_HOLD_TIME
		&"meal_in":
			if not faded_out:
				_fade_purpose = &""
				if not _progress.complete_step(PrologueProgress.STORE_EATEN):
					_fail_story("Chưa đủ điều kiện kết thúc bữa ăn.")
					return
				_phone_table_lit_timer = PHONE_TABLE_LIT_DELAY
				_play_sfx(&"phone_vibrate", -5.0)
				_play_dialogue(PrologueSequence.STORE_DEPARTURE, departure_dialogue)
		&"silence_enter_out":
			if faded_out:
				_phone_table_lit_timer = 0.0
				_set_pov_mode(&"off")
				_pov.hide()
				_set_pov_high_res_scaling(false)
				_ui.set_dialogue_bottom_mode(false)
				_start_fade(&"silence_enter_in", false)
		&"silence_enter_in":
			if not faded_out:
				_fade_purpose = &""
				_presentation = &"silence_hold"
				_silence_hold_left = SILENCE_HOLD_TIME
				_measured_timings["silence_start_sec"] = _game_clock
		&"demo_end_out":
			if faded_out:
				_fade_purpose = &""
				_clock.hide()
				_hook_image.hide()
				_hook_msg.show()
				_ending_menu.hide()
				_ending.show()
				_hook_stage = 0
				_hook_timer = 2.2
				_play_sfx(&"phone_vibrate", -4.0)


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
		if target.interaction_id == &"store_checkout" and _progress.has_completed(PrologueProgress.STORE_PAID):
			var c_visit: int = int(_examine_counts.get(&"checkout_repeat", 0))
			_examine_counts[&"checkout_repeat"] = c_visit + 1
			if c_visit == 0 and _staff_repeat_dialogue != null:
				_examine_counts[&"store_checkout"] = 1
				_staff_anchor.global_position = _marker(&"StaffPosition") + Vector2(118, -112)
				_ui.set_dialogue_anchor(_staff_anchor)
				start_dialogue(_staff_repeat_dialogue)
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
			_play_sfx(&"door_chime", -4.0)
			_play_sfx(&"door_slide", -4.0)
			_start_fade(&"demo_end_out", true)


func _on_progress_changed() -> void:
	if is_instance_valid(_store_area) and _store_area.area_id == &"store" and not _router.exiting:
		_refresh_store()


func _refresh_noodle_cup() -> void:
	if not is_instance_valid(_store_area) or _store_area.area_id != &"store":
		_player.idle_holding_enabled = false
		_cup.hide()
		return
	var state: PrologueProgress.NoodleState = _progress.get_noodle_state()
	var has_cup: bool = state > PrologueProgress.NoodleState.NONE and state < PrologueProgress.NoodleState.EATEN
	var on_table: bool = _presentation == &"eat" or _fade_purpose in [&"meal_out", &"meal_in"]
	var table_cup: Sprite2D = _store_area.get_node("Furnishings/StudyDesk/TableNoodleCup")
	if state == PrologueProgress.NoodleState.EATEN:
		table_cup.visible = true
		table_cup.texture = CUP_EMPTY
	else:
		table_cup.visible = has_cup and on_table
		table_cup.texture = CUP_OPEN
	_player.idle_holding_enabled = (
		has_cup and not on_table and _presentation != &"pour"
		and state in [PrologueProgress.NoodleState.UNPAID, PrologueProgress.NoodleState.PAID]
		and _standing_sprite.visible
	)
	var hide_carried_cup: bool = (
		_standing_sprite.animation == &"idle_holding"
		or String(_standing_sprite.animation).begins_with("walk")
	)
	_cup.visible = has_cup and not on_table and not hide_carried_cup
	_cup.texture = CUP_OPEN if state == PrologueProgress.NoodleState.PREPARED or _presentation == &"pour" else CUP_CLOSED
	_cup.position = Vector2(12, -29) if _presentation == &"pour" else Vector2(12, -31)
	var cup_tint := Color(0.92, 1.0, 0.56, 1.0) if _progress.selected_noodle_flavor == &"chicken" else Color.WHITE
	_cup.modulate = cup_tint
	table_cup.modulate = cup_tint


func _refresh_store() -> void:
	var state: PrologueProgress.NoodleState = _progress.get_noodle_state()
	_refresh_noodle_cup()
	var ready: bool = _progress.has_completed(PrologueProgress.STORE_READY_TO_LEAVE)
	_backpack.visible = ready
	_store_area.get_node("Furnishings/Chair/Backpack").visible = not ready
	_store_area.get_node("Furnishings/StudyDesk/Notebook").visible = not ready
	_store_area.get_node("Furnishings/StudyDesk/Pen").hide()
	$EmptyCup.hide()
	_set_action_label("Noodles", "Chọn mì" if state == PrologueProgress.NoodleState.NONE else "Đã chọn mì")
	_set_action_label("Checkout", "Thanh toán" if state == PrologueProgress.NoodleState.UNPAID else "Quầy thu ngân")
	_set_action_label("HotWater", "Trụng mì" if state == PrologueProgress.NoodleState.PAID else "Trạm nước nóng")
	_set_action_label("StudyDesk", "Ngồi ăn" if state == PrologueProgress.NoodleState.PREPARED else "Bàn học")
	_set_action_label("Exit", "Ra ngoài" if ready else "Kiểm tra cửa")
	if is_instance_valid(_ui) and _ui.has_method("update_phone_state"):
		_ui.update_phone_state(int(state), _progress.get_flavor_title(), _progress.get_flavor_price_text(), _receipt_2217_printed)
	if _router.is_explore():
		_feedback.text = _goal()


func _set_action_label(node_name: String, text: String) -> void:
	var target: Interactable = _store_area.get_node("Interactables/" + node_name)
	target.action_label = text
	if target == _focused_target:
		target.set_focused(true)


func _goal() -> String:
	return ""


func _fail_story(reason: String) -> void:
	_active_story_sequence = &""
	_fade_purpose = &""
	_eat_active = false
	_hook_stage = -1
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


func _exit_tree() -> void:
	var sm_exit: Node = get_node_or_null("/root/SoundManager")
	if sm_exit != null:
		sm_exit.call("stop_all_ambience")
	_set_pov_high_res_scaling(false)


func _play_sfx(sfx_name: StringName, volume_db: float = -4.0, pitch: float = 1.0) -> void:
	var sm: Node = get_node_or_null("/root/SoundManager")
	if sm != null:
		sm.call("play_sfx", sfx_name, volume_db, pitch)


func _set_late_night_customers_visible(show_customers: bool) -> void:
	# Ẩn khách mua đồ (NPC #2 & #3) lúc 22:17 để cửa hàng vắng đi về khuya; giữ nguyên NPC #1 ở quầy bar.
	if is_instance_valid(_pov_cooler_npc):
		_pov_cooler_npc.visible = show_customers
	if is_instance_valid(_pov_freshfood_npc):
		_pov_freshfood_npc.visible = show_customers
	if is_instance_valid(_store_area):
		for rel: String in ["Furnishings/NpcCoolerCustomer", "Furnishings/NpcFreshFoodCustomer"]:
			var npc_node: Node = _store_area.get_node_or_null(rel)
			if npc_node is CanvasItem:
				(npc_node as CanvasItem).visible = show_customers


func _show_minh_bark(key: StringName, lines: Array[String]) -> void:
	if lines.is_empty():
		return
	var idx: int = int(_examine_counts.get(key, 0)) % lines.size()
	_examine_counts[key] = idx + 1
	_ui.show_thought_bark(lines[idx], _player.get_node("DialogueAnchor"))


func _show_store_examine_bark(interaction_id: StringName) -> void:
	var state: int = int(_progress.get_noodle_state())
	var prev: int = int(_examine_counts.get(interaction_id, 0))
	var visit: int = prev + 1
	_examine_counts[interaction_id] = visit
	var entry: Dictionary = ExamineBarkDatabase.query_entry(
		interaction_id, state, visit, _progress.selected_noodle_flavor
	)
	if entry.is_empty():
		return
	var effect: StringName = entry.get("world_effect", &"")
	if not effect.is_empty():
		if effect == &"receipt_2217":
			_receipt_2217_printed = true
		if _atmo != null and _atmo.has_method("apply_world_effect"):
			_atmo.call("apply_world_effect", effect)
	var lines_var: Variant = entry.get("lines", [])
	if lines_var is Array and not (lines_var as Array).is_empty():
		var lines: Array = lines_var as Array
		var msg: String = str(lines[prev % lines.size()])
		_ui.show_thought_bark(msg, _player.get_node("DialogueAnchor"))


func _set_pov_mode(mode: StringName) -> void:
	_pov_mode = mode
	if is_instance_valid(_pov_study_bg):
		_pov_study_bg.visible = mode == &"study"
	if is_instance_valid(_pov_hand):
		_pov_hand.visible = mode == &"study"
	if is_instance_valid(_pov_eat_bg):
		_pov_eat_bg.visible = mode in [&"eat", &"after_eat", &"after_eat_phone_lit", &"phone_2217"]
	if is_instance_valid(_pov_phone_table):
		_pov_phone_table.visible = mode in [&"eat", &"after_eat"]
	if is_instance_valid(_pov_phone_table_lit):
		_pov_phone_table_lit.visible = mode == &"after_eat_phone_lit"
	if is_instance_valid(_pov_empty_cup):
		_pov_empty_cup.visible = mode in [&"after_eat", &"after_eat_phone_lit", &"phone_2217"]
	if is_instance_valid(_pov_eat_hands):
		_pov_eat_hands.visible = mode == &"eat"
		_pov_eat_hands.frame = 0
	if is_instance_valid(_pov_chicken_overlay):
		_pov_chicken_overlay.visible = (mode == &"eat" and _progress.selected_noodle_flavor == &"chicken")
		_pov_chicken_overlay.frame = 0
	if is_instance_valid(_pov_phone_2217_hand):
		_pov_phone_2217_hand.visible = mode == &"phone_2217"
		_pov_phone_2217_hand.frame = 0


func _set_pov_high_res_scaling(enabled: bool) -> void:
	if _pov_scale_active == enabled:
		return
	var win: Window = get_window()
	if win == null:
		return
	if enabled:
		_saved_scale_mode = win.content_scale_mode
		win.content_scale_mode = Window.CONTENT_SCALE_MODE_CANVAS_ITEMS
	else:
		win.content_scale_mode = _saved_scale_mode
	_pov_scale_active = enabled


func _restart_story() -> void:
	if _router.exiting:
		return
	_router.exiting = true
	CheckpointManager.clear_checkpoint()
	_eat_active = false
	_eat_anim_playing = false
	_pour_active = false
	_pour_elapsed = 0.0
	_pour_progress_val = 0.0
	_pos_scan_left = 0.0
	if is_instance_valid(_noodle_picker):
		_noodle_picker.hide()
	if is_instance_valid(_pour_hud):
		_pour_hud.hide()
	if is_instance_valid(_pos_badge):
		_pos_badge.hide()
	_silence_hold_left = 0.0
	_hook_stage = -1
	_meal_dark_hold_left = 0.0
	_phone_table_lit_timer = 0.0
	_examine_counts.clear()
	_ui.hide_thought_bark()
	_set_pov_mode(&"off")
	var sm_rst: Node = get_node_or_null("/root/SoundManager")
	if sm_rst != null:
		sm_rst.call("stop_water_pour")
	_sequence.cancel()
	_transition.cancel()
	_pause_menu.shutdown()
	get_tree().paused = false
	process_mode = Node.PROCESS_MODE_DISABLED
	# Hosted by Main: let the host free this session and spawn a clean one.
	if not replay_requested.get_connections().is_empty():
		replay_requested.emit()
		return
	# F6 runs this scene without a host, so there is nothing else to restart.
	get_tree().call_deferred("change_scene_to_file", STORY_PATH)


func _build_staff_repeat_dialogue() -> void:
	var line := DialogueLine.new()
	line.line_id = &"store_checkout_repeat"
	line.speaker = "Nhân viên"
	line.speaker_id = &"staff"
	line.text = "Cảm ơn em. Nước nóng ở gần bàn nhé."
	line.line_type = DialogueLine.LineType.SPOKEN
	line.silent_typewriter = true
	var seq := DialogueSequence.new()
	seq.dialogue_id = &"store_checkout_repeat"
	seq.lines = Array([line], TYPE_OBJECT, &"Resource", DialogueLine)
	_staff_repeat_dialogue = seq


func _start_interactive_eat() -> void:
	_lock_story()
	_presentation = &"eat"
	_pose_elapsed = 0.0
	_eat_active = true
	_eat_bites_done = 0
	_eat_anim_playing = false
	_eat_anim_timer = 0.0
	_measured_timings["eat_start_sec"] = _game_clock
	_player.global_position = _marker(&"EatSeat")
	_set_seated(true)
	_set_pov_high_res_scaling(true)
	_set_pov_mode(&"eat")
	_pov.show()
	_ui.set_dialogue_bottom_mode(true)
	_refresh_noodle_cup()
	if is_instance_valid(_pov_eat_hint):
		_pov_eat_hint.show()
	if _atmo != null and _atmo.has_method("set_night_stage"):
		_atmo.call("set_night_stage", &"eating")


func _try_start_eat_bite() -> void:
	if not _eat_active or _eat_anim_playing:
		return
	if _eat_bites_done >= REQUIRED_EAT_BITES:
		return
	_eat_bites_done += 1
	_eat_anim_playing = true
	_eat_anim_timer = 0.0
	if is_instance_valid(_pov_eat_hint):
		_pov_eat_hint.hide()
	var sm: Node = get_node_or_null("/root/SoundManager")
	if sm != null:
		sm.call("play_slurp")
	if _eat_bites_done == 2:
		_depart_customer_gradually("Furnishings/NpcFreshFoodCustomer", _pov_freshfood_npc, -12.0)
	elif _eat_bites_done == 4:
		_depart_customer_gradually("Furnishings/NpcCoolerCustomer", _pov_cooler_npc, -10.0)
		if _atmo != null and _atmo.has_method("kill_led_panel"):
			_atmo.call("kill_led_panel", 4, true)


func _depart_customer_gradually(world_rel: String, pov_node: Sprite2D, vol_db: float) -> void:
	_play_sfx(&"door_chime", vol_db)
	_play_sfx(&"door_slide", vol_db - 2.0)
	if is_instance_valid(pov_node) and pov_node.visible:
		var tw := create_tween()
		tw.tween_property(pov_node, "modulate:a", 0.0, 1.35)
		tw.tween_callback(pov_node.hide)
	if is_instance_valid(_store_area):
		var wn: Node = _store_area.get_node_or_null(world_rel)
		if wn is CanvasItem:
			var ci := wn as CanvasItem
			var tw_w := create_tween()
			tw_w.tween_property(ci, "modulate:a", 0.0, 1.35)
			tw_w.tween_callback(ci.hide)


func _finish_interactive_eat() -> void:
	_eat_active = false
	_eat_anim_playing = false
	_presentation = &""
	_measured_timings["eat_end_sec"] = _game_clock
	if is_instance_valid(_pov_eat_hint):
		_pov_eat_hint.hide()
	_play_sfx(&"cup_set_down", -4.0)
	_start_fade(&"meal_out", true)


func _check_crossing_beats(px: float) -> void:
	if not _crossing_car_done and _progress.has_completed(PrologueProgress.STORE_INTRO_DONE) and px > 760.0:
		_crossing_car_done = true
		_play_sfx(&"door_slide", -18.0, 0.72)
	if not _phantom_door_done and _progress.has_completed(PrologueProgress.STORE_PREPARED) and px < 920.0:
		_phantom_door_done = true
		_trigger_phantom_exit_door()


func _trigger_phantom_exit_door() -> void:
	_play_sfx(&"door_chime", -9.0)
	_play_sfx(&"door_slide", -13.0)
	if not is_instance_valid(_store_area):
		return
	var door_spr: Node = _store_area.get_node_or_null("Furnishings/ExitDoor/DoorSprite")
	if door_spr is Sprite2D:
		var ds := door_spr as Sprite2D
		var base_x: float = ds.position.x
		var tw := create_tween()
		tw.tween_property(ds, "position:x", base_x + 5.0, 0.25)
		tw.tween_interval(0.35)
		tw.tween_property(ds, "position:x", base_x, 0.30)


func _process_ending_hook(delta: float) -> void:
	_hook_timer -= delta
	if _hook_timer > 0.0:
		return
	match _hook_stage:
		0:
			# Phone text gone -> elevator ding & 4th floor reveal
			_hook_stage = 1
			_hook_timer = 3.0
			_hook_msg.hide()
			_hook_image.modulate = Color(1, 1, 1, 1)
			_hook_image.show()
			_play_sfx(&"elevator_ding", -4.0)
			var sm: Node = get_node_or_null("/root/SoundManager")
			if sm != null:
				sm.call("start_ending_drone")
		1:
			# Cut to pure dark silence before minimalist menu
			_hook_stage = 2
			_hook_timer = 0.85
			_hook_image.hide()
		2:
			_hook_stage = -1
			_ending_title.text = "THE FOURTH FLOOR"
			_ending_text.text = ""
			_ending_text.hide()
			_ending_menu.show()
			var rb: Button = _ending_menu.get_node_or_null("Lines/Restart") as Button
			if rb != null:
				rb.grab_focus()


func is_eating_active() -> bool:
	return _eat_active


func get_measured_timings() -> Dictionary:
	return _measured_timings.duplicate()


func _play_ui_hover() -> void:
	var sm: Node = get_node_or_null("/root/SoundManager")
	if sm != null:
		sm.call("play_ui_hover")


func _open_noodle_picker() -> void:
	_ui.hide_thought_bark()
	_begin_ui_context(SessionInputRouter.InputContext.MODAL)
	_noodle_picker.show()
	_spicy_btn.grab_focus()


func _close_noodle_picker() -> void:
	if is_instance_valid(_noodle_picker):
		_noodle_picker.hide()
	_play_sfx(&"ui_select", -8.0)
	_restore_exploration()


func _on_flavor_chosen(flavor: StringName) -> void:
	_progress.selected_noodle_flavor = flavor
	_play_sfx(&"ui_select", -6.0)
	_noodle_picker.hide()
	_restore_exploration()
	_play_cue(PrologueSequence.STORE_PICKUP, 0.5)


func _start_checkout_scan() -> void:
	_lock_story()
	_presentation = &"checkout"
	_pos_badge_lbl.text = "POS · Quét %s (%s)" % [_progress.get_flavor_title(), _progress.get_flavor_price_text()]
	_pos_badge.show()
	_play_sfx(&"barcode_beep", -4.0)
	_pos_scan_left = 0.50


func _build_dynamic_checkout_dialogue() -> DialogueSequence:
	var base: DialogueSequence = checkout_dialogue
	var cloned := DialogueSequence.new()
	cloned.dialogue_id = base.dialogue_id
	var new_lines: Array[DialogueLine] = []
	for line: DialogueLine in base.lines:
		var nl := line.duplicate() as DialogueLine
		if nl.line_id == &"store_checkout_02":
			nl.text = "Ừ, %s của em %s nhé." % [_progress.get_flavor_title(), _progress.get_flavor_price_text()]
		new_lines.append(nl)
	cloned.lines = new_lines
	return cloned


func _start_interactive_pour() -> void:
	_lock_story()
	_presentation = &"pour"
	_pose_elapsed = 0.0
	_pour_active = true
	_pour_elapsed = 0.0
	_pour_stream.show()
	_pour_bar.value = _pour_progress_val * 100.0
	_pour_hud.show()
	_play_sfx(&"cup_lid_open", -6.0)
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
	if holding:
		_pour_progress_val = minf(1.0, _pour_progress_val + delta / POUR_HOLD_TIME)
		_pour_bar.value = _pour_progress_val * 100.0
		var sm: Node = get_node_or_null("/root/SoundManager")
		if sm != null:
			sm.call("set_water_pour_progress", _pour_progress_val)
	if _pour_progress_val >= 1.0:
		_pour_active = false
		_pour_hud.hide()
		_pour_stream.hide()
		_pour_progress_val = 0.0
		var sm_done: Node = get_node_or_null("/root/SoundManager")
		if sm_done != null:
			sm_done.call("stop_water_pour")
		_commit_and_release(PrologueProgress.STORE_PREPARED)


func _cancel_incomplete_pour() -> void:
	_pour_active = false
	_pour_hud.hide()
	_pour_stream.hide()
	var sm: Node = get_node_or_null("/root/SoundManager")
	if sm != null:
		sm.call("stop_water_pour")
	_play_sfx(&"interact_fail", -5.0)
	_release_story()
	_ui.show_thought_bark("Chưa đủ nước sôi... giữ E thêm chút nữa.", _player.get_node("DialogueAnchor"))


func set_pour_test_hold(enabled: bool) -> void:
	_pour_hold_test_override = enabled
