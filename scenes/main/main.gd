extends Node
## Minimal title/session host, supporting fresh starts, checkpoints, and clean replay.

const PROLOGUE_SCENE: PackedScene = preload("res://scenes/levels/store_story.tscn")

@export var session_scene: PackedScene

var _session: Node2D

@onready var _menu: CanvasLayer = $MainMenu
@onready var _sessions: Node = $SessionContainer


func _ready() -> void:
	get_tree().paused = false
	_menu.start_requested.connect(_start_session)
	if _menu.has_signal(&"continue_requested"):
		_menu.continue_requested.connect(_continue_session)
	_menu.quit_requested.connect(_on_quit_requested)
	PrototypeDisplay.fit_window_to_screen(get_window())


func _start_session() -> void:
	if is_instance_valid(_session):
		return
	CheckpointManager.clear_checkpoint()
	_menu.hide()
	_spawn_session({})


func _continue_session() -> void:
	if is_instance_valid(_session):
		return
	var ckpt: Dictionary = CheckpointManager.load_checkpoint()
	_menu.hide()
	_spawn_session(ckpt)


func _spawn_session(checkpoint_data: Dictionary = {}) -> void:
	var scene: PackedScene = PROLOGUE_SCENE if session_scene == null else session_scene
	_session = scene.instantiate()
	_sessions.add_child(_session)
	_session.title_requested.connect(_on_title_requested)
	if _session.has_signal(&"replay_requested"):
		_session.connect(&"replay_requested", _on_replay_requested.bind(_session))
	if not checkpoint_data.is_empty() and _session.has_method(&"apply_checkpoint"):
		_session.call(&"apply_checkpoint", checkpoint_data)


func _release_session() -> void:
	if not is_instance_valid(_session):
		_session = null
		return
	var ended: Node2D = _session
	_session = null
	_sessions.remove_child(ended)
	ended.queue_free()


func _on_replay_requested(session: Node2D) -> void:
	_replay.call_deferred(session)


func _replay(session: Node2D) -> void:
	if session != _session or not is_instance_valid(session):
		return
	CheckpointManager.clear_checkpoint()
	_release_session()
	get_tree().paused = false
	_spawn_session({})


func _on_title_requested() -> void:
	_show_title.call_deferred()


func _show_title() -> void:
	_release_session()
	get_tree().paused = false
	_menu.show()


func _on_quit_requested() -> void:
	get_tree().quit()
