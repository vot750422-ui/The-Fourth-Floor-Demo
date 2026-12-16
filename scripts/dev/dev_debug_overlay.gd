extends Node2D
## Dev-only world overlay: draws physics collision shapes, player collider, and Interactable zones.

var _store_root: Node2D
var _player: CharacterBody2D
var _font: Font


func bind(store_root: Node2D, player: CharacterBody2D) -> void:
	_store_root = store_root
	_player = player
	z_index = 240
	_font = load("res://assets/fonts/IBMPlexSans-Regular.ttf") as Font
	if _font == null:
		_font = ThemeDB.fallback_font


func _process(_delta: float) -> void:
	var dt: Node = get_node_or_null("/root/DevTools")
	var should_show: bool = dt != null and bool(dt.call("is_dev_enabled")) and bool(dt.get("dev_show_debug_overlay"))
	if visible != should_show:
		visible = should_show
	if visible:
		queue_redraw()


func _draw() -> void:
	var dt: Node = get_node_or_null("/root/DevTools")
	if dt == null or not bool(dt.get("dev_show_debug_overlay")):
		return
	if is_instance_valid(_store_root):
		_draw_collisions_recursive(_store_root)
		_draw_interactables_recursive(_store_root)
	if is_instance_valid(_player):
		_draw_player_collider(_player)


func _draw_collisions_recursive(node: Node) -> void:
	if node is StaticBody2D and (node as CanvasItem).visible:
		for ch: Node in node.get_children():
			if ch is CollisionShape2D and not (ch as CollisionShape2D).disabled:
				_draw_shape_node(ch as CollisionShape2D, Color(0.25, 0.92, 0.45, 0.22), Color(0.30, 1.0, 0.50, 0.85))
			elif ch is CollisionPolygon2D and not (ch as CollisionPolygon2D).disabled:
				var cp := ch as CollisionPolygon2D
				var pts := PackedVector2Array()
				for p: Vector2 in cp.polygon:
					pts.append(to_local(cp.to_global(p)))
				if pts.size() >= 3:
					draw_colored_polygon(pts, Color(0.25, 0.92, 0.45, 0.20))
					pts.append(pts[0])
					draw_polyline(pts, Color(0.30, 1.0, 0.50, 0.85), 1.0)
	for ch: Node in node.get_children():
		_draw_collisions_recursive(ch)


func _draw_interactables_recursive(node: Node) -> void:
	if node is Interactable:
		var inter := node as Interactable
		var enabled: bool = inter.can_interact()
		var fill_c: Color = Color(1.0, 0.72, 0.18, 0.18) if enabled else Color(0.6, 0.6, 0.6, 0.08)
		var edge_c: Color = Color(1.0, 0.80, 0.25, 0.90) if enabled else Color(0.55, 0.55, 0.55, 0.45)
		for ch: Node in inter.get_children():
			if ch is CollisionShape2D and not (ch as CollisionShape2D).disabled:
				_draw_shape_node(ch as CollisionShape2D, fill_c, edge_c)
		if _font != null:
			var lbl_pos: Vector2 = to_local(inter.global_position) + Vector2(-30.0, -52.0)
			draw_string(_font, lbl_pos, String(inter.interaction_id), HORIZONTAL_ALIGNMENT_LEFT, -1, 8, edge_c)
	for ch: Node in node.get_children():
		_draw_interactables_recursive(ch)


func _draw_player_collider(player: CharacterBody2D) -> void:
	for ch: Node in player.get_children():
		if ch is CollisionShape2D and not (ch as CollisionShape2D).disabled:
			_draw_shape_node(ch as CollisionShape2D, Color(0.30, 0.72, 1.0, 0.30), Color(0.45, 0.85, 1.0, 0.95))
	var pt: Vector2 = to_local(player.global_position)
	draw_line(pt + Vector2(-4, 0), pt + Vector2(4, 0), Color(1.0, 0.35, 0.35, 0.95), 1.0)
	draw_line(pt + Vector2(0, -4), pt + Vector2(0, 4), Color(1.0, 0.35, 0.35, 0.95), 1.0)


func _draw_shape_node(cs: CollisionShape2D, fill_c: Color, edge_c: Color) -> void:
	if cs.shape == null:
		return
	var center: Vector2 = to_local(cs.global_position)
	if cs.shape is RectangleShape2D:
		var sz: Vector2 = (cs.shape as RectangleShape2D).size * cs.global_scale
		var rect := Rect2(center - sz * 0.5, sz)
		draw_rect(rect, fill_c, true)
		draw_rect(rect, edge_c, false, 1.0)
	elif cs.shape is CircleShape2D:
		var r: float = (cs.shape as CircleShape2D).radius * maxf(cs.global_scale.x, cs.global_scale.y)
		draw_circle(center, r, fill_c)
		draw_arc(center, r, 0.0, TAU, 24, edge_c, 1.0)
	elif cs.shape is CapsuleShape2D:
		var cap := cs.shape as CapsuleShape2D
		var sz: Vector2 = Vector2(cap.radius * 2.0, cap.height) * cs.global_scale
		var rect := Rect2(center - sz * 0.5, sz)
		draw_rect(rect, fill_c, true)
		draw_rect(rect, edge_c, false, 1.0)
