extends Node2D
## Option A (Bright & Wide Scatter) — Natural 24/7 GS25 convenience-store lighting:
## wide diffused ceiling LED panels + glowing glass beverage coolers + warm bun warmer + EXIT sign.

@export var ambient_tint: Color = Color(0.72, 0.76, 0.82, 1.0)

# Exact measured X_world centers of the 8 recessed LED ceiling panels in store_ceiling_led_panels.png
const LED_PANEL_XS: Array[float] = [57.5, 293.0, 525.0, 700.5, 898.0, 1074.0, 1306.0, 1536.0]

var _cctv_leds: Array[Sprite2D] = []
var _blink_time: float = 0.0
var _bar_npc_sprites: Array[Sprite2D] = []
var _cooler_npc_sprite: Sprite2D = null
var _freshfood_npc_sprite: Sprite2D = null


func _ready() -> void:
	var modulate := CanvasModulate.new()
	modulate.name = "NightAmbient"
	modulate.color = ambient_tint
	add_child(modulate)

	var wide_panel_tex := _make_wide_diffused_panel_cookie(128, 128)
	var radial_tex := _make_soft_radial_cookie(96)
	var add_mat := CanvasItemMaterial.new()
	add_mat.blend_mode = CanvasItemMaterial.BLEND_MODE_ADD

	# --- Layer A: True PointLight2D illumination (12 lights total, safe for Compatibility renderer) ---
	# 1. 8 wide-diffused 600x600 LED ceiling panels (broad 160-deg scatter, no harsh spotlight/headlight beams)
	for i: int in range(LED_PANEL_XS.size()):
		var lx: float = LED_PANEL_XS[i]
		var energy: float = 0.24 if (i == 0 or i == 7) else 0.27
		_add_point_light(
			wide_panel_tex,
			Vector2(lx, 178.0),
			Vector2(3.75, 3.05),
			Color(0.96, 0.98, 1.0, 1.0),
			energy
		)

	# 2. Bright backlit glass beverage coolers + Fresh Food case (giant glowing cold lightboxes)
	_add_point_light(
		radial_tex,
		Vector2(745.0, 224.0),
		Vector2(3.85, 2.55),
		Color(0.74, 0.91, 1.0, 1.0),
		0.34
	)
	_add_point_light(
		radial_tex,
		Vector2(965.0, 224.0),
		Vector2(3.55, 2.55),
		Color(0.74, 0.91, 1.0, 1.0),
		0.34
	)

	# 3. Warm amber countertop steamed-bun warmer (cozy warm spill onto counter wood & blue checkout wall)
	_add_point_light(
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
		_add_bloom(radial_tex, add_mat, Vector2(lx, 38.0), Vector2(1.25, 0.48), Color(0.95, 0.98, 1.0, 0.11), 6)

	# Backlit drink coolers + Fresh Food glass interior glow
	_add_bloom(radial_tex, add_mat, Vector2(745.0, 222.0), Vector2(3.4, 1.75), Color(0.74, 0.91, 1.0, 0.08), 4)
	_add_bloom(radial_tex, add_mat, Vector2(965.0, 222.0), Vector2(3.0, 1.75), Color(0.74, 0.91, 1.0, 0.08), 4)

	# Subtle screen glow from the 3 overhead checkout menu TVs
	_add_bloom(radial_tex, add_mat, Vector2(1232.0, 146.0), Vector2(2.4, 0.85), Color(0.68, 0.88, 1.0, 0.06), 5)

	# Warm bun warmer glass & emerald EXIT sign surface sheen
	_add_bloom(radial_tex, add_mat, Vector2(1329.0, 236.0), Vector2(0.80, 0.82), Color(1.0, 0.74, 0.34, 0.09), 6)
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
		var freshfood_node: Node = parent_store.get_node_or_null("Furnishings/NpcFreshFoodCustomer")
		if freshfood_node is Sprite2D:
			_freshfood_npc_sprite = freshfood_node as Sprite2D


func _process(delta: float) -> void:
	_blink_time += delta
	var cycle: float = fposmod(_blink_time, 1.4)
	var strength: float = 1.0 if cycle < 0.75 else 0.10
	for led: Sprite2D in _cctv_leds:
		led.modulate.a = 0.90 * strength

	# Subtle breathing/music body-bob + phone scroll + blink on NPC #1 bar student (4.2s loop)
	# F0: neutral, F1: gentle 1px upper-body bob/exhale, F2: bob + thumb scroll, F3: blink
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
