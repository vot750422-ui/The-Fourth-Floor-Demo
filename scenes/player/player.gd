extends CharacterBody2D
## Horizontal movement (default) and 2D planar floor movement (Store). Scene origin is at feet.

@export_range(1.0, 500.0, 1.0) var move_speed: float = 120.0
@export var movement_enabled: bool = true
@export var planar_movement_enabled: bool = false
## Walkable feet-Y band used only in planar (Store) movement. The old limit relied
## on the 44 px body collider hitting the NorthWall; keep it explicit instead.
@export var planar_min_feet_y: float = 307.0
@export var planar_max_feet_y: float = 358.0

var idle_holding_enabled: bool = false

@onready var _visuals: Node2D = $Visuals
@onready var _sprite: AnimatedSprite2D = $Visuals/Sprite2D
@onready var _body_shape: CollisionShape2D = $BodyShape
@onready var _foot_shape: CollisionShape2D = $FootShape

var _planar_shapes_active: bool = false
var _last_walk_step_frame: int = -1


func _physics_process(delta: float) -> void:
	_apply_planar_collision()
	if not planar_movement_enabled:
		if not is_on_floor():
			velocity += get_gravity() * delta

		var direction: float = 0.0
		if movement_enabled:
			direction = Input.get_axis("move_left", "move_right")

		velocity.x = direction * move_speed
		if not is_zero_approx(direction):
			_visuals.scale.x = -1.0 if direction < 0.0 else 1.0

		move_and_slide()
		if _sprite.animation == &"stand_up" and _sprite.is_playing():
			return
		if not is_zero_approx(velocity.x):
			_sprite.play(&"walk_right")
		else:
			_sprite.play(&"idle_holding" if idle_holding_enabled else &"idle_right")
	else:
		# 2D Planar movement with depth in Store floor
		var input_vec := Vector2.ZERO
		if movement_enabled:
			var h := Input.get_axis("move_left", "move_right")
			var v := Input.get_axis("move_up", "move_down")
			input_vec = Vector2(h, v)
			if input_vec.length_squared() > 1.0:
				input_vec = input_vec.normalized()

		velocity = input_vec * move_speed

		# When moving horizontally, update facing direction; when purely vertical, keep current facing
		if not is_zero_approx(input_vec.x):
			_visuals.scale.x = -1.0 if input_vec.x < 0.0 else 1.0

		move_and_slide()
		position.y = clampf(position.y, planar_min_feet_y, planar_max_feet_y)
		if _sprite.animation == &"stand_up" and _sprite.is_playing():
			return
		if not velocity.is_zero_approx():
			_sprite.play(&"walk_right")
			if _sprite.frame in [1, 4] and _sprite.frame != _last_walk_step_frame:
				_last_walk_step_frame = _sprite.frame
				var sm: Node = get_node_or_null("/root/SoundManager")
				if sm != null:
					sm.call("play_footstep", clampf(velocity.length() / maxf(move_speed, 1.0), 0.7, 1.3))
			elif _sprite.frame not in [1, 4]:
				_last_walk_step_frame = -1
		else:
			_last_walk_step_frame = -1
			_sprite.play(&"idle_holding" if idle_holding_enabled else &"idle_right")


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
