class_name StoreSessionBase
extends Node2D
## Persistent store session base: one input router, area transitions, continuous Y-sort, and local progress.

signal title_requested
signal replay_requested

@export var table_dialogue: DialogueSequence
@export var box_dialogue: DialogueSequence
@export var sequence_test_enabled: bool = true

var _focused_target: Interactable
var _router: SessionInputRouter = SessionInputRouter.new()
var _interactions: SessionInteractionLog = SessionInteractionLog.new()
var _cam_x: float = 0.0
var _cam_initialized: bool = false

@onready var _player: CharacterBody2D = $Player
@onready var _camera: Camera2D = $Camera2D
@onready var _sensor: InteractionSensor = $Player/InteractionSensor
@onready var _feedback: Label = $TestOverlay/Feedback
@onready var _ui: PrologueUI = $UI
@onready var _progress: PrologueProgress = $Progress
@onready var _sequence: PrologueSequence = $SequenceDirector
@onready var _progress_label: Label = $TestOverlay/ProgressStatus
@onready var _pause_menu: PauseMenu = $PauseLayer
@onready var _transition: SceneTransition = $TransitionController


func _ready() -> void:
	_sensor.target_changed.connect(_on_target_changed)
	_sensor.interaction_requested.connect(_on_interaction_requested)
	_ui.phone_requested.connect(open_test_modal)
	_ui.panel_closed.connect(_on_panel_closed)
	_ui.dialogue_finished.connect(_on_dialogue_finished)
	_ui.set_dialogue_anchor($Player/DialogueAnchor)
	_sequence.sequence_started.connect(_on_sequence_started)
	_sequence.dialogue_requested.connect(_on_sequence_dialogue_requested)
	_sequence.sequence_finished.connect(_on_sequence_finished)
	_progress.progress_changed.connect(_on_progress_changed)
	_on_progress_changed()
	_pause_menu.title_requested.connect(_on_title_requested)
	_transition.transition_started.connect(_on_transition_started)
	_transition.transition_finished.connect(_on_transition_finished)
	_transition.transition_failed.connect(_on_transition_failed)
	if not _transition.configure($AreaContainer, _player, _camera, _sensor, _progress):
		_player.movement_enabled = false
		_sensor.interaction_enabled = false
		push_error("Không khởi tạo được khu vực cửa hàng.")
	if is_instance_valid(_transition.current_area) and _transition.current_area.area_id == &"store":
		_player.planar_movement_enabled = true
	snap_camera_to_player()
	PrototypeDisplay.fit_window_to_screen(get_window())


func snap_camera_to_player() -> void:
	if not is_instance_valid(_player) or not is_instance_valid(_camera):
		return
	_cam_x = clampf(_player.position.x, float(_camera.limit_left) + 320.0, float(_camera.limit_right) - 320.0)
	_cam_initialized = true
	_camera.position.x = roundf(_cam_x)


func _process(delta: float) -> void:
	if not _router.is_transition() and is_instance_valid(_player) and is_instance_valid(_camera):
		if not _cam_initialized:
			snap_camera_to_player()
		var look_offset: float = 0.0
		if _player.facing_dir == &"right":
			var p_vis := _player.get_node_or_null("Visuals") as Node2D
			look_offset = -22.0 if (p_vis != null and p_vis.scale.x < 0.0) else 22.0
		var focus_pull: float = 0.0
		if _router.is_explore() and is_instance_valid(_focused_target):
			focus_pull = clampf(_focused_target.global_position.x - _player.global_position.x, -48.0, 48.0) * (14.0 / 48.0)
		var min_c: float = float(_camera.limit_left) + 320.0
		var max_c: float = float(_camera.limit_right) - 320.0
		var target_cam_x: float = clampf(_player.position.x + look_offset + focus_pull, min_c, max_c)
		var alpha: float = 1.0 - exp(-6.0 * clampf(delta, 0.0, 0.1))
		_cam_x = lerpf(_cam_x, target_cam_x, alpha)
		_camera.position.x = roundf(_cam_x)
	if is_instance_valid(_player):
		if _player.planar_movement_enabled:
			_player.z_index = clampi(int(round(_player.position.y)) - 300, 1, 80)
		else:
			_player.z_index = 15
	_sync_interaction_permission()


func _unhandled_input(event: InputEvent) -> void:
	if _router.exiting or get_tree().paused:
		return
	if _router.is_modal() and _ui.is_modal_open():
		if (event.is_action_pressed("phone") or event.is_action_pressed("pause") or event.is_action_pressed("backlog")) and not event.is_echo():
			get_viewport().set_input_as_handled()
			if _ui.has_method("is_backlog_open") and _ui.is_backlog_open():
				_ui.close_backlog()
			else:
				_ui.close_phone()
			return
	if _router.blocks_world_input() or _router.is_modal():
		if event.is_action("interact") or event.is_action("dialogue_advance"):
			get_viewport().set_input_as_handled()
		return
	if event.is_echo():
		return
	if _router.is_dialogue():
		if event.is_action_pressed("pause") and not event.is_echo() and get_tree().get_nodes_in_group("optional_npc_banter").size() > 0:
			get_viewport().set_input_as_handled()
			_ui.cancel_optional_dialogue()
			return
		if _ui.has_dialogue_choices():
			if event.is_action_pressed("interact") and not event.is_echo():
				get_viewport().set_input_as_handled()
				_ui.advance_dialogue()
			return
		if event.is_action_pressed("dialogue_advance"):
			get_viewport().set_input_as_handled()
			_ui.advance_dialogue()
		return
	if event.is_action_pressed("backlog"):
		get_viewport().set_input_as_handled()
		if _player.movement_enabled and _ui.has_method("open_backlog"):
			_begin_ui_context(SessionInputRouter.InputContext.MODAL)
			if not _ui.open_backlog():
				_restore_exploration()
		return
	if event.is_action_pressed("phone"):
		get_viewport().set_input_as_handled()
		if _player.movement_enabled:
			open_test_modal()
		return
	if event.is_action_pressed("interact"):
		get_viewport().set_input_as_handled()
		if _player.movement_enabled:
			_sensor.request_interaction()


func start_dialogue(sequence: DialogueSequence, npc_entry: NpcChatEntry = null, optional_flavor: bool = false) -> bool:
	if _router.exiting or get_tree().paused or sequence == null:
		return false
	if not _router.is_explore():
		return false
	_begin_ui_context(SessionInputRouter.InputContext.DIALOGUE)
	if _ui.show_dialogue(sequence, npc_entry, optional_flavor):
		return true
	_restore_exploration()
	return false


func open_test_modal() -> bool:
	if _router.exiting or get_tree().paused or not _router.is_explore():
		return false
	_begin_ui_context(SessionInputRouter.InputContext.MODAL)
	if _ui.open_phone():
		return true
	_restore_exploration()
	return false


func request_area_transition(area_id: StringName, entry_id: StringName) -> bool:
	if _router.exiting or get_tree().paused or not _router.is_explore():
		return false
	if not _player.movement_enabled or _sequence.is_running():
		return false
	return _transition.request_transition(area_id, entry_id)


func get_input_context() -> SessionInputRouter.InputContext:
	return _router.context


func get_interaction_count() -> int:
	return _interactions.count


func _on_transition_started(_area_id: StringName, _entry_id: StringName) -> void:
	_router.enter_transition(_player.movement_enabled)
	_player.movement_enabled = false
	_player.velocity = Vector2.ZERO
	_sync_interaction_permission()
	_feedback.text = "Đang chuyển khu vực..."


func _on_transition_finished(area_id: StringName, _entry_id: StringName) -> void:
	if not _restore_after_transition():
		return
	if is_instance_valid(_player):
		_player.planar_movement_enabled = (area_id == &"store")
	_feedback.text = "Đã tới %s." % area_id


func _restore_after_transition() -> bool:
	if _router.exiting or get_tree().paused or not _router.is_transition():
		return false
	if _transition.is_busy():
		return false
	_router.exit_transition()
	_player.movement_enabled = _router.movement_before_transition
	_sync_interaction_permission()
	return true


func _on_transition_failed(reason: String) -> void:
	if not _router.exiting:
		_restore_after_transition()
		_feedback.text = "Không chuyển khu vực: %s" % reason


func _begin_ui_context(context: SessionInputRouter.InputContext) -> void:
	_router.enter_ui(context, _player.movement_enabled)
	_player.movement_enabled = false
	_player.velocity.x = 0.0
	_sync_interaction_permission()


func _restore_exploration() -> void:
	_router.exit_to_explore()
	_player.movement_enabled = _router.movement_before_ui
	_sync_interaction_permission()


func _sync_interaction_permission() -> void:
	_sensor.interaction_enabled = _router.is_explore() and _player.movement_enabled
	_sensor.get_current_target()


func _on_panel_closed(panel_id: StringName) -> void:
	if panel_id == &"backlog_pause":
		if is_instance_valid(_pause_menu) and _pause_menu.has_method("restore_menu_focus"):
			_pause_menu.call("restore_menu_focus")
		return
	if not _router.exiting and not get_tree().paused and _router.is_modal():
		_restore_exploration()


func _on_dialogue_finished(dialogue_id: StringName) -> void:
	if _router.exiting or get_tree().paused or _ui.is_dialogue_active():
		return
	if _sequence.is_running():
		_sequence.accept_dialogue_finished(dialogue_id)
		return
	if _router.is_dialogue():
		_restore_exploration()


func _on_sequence_started(_sequence_id: StringName) -> void:
	_begin_ui_context(SessionInputRouter.InputContext.SCRIPTED)


func _on_sequence_dialogue_requested(dialogue: DialogueSequence) -> void:
	if _router.exiting or get_tree().paused or not _router.is_scripted():
		return
	_router.context = SessionInputRouter.InputContext.DIALOGUE
	if not _ui.show_dialogue(dialogue):
		_sequence.cancel()
		_restore_exploration()


func _on_sequence_finished(sequence_id: StringName) -> void:
	if _router.exiting or get_tree().paused or _ui.is_dialogue_active():
		return
	if _sequence.is_running():
		return
	if _progress.complete_step(sequence_id):
		_feedback.text = "Đã hoàn tất: %s" % sequence_id
	_restore_exploration()


func _on_progress_changed() -> void:
	if is_instance_valid(_transition) and is_instance_valid(_transition.current_area):
		_transition.current_area.apply_progress(_progress)
	_progress_label.text = ""


func _on_target_changed(target: Interactable) -> void:
	if is_instance_valid(_focused_target) and not _focused_target.is_queued_for_deletion():
		_focused_target.set_focused(false)
	_focused_target = target
	if is_instance_valid(target):
		target.set_focused(true)


func _on_interaction_requested(target: Interactable) -> void:
	if _router.exiting or get_tree().paused or not _router.is_explore():
		return
	if not _player.movement_enabled or not is_instance_valid(target) or target.is_queued_for_deletion():
		return
	if target != _sensor.get_current_target() or not target.can_interact():
		return
	if target is TransitionDoor:
		if sequence_test_enabled and not target.required_step.is_empty():
			if not _progress.has_completed(target.required_step):
				return
		if target.interact():
			request_area_transition(target.destination_area, target.destination_entry)
		return
	if target.interact():
		_interactions.record()


func _on_title_requested() -> void:
	if _router.exiting:
		return
	_router.exiting = true
	_transition.cancel()
	_sequence.cancel()
	_progress.reset()
	_pause_menu.shutdown()
	process_mode = Node.PROCESS_MODE_DISABLED
	get_tree().paused = false
	if title_requested.get_connections().is_empty():
		get_tree().call_deferred("change_scene_to_file", "res://scenes/main/main.tscn")
	else:
		title_requested.emit()
