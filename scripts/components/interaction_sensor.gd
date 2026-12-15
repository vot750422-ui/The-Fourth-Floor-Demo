class_name InteractionSensor
extends Area2D
## Finds one nearest enabled Interactable within the current area's subtree.

signal target_changed(target: Interactable)
signal interaction_requested(target: Interactable)

@export var interaction_enabled: bool = true

var _interaction_root: Node
var _current_target: Interactable
var _target_instance_id: int = 0


func _physics_process(_delta: float) -> void:
	_refresh_target()


func set_interaction_root(area_root: Node) -> void:
	_interaction_root = area_root
	_set_target(null)


func get_current_target() -> Interactable:
	_refresh_target()
	return _current_target


func request_interaction() -> void:
	_refresh_target()
	if is_instance_valid(_current_target):
		interaction_requested.emit(_current_target)


func _refresh_target() -> void:
	var nearest: Interactable = null
	var nearest_distance: float = INF
	if not interaction_enabled or not is_instance_valid(_interaction_root):
		_set_target(null)
		return
	if _interaction_root.is_queued_for_deletion() or not _interaction_root.is_inside_tree():
		_set_target(null)
		return

	for area in get_overlapping_areas():
		if not is_instance_valid(area) or area.is_queued_for_deletion():
			continue
		if not area is Interactable or not area.can_interact():
			continue
		if area != _interaction_root and not _interaction_root.is_ancestor_of(area):
			continue

		var distance: float = global_position.distance_squared_to(area.global_position)
		if nearest == null or distance < nearest_distance:
			nearest = area
			nearest_distance = distance
		elif distance == nearest_distance:
			if String(area.interaction_id) < String(nearest.interaction_id):
				nearest = area

	_set_target(nearest)


func _set_target(target: Interactable) -> void:
	var next_id: int = target.get_instance_id() if is_instance_valid(target) else 0
	# The old reference may already be freed, so compare the stored instance ID.
	if next_id == _target_instance_id:
		return
	_current_target = target
	_target_instance_id = next_id
	target_changed.emit(target)
