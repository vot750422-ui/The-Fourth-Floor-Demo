class_name SceneTransition
extends Node
## Replaces only the area subtree, while the session and its systems stay alive.

signal transition_started(area_id: StringName, entry_id: StringName)
signal transition_finished(area_id: StringName, entry_id: StringName)
signal transition_failed(reason: String)
signal fade_finished(faded_out: bool)

enum Phase { IDLE, FADING_OUT, SWAPPING, SETTLING, FADING_IN, LOCAL_OUT, LOCAL_IN }

@export var area_scenes: Dictionary[StringName, PackedScene] = {}

var current_area: PrologueArea
var _phase: Phase = Phase.IDLE
var _container: Node2D
var _player: CharacterBody2D
var _camera: Camera2D
var _sensor: InteractionSensor
var _progress: PrologueProgress
var _pending_area: PrologueArea
var _entry_id: StringName = &""
var _settle_frames: int = 0
var _physics_before_transition: bool = true

@onready var _animation: AnimationPlayer = $FadeAnimation
@onready var _overlay: ColorRect = $FadeLayer/FadeOverlay


func _ready() -> void:
	_animation.animation_finished.connect(_on_animation_finished)
	_overlay.hide()


func _process(_delta: float) -> void:
	# Scene-tree/physics mutations run in an idle frame, never inside an Area signal.
	if _phase == Phase.SWAPPING:
		_swap_area()


func _physics_process(_delta: float) -> void:
	if _phase != Phase.SETTLING:
		return
	_settle_frames += 1
	if _settle_frames >= 2:
		_phase = Phase.FADING_IN
		_animation.play(&"fade_in")


func configure(container: Node2D, player: CharacterBody2D, camera: Camera2D,
		sensor: InteractionSensor, progress: PrologueProgress) -> bool:
	_container = container
	_player = player
	_camera = camera
	_sensor = sensor
	_progress = progress
	if container.get_child_count() != 1:
		return false
	current_area = container.get_child(0) as PrologueArea
	if current_area == null or not current_area.get_entry_error(&"Start").is_empty():
		return false
	_enter_area(&"Start")
	return true


func is_busy() -> bool:
	return _phase != Phase.IDLE


func fade_in_place(fade_out: bool, duration_sec: float = -1.0) -> bool:
	if is_busy() or get_tree().paused or not is_instance_valid(current_area):
		return false
	_physics_before_transition = _player.is_physics_processing()
	_phase = Phase.LOCAL_OUT if fade_out else Phase.LOCAL_IN
	_overlay.color.a = 0.0 if fade_out else 1.0
	_overlay.show()
	_animation.speed_scale = (0.3 / duration_sec) if duration_sec > 0.0 else 1.0
	_animation.play(&"fade_out" if fade_out else &"fade_in")
	return true


func set_manual_blackout(alpha: float) -> void:
	if is_busy() or not is_instance_valid(_overlay):
		return
	var clamped: float = clampf(alpha, 0.0, 1.0)
	_overlay.color.a = clamped
	_overlay.visible = clamped > 0.005


func request_transition(area_id: StringName, entry_id: StringName) -> bool:
	if is_busy() or get_tree().paused or not is_instance_valid(current_area):
		return false
	if not area_scenes.has(area_id) or area_scenes[area_id] == null:
		transition_failed.emit("Area đích chưa được đăng ký: %s." % area_id)
		return false
	if not area_scenes[area_id].can_instantiate():
		transition_failed.emit("PackedScene đích không thể tạo instance.")
		return false
	var candidate: Node = area_scenes[area_id].instantiate()
	var area: PrologueArea = candidate as PrologueArea
	var error: String = "Scene đích không phải PrologueArea."
	if area != null:
		error = area.get_entry_error(entry_id)
		if area.area_id != area_id:
			error = "ID của Area không khớp registry."
	if not error.is_empty():
		candidate.free()
		transition_failed.emit(error)
		return false
	_pending_area = area
	_entry_id = entry_id
	_phase = Phase.FADING_OUT
	_physics_before_transition = _player.is_physics_processing()
	transition_started.emit(area_id, entry_id)
	_player.velocity = Vector2.ZERO
	_player.set_physics_process(false)
	_sensor.set_interaction_root(null)
	_overlay.color.a = 0.0
	_overlay.show()
	_animation.speed_scale = 1.0
	_animation.play(&"fade_out")
	return true


func cancel() -> void:
	# Called before leaving the session; no completion signal can restore gameplay.
	_animation.stop()
	_animation.speed_scale = 1.0
	if is_instance_valid(_pending_area):
		_pending_area.free()
	_pending_area = null
	if is_busy() and is_instance_valid(_player):
		_player.set_physics_process(_physics_before_transition)
	_phase = Phase.IDLE
	_overlay.hide()
	_overlay.color.a = 0.0


func _exit_tree() -> void:
	# A preloaded candidate is not yet a child, so explicitly release it on teardown.
	if is_instance_valid(_pending_area):
		_pending_area.free()
	_pending_area = null


func _swap_area() -> void:
	if get_tree().paused or _phase != Phase.SWAPPING:
		return
	# A destination may change during the fade or in its _ready(). Keep the old
	# area alive until the attached candidate has passed validation as well.
	if not is_instance_valid(_pending_area):
		_abort_transition("Area đích không còn tồn tại sau fade.")
		return
	var error: String = _pending_area.get_entry_error(_entry_id)
	if not error.is_empty():
		_abort_transition(error)
		return
	_container.add_child(_pending_area)
	error = _pending_area.get_entry_error(_entry_id)
	if _pending_area.is_queued_for_deletion():
		error = "Area đích bị hủy khi khởi tạo."
	if not error.is_empty():
		_container.remove_child(_pending_area)
		_abort_transition(error)
		return
	var old_area: PrologueArea = current_area
	_container.remove_child(old_area)
	current_area = _pending_area
	_pending_area = null
	_enter_area(_entry_id)
	old_area.queue_free()
	_settle_frames = 0
	_phase = Phase.SETTLING


func _abort_transition(reason: String) -> void:
	cancel()
	_sensor.set_interaction_root(current_area.get_node("Interactables"))
	transition_failed.emit(reason)


func _enter_area(entry_id: StringName) -> void:
	current_area.apply_progress(_progress)
	var spawn: Marker2D = current_area.get_spawn(entry_id)
	_player.global_position = spawn.global_position
	_player.velocity = Vector2.ZERO
	_player.get_node("Visuals").scale.x = float(spawn.get_meta(&"facing", 1.0))
	_player.reset_physics_interpolation()
	var bounds: Rect2 = current_area.camera_limits
	var origin: Vector2 = current_area.global_position
	_camera.limit_left = roundi(origin.x + bounds.position.x)
	_camera.limit_top = roundi(origin.y + bounds.position.y)
	_camera.limit_right = roundi(origin.x + bounds.end.x)
	_camera.limit_bottom = roundi(origin.y + bounds.end.y)
	_camera.global_position = Vector2(roundf(_player.global_position.x),
		origin.y + current_area.camera_y)
	_camera.reset_physics_interpolation()
	_camera.reset_smoothing()
	_camera.force_update_scroll()
	_sensor.set_interaction_root(current_area.get_node("Interactables"))


func _on_animation_finished(animation_name: StringName) -> void:
	if get_tree().paused:
		return
	_animation.speed_scale = 1.0
	if _phase == Phase.LOCAL_OUT and animation_name == &"fade_out":
		_overlay.color.a = 1.0
		_phase = Phase.IDLE
		fade_finished.emit(true)
	elif _phase == Phase.LOCAL_IN and animation_name == &"fade_in":
		_overlay.hide()
		_overlay.color.a = 0.0
		_phase = Phase.IDLE
		fade_finished.emit(false)
	elif _phase == Phase.FADING_OUT and animation_name == &"fade_out":
		_overlay.color.a = 1.0
		_phase = Phase.SWAPPING
	elif _phase == Phase.FADING_IN and animation_name == &"fade_in":
		_overlay.hide()
		_overlay.color.a = 0.0
		_phase = Phase.IDLE
		_player.set_physics_process(_physics_before_transition)
		transition_finished.emit(current_area.area_id, _entry_id)
