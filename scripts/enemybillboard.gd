# res://scripts/enemybillboard.gd

extends CharacterBody3D

@export var m_orbit_radius: float = 5.0
@export var m_orbit_speed: float = 0.5
@export var m_float_height_min: float = 0.5
@export var m_float_height_max: float = 1.5
@export var m_respawn_time: float = 30.0
@export var m_texture: Texture2D
@export var m_max_hp: int = 10
@export var m_knockback_distance: float = 0.25   # meters per hit

var m_angle: float = 0.0
var m_alive: bool = true
var m_hp: int
var m_respawn_timer: Timer

@onready var m_sprite: Sprite3D = Sprite3D.new()

func _ready():
	# Visual
	m_sprite.texture = m_texture
	m_sprite.pixel_size = 0.001
	m_sprite.billboard = BaseMaterial3D.BILLBOARD_ENABLED
	add_child(m_sprite)

	# Collider
	var l_collision := CollisionShape3D.new()
	var l_shape := SphereShape3D.new()
	l_shape.radius = 0.75
	l_collision.shape = l_shape
	add_child(l_collision)

	# Respawn timer
	m_respawn_timer = Timer.new()
	m_respawn_timer.wait_time = m_respawn_time
	m_respawn_timer.one_shot = true
	m_respawn_timer.timeout.connect(_on_respawn_timeout)
	add_child(m_respawn_timer)

	# Initialize HP
	m_hp = m_max_hp


func _physics_process(l_delta: float):
	if m_alive:
		# Orbit target position
		m_angle += m_orbit_speed * l_delta

		var l_x: float = cos(m_angle) * m_orbit_radius
		var l_z: float = sin(m_angle) * m_orbit_radius
		var l_y: float = lerp(
			m_float_height_min,
			m_float_height_max,
			(sin(Time.get_ticks_msec() / 500.0) + 1.0) / 2.0
		)

		var l_target: Vector3 = Vector3(l_x, l_y, l_z)

		# Move smoothly toward target
		var l_desired_velocity: Vector3 = (l_target - global_transform.origin) / l_delta
		velocity = velocity.lerp(l_desired_velocity, 0.1)
	else:
		# Fall to ground
		if global_transform.origin.y > 0.0:
			velocity = Vector3(0, -5.0, 0)
		else:
			velocity = Vector3.ZERO

	move_and_slide()


func hit(l_from_direction: Vector3 = Vector3.ZERO):
	if not m_alive:
		return

	m_hp -= 1
	print("Enemy hit! HP left: ", m_hp)

	# Apply knockback
	if l_from_direction != Vector3.ZERO:
		var l_knockback_vec: Vector3 = l_from_direction.normalized() * (m_knockback_distance / get_physics_process_delta_time())
		velocity += l_knockback_vec

	if m_hp <= 0:
		_die()


func _die():
	m_alive = false
	m_respawn_timer.start()
	# Notify main scene to increment score
	var l_main := get_tree().current_scene
	if l_main and l_main.has_method("increment_score"):
		l_main.increment_score()


func _on_respawn_timeout():
	# Reset HP and revive
	m_hp = m_max_hp
	m_alive = true
	# Reset vertical position so it floats again
	var l_origin := global_transform.origin
	l_origin.y = m_float_height_max
	global_transform.origin = l_origin
	
