extends CharacterBody2D
## Horizontal movement (default) and 2D planar floor movement (Store). Scene origin is at feet.

@export_range(1.0, 500.0, 1.0) var move_speed: float = 96.0
@export_range(1.0, 500.0, 1.0) var fast_walk_speed: float = 126.0
@export var movement_enabled: bool = true
@export var planar_movement_enabled: bool = false
## Walkable feet-Y band used only in planar (Store) movement. The old limit relied
## on the 44 px body collider hitting the NorthWall; keep it explicit instead.
@export var planar_min_feet_y: float = 307.0
@export var planar_max_feet_y: float = 358.0

const ACCEL_RATE := 440.0
const DECEL_RATE := 760.0
const WALK_RAMP_DELAY := 1.0
const WALK_RAMP_DUR := 0.65

var idle_holding_enabled: bool = false
var facing_dir: StringName = &"right"

@onready var _visuals: Node2D = $Visuals
@onready var _sprite: AnimatedSprite2D = $Visuals/Sprite2D
@onready var _foot_shadow: Sprite2D = $Visuals/FootShadow
@onready var _body_shape: CollisionShape2D = $BodyShape
@onready var _foot_shape: CollisionShape2D = $FootShape

var _planar_shapes_active: bool = false
var _last_walk_step_frame: int = -1
var _turn_pause: float = 0.0
var _walk_hold_t: float = 0.0


func get_current_target_speed() -> float:
	var ramp_frac: float = clampf((_walk_hold_t - WALK_RAMP_DELAY) / WALK_RAMP_DUR, 0.0, 1.0)
	return lerpf(move_speed, maxf(move_speed, fast_walk_speed), ramp_frac)


func _physics_process(delta: float) -> void:
	_apply_planar_collision()
	if not planar_movement_enabled:
		if not is_on_floor():
			velocity += get_gravity() * delta

		var direction: float = 0.0
		if movement_enabled:
			direction = Input.get_axis("move_left", "move_right")
		if not is_zero_approx(direction):
			_walk_hold_t += delta
		else:
			_walk_hold_t = maxf(0.0, _walk_hold_t - delta * 2.5)

		var target_spd: float = get_current_target_speed()
		velocity.x = move_toward(velocity.x, direction * target_spd, (ACCEL_RATE if not is_zero_approx(direction) else DECEL_RATE) * delta)
		if not is_zero_approx(direction):
			_visuals.scale.x = -1.0 if direction < 0.0 else 1.0
			facing_dir = &"right"

		move_and_slide()
		if _sprite.animation == &"stand_up" and _sprite.is_playing():
			return
		if absf(velocity.x) > 8.0:
			_sprite.speed_scale = clampf(absf(velocity.x) / maxf(move_speed, 1.0), 0.72, 1.32)
			_sprite.play(&"walk_right_holding" if idle_holding_enabled else &"walk_right")
		else:
			_sprite.speed_scale = 1.0
			_sprite.play(&"idle_holding" if idle_holding_enabled else &"idle_right")
	else:
		# Weighted 2D Planar 4-dir walking: gentle stroll ramping smoothly when held
		var input_vec := Vector2.ZERO
		if movement_enabled:
			var h := Input.get_axis("move_left", "move_right")
			var v := Input.get_axis("move_up", "move_down")
			input_vec = Vector2(h, v)
			if input_vec.length_squared() > 1.0:
				input_vec = input_vec.normalized()

		if input_vec.length_squared() > 0.01:
			_walk_hold_t += delta
			var next_dir: StringName = facing_dir
			if absf(input_vec.x) >= absf(input_vec.y) * 1.15:
				next_dir = &"right"
				var next_flip: float = -1.0 if input_vec.x < 0.0 else 1.0
				if not is_zero_approx(_visuals.scale.x - next_flip) and velocity.length() < 24.0:
					_turn_pause = 0.07
				_visuals.scale.x = next_flip
			else:
				var vert_dir: StringName = &"up" if input_vec.y < 0.0 else &"down"
				if vert_dir != facing_dir and velocity.length() < 24.0:
					_turn_pause = 0.07
				next_dir = vert_dir
				_visuals.scale.x = 1.0
			if next_dir != facing_dir:
				facing_dir = next_dir
		else:
			_walk_hold_t = maxf(0.0, _walk_hold_t - delta * 2.5)

		if _turn_pause > 0.0:
			_turn_pause = maxf(0.0, _turn_pause - delta)
			velocity = velocity.move_toward(Vector2.ZERO, DECEL_RATE * delta)
		else:
			var rate: float = ACCEL_RATE if input_vec.length_squared() > 0.01 else DECEL_RATE
			var target_spd: float = get_current_target_speed()
			velocity = velocity.move_toward(input_vec * target_spd, rate * delta)

		move_and_slide()
		position.y = clampf(position.y, planar_min_feet_y, planar_max_feet_y)
		if _sprite.animation == &"stand_up" and _sprite.is_playing():
			return
		var speed_mag: float = velocity.length()
		if speed_mag > 10.0:
			var walk_anim: StringName = &"walk_right_holding" if idle_holding_enabled else &"walk_right"
			var step_frames: Array[int] = [1, 4]
			if facing_dir == &"down":
				walk_anim = &"walk_down"
				step_frames = [0, 2]
			elif facing_dir == &"up":
				walk_anim = &"walk_up"
				step_frames = [0, 2]
			_sprite.speed_scale = clampf(speed_mag / maxf(move_speed, 1.0), 0.72, 1.32)
			_sprite.play(walk_anim)
			if _sprite.frame in step_frames and _sprite.frame != _last_walk_step_frame:
				_last_walk_step_frame = _sprite.frame
				var sm: Node = get_node_or_null("/root/SoundManager")
				if sm != null:
					sm.call("play_footstep", clampf(speed_mag / maxf(move_speed, 1.0), 0.75, 1.30))
			elif _sprite.frame not in step_frames:
				_last_walk_step_frame = -1
		else:
			_sprite.speed_scale = 1.0
			_last_walk_step_frame = -1
			if facing_dir == &"down":
				_sprite.play(&"idle_down")
			elif facing_dir == &"up":
				_sprite.play(&"idle_up")
			elif idle_holding_enabled:
				_visuals.scale.x = 1.0 if facing_dir != &"right" or _visuals.scale.x >= 0.0 else -1.0
				_sprite.play(&"idle_holding")
			else:
				_sprite.play(&"idle_right")


func play_stand_up() -> void:
	velocity = Vector2.ZERO
	_visuals.scale.x = 1.0
	_sprite.play(&"stand_up")


func _apply_planar_collision() -> void:
	if _planar_shapes_active == planar_movement_enabled:
		return
	_planar_shapes_active = planar_movement_enabled
	# Planar (Store) uses a small feet footprint so the tall body collider cannot
	# collide with low furniture footprints while Minh walks behind them.
	_body_shape.disabled = planar_movement_enabled
	_foot_shape.disabled = not planar_movement_enabled
