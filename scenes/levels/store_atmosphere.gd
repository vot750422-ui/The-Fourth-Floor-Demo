extends Node2D
## Option A (Bright & Wide Scatter) — Natural 24/7 M24 convenience-store lighting:
## wide diffused ceiling LED panels + glowing glass beverage coolers + warm bun warmer + EXIT sign.

@export var ambient_tint: Color = Color(0.70, 0.76, 0.84, 1.0)

const ENABLE_STORE_ANOMALIES: bool = false
# Exact measured X_world centers of the 8 recessed LED ceiling panels in store_ceiling_led_panels.png
const LED_PANEL_XS: Array[float] = [57.5, 293.0, 525.0, 700.5, 898.0, 1074.0, 1306.0, 1536.0]

var _cctv_leds: Array[Sprite2D] = []
var _led_lights: Array[PointLight2D] = []
var _led_blooms: Array[Sprite2D] = []
var _led_dead: Dictionary = {}
var _ambient_node: CanvasModulate = null
var _blink_time: float = 0.0
var _bar_npc_sprites: Array[Sprite2D] = []
var _cooler_npc_sprite: Sprite2D = null
var _freshfood_npc_sprite: Sprite2D = null
var _npc_scroll_muted: bool = false
var _player_ref: Node2D = null
var _pos_history: Array[Vector2] = []
var _cctv_delayed_world_x: float = 476.0
var _cctv_screen: Control = null
var _cctv_dot: ColorRect = null
var _exit_reflection: Sprite2D = null
var _refl_history: Array[Vector2] = []
var _outside_night_tint: ColorRect = null
var _world_clock: float = 0.0
var _night_stage: StringName = &"normal"
var _bun_light: PointLight2D = null
var _bun_bloom: Sprite2D = null
var _world_effects: Dictionary = {}
var _overlay_can: Sprite2D = null
var _overlay_wc_puddle: Sprite2D = null
var _overlay_ext_red: Sprite2D = null
var _bar_near_time: float = 0.0
var _cooler_near_time: float = 0.0
var _fresh_near_time: float = 0.0
var _cooler_base_x: float = 708.0
var _fresh_base_x: float = 1068.0
var _talking_npc: StringName = &""


func _ready() -> void:
	var modulate := CanvasModulate.new()
	modulate.name = "NightAmbient"
	modulate.color = ambient_tint
	add_child(modulate)
	_ambient_node = modulate

	var wide_panel_tex := _make_wide_diffused_panel_cookie(128, 128)
	var radial_tex := _make_soft_radial_cookie(96)
	var add_mat := CanvasItemMaterial.new()
	add_mat.blend_mode = CanvasItemMaterial.BLEND_MODE_ADD

	# --- Layer A: True PointLight2D illumination (8 lights total — optimized for iGPU 60 FPS) ---
	# 1. 4 wide-diffused ceiling LED pair lights (covers all 8 ceiling panels without overlapping pass cost;
	#    individual panel blooms & kill_led_panel dimming stay mapped per-panel via _led_blooms & _led_lights)
	const CEILING_LIGHT_XS: Array[float] = [175.0, 612.5, 965.0, 1421.0]
	var pair_lights: Array[PointLight2D] = []
	for i: int in range(CEILING_LIGHT_XS.size()):
		var lx: float = CEILING_LIGHT_XS[i]
		var energy: float = 0.30 if (i == 0 or i == 3) else 0.35
		var pl: PointLight2D = _add_point_light(
			wide_panel_tex,
			Vector2(lx, 178.0),
			Vector2(5.40, 3.25),
			Color(0.96, 0.98, 1.0, 1.0),
			energy
		)
		pair_lights.append(pl)
	# Map all 8 panel indices onto their 4 enclosing PointLight2Ds (index // 2)
	for j: int in range(LED_PANEL_XS.size()):
		_led_lights.append(pair_lights[j / 2])

	# 2. Bright backlit glass beverage coolers + Fresh Food case (giant glowing cold lightboxes)
	_add_point_light(
		radial_tex,
		Vector2(745.0, 224.0),
		Vector2(3.85, 2.55),
		Color(0.72, 0.89, 1.0, 1.0),
		0.26
	)
	_add_point_light(
		radial_tex,
		Vector2(965.0, 224.0),
		Vector2(3.55, 2.55),
		Color(0.72, 0.89, 1.0, 1.0),
		0.26
	)

	# 3. Warm amber countertop steamed-bun warmer (cozy warm spill onto counter wood & blue checkout wall)
	_bun_light = _add_point_light(
		radial_tex,
		Vector2(1329.0, 236.0),
		Vector2(2.20, 2.10),
		Color(1.0, 0.72, 0.34, 1.0),
		0.44
	)

	# 4. Crisp emerald glow spilling from the EXIT sign above the automatic sliding door
	_add_point_light(
		radial_tex,
		Vector2(1508.0, 128.0),
		Vector2(1.50, 1.25),
		Color(0.32, 1.0, 0.58, 1.0),
		0.36
	)

	# --- Layer B: Soft emissive surface scatter directly on luminous fixtures ---
	# Ceiling LED panel glass glow
	for lx: float in LED_PANEL_XS:
		var bl: Sprite2D = _add_bloom(radial_tex, add_mat, Vector2(lx, 30.0), Vector2(1.20, 0.42), Color(0.92, 0.97, 1.0, 0.10), 6)
		_led_blooms.append(bl)

	# Backlit drink coolers + Fresh Food glass interior glow
	_add_bloom(radial_tex, add_mat, Vector2(745.0, 222.0), Vector2(3.2, 1.65), Color(0.70, 0.88, 1.0, 0.06), 4)
	_add_bloom(radial_tex, add_mat, Vector2(965.0, 222.0), Vector2(2.8, 1.65), Color(0.70, 0.88, 1.0, 0.06), 4)

	# Subtle screen glow from the 3 overhead checkout menu TVs
	_add_bloom(radial_tex, add_mat, Vector2(1232.0, 146.0), Vector2(2.4, 0.85), Color(0.68, 0.88, 1.0, 0.06), 5)

	# Warm bun warmer glass & emerald EXIT sign surface sheen
	_bun_bloom = _add_bloom(radial_tex, add_mat, Vector2(1329.0, 236.0), Vector2(0.80, 0.82), Color(1.0, 0.74, 0.34, 0.09), 6)
	_add_bloom(radial_tex, add_mat, Vector2(1508.0, 128.0), Vector2(0.75, 0.46), Color(0.28, 0.98, 0.56, 0.12), 6)

	# Tight blinking red REC LED dots on left & right corner CCTV cameras
	for cam_pos: Vector2 in [Vector2(6.0, 91.0), Vector2(1594.0, 91.0)]:
		var led := _add_bloom(radial_tex, add_mat, cam_pos, Vector2(0.14, 0.14), Color(1.0, 0.24, 0.22, 0.90), 7)
		_cctv_leds.append(led)

	var parent_store: Node = get_parent()
	if parent_store != null:
		for rel: String in [
				"Furnishings/WindowBarCounter/NpcBarStudentBody",
				"Furnishings/WindowBarCounter/NpcBarStudentArms"]:
			var spr: Node = parent_store.get_node_or_null(rel)
			if spr is Sprite2D:
				_bar_npc_sprites.append(spr as Sprite2D)
		var cooler_node: Node = parent_store.get_node_or_null("Furnishings/NpcCoolerCustomer")
		if cooler_node is Sprite2D:
			_cooler_npc_sprite = cooler_node as Sprite2D
			_cooler_base_x = _cooler_npc_sprite.position.x
		var freshfood_node: Node = parent_store.get_node_or_null("Furnishings/NpcFreshFoodCustomer")
		if freshfood_node is Sprite2D:
			_freshfood_npc_sprite = freshfood_node as Sprite2D
			_fresh_base_x = _freshfood_npc_sprite.position.x
	if ENABLE_STORE_ANOMALIES:
		_build_cctv_and_reflection_anomalies()
		_build_world_change_overlays()
	else:
		# Exterior glass darkness overlay clipped cleanly inside lower exit door glass panes (below EXIT header)
		var glass_dark := ColorRect.new()
		glass_dark.name = "ExteriorNightGlass"
		glass_dark.position = Vector2(1466, 154)
		glass_dark.size = Vector2(84, 138)
		glass_dark.color = Color(0.015, 0.032, 0.078, 0.54)
		glass_dark.mouse_filter = Control.MOUSE_FILTER_IGNORE
		glass_dark.z_index = 0
		add_child(glass_dark)
		_outside_night_tint = glass_dark


func _build_world_change_overlays() -> void:
	var can_tex := load("res://assets/props/Store/world_anom_cooler_rotated_can.png") as Texture2D
	if can_tex != null:
		var sp := Sprite2D.new()
		sp.name = "CoolerRotatedCan"
		sp.texture = can_tex
		sp.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
		sp.position = Vector2(738, 224)
		sp.z_index = -1
		sp.visible = false
		add_child(sp)
		_overlay_can = sp

	var pud_tex := load("res://assets/props/Store/world_anom_wc_puddle.png") as Texture2D
	if pud_tex != null:
		var sp2 := Sprite2D.new()
		sp2.name = "WcDripPuddle"
		sp2.texture = pud_tex
		sp2.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
		sp2.position = Vector2(82, 314)
		sp2.z_index = -1
		sp2.visible = false
		add_child(sp2)
		_overlay_wc_puddle = sp2

	var ext_tex := load("res://assets/props/Store/world_anom_extinguisher_red.png") as Texture2D
	if ext_tex != null:
		var sp3 := Sprite2D.new()
		sp3.name = "ExtinguisherRedGauge"
		sp3.texture = ext_tex
		sp3.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
		sp3.position = Vector2(1584, 278)
		sp3.z_index = 1
		sp3.visible = false
		add_child(sp3)
		_overlay_ext_red = sp3


func apply_world_effect(effect_id: StringName) -> void:
	if not ENABLE_STORE_ANOMALIES or effect_id.is_empty():
		return
	var first_time: bool = not bool(_world_effects.get(effect_id, false))
	_world_effects[effect_id] = true
	match effect_id:
		&"cooler_rotate_can":
			if is_instance_valid(_overlay_can):
				_overlay_can.visible = true
		&"wc_drip":
			if is_instance_valid(_overlay_wc_puddle):
				_overlay_wc_puddle.visible = true
			var sm: Node = get_node_or_null("/root/SoundManager")
			if sm != null:
				sm.call("play_sfx", &"water_drip", -4.0)
		&"freeze_bar_npc":
			set_npc_scroll_frozen(true)
		&"extinguisher_red":
			if is_instance_valid(_overlay_ext_red):
				_overlay_ext_red.visible = true
		&"bun_warmer_dim":
			if is_instance_valid(_bun_light):
				_bun_light.energy = 0.04
			if is_instance_valid(_bun_bloom):
				_bun_bloom.visible = false
			var parent_store: Node = get_parent()
			if parent_store != null:
				var bw: Node = parent_store.get_node_or_null("Furnishings/CheckoutCounter/BunWarmerSprite")
				if bw is CanvasItem:
					(bw as CanvasItem).modulate = Color(0.72, 0.76, 0.84, 1.0)
			if first_time:
				var sm2: Node = get_node_or_null("/root/SoundManager")
				if sm2 != null:
					sm2.call("play_sfx", &"interact_fail", -14.0)


func has_world_effect(effect_id: StringName) -> bool:
	return bool(_world_effects.get(effect_id, false))


func get_active_world_effects_count() -> int:
	return _world_effects.size()


func _build_cctv_and_reflection_anomalies() -> void:
	# Small CRT CCTV counter feed mounted near POS side of counter showing 2.5s delayed player dot
	var bezel := Panel.new()
	bezel.name = "CctvMonitorAnom"
	bezel.position = Vector2(1262, 250)
	bezel.size = Vector2(26, 17)
	bezel.z_index = 4
	var st := StyleBoxFlat.new()
	st.bg_color = Color(0.03, 0.08, 0.05, 0.95)
	st.border_width_left = 1
	st.border_width_top = 1
	st.border_width_right = 1
	st.border_width_bottom = 1
	st.border_color = Color(0.18, 0.25, 0.22, 1.0)
	bezel.add_theme_stylebox_override("panel", st)
	add_child(bezel)
	_cctv_screen = bezel

	var scan := ColorRect.new()
	scan.position = Vector2(2, 5)
	scan.size = Vector2(26, 1)
	scan.color = Color(0.28, 0.68, 0.42, 0.28)
	bezel.add_child(scan)

	var dot := ColorRect.new()
	dot.name = "DelayedDot"
	dot.position = Vector2(8, 7)
	dot.size = Vector2(3, 8)
	dot.color = Color(0.55, 0.98, 0.65, 0.92)
	bezel.add_child(dot)
	_cctv_dot = dot

	# Subtle exit glass pixel silhouette reflecting Minh with 0.6s lag near right exit door
	var refl_tex := load("res://assets/props/Store/glass_reflection_minh.png") as Texture2D
	if refl_tex != null:
		var refl := Sprite2D.new()
		refl.name = "GlassReflectionLag"
		refl.texture = refl_tex
		refl.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
		refl.modulate = Color(0.85, 0.94, 1.0, 0.0)
		refl.position = Vector2(1490, 246)
		refl.z_index = 1
		add_child(refl)
		_exit_reflection = refl

	# Exterior glass darkness overlay clipped cleanly inside lower exit door glass panes (below EXIT header)
	var glass_dark := ColorRect.new()
	glass_dark.name = "ExteriorNightGlass"
	glass_dark.position = Vector2(1466, 154)
	glass_dark.size = Vector2(84, 138)
	glass_dark.color = Color(0.02, 0.05, 0.12, 0.0)
	glass_dark.mouse_filter = Control.MOUSE_FILTER_IGNORE
	glass_dark.z_index = 0
	add_child(glass_dark)
	_outside_night_tint = glass_dark


func set_player_ref(p: Node2D) -> void:
	_player_ref = p


func set_night_stage(stage: StringName) -> void:
	_night_stage = stage
	if _ambient_node == null:
		return
	var target_col: Color = ambient_tint
	var target_glass_alpha: float = 0.54
	if stage == &"eating":
		target_col = Color(0.64, 0.70, 0.79, 1.0)
		target_glass_alpha = 0.60
	elif stage == &"after_2217":
		target_col = Color(0.58, 0.66, 0.76, 1.0)
		target_glass_alpha = 0.66
	var tw := create_tween()
	tw.set_parallel(true)
	tw.tween_property(_ambient_node, "color", target_col, 1.4)
	if is_instance_valid(_outside_night_tint):
		tw.tween_property(_outside_night_tint, "color:a", target_glass_alpha, 1.4)


func kill_led_panel(index: int, play_sound: bool = true) -> void:
	if not ENABLE_STORE_ANOMALIES:
		return
	if _led_dead.get(index, false):
		return
	_led_dead[index] = true
	if index >= 0 and index < _led_lights.size() and is_instance_valid(_led_lights[index]):
		_led_lights[index].energy = maxf(0.14, _led_lights[index].energy * 0.42)
	if index >= 0 and index < _led_blooms.size() and is_instance_valid(_led_blooms[index]):
		_led_blooms[index].visible = false
	if play_sound:
		var sm: Node = get_node_or_null("/root/SoundManager")
		if sm != null:
			sm.call("play_sfx", &"fluorescent_pop", -4.0)


func set_npc_scroll_frozen(frozen: bool) -> void:
	_npc_scroll_muted = frozen


func set_talking_npc(npc_id: StringName) -> void:
	_talking_npc = npc_id


func get_cctv_delayed_x() -> float:
	return _cctv_delayed_world_x


func _update_npc_proximity_reactions(delta: float, px: float) -> void:
	if ENABLE_STORE_ANOMALIES and absf(px - 519.0) <= 52.0:
		_bar_near_time += delta
		if _bar_near_time >= 5.0 and not _npc_scroll_muted:
			apply_world_effect(&"freeze_bar_npc")
	else:
		_bar_near_time = 0.0

	if is_instance_valid(_cooler_npc_sprite) and _cooler_npc_sprite.visible:
		var dist_c: float = px - _cooler_base_x
		if absf(dist_c) <= 44.0 or _talking_npc == &"cooler_girl":
			_cooler_near_time += delta
			_cooler_npc_sprite.flip_h = (dist_c < -6.0)
			if absf(dist_c) <= 40.0:
				var shift: float = 8.0 if dist_c < 0.0 else -8.0
				_cooler_npc_sprite.position.x = lerpf(_cooler_npc_sprite.position.x, _cooler_base_x + (shift if _cooler_near_time >= 2.0 else 0.0), minf(1.0, delta * 5.0))
		else:
			_cooler_near_time = 0.0
			_cooler_npc_sprite.flip_h = false
			_cooler_npc_sprite.position.x = lerpf(_cooler_npc_sprite.position.x, _cooler_base_x, minf(1.0, delta * 5.0))

	if is_instance_valid(_freshfood_npc_sprite) and _freshfood_npc_sprite.visible:
		var dist_f: float = px - _fresh_base_x
		if absf(dist_f) <= 44.0 or _talking_npc == &"backpack_guy":
			_fresh_near_time += delta
			_freshfood_npc_sprite.flip_h = (dist_f < -6.0)
			if absf(dist_f) <= 40.0:
				var shift2: float = 8.0 if dist_f < 0.0 else -8.0
				_freshfood_npc_sprite.position.x = lerpf(_freshfood_npc_sprite.position.x, _fresh_base_x + (shift2 if _fresh_near_time >= 2.0 else 0.0), minf(1.0, delta * 5.0))
		else:
			_fresh_near_time = 0.0
			_freshfood_npc_sprite.flip_h = false
			_freshfood_npc_sprite.position.x = lerpf(_freshfood_npc_sprite.position.x, _fresh_base_x, minf(1.0, delta * 5.0))


func is_led_dead(index: int) -> bool:
	return bool(_led_dead.get(index, false))


func _process(delta: float) -> void:
	_world_clock += delta
	_blink_time += delta
	var gs: Node = get_node_or_null("/root/GameSettings")
	var red_flicker: bool = false if gs == null else bool(gs.get("reduce_flicker"))
	var cycle: float = fposmod(_blink_time, 1.4)
	var strength: float = 1.0 if (red_flicker or cycle < 0.75) else 0.10
	for led: Sprite2D in _cctv_leds:
		led.modulate.a = (0.45 if red_flicker else 0.90) * strength

	# Record player X history only when store anomalies are explicitly enabled
	if is_instance_valid(_player_ref):
		var px: float = _player_ref.global_position.x
		if ENABLE_STORE_ANOMALIES:
			_pos_history.append(Vector2(_world_clock, px))
			while _pos_history.size() > 2 and _world_clock - _pos_history[0].x > 2.6:
				_pos_history.pop_front()
			var target_t_cctv: float = _world_clock - 2.5
			for item: Vector2 in _pos_history:
				if item.x <= target_t_cctv:
					_cctv_delayed_world_x = item.y
			if is_instance_valid(_cctv_dot):
				var norm_x: float = clampf((_cctv_delayed_world_x - 100.0) / 1400.0, 0.0, 1.0)
				_cctv_dot.position.x = roundf(lerpf(2.0, 25.0, norm_x))

			_refl_history.append(Vector2(_world_clock, px))
			while _refl_history.size() > 2 and _world_clock - _refl_history[0].x > 0.7:
				_refl_history.pop_front()
			if is_instance_valid(_exit_reflection):
				var lag_x: float = px
				for r_item: Vector2 in _refl_history:
					if r_item.x <= _world_clock - 0.60:
						lag_x = r_item.y
				var near_glass: bool = px > 1360.0 and px < 1545.0
				_exit_reflection.position.x = clampf(lag_x + 12.0, 1468.0, 1516.0)
				_exit_reflection.modulate.a = 0.34 if near_glass else 0.0
		_update_npc_proximity_reactions(delta, px)

	# Subtle breathing/music body-bob + phone scroll + blink on NPC #1 bar student (4.2s loop)
	if _npc_scroll_muted or _talking_npc == &"bar_student":
		for spr: Sprite2D in _bar_npc_sprites:
			if is_instance_valid(spr):
				spr.frame = 0
	else:
		var npc_t: float = fposmod(_blink_time, 4.2)
		var npc_frame: int = 0
		if npc_t < 0.65:
			npc_frame = 0
		elif npc_t < 1.25:
			npc_frame = 1
		elif npc_t < 1.85:
			npc_frame = 0
		elif npc_t < 2.45:
			npc_frame = 2
		elif npc_t < 3.05:
			npc_frame = 0
		elif npc_t < 3.55:
			npc_frame = 1
		elif npc_t < 3.97:
			npc_frame = 0
		else:
			npc_frame = 3
		for spr: Sprite2D in _bar_npc_sprites:
			if is_instance_valid(spr):
				spr.frame = npc_frame

	# Subtle breathing + hair sway + reaching to browse drink cooler on NPC #2 (5.6s loop)
	if is_instance_valid(_cooler_npc_sprite):
		var c_t: float = fposmod(_blink_time + 1.35, 5.6)
		var c_frame: int = 0
		if c_t < 1.25:
			c_frame = 0
		elif c_t < 2.15:
			c_frame = 1
		elif c_t < 2.95:
			c_frame = 0
		elif c_t < 4.25:
			c_frame = 2
		elif c_t < 4.95:
			c_frame = 3
		else:
			c_frame = 0
		_cooler_npc_sprite.frame = c_frame

	# Subtle breathing + reaching to browse Fresh Food display on NPC #3 (6.2s loop, staggered phase)
	if is_instance_valid(_freshfood_npc_sprite):
		var f_t: float = fposmod(_blink_time + 3.10, 6.2)
		var f_frame: int = 0
		if f_t < 1.45:
			f_frame = 0
		elif f_t < 2.40:
			f_frame = 1
		elif f_t < 3.30:
			f_frame = 0
		elif f_t < 4.75:
			f_frame = 2
		elif f_t < 5.50:
			f_frame = 3
		else:
			f_frame = 0
		_freshfood_npc_sprite.frame = f_frame


func _add_point_light(
		tex: Texture2D,
		pos: Vector2,
		scl: Vector2,
		col: Color,
		light_energy: float
) -> PointLight2D:
	var light := PointLight2D.new()
	light.texture = tex
	light.position = pos
	light.scale = scl
	light.color = col
	light.energy = light_energy
	light.blend_mode = Light2D.BLEND_MODE_ADD
	add_child(light)
	return light


func _add_bloom(
		tex: Texture2D,
		mat: CanvasItemMaterial,
		pos: Vector2,
		scl: Vector2,
		col: Color,
		z: int
) -> Sprite2D:
	var s := Sprite2D.new()
	s.texture = tex
	s.material = mat
	s.position = pos
	s.scale = scl
	s.modulate = col
	s.z_index = z
	add_child(s)
	return s


func _make_wide_diffused_panel_cookie(w: int, h: int) -> ImageTexture:
	## Wide Lambertian ceiling LED panel scatter: brightest directly near panel (v=0.14),
	## spreading smoothly & broadly across wall + floor without sharp spotlight edges.
	var img := Image.create(w, h, false, Image.FORMAT_RGBA8)
	var v_origin: float = 0.14
	for y: int in range(h):
		var v: float = (float(y) + 0.5) / float(h)
		var y_atten: float = 0.0
		var half_w: float = 0.34
		if v < v_origin:
			var t_up: float = (v_origin - v) / v_origin
			y_atten = pow(maxf(0.0, 1.0 - t_up), 1.8) * 0.85
			half_w = 0.34 + 0.08 * t_up
		else:
			var t_dn: float = (v - v_origin) / (1.0 - v_origin)
			# Smooth broad decay from ceiling down to floor (still well lit mid-wall, gentle fade near bottom)
			var inv_sq: float = 1.0 / (1.0 + 2.1 * t_dn * t_dn)
			var edge_fade: float = _smoothstep(1.0, 0.72, t_dn)
			y_atten = inv_sq * edge_fade
			half_w = 0.28 + 0.22 * pow(t_dn, 0.55)

		for x: int in range(w):
			var u: float = (float(x) + 0.5) / float(w)
			var dx: float = absf(u - 0.5) / half_w
			var x_atten: float = 0.0
			if dx < 1.0:
				var soft: float = 1.0 / (1.0 + 1.25 * dx * dx)
				x_atten = soft * _smoothstep(1.0, 0.42, dx)
			var val: float = clampf(y_atten * x_atten, 0.0, 1.0)
			img.set_pixel(x, y, Color(val, val, val, 1.0))
	return ImageTexture.create_from_image(img)


func _make_soft_radial_cookie(size: int) -> ImageTexture:
	## Broad, smooth radial light falloff: bright near source, gentle natural scatter outward.
	var img := Image.create(size, size, false, Image.FORMAT_RGBA8)
	var inv_edge: float = 1.0 / 5.5
	var denom: float = 1.0 - inv_edge
	for y: int in range(size):
		var dy: float = ((float(y) + 0.5) / float(size) - 0.5) * 2.0
		for x: int in range(size):
			var dx: float = ((float(x) + 0.5) / float(size) - 0.5) * 2.0
			var r: float = sqrt(dx * dx + dy * dy)
			var val: float = 0.0
			if r < 1.0:
				var inv_sq: float = clampf((1.0 / (1.0 + 4.5 * r * r) - inv_edge) / denom, 0.0, 1.0)
				val = inv_sq * _smoothstep(1.0, 0.58, r)
			img.set_pixel(x, y, Color(val, val, val, 1.0))
	return ImageTexture.create_from_image(img)


func _smoothstep(edge0: float, edge1: float, x: float) -> float:
	var t: float = clampf((x - edge0) / (edge1 - edge0), 0.0, 1.0)
	return t * t * (3.0 - 2.0 * t)
