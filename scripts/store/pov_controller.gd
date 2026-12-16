class_name PovController
extends RefCounted
## Owns first-person Desk / Eat / 22:17 Phone POV layers, frame animation, and cooler flicker.

const EAT_BITE_DURATION: float = 1.72
const EAT_FRAME_DURATIONS: Array[float] = [0.29, 0.26, 0.32, 0.33, 0.26, 0.26]
const POV_HAND_BASE: Vector2 = Vector2(346.6667, 200.0)
const POV_HAND_FRAMES: Array[int] = [0, 1, 2, 3]
const HAND_WRITE_RATE_HZ: float = 3.8
const PHONE_2217_BREATH_TIME: float = 0.95

var mode: StringName = &"off"

var _root: Control
var _study_bg: TextureRect
var _eat_bg: TextureRect
var _hand: Sprite2D
var _phone_table: TextureRect
var _phone_table_lit: TextureRect
var _empty_cup: TextureRect
var _eat_hands: Sprite2D
var _chicken_overlay: Sprite2D
var _phone_2217_hand: Sprite2D
var _npc_cooler: Sprite2D
var _npc_freshfood: Sprite2D
var _cooler_default_tex: Texture2D
var _freshfood_default_tex: Texture2D
var _flicker: ColorRect
var _eat_hint: Label
var _ui: PrologueUI

var _eat_anim_playing: bool = false
var _eat_anim_timer: float = 0.0
var _steam_overlay: Control
var _steam_wisps: Array[ColorRect] = []
var steam_strength: float = 0.0
var _glance_t: float = 0.0


func bind(pov_root: Control, ui_layer: PrologueUI) -> void:
	_root = pov_root
	_ui = ui_layer
	_study_bg = pov_root.get_node("DeskBackground")
	_eat_bg = pov_root.get_node("EatBackground")
	_hand = pov_root.get_node("WritingHand")
	_phone_table = pov_root.get_node("PhoneOnTablePov")
	_phone_table_lit = pov_root.get_node("PhoneOnTableLit2217Pov")
	_empty_cup = pov_root.get_node("EmptyCupPov")
	_eat_hands = pov_root.get_node("EatHandsPov")
	_chicken_overlay = pov_root.get_node("EatChickenOverlay")
	_phone_2217_hand = pov_root.get_node("Phone2217HandPov")
	_npc_cooler = pov_root.get_node("NpcCoolerCustomerPov")
	_npc_freshfood = pov_root.get_node("NpcFreshFoodCustomerPov")
	if is_instance_valid(_npc_cooler):
		_cooler_default_tex = _npc_cooler.texture
	if is_instance_valid(_npc_freshfood):
		_freshfood_default_tex = _npc_freshfood.texture
	_flicker = pov_root.get_node("CoolerFlicker")
	_eat_hint = pov_root.get_node("EatBiteHint")
	if is_instance_valid(_eat_hint):
		var sb := StyleBoxFlat.new()
		sb.bg_color = Color(0.03, 0.05, 0.09, 0.88)
		sb.border_width_left = 1
		sb.border_width_top = 1
		sb.border_width_right = 1
		sb.border_width_bottom = 1
		sb.border_color = Color(0.42, 0.84, 0.96, 0.92)
		sb.set_corner_radius_all(2)
		sb.content_margin_left = 7.0
		sb.content_margin_right = 7.0
		sb.content_margin_top = 2.0
		sb.content_margin_bottom = 2.0
		_eat_hint.add_theme_stylebox_override("normal", sb)
	_init_steam_wisps()


func _init_steam_wisps() -> void:
	if not is_instance_valid(_root) or is_instance_valid(_steam_overlay):
		return
	_steam_overlay = Control.new()
	_steam_overlay.name = "EatSteamWisps"
	_steam_overlay.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_steam_overlay.set_anchors_preset(Control.PRESET_FULL_RECT)
	_steam_overlay.hide()
	_root.add_child(_steam_overlay)
	if is_instance_valid(_chicken_overlay):
		_root.move_child(_steam_overlay, _chicken_overlay.get_index() + 1)
	_steam_wisps.clear()
	for i: int in range(5):
		var cr := ColorRect.new()
		cr.mouse_filter = Control.MOUSE_FILTER_IGNORE
		cr.color = Color(0.95, 0.97, 0.99, 0.0)
		cr.size = Vector2(3.0 if i % 2 == 0 else 4.0, 3.0)
		_steam_overlay.add_child(cr)
		_steam_wisps.append(cr)


func set_mode(new_mode: StringName, flavor: StringName) -> void:
	mode = new_mode
	if is_instance_valid(_study_bg):
		_study_bg.visible = new_mode == &"study"
	if is_instance_valid(_hand):
		_hand.visible = new_mode == &"study"
	if is_instance_valid(_eat_bg):
		_eat_bg.visible = new_mode in [&"eat", &"after_eat", &"after_eat_phone_lit", &"phone_2217"]
	if is_instance_valid(_phone_table):
		_phone_table.visible = new_mode in [&"eat", &"after_eat"]
	if is_instance_valid(_phone_table_lit):
		_phone_table_lit.visible = new_mode == &"after_eat_phone_lit"
	if is_instance_valid(_empty_cup):
		_empty_cup.visible = new_mode in [&"after_eat", &"after_eat_phone_lit", &"phone_2217"]
	if is_instance_valid(_eat_hands):
		_eat_hands.visible = new_mode == &"eat"
		_eat_hands.frame = 0
	if is_instance_valid(_chicken_overlay):
		_chicken_overlay.visible = (new_mode == &"eat" and flavor == &"chicken")
		_chicken_overlay.frame = 0
	if is_instance_valid(_phone_2217_hand):
		_phone_2217_hand.visible = new_mode == &"phone_2217"
		_phone_2217_hand.frame = 0
	if is_instance_valid(_steam_overlay):
		_steam_overlay.visible = (new_mode == &"eat" and steam_strength > 0.01)
	if new_mode != &"eat":
		steam_strength = 0.0
		set_eat_glance_offset(0.0)


func show_pov(new_mode: StringName, flavor: StringName, bottom_subtitle: bool) -> void:
	set_mode(new_mode, flavor)
	if is_instance_valid(_root):
		_root.show()
	if is_instance_valid(_ui):
		_ui.set_dialogue_bottom_mode(bottom_subtitle)


func hide_pov() -> void:
	set_mode(&"off", &"spicy")
	if is_instance_valid(_root):
		_root.hide()
	if is_instance_valid(_eat_hint):
		_eat_hint.hide()
	if is_instance_valid(_ui):
		_ui.set_dialogue_bottom_mode(false)


func set_steam_strength(strength: float) -> void:
	steam_strength = clampf(strength, 0.0, 1.0)
	if is_instance_valid(_steam_overlay):
		_steam_overlay.visible = (mode == &"eat" and steam_strength > 0.01)


func set_eat_glance_offset(amount: float) -> void:
	_glance_t = clampf(amount, 0.0, 1.0)
	if is_instance_valid(_eat_bg):
		_eat_bg.pivot_offset = Vector2(320.0, 220.0)
		var sc: float = 1.0 + 0.025 * _glance_t
		_eat_bg.scale = Vector2(sc, sc)
		_eat_bg.offset_top = 4.0 * _glance_t
		_eat_bg.offset_bottom = 4.0 * _glance_t


func start_eat_bite(bite_idx: int = -1) -> void:
	_eat_anim_playing = true
	_eat_anim_timer = 0.0
	if is_instance_valid(_eat_hint):
		_eat_hint.hide()
	var sm: Node = _get_sm()
	if sm != null:
		sm.call("play_slurp", bite_idx)


func is_bite_playing() -> bool:
	return _eat_anim_playing


func reset_eat_anim() -> void:
	_eat_anim_playing = false
	_eat_anim_timer = 0.0


func get_eat_anim_timer() -> float:
	return _eat_anim_timer


func set_bite_hint_visible(vis: bool) -> void:
	if is_instance_valid(_eat_hint):
		_eat_hint.text = "[E]" if vis else ""
		_eat_hint.visible = vis


func get_customer_sprite(which: StringName) -> Sprite2D:
	return _npc_freshfood if which == &"freshfood" else (_npc_cooler if which == &"cooler" else null)


func set_customer_pose(which: StringName, tex: Texture2D, pos: Vector2, hframes_count: int = 3) -> void:
	var spr: Sprite2D = get_customer_sprite(which)
	if not is_instance_valid(spr) or tex == null:
		return
	spr.texture = tex
	spr.hframes = hframes_count
	spr.frame = 0
	spr.position = pos
	spr.scale = Vector2(0.33333334, 0.33333334)


func set_customers_visible(show_customers: bool) -> void:
	if is_instance_valid(_npc_cooler):
		if _cooler_default_tex != null:
			_npc_cooler.texture = _cooler_default_tex
		_npc_cooler.hframes = 3
		_npc_cooler.frame = 0
		_npc_cooler.position = Vector2(100.666664, 31.333334)
		_npc_cooler.scale = Vector2(0.33333334, 0.33333334)
		_npc_cooler.visible = show_customers
		_npc_cooler.modulate.a = 1.0 if show_customers else 0.0
	if is_instance_valid(_npc_freshfood):
		if _freshfood_default_tex != null:
			_npc_freshfood.texture = _freshfood_default_tex
		_freshfood_default_tex = _npc_freshfood.texture
		_npc_freshfood.hframes = 3
		_npc_freshfood.frame = 0
		_npc_freshfood.position = Vector2(172.66667, 30.0)
		_npc_freshfood.scale = Vector2(0.33333334, 0.33333334)
		_npc_freshfood.visible = show_customers
		_npc_freshfood.modulate.a = 1.0 if show_customers else 0.0


func process_ambient(pose_elapsed: float, study_writing: bool) -> void:
	if not is_instance_valid(_root) or not _root.visible:
		return
	if is_instance_valid(_hand) and _hand.visible:
		_hand.position = POV_HAND_BASE
		_hand.frame = POV_HAND_FRAMES[int(pose_elapsed * HAND_WRITE_RATE_HZ) % POV_HAND_FRAMES.size()] if study_writing else 0
	if is_instance_valid(_phone_2217_hand) and _phone_2217_hand.visible:
		_phone_2217_hand.frame = int(pose_elapsed / PHONE_2217_BREATH_TIME) % 2
	if is_instance_valid(_npc_cooler) and _npc_cooler.visible and _npc_cooler.hframes >= 3:
		var npc_t: float = fposmod(pose_elapsed, 5.6)
		_npc_cooler.frame = 0 if npc_t < 1.30 else (1 if npc_t < 2.25 else (0 if npc_t < 3.25 else (2 if npc_t < 4.55 else 0)))
	if is_instance_valid(_npc_freshfood) and _npc_freshfood.visible and _npc_freshfood.hframes >= 3:
		var ff_t: float = fposmod(pose_elapsed + 2.4, 6.4)
		_npc_freshfood.frame = 0 if ff_t < 1.60 else (1 if ff_t < 2.65 else (0 if ff_t < 3.70 else (2 if ff_t < 5.20 else 0)))
	if is_instance_valid(_flicker):
		var gs_f: Node = _root.get_node_or_null("/root/GameSettings")
		var red_f: bool = false if gs_f == null else bool(gs_f.get("reduce_flicker"))
		var cycle: float = fmod(pose_elapsed, 4.6)
		var flicker_alpha: float = 0.015 if red_f else (0.015 + 0.015 * sin(pose_elapsed * 2.4))
		if not red_f and cycle > 4.35 and cycle < 4.48:
			flicker_alpha = 0.075
		_flicker.color.a = flicker_alpha
	if is_instance_valid(_eat_hint) and _eat_hint.visible:
		_eat_hint.modulate.a = 0.78 + 0.22 * (0.5 + 0.5 * sin(pose_elapsed * 4.2))
	if is_instance_valid(_steam_overlay):
		_steam_overlay.visible = (mode == &"eat" and steam_strength > 0.01)
		if _steam_overlay.visible:
			for i: int in range(_steam_wisps.size()):
				var wisp: ColorRect = _steam_wisps[i]
				var phase: float = fposmod(pose_elapsed * 0.42 + float(i) * 0.21, 1.0)
				var base_x: float = 282.0 + float(i) * 9.5 + sin(pose_elapsed * 2.1 + float(i) * 1.4) * 3.5
				var base_y: float = 214.0 - phase * 36.0
				wisp.position = Vector2(base_x, base_y).round()
				var arch: float = sin(phase * PI)
				wisp.color.a = arch * 0.28 * steam_strength


func step_eat_bite(delta: float) -> bool:
	## Advances bite animation frames; returns true when bite completes.
	if not _eat_anim_playing:
		return false
	var target_dur: float = EAT_BITE_DURATION
	var dt_node: Node = null if not is_instance_valid(_root) else _root.get_node_or_null("/root/DevTools")
	if dt_node != null and dt_node.has_method("get_timing"):
		target_dur = maxf(0.20, float(dt_node.call("get_timing", &"eat_bite_dur", EAT_BITE_DURATION)))
	var dur_scale: float = target_dur / EAT_BITE_DURATION
	_eat_anim_timer += delta
	var eat_t: float = minf(_eat_anim_timer, target_dur)
	var acc: float = 0.0
	var frame_idx: int = 0
	for idx: int in range(EAT_FRAME_DURATIONS.size()):
		acc += EAT_FRAME_DURATIONS[idx] * dur_scale
		if eat_t < acc:
			frame_idx = idx
			break
	if is_instance_valid(_eat_hands):
		_eat_hands.frame = frame_idx
	if is_instance_valid(_chicken_overlay) and _chicken_overlay.visible:
		_chicken_overlay.frame = frame_idx
	if _eat_anim_timer >= target_dur:
		_eat_anim_playing = false
		_eat_anim_timer = 0.0
		if is_instance_valid(_eat_hands):
			_eat_hands.frame = 0
		if is_instance_valid(_chicken_overlay):
			_chicken_overlay.frame = 0
		return true
	return false


func _get_sm() -> Node:
	return null if not is_instance_valid(_root) else _root.get_node_or_null("/root/SoundManager")
