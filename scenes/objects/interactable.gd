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

var _bob_t: float = 0.0
var _appear_t: float = 0.0
var _flash_t: float = 0.0

@onready var _prompt: PanelContainer = $PromptAnchor/PromptPanel
@onready var _prompt_label: Label = $PromptAnchor/PromptPanel/PromptRow/PromptLabel
@onready var _focus_outline: Line2D = $FocusOutline
@onready var _prompt_anchor: Marker2D = $PromptAnchor
@onready var _shape: CollisionShape2D = $InteractionShape


func _ready() -> void:
	_prompt_anchor.position = prompt_offset
	if interaction_size != Vector2.ZERO and _shape.shape is RectangleShape2D:
		var cloned: RectangleShape2D = _shape.shape.duplicate() as RectangleShape2D
		cloned.size = interaction_size
		_shape.shape = cloned
	_focus_outline.visible = false
	set_focused(false)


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


func set_focused(focused: bool) -> void:
	var was_visible: bool = _prompt.visible
	_prompt_label.text = action_label
	_prompt.visible = focused
	_focus_outline.visible = false
	if focused:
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
			sm_fail.call("play_sfx", &"interact_fail")
		return false
	flash_prompt()
	var sm: Node = get_node_or_null("/root/SoundManager")
	if sm != null:
		sm.call("play_sfx", &"interact_ok")
	interacted.emit(interaction_id)
	return true


func _center_prompt(bob_y: float) -> void:
	var min_sz: Vector2 = _prompt.get_combined_minimum_size()
	var w: float = maxf(_prompt.size.x, min_sz.x)
	var h: float = maxf(_prompt.size.y, min_sz.y)
	_prompt.position = Vector2(-roundf(w * 0.5), -roundf(h) + roundf(bob_y))
