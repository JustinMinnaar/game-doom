# res://scripts/player.gd

extends CharacterBody3D

@export var m_speed: float = 5.0
@export var m_mouse_sensitivity: float = 0.002
@export var m_gravity: float = ProjectSettings.get_setting("physics/3d/default_gravity")

@onready var m_camera: Camera3D = Camera3D.new()
@onready var m_ray: RayCast3D = RayCast3D.new()

func _ready():
	# Setup camera
	add_child(m_camera)
	m_camera.position = Vector3(0, 0.6, 0)

	# Setup raycast (forward from camera)
	m_camera.add_child(m_ray)
	m_ray.target_position = Vector3(0, 0, -20)
	m_ray.enabled = true
	# Optional: ensure the ray checks the layer your enemies are on (e.g., layer 1)
	# m_ray.collision_mask = 1

	# Collision shape
	var l_shape: CollisionShape3D = CollisionShape3D.new()
	var l_capsule: CapsuleShape3D = CapsuleShape3D.new()
	l_capsule.radius = 0.4
	l_capsule.height = 1.6
	l_shape.shape = l_capsule
	add_child(l_shape)

	Input.set_mouse_mode(Input.MOUSE_MODE_CAPTURED)

func _input(l_event):
	if l_event is InputEventMouseMotion:
		rotate_y(-l_event.relative.x * m_mouse_sensitivity)
		m_camera.rotate_x(-l_event.relative.y * m_mouse_sensitivity)
		m_camera.rotation_degrees.x = clamp(m_camera.rotation_degrees.x, -80, 80)

func _physics_process(l_delta: float):
	# Gravity
	if not is_on_floor():
		velocity.y -= m_gravity * l_delta
	else:
		velocity.y = 0.0

	# Movement
	var l_input_dir: Vector2 = Input.get_vector("move_left", "move_right", "move_forward", "move_back")
	var l_direction: Vector3 = (transform.basis * Vector3(l_input_dir.x, 0, l_input_dir.y)).normalized()
	velocity.x = l_direction.x * m_speed
	velocity.z = l_direction.z * m_speed

	move_and_slide()

	# Shooting
	if Input.is_action_just_pressed("shoot"):
		if m_ray.is_colliding():
			var l_target := m_ray.get_collider()
			var l_hit_pos: Vector3 = m_ray.get_collision_point()

			if l_target and l_target.has_method("hit"):
				# Explicit type for direction to satisfy static typing
				var l_dir: Vector3 = (l_target.global_transform.origin - global_transform.origin)
				l_target.hit(l_dir)
				_spawn_hit_indicator(l_hit_pos, true)
			else:
				# Hit wall/floor
				_spawn_hit_indicator(l_hit_pos, false)
		else:
			# Ray didn’t hit anything — project forward
			var l_miss_pos: Vector3 = m_ray.global_transform.origin + m_ray.global_transform.basis.z * -20.0
			_spawn_hit_indicator(l_miss_pos, false)

func _spawn_hit_indicator(l_position: Vector3, l_is_enemy: bool):
	var l_indicator: MeshInstance3D = MeshInstance3D.new()
	var l_mesh: SphereMesh = SphereMesh.new()
	l_mesh.radius = 0.05
	l_indicator.mesh = l_mesh

	var l_mat: StandardMaterial3D = StandardMaterial3D.new()
	l_mat.albedo_color = Color.RED if l_is_enemy else Color.YELLOW
	l_indicator.material_override = l_mat

	l_indicator.global_transform.origin = l_position
	get_tree().current_scene.add_child(l_indicator)

	# Auto-remove after 0.5s
	var l_timer := get_tree().create_timer(0.5)
	l_timer.timeout.connect(func(): l_indicator.queue_free())
