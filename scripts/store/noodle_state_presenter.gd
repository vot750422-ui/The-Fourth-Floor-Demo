class_name NoodleStatePresenter
extends RefCounted
## Synchronizes Minh's 2D world sprites (carried cup, table cup, backpack, notebook, seated pose, pour stream).

const STUDY_IDLE_TEX: Texture2D = preload("res://assets/sprites/characters/minh_sit_study.png")
const STUDY_WRITE2_TEX: Texture2D = preload("res://assets/sprites/characters/minh_sit_study_write2.png")
const CUP_CLOSED_TEX: Texture2D = preload("res://assets/props/noodle_cup_closed.png")
const CUP_OPEN_TEX: Texture2D = preload("res://assets/props/noodle_cup_open.png")
const CUP_EMPTY_TEX: Texture2D = preload("res://assets/props/noodle_cup_empty_2d.png")
const BACKPACK_SIDE_TEX: Texture2D = preload("res://assets/sprites/characters/minh_backpack_side.png")
const BACKPACK_BACK_TEX: Texture2D = preload("res://assets/sprites/characters/minh_backpack_back.png")
const BACKPACK_FRONT_TEX: Texture2D = preload("res://assets/sprites/characters/minh_backpack_front.png")
const TRASH_PROP_TEX: Texture2D = preload("res://assets/props/trash_cup_and_can.png")
const TOSS_TRASH_SHEET_TEX: Texture2D = preload("res://assets/sprites/characters/minh_toss_trash_sheet.png")
const STANDING_SPRITE_POSITION: Vector2 = Vector2(0, -59)

var _player: CharacterBody2D
var _standing_sprite: AnimatedSprite2D
var _seated_pose: Node2D
var _study_sprite: Sprite2D
var _frustrated_sprite: Sprite2D
var _eat_sprite: Sprite2D
var _cup: Sprite2D
var _backpack: Sprite2D
var _toss_sprite: Sprite2D
var _pour_stream: Sprite2D
var _empty_cup: Sprite2D


func bind(story_root: Node2D) -> void:
	_player = story_root.get_node("Player")
	_standing_sprite = story_root.get_node("Player/Visuals/Sprite2D")
	_seated_pose = story_root.get_node("Player/Visuals/SeatedPose")
	_study_sprite = story_root.get_node("Player/Visuals/SeatedPose/StudySprite")
	_frustrated_sprite = story_root.get_node("Player/Visuals/SeatedPose/FrustratedSprite")
	_eat_sprite = story_root.get_node("Player/Visuals/SeatedPose/EatSprite")
	_cup = story_root.get_node("Player/Visuals/NoodleCup")
	_backpack = story_root.get_node("Player/Visuals/Backpack")
	var visuals := story_root.get_node("Player/Visuals")
	_toss_sprite = visuals.get_node_or_null("TrashTossSprite") as Sprite2D
	if _toss_sprite == null:
		_toss_sprite = Sprite2D.new()
		_toss_sprite.name = "TrashTossSprite"
		_toss_sprite.texture = TOSS_TRASH_SHEET_TEX
		_toss_sprite.hframes = 4
		_toss_sprite.frame = 0
		_toss_sprite.position = STANDING_SPRITE_POSITION
		_toss_sprite.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
		_toss_sprite.z_index = 2
		_toss_sprite.hide()
		visuals.add_child(_toss_sprite)
	_pour_stream = story_root.get_node("Player/Visuals/PourStream")
	_empty_cup = story_root.get_node("EmptyCup")


func set_trash_toss_frame(active: bool, frame_idx: int = 0) -> void:
	if is_instance_valid(_toss_sprite):
		_toss_sprite.visible = active
		_toss_sprite.frame = clampi(frame_idx, 0, 3)
	if is_instance_valid(_standing_sprite):
		_standing_sprite.visible = not active and (not is_instance_valid(_seated_pose) or not _seated_pose.visible)
	if active:
		if is_instance_valid(_cup):
			_cup.hide()
		if is_instance_valid(_backpack):
			_backpack.hide()


func set_seated(seated: bool) -> void:
	_seated_pose.visible = seated
	_standing_sprite.visible = not seated
	_study_sprite.hide()
	_frustrated_sprite.hide()
	_eat_sprite.visible = seated
	_eat_sprite.offset = Vector2.ZERO
	_player.get_node("DialogueAnchor").position = Vector2(0, -44.0 if seated else -54.0)
	_player.get_node("Visuals").scale.x = 1.0


func set_study_pose(pose: StringName) -> void:
	if pose not in [&"sit_study", &"sit_frustrated"] or not _seated_pose.visible:
		return
	_study_sprite.texture = STUDY_IDLE_TEX
	_study_sprite.visible = pose == &"sit_study"
	_frustrated_sprite.visible = pose == &"sit_frustrated"
	_eat_sprite.hide()
	_player.get_node("DialogueAnchor").position = Vector2(-46, -112)


func update_writing_pose(writing: bool, clock: float) -> void:
	if _study_sprite.visible:
		var write_tick: bool = writing and fposmod(clock, 0.56) < 0.28
		_study_sprite.texture = STUDY_WRITE2_TEX if write_tick else STUDY_IDLE_TEX


func update_eat_bob(anim_timer: float) -> void:
	if is_instance_valid(_eat_sprite):
		_eat_sprite.offset.y = roundf(sin(anim_timer * 6.0) * 1.5)


func set_pour_stream_visible(vis: bool) -> void:
	if is_instance_valid(_pour_stream):
		_pour_stream.visible = vis


func update_pour_stream_anim(clock: float) -> void:
	if is_instance_valid(_pour_stream):
		_pour_stream.frame = int(floor(clock * 10.0)) % 3
		_pour_stream.modulate.a = 0.72 + sin(clock * 9.0) * 0.22


func reset_standing_visual() -> void:
	if is_instance_valid(_toss_sprite):
		_toss_sprite.hide()
	_standing_sprite.scale = Vector2.ONE
	_standing_sprite.position = STANDING_SPRITE_POSITION


func refresh_cup_and_belongings(
		store_area: Node2D,
		progress: PrologueProgress,
		presentation: StringName,
		fade_purpose: StringName
) -> void:
	if not is_instance_valid(store_area) or store_area.area_id != &"store":
		_player.idle_holding_enabled = false
		_cup.hide()
		return
	var state: PrologueProgress.NoodleState = progress.get_noodle_state()
	var has_cup: bool = state > PrologueProgress.NoodleState.NONE and state < PrologueProgress.NoodleState.EATEN
	var trash_taken: bool = progress.has_completed(PrologueProgress.STORE_TRASH_TAKEN) or presentation == &"trash_pick"
	var trash_disposed: bool = progress.has_completed(PrologueProgress.STORE_TRASH_DISPOSED) or presentation == &"trash_toss"
	var carrying_trash: bool = trash_taken and not trash_disposed
	var on_table: bool = presentation == &"eat" or fade_purpose in [&"meal_out", &"meal_in"]
	var table_cup: Sprite2D = store_area.get_node("Furnishings/StudyDesk/TableNoodleCup")
	if state == PrologueProgress.NoodleState.EATEN:
		table_cup.visible = not trash_taken
		table_cup.texture = CUP_EMPTY_TEX
	else:
		table_cup.visible = has_cup and on_table
		table_cup.texture = CUP_OPEN_TEX
	var table_can: Node = store_area.get_node_or_null("Furnishings/StudyDesk/DrinkCanOnTable")
	if table_can is CanvasItem:
		(table_can as CanvasItem).visible = not trash_taken
	_player.idle_holding_enabled = (
		((has_cup and not on_table) or carrying_trash)
		and _standing_sprite.visible
	)
	var cup_tint := Color(0.92, 1.0, 0.56, 1.0) if progress.selected_noodle_flavor == &"chicken" else Color.WHITE
	table_cup.modulate = cup_tint
	sync_facing_overlays(progress, presentation, fade_purpose)

	var ready: bool = progress.has_completed(PrologueProgress.STORE_READY_TO_LEAVE) or presentation == &"pack_equipped"
	store_area.get_node("Furnishings/Chair/Backpack").visible = not ready
	store_area.get_node("Furnishings/StudyDesk/Notebook").visible = not ready
	store_area.get_node("Furnishings/StudyDesk/Pen").hide()
	if is_instance_valid(_empty_cup):
		_empty_cup.hide()


func sync_facing_overlays(
		progress: PrologueProgress,
		presentation: StringName,
		fade_purpose: StringName
) -> void:
	if not is_instance_valid(_player) or not is_instance_valid(_standing_sprite):
		return
	var anim: StringName = _standing_sprite.animation
	var frm: int = _standing_sprite.frame
	var bob_y: float = 1.0 if (
		(anim in [&"walk_right", &"walk_right_holding"] and frm in [1, 4])
		or (anim in [&"walk_down", &"walk_up"] and frm in [1, 3])
		or (anim in [&"idle_down", &"idle_up"] and frm == 1)
	) else 0.0

	var state: PrologueProgress.NoodleState = progress.get_noodle_state()
	var has_cup: bool = state > PrologueProgress.NoodleState.NONE and state < PrologueProgress.NoodleState.EATEN
	var trash_taken: bool = progress.has_completed(PrologueProgress.STORE_TRASH_TAKEN) or presentation == &"trash_pick"
	var trash_disposed: bool = progress.has_completed(PrologueProgress.STORE_TRASH_DISPOSED) or presentation == &"trash_toss"
	var carrying_trash: bool = trash_taken and not trash_disposed
	var on_table: bool = presentation == &"eat" or fade_purpose in [&"meal_out", &"meal_in"]
	var cup_tint := Color(0.92, 1.0, 0.56, 1.0) if progress.selected_noodle_flavor == &"chicken" else Color.WHITE
	if is_instance_valid(_cup):
		if carrying_trash:
			_cup.visible = _standing_sprite.visible and _player.facing_dir != &"up"
			_cup.texture = TRASH_PROP_TEX
			_cup.position = Vector2(21.0, -76.0 + bob_y) if _player.facing_dir == &"right" else Vector2(0.0, -68.0 + bob_y)
			_cup.z_index = 2
			_cup.modulate = Color.WHITE
		else:
			_cup.visible = has_cup and not on_table and _standing_sprite.visible and _player.facing_dir != &"up"
			_cup.texture = CUP_OPEN_TEX if state == PrologueProgress.NoodleState.PREPARED or presentation == &"pour" else CUP_CLOSED_TEX
			_cup.position = Vector2(21.0, -76.0 + bob_y) if _player.facing_dir == &"right" else Vector2(0.0, -68.0 + bob_y)
			_cup.z_index = 2
			_cup.modulate = cup_tint

	var ready: bool = progress.has_completed(PrologueProgress.STORE_READY_TO_LEAVE) or presentation == &"pack_equipped"
	if is_instance_valid(_backpack):
		_backpack.visible = ready and _standing_sprite.visible
		if _player.facing_dir == &"up":
			_backpack.texture = BACKPACK_BACK_TEX
		elif _player.facing_dir == &"down":
			_backpack.texture = BACKPACK_FRONT_TEX
		else:
			_backpack.texture = BACKPACK_SIDE_TEX
		_backpack.position = Vector2(0.0, -59.0 + bob_y)
		_backpack.z_index = 1
