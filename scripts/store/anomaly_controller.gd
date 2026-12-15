class_name AnomalyController
extends RefCounted
## Reusable atmospheric anomaly & natural customer-departure coordinator.
## Supernatural anomalies are disabled inside the ordinary late-night store demo
## and reserved for later post-store chapters (road home / dorm lobby / 4th floor).

const STORE_ANOMALIES_ENABLED: bool = false
const CROSSING_CAR_X: float = 760.0
const PHANTOM_DOOR_X: float = 920.0
const PHANTOM_DOOR_TWITCH_PX: float = 5.0
const LED_FAIL_INDEX: int = 4

var receipt_printed: bool = false
var crossing_car_done: bool = false
var phantom_door_done: bool = false
var staff_repeat_dialogue: DialogueSequence


func _init() -> void:
	_build_staff_repeat_dialogue()


func reset() -> void:
	receipt_printed = false
	crossing_car_done = false
	phantom_door_done = false


func _build_staff_repeat_dialogue() -> void:
	var line := DialogueLine.new()
	line.line_id = &"store_checkout_repeat"
	line.speaker = "Nhân viên"
	line.speaker_id = &"staff"
	line.text = "Cảm ơn em. Nước nóng ở gần bàn nhé."
	line.line_type = DialogueLine.LineType.SPOKEN
	line.silent_typewriter = true
	var seq := DialogueSequence.new()
	seq.dialogue_id = &"store_checkout_repeat"
	seq.lines = Array([line], TYPE_OBJECT, &"Resource", DialogueLine)
	staff_repeat_dialogue = seq


func check_crossing_beats(
		player_x: float,
		progress: PrologueProgress,
		store_area: Node2D
) -> void:
	if not STORE_ANOMALIES_ENABLED:
		return
	if not crossing_car_done and progress.has_completed(PrologueProgress.STORE_INTRO_DONE) and player_x > CROSSING_CAR_X:
		crossing_car_done = true
		_play_sfx(store_area, &"door_slide", -18.0, 0.72)
	if not phantom_door_done and progress.has_completed(PrologueProgress.STORE_PREPARED) and player_x < PHANTOM_DOOR_X:
		phantom_door_done = true
		_trigger_phantom_exit_door(store_area)


func handle_eat_bite_departure(
		bite_idx: int,
		store_area: Node2D,
		pov: PovController,
		_atmo: Node
) -> void:
	if bite_idx == 2:
		_depart_customer_naturally(store_area, "Furnishings/NpcFreshFoodCustomer", pov, &"_npc_freshfood", -13.0)
	elif bite_idx == 4:
		_depart_customer_naturally(store_area, "Furnishings/NpcCoolerCustomer", pov, &"_npc_cooler", -11.0)


func apply_world_effect(effect: StringName, atmo: Node) -> void:
	if effect.is_empty():
		return
	if effect == &"receipt_printed":
		receipt_printed = true
		return
	if not STORE_ANOMALIES_ENABLED:
		return
	if atmo != null and atmo.has_method("apply_world_effect"):
		atmo.call("apply_world_effect", effect)


func set_store_customers_visible(store_area: Node2D, pov: PovController, show_customers: bool) -> void:
	if is_instance_valid(store_area):
		for rel: String in ["Furnishings/NpcCoolerCustomer", "Furnishings/NpcFreshFoodCustomer"]:
			var npc: Node = store_area.get_node_or_null(rel)
			if npc is CanvasItem:
				(npc as CanvasItem).visible = show_customers
				(npc as CanvasItem).modulate.a = 1.0 if show_customers else 0.0
	if pov != null:
		pov.set_customers_visible(show_customers)


func _depart_customer_naturally(
		store_area: Node2D,
		world_rel: String,
		pov: PovController,
		pov_field: StringName,
		vol_db: float
) -> void:
	_play_sfx(store_area, &"door_chime", vol_db)
	_play_sfx(store_area, &"door_slide", vol_db - 2.0)
	if pov != null:
		var pov_node: Sprite2D = pov.get(pov_field) as Sprite2D
		if is_instance_valid(pov_node) and pov_node.visible:
			var start_x: float = pov_node.position.x
			var tw := store_area.create_tween()
			tw.set_parallel(true)
			tw.tween_property(pov_node, "position:x", start_x + 92.0, 1.35)
			tw.tween_property(pov_node, "modulate:a", 0.0, 1.35)
			tw.chain().tween_callback(pov_node.hide)
	if is_instance_valid(store_area):
		var wn: Node = store_area.get_node_or_null(world_rel)
		if wn is CanvasItem:
			var ci := wn as CanvasItem
			var tw_w := store_area.create_tween()
			tw_w.tween_property(ci, "modulate:a", 0.0, 1.35)
			tw_w.tween_callback(ci.hide)


func _trigger_phantom_exit_door(store_area: Node2D) -> void:
	_play_sfx(store_area, &"door_chime", -9.0)
	_play_sfx(store_area, &"door_slide", -13.0)
	if not is_instance_valid(store_area):
		return
	var door_spr: Node = store_area.get_node_or_null("Furnishings/ExitDoor/DoorSprite")
	if door_spr is Sprite2D:
		var ds := door_spr as Sprite2D
		var base_x: float = ds.position.x
		var tw := store_area.create_tween()
		tw.tween_property(ds, "position:x", base_x + PHANTOM_DOOR_TWITCH_PX, 0.25)
		tw.tween_interval(0.35)
		tw.tween_property(ds, "position:x", base_x, 0.30)


func _play_sfx(host: Node, sfx_name: StringName, vol_db: float, pitch: float = 1.0) -> void:
	if not is_instance_valid(host):
		return
	var sm: Node = host.get_node_or_null("/root/SoundManager")
	if sm != null:
		sm.call("play_sfx", sfx_name, vol_db, pitch)
