class_name PrologueArea
extends Node2D
## Area-local configuration and presentation. Progress belongs to the session.

@export var area_id: StringName = &""
@export var camera_limits: Rect2 = Rect2(0, 0, 1280, 360)
@export var camera_y: float = 180.0


func get_spawn(entry_id: StringName) -> Marker2D:
	var points: Node = get_node_or_null("SpawnPoints")
	if points != null:
		for point: Node in points.get_children():
			if point is Marker2D and point.name == entry_id:
				return point
	return null


func get_entry_error(entry_id: StringName) -> String:
	if area_id.is_empty() or get_node_or_null("Interactables") == null:
		return "Area thiếu ID hoặc Interactables."
	if camera_limits.size.x < 640 or camera_limits.size.y < 360:
		return "Giới hạn camera nhỏ hơn canvas 640 × 360."
	if camera_y < camera_limits.position.y + 180 or camera_y > camera_limits.end.y - 180:
		return "Camera Y nằm ngoài giới hạn."
	var spawn: Marker2D = get_spawn(entry_id)
	if spawn == null:
		return "Không tìm thấy SpawnPoint: %s." % entry_id
	if not camera_limits.has_point(spawn.position):
		return "SpawnPoint nằm ngoài giới hạn Area."
	return ""


func apply_progress(progress: PrologueProgress) -> void:
	# Rebuild only the two P4 trial props; no official Prologue story data here.
	var table: Interactable = get_node_or_null("Interactables/Table")
	var box: Interactable = get_node_or_null("Interactables/Box")
	if table != null and progress.has_completed(PrologueProgress.TABLE_READ):
		table.action_label = "Bàn đã đọc"
		table.get_node("TableName").text = "ĐÃ ĐỌC"
	if box != null and progress.has_completed(PrologueProgress.BOX_CHECKED):
		box.action_label = "Hộp đã kiểm tra"
		box.get_node("BoxName").text = "ĐÃ XEM"
