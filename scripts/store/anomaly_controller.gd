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

const TEX_FRESHFOOD_POS1: Texture2D = preload("res://assets/sprites/ui/desk_pov_960/npc_freshfood_pos1_hd_sheet.png")
const TEX_FRESHFOOD_POS2: Texture2D = preload("res://assets/sprites/ui/desk_pov_960/npc_freshfood_pos2_hd_sheet.png")
const TEX_COOLER_POS1: Texture2D = preload("res://assets/sprites/ui/desk_pov_960/npc_cooler_pos1_hd_sheet.png")
const TEX_COOLER_POS2: Texture2D = preload("res://assets/sprites/ui/desk_pov_960/npc_cooler_pos2_hd_sheet.png")

const CROSSFADE_HALF_SEC: float = 0.09
const FRESHFOOD_POS2_DELAY_SEC: float = 1.2
const FRESHFOOD_POS2_HOLD_SEC: float = 2.0
const COOLER_POS2_HOLD_SEC: float = 1.0
const DEPART_FADE_SEC: float = 1.0

# 640x360 coordinates (= 960x540 / 1.5) matched to aisle landmarks on eat_bg_960.png
const POS_FRESHFOOD_1: Vector2 = Vector2(300.0, 28.0)          # 960p: (450, 42) -> Blue #1
const POS_FRESHFOOD_2: Vector2 = Vector2(330.66666, 28.666666) # 960p: (496, 43) -> Blue #2
const POS_COOLER_1: Vector2 = Vector2(374.66666, 30.666666)    # 960p: (562, 46) -> Red #1
const POS_COOLER_2: Vector2 = Vector2(305.33334, 28.666666)    # 960p: (458, 43) -> Red #2

var receipt_printed: bool = false
var crossing_car_done: bool = false
var phantom_door_done: bool = false
var _freshfood_tween: Tween
var _cooler_tween: Tween
var _freshfood_stage: int = 0
var _cooler_stage: int = 0


func _init() -> void:
	pass


func reset() -> void:
	receipt_printed = false
	crossing_car_done = false
	phantom_door_done = false
	cancel_departures()
	_freshfood_stage = 0
	_cooler_stage = 0


func cancel_departures() -> void:
	if _freshfood_tween != null and _freshfood_tween.is_valid():
		_freshfood_tween.kill()
	_freshfood_tween = null
	if _cooler_tween != null and _cooler_tween.is_valid():
		_cooler_tween.kill()
	_cooler_tween = null


func get_freshfood_stage() -> int:
	return _freshfood_stage


func get_cooler_stage() -> int:
	return _cooler_stage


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
	if not is_instance_valid(store_area) or pov == null:
		return
	if bite_idx == 1:
		_step_freshfood_to_pos1(store_area, pov)
	elif bite_idx == 2:
		_step_cooler_to_pos1(store_area, pov)
		_schedule_freshfood_pos2_and_depart(store_area, pov)
	elif bite_idx == 3:
		_step_cooler_to_pos2_and_depart(store_area, pov)


func step_freshfood_to_pos1(store_area: Node2D, pov: PovController) -> void:
	if is_instance_valid(store_area) and pov != null:
		_step_freshfood_to_pos1(store_area, pov)


func step_freshfood_to_pos2(store_area: Node2D, pov: PovController) -> void:
	if _freshfood_stage >= 2 or not is_instance_valid(store_area) or pov == null:
		return
	var spr: Sprite2D = pov.get_customer_sprite(&"freshfood")
	if not is_instance_valid(spr) or not spr.visible:
		return
	_freshfood_stage = 2
	if _freshfood_tween != null and _freshfood_tween.is_valid():
		_freshfood_tween.kill()
	_freshfood_tween = store_area.create_tween()
	_freshfood_tween.tween_property(spr, "modulate:a", 0.0, CROSSFADE_HALF_SEC)
	_freshfood_tween.tween_callback(func() -> void:
		pov.set_customer_pose(&"freshfood", TEX_FRESHFOOD_POS2, POS_FRESHFOOD_2, 3)
	)
	_freshfood_tween.tween_property(spr, "modulate:a", 1.0, CROSSFADE_HALF_SEC)


func depart_freshfood(store_area: Node2D, pov: PovController, fade_sec: float = DEPART_FADE_SEC) -> void:
	if _freshfood_stage >= 3 or not is_instance_valid(store_area) or pov == null:
		return
	var spr: Sprite2D = pov.get_customer_sprite(&"freshfood")
	if not is_instance_valid(spr):
		return
	if _freshfood_tween != null and _freshfood_tween.is_valid():
		_freshfood_tween.kill()
	if _freshfood_stage < 2:
		pov.set_customer_pose(&"freshfood", TEX_FRESHFOOD_POS2, POS_FRESHFOOD_2, 3)
		spr.modulate.a = 1.0
	_freshfood_stage = 3
	var dur: float = maxf(fade_sec, 0.05)
	_play_door_exit_sfx(store_area, -18.0)
	_fade_world_customer(store_area, "Furnishings/NpcFreshFoodCustomer", dur)
	_freshfood_tween = store_area.create_tween()
	_freshfood_tween.tween_property(spr, "modulate:a", 0.0, dur)
	_freshfood_tween.tween_callback(spr.hide)


func step_cooler_to_pos1(store_area: Node2D, pov: PovController) -> void:
	if is_instance_valid(store_area) and pov != null:
		_step_cooler_to_pos1(store_area, pov)


func step_cooler_to_pos2(store_area: Node2D, pov: PovController) -> void:
	if _cooler_stage >= 2 or not is_instance_valid(store_area) or pov == null:
		return
	var spr: Sprite2D = pov.get_customer_sprite(&"cooler")
	if not is_instance_valid(spr) or not spr.visible:
		return
	_cooler_stage = 2
	if _cooler_tween != null and _cooler_tween.is_valid():
		_cooler_tween.kill()
	_cooler_tween = store_area.create_tween()
	_cooler_tween.tween_property(spr, "modulate:a", 0.0, CROSSFADE_HALF_SEC)
	_cooler_tween.tween_callback(func() -> void:
		pov.set_customer_pose(&"cooler", TEX_COOLER_POS2, POS_COOLER_2, 3)
	)
	_cooler_tween.tween_property(spr, "modulate:a", 1.0, CROSSFADE_HALF_SEC)


func depart_cooler(store_area: Node2D, pov: PovController, fade_sec: float = DEPART_FADE_SEC, play_door_sfx: bool = true) -> void:
	if _cooler_stage >= 3 or not is_instance_valid(store_area) or pov == null:
		return
	var spr: Sprite2D = pov.get_customer_sprite(&"cooler")
	if not is_instance_valid(spr):
		return
	if _cooler_tween != null and _cooler_tween.is_valid():
		_cooler_tween.kill()
	if _cooler_stage < 2:
		pov.set_customer_pose(&"cooler", TEX_COOLER_POS2, POS_COOLER_2, 3)
		spr.modulate.a = 1.0
	_cooler_stage = 3
	var dur: float = maxf(fade_sec, 0.05)
	if play_door_sfx:
		_play_door_exit_sfx(store_area, -16.5)
	_fade_world_customer(store_area, "Furnishings/NpcCoolerCustomer", dur)
	_cooler_tween = store_area.create_tween()
	_cooler_tween.tween_property(spr, "modulate:a", 0.0, dur)
	_cooler_tween.tween_callback(spr.hide)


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
	cancel_departures()
	_freshfood_stage = 0
	_cooler_stage = 0
	if is_instance_valid(store_area):
		for rel: String in ["Furnishings/NpcCoolerCustomer", "Furnishings/NpcFreshFoodCustomer"]:
			var npc: Node = store_area.get_node_or_null(rel)
			if npc is CanvasItem:
				(npc as CanvasItem).visible = show_customers
				(npc as CanvasItem).modulate.a = 1.0 if show_customers else 0.0
	if pov != null:
		pov.set_customers_visible(show_customers)


func dev_set_customer_stages(store_area: Node2D, pov: PovController, ff_stage: int, cl_stage: int) -> void:
	set_store_customers_visible(store_area, pov, true)
	var ff_clamped: int = clampi(ff_stage, 0, 3)
	var cl_clamped: int = clampi(cl_stage, 0, 3)
	_freshfood_stage = ff_clamped
	_cooler_stage = cl_clamped
	if pov != null:
		var ff_spr: Sprite2D = pov.get_customer_sprite(&"freshfood")
		if is_instance_valid(ff_spr):
			if ff_clamped == 1:
				pov.set_customer_pose(&"freshfood", TEX_FRESHFOOD_POS1, POS_FRESHFOOD_1, 3)
			elif ff_clamped == 2:
				pov.set_customer_pose(&"freshfood", TEX_FRESHFOOD_POS2, POS_FRESHFOOD_2, 3)
			elif ff_clamped >= 3:
				ff_spr.hide()
				ff_spr.modulate.a = 0.0
		var cl_spr: Sprite2D = pov.get_customer_sprite(&"cooler")
		if is_instance_valid(cl_spr):
			if cl_clamped == 1:
				pov.set_customer_pose(&"cooler", TEX_COOLER_POS1, POS_COOLER_1, 3)
			elif cl_clamped == 2:
				pov.set_customer_pose(&"cooler", TEX_COOLER_POS2, POS_COOLER_2, 3)
			elif cl_clamped >= 3:
				cl_spr.hide()
				cl_spr.modulate.a = 0.0
	if is_instance_valid(store_area):
		var ff_world: Node = store_area.get_node_or_null("Furnishings/NpcFreshFoodCustomer")
		if ff_world is CanvasItem:
			(ff_world as CanvasItem).visible = ff_clamped < 3
			(ff_world as CanvasItem).modulate.a = 1.0 if ff_clamped < 3 else 0.0
		var cl_world: Node = store_area.get_node_or_null("Furnishings/NpcCoolerCustomer")
		if cl_world is CanvasItem:
			(cl_world as CanvasItem).visible = cl_clamped < 3
			(cl_world as CanvasItem).modulate.a = 1.0 if cl_clamped < 3 else 0.0


func _step_freshfood_to_pos1(store_area: Node2D, pov: PovController) -> void:
	if _freshfood_stage >= 1:
		return
	var spr: Sprite2D = pov.get_customer_sprite(&"freshfood")
	if not is_instance_valid(spr) or not spr.visible:
		return
	_freshfood_stage = 1
	if _freshfood_tween != null and _freshfood_tween.is_valid():
		_freshfood_tween.kill()
	_freshfood_tween = store_area.create_tween()
	_freshfood_tween.tween_property(spr, "modulate:a", 0.0, CROSSFADE_HALF_SEC)
	_freshfood_tween.tween_callback(func() -> void:
		pov.set_customer_pose(&"freshfood", TEX_FRESHFOOD_POS1, POS_FRESHFOOD_1, 3)
	)
	_freshfood_tween.tween_property(spr, "modulate:a", 1.0, CROSSFADE_HALF_SEC)


func _schedule_freshfood_pos2_and_depart(store_area: Node2D, pov: PovController) -> void:
	if _freshfood_stage >= 2:
		return
	var spr: Sprite2D = pov.get_customer_sprite(&"freshfood")
	if not is_instance_valid(spr) or not spr.visible:
		return
	if _freshfood_tween != null and _freshfood_tween.is_valid():
		_freshfood_tween.kill()
	if _freshfood_stage < 1:
		_freshfood_stage = 1
		pov.set_customer_pose(&"freshfood", TEX_FRESHFOOD_POS1, POS_FRESHFOOD_1, 3)
		spr.modulate.a = 1.0
	else:
		# Ensure Pos 1 pose & full opacity if Bite 2 lands mid-crossfade
		pov.set_customer_pose(&"freshfood", TEX_FRESHFOOD_POS1, POS_FRESHFOOD_1, 3)
		spr.modulate.a = 1.0
	_freshfood_tween = store_area.create_tween()
	_freshfood_tween.tween_interval(FRESHFOOD_POS2_DELAY_SEC)
	_freshfood_tween.tween_property(spr, "modulate:a", 0.0, CROSSFADE_HALF_SEC)
	_freshfood_tween.tween_callback(func() -> void:
		_freshfood_stage = 2
		pov.set_customer_pose(&"freshfood", TEX_FRESHFOOD_POS2, POS_FRESHFOOD_2, 3)
	)
	_freshfood_tween.tween_property(spr, "modulate:a", 1.0, CROSSFADE_HALF_SEC)
	_freshfood_tween.tween_interval(FRESHFOOD_POS2_HOLD_SEC)
	_freshfood_tween.tween_callback(func() -> void:
		_freshfood_stage = 3
		_play_door_exit_sfx(store_area, -18.0)
		_fade_world_customer(store_area, "Furnishings/NpcFreshFoodCustomer", DEPART_FADE_SEC)
	)
	_freshfood_tween.tween_property(spr, "modulate:a", 0.0, DEPART_FADE_SEC)
	_freshfood_tween.tween_callback(spr.hide)


func _step_cooler_to_pos1(store_area: Node2D, pov: PovController) -> void:
	if _cooler_stage >= 1:
		return
	var spr: Sprite2D = pov.get_customer_sprite(&"cooler")
	if not is_instance_valid(spr) or not spr.visible:
		return
	_cooler_stage = 1
	if _cooler_tween != null and _cooler_tween.is_valid():
		_cooler_tween.kill()
	_cooler_tween = store_area.create_tween()
	_cooler_tween.tween_property(spr, "modulate:a", 0.0, CROSSFADE_HALF_SEC)
	_cooler_tween.tween_callback(func() -> void:
		pov.set_customer_pose(&"cooler", TEX_COOLER_POS1, POS_COOLER_1, 3)
	)
	_cooler_tween.tween_property(spr, "modulate:a", 1.0, CROSSFADE_HALF_SEC)


func _step_cooler_to_pos2_and_depart(store_area: Node2D, pov: PovController) -> void:
	if _cooler_stage >= 2:
		return
	var spr: Sprite2D = pov.get_customer_sprite(&"cooler")
	if not is_instance_valid(spr) or not spr.visible:
		return
	if _cooler_tween != null and _cooler_tween.is_valid():
		_cooler_tween.kill()
	if _cooler_stage < 1:
		pov.set_customer_pose(&"cooler", TEX_COOLER_POS1, POS_COOLER_1, 3)
	spr.modulate.a = 1.0
	_cooler_tween = store_area.create_tween()
	_cooler_tween.tween_property(spr, "modulate:a", 0.0, CROSSFADE_HALF_SEC)
	_cooler_tween.tween_callback(func() -> void:
		_cooler_stage = 2
		pov.set_customer_pose(&"cooler", TEX_COOLER_POS2, POS_COOLER_2, 3)
	)
	_cooler_tween.tween_property(spr, "modulate:a", 1.0, CROSSFADE_HALF_SEC)
	_cooler_tween.tween_interval(COOLER_POS2_HOLD_SEC)
	_cooler_tween.tween_callback(func() -> void:
		_cooler_stage = 3
		_play_door_exit_sfx(store_area, -16.5)
		_fade_world_customer(store_area, "Furnishings/NpcCoolerCustomer", DEPART_FADE_SEC)
	)
	_cooler_tween.tween_property(spr, "modulate:a", 0.0, DEPART_FADE_SEC)
	_cooler_tween.tween_callback(spr.hide)


func _play_door_exit_sfx(store_area: Node2D, vol_db: float) -> void:
	if not is_instance_valid(store_area):
		return
	var sm: Node = store_area.get_node_or_null("/root/SoundManager")
	if sm != null and sm.has_method("play_door_chime"):
		sm.call("play_door_chime", vol_db, vol_db - 4.0, 0.05)
	else:
		_play_sfx(store_area, &"door_chime", vol_db)
		_play_sfx(store_area, &"door_slide", vol_db - 4.0)


func _fade_world_customer(store_area: Node2D, world_rel: String, duration: float) -> void:
	if not is_instance_valid(store_area):
		return
	var wn: Node = store_area.get_node_or_null(world_rel)
	if wn is CanvasItem:
		var ci := wn as CanvasItem
		var tw_w := store_area.create_tween()
		tw_w.tween_property(ci, "modulate:a", 0.0, duration)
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
