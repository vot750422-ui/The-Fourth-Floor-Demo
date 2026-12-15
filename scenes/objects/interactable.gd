class_name Interactable
extends Area2D
## Reusable interaction metadata and signals. Input is handled by the owning scene.

signal interacted(interaction_id: StringName)

@export var interaction_id: StringName = &""
@export var action_label: String = "Tương tác"
@export var interaction_enabled: bool = true
## Local offset of the interaction prompt, relative to this interactable's origin.
@export var prompt_offset: Vector2 = Vector2(0, -68)
@export var interaction_size: Vector2 = Vector2.ZERO
@export var min_player_y: float = -INF
@export var max_player_y: float = INF
@export var max_interact_distance: float = 0.0

var _bob_t: float = 0.0
var _appear_t: float = 0.0
var _flash_t: float = 0.0
var _was_focused_once: bool = false

static var _seen_categories: Dictionary = {}

@onready var _prompt: PanelContainer = $PromptAnchor/PromptPanel
@onready var _prompt_label: Label = $PromptAnchor/PromptPanel/PromptRow/PromptLabel
@onready var _focus_outline: Line2D = $FocusOutline
@onready var _prompt_anchor: Marker2D = $PromptAnchor
@onready var _shape: CollisionShape2D = $InteractionShape


func _ready() -> void:
	_prompt_anchor.z_index = 120
	_prompt_anchor.position = prompt_offset
	if interaction_size != Vector2.ZERO and _shape.shape is RectangleShape2D:
		var cloned: RectangleShape2D = _shape.shape.duplicate() as RectangleShape2D
		cloned.size = interaction_size
		_shape.shape = cloned
	var ext_sz: Vector2 = interaction_size if interaction_size != Vector2.ZERO else Vector2(68, 64)
	var ow: float = clampf(ext_sz.x * 0.34, 11.0, 32.0)
	var oh: float = clampf(ext_sz.y * 0.68, 32.0, 52.0)
	var ox: float = 0.0
	if interaction_id == &"store_examine_extinguisher":
		ox = 14.0
		ow = 10.0
		oh = 38.0
		_focus_outline.position = Vector2(0.0, -4.0)
		_prompt_anchor.position.x = 12.0
	elif interaction_id == &"store_exit":
		ox = 18.0
		ow = 44.0
		oh = 156.0
		_focus_outline.position = Vector2(0.0, 0.0)
		_prompt_anchor.position.x = 18.0
	_focus_outline.points = PackedVector2Array([
		Vector2(ox - ow, 0.0), Vector2(ox - ow, -oh), Vector2(ox + ow, -oh), Vector2(ox + ow, 0.0), Vector2(ox - ow, 0.0)
	])
	_focus_outline.width = 1.0
	_focus_outline.default_color = Color(0.56, 0.86, 0.96, 0.0)
	_focus_outline.visible = false
	set_focused(false)


static func reset_session_categories() -> void:
	_seen_categories.clear()


func _get_category() -> StringName:
	if String(interaction_id).begins_with("store_examine_"):
		return &"examine"
	return interaction_id


func _process(delta: float) -> void:
	if not _prompt.visible:
		return
	_bob_t += delta
	_appear_t = minf(1.0, _appear_t + delta / 0.12)
	if _flash_t > 0.0:
		_flash_t = maxf(0.0, _flash_t - delta)
		var pulse: float = 1.0 + 0.45 * (_flash_t / 0.14)
		_prompt.modulate = Color(pulse, pulse, pulse, _appear_t)
	else:
		_prompt.modulate = Color(1.0, 1.0, 1.0, _appear_t)
	_center_prompt(sin(_bob_t * 3.8) * 1.6)


func can_interact() -> bool:
	return (
		interaction_enabled
		and not interaction_id.is_empty()
		and is_inside_tree()
		and is_visible_in_tree()
		and not is_queued_for_deletion()
	)


func can_interact_from(player_pos: Vector2) -> bool:
	if not can_interact():
		return false
	if player_pos.y < min_player_y or player_pos.y > max_player_y:
		return false
	if max_interact_distance > 0.0 and player_pos.distance_to(global_position) > max_interact_distance:
		return false
	return true


func set_focused(focused: bool) -> void:
	var was_visible: bool = _prompt.visible
	var cat: StringName = _get_category()
	if not focused and _was_focused_once:
		_seen_categories[cat] = true
	var show_text: bool = not _seen_categories.has(cat)
	_prompt_label.text = action_label
	_prompt_label.visible = show_text
	_prompt.visible = focused
	_focus_outline.visible = focused and can_interact()
	if focused:
		_was_focused_once = true
		_prompt.reset_size()
		if not was_visible:
			_bob_t = 0.0
			_appear_t = 0.0
			_flash_t = 0.0
		_prompt.modulate = Color(1.0, 1.0, 1.0, _appear_t if was_visible else 1.0)
		_center_prompt(sin(_bob_t * 3.8) * 1.6 if was_visible else 0.0)


func flash_prompt() -> void:
	if _prompt.visible:
		_flash_t = 0.14


func interact() -> bool:
	if not can_interact():
		var sm_fail: Node = get_node_or_null("/root/SoundManager")
		if sm_fail != null:
			sm_fail.call("play_sfx", &"interact_fail", -14.0)
		return false
	_seen_categories[_get_category()] = true
	flash_prompt()
	var sm: Node = get_node_or_null("/root/SoundManager")
	if sm != null:
		if sm.has_method("play_interact_object"):
			sm.call("play_interact_object")
		else:
			sm.call("play_sfx", &"interact_ok", -11.5)
	interacted.emit(interaction_id)
	return true


func _center_prompt(bob_y: float) -> void:
	var min_sz: Vector2 = _prompt.get_combined_minimum_size()
	var w: float = maxf(_prompt.size.x, min_sz.x)
	var h: float = maxf(_prompt.size.y, min_sz.y)
	_prompt.position = Vector2(-roundf(w * 0.5), -roundf(h) + roundf(bob_y))
