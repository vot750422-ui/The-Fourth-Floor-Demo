extends Node2D
## Persistent prototype session: one input router, area transitions and local progress.
## The session never swaps scenes; the title host instantiates and frees it.

signal title_requested
## Asks the title host to end this session and start a clean one. The session never swaps scenes.
signal replay_requested

@export var table_dialogue: DialogueSequence
@export var box_dialogue: DialogueSequence
@export var sequence_test_enabled: bool = true

var _focused_target: Interactable
var _router: SessionInputRouter = SessionInputRouter.new()
var _interactions: SessionInteractionLog = SessionInteractionLog.new()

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
	add_child(_router)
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
		push_error("Không khởi tạo được khu vực thử P5.")
	if is_instance_valid(_transition.current_area) and _transition.current_area.area_id == &"store":
		_player.planar_movement_enabled = true
	PrototypeDisplay.fit_window_to_screen(get_window())


func _process(_delta: float) -> void:
	if not _router.is_transition():
		_camera.position.x = roundf(_player.position.x)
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
		if (event.is_action_pressed("phone") or event.is_action_pressed("pause")) and not event.is_echo():
			get_viewport().set_input_as_handled()
			_ui.close_phone()
			return
	if _router.blocks_world_input() or _router.is_modal():
		if event.is_action("interact") or event.is_action("dialogue_advance"):
			get_viewport().set_input_as_handled()
		return
	if event.is_echo():
		return
	if _router.is_dialogue():
		if event.is_action_pressed("dialogue_advance"):
			get_viewport().set_input_as_handled()
			_ui.advance_dialogue()
		# Even a closing E belongs only to dialogue; never fall through to the world.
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


func start_dialogue(sequence: DialogueSequence) -> bool:
	if _router.exiting or get_tree().paused or sequence == null:
		return false
	if not _router.is_explore():
		return false
	_begin_ui_context(SessionInputRouter.InputContext.DIALOGUE)
	if _ui.show_dialogue(sequence):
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


## Context currently owned by the session. Read-only view for tests and tooling.
func get_input_context() -> SessionInputRouter.InputContext:
	return _router.context


## Number of world interactions accepted since the session started.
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
	_feedback.text = "Đã tới %s. Cửa E để quay lại; tiến trình vẫn được giữ." % area_id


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
	# Refresh now so opening UI hides the prompt before another physics step.
	_sensor.get_current_target()


func _on_panel_closed(_panel_id: StringName) -> void:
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
	_feedback.text = "Đang quan sát... (cue thử nghiệm 1 giây; Esc để tạm dừng)"


func _on_sequence_dialogue_requested(dialogue: DialogueSequence) -> void:
	if _router.exiting or get_tree().paused or not _router.is_scripted():
		return
	_router.context = SessionInputRouter.InputContext.DIALOGUE
	if not _ui.show_dialogue(dialogue):
		_sequence.cancel()
		_restore_exploration()
		_feedback.text = "Không mở được dữ liệu thoại thử. Tiến trình chưa được ghi."
	else:
		_feedback.text = "Đang đọc thoại thử: %s (E / Enter để tiếp tục)" % dialogue.dialogue_id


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
	if not sequence_test_enabled:
		_progress_label.text = "Kiểm thử riêng P1–P3 (không chạy sequence P4)."
	elif _progress.has_completed(PrologueProgress.BOX_CHECKED):
		_progress_label.text = "P6: Bàn và hộp hoàn tất → cửa phải sang B; có thể quay lại A."
	elif _progress.has_completed(PrologueProgress.TABLE_READ):
		_progress_label.text = "P6: Đã đọc bàn → tới hộp, nhấn E."
	else:
		_progress_label.text = "P6: Đọc bàn trước → kiểm tra hộp → cửa sang B. Esc: tạm dừng."


func _on_target_changed(target: Interactable) -> void:
	if is_instance_valid(_focused_target) and not _focused_target.is_queued_for_deletion():
		_focused_target.set_focused(false)
	_focused_target = target
	if is_instance_valid(target):
		target.set_focused(true)


func _on_interaction_requested(target: Interactable) -> void:
	if _router.exiting or get_tree().paused or not _router.is_explore():
		return
	if not _player.movement_enabled:
		return
	if not is_instance_valid(target) or target.is_queued_for_deletion():
		return
	if target != _sensor.get_current_target() or not target.can_interact():
		return
	if target is TransitionDoor:
		if sequence_test_enabled and not target.required_step.is_empty():
			if not _progress.has_completed(target.required_step):
				_feedback.text = "Hãy đọc bàn và kiểm tra hộp trước khi sang khu B."
				return
		if target.interact():
			request_area_transition(target.destination_area, target.destination_entry)
		return

	var interaction_id: StringName = target.interaction_id
	var step_id: StringName = &""
	if sequence_test_enabled and interaction_id in [&"test_table", &"test_box"]:
		step_id = PrologueProgress.TABLE_READ if interaction_id == &"test_table" else (
			PrologueProgress.BOX_CHECKED
		)
		if not _progress.can_complete(step_id):
			_feedback.text = "Đã xem vật này." if _progress.has_completed(step_id) else (
				"Hãy đọc bàn trước khi kiểm tra hộp."
			)
			return
	if not target.interact():
		return
	var count: int = _interactions.record()
	var response: String = "Đã tương tác [%s]." % interaction_id
	if interaction_id == &"test_table":
		response = "Đã xem bàn [test_table]."
	elif interaction_id == &"test_box":
		response = "Đã kiểm tra hộp [test_box]."
	_feedback.text = "Lần %d | %s" % [count, response]
	if not step_id.is_empty():
		var dialogue: DialogueSequence = table_dialogue if interaction_id == &"test_table" else (
			box_dialogue
		)
		if not _sequence.try_start(step_id, dialogue):
			_feedback.text = "Chưa chạy được sequence; kiểm tra Resource thoại."
		return
	if interaction_id == &"test_table" and table_dialogue != null:
		start_dialogue(table_dialogue)
	elif interaction_id == &"test_box" and box_dialogue != null:
		start_dialogue(box_dialogue)
	elif interaction_id == &"test_notice" and box_dialogue != null:
		# Reuse the P3 sample to test speech/thought presentation after an area swap.
		start_dialogue(box_dialogue)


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
		# F6 can run this session without the title host; return to the host once.
		get_tree().call_deferred("change_scene_to_file", "res://scenes/main/main.tscn")
	else:
		title_requested.emit()
