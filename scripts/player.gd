# res://scripts/player.gd

extends CharacterBody3D

@export var m_speed: float = 5.0
@export var m_mouse_sensitivity: float = 0.002
@export var m_gravity: float = ProjectSettings.get_setting("physics/3d/default_gravity")

@onready var m_camera: Camera3D = Camera3D.new()
@onready var m_ray: RayCast3D = RayCast3D.new()
var m_muzzle_material: StandardMaterial3D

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
		# Muzzle flash
		var l_main := get_tree().current_scene
		_spawn_muzzle_flash()
		if l_main and l_main.has_method("log"):
			l_main.log("Player fired a shot")
		if m_ray.is_colliding():
			var l_target := m_ray.get_collider()
			var l_hit_pos: Vector3 = m_ray.get_collision_point()

			if l_target and l_target.has_method("hit"):
				# Explicit type for direction to satisfy static typing
				var l_dir: Vector3 = (l_target.global_transform.origin - global_transform.origin)
				l_target.hit(l_dir, l_hit_pos)
				_spawn_hit_indicator(l_hit_pos, true)
				if l_main and l_main.has_method("log"):
					l_main.log("Hit enemy at %s" % str(l_hit_pos))
			else:
				# Hit wall/floor
				_spawn_hit_indicator(l_hit_pos, false)
				if l_main and l_main.has_method("create_wall_decal"):
					l_main.create_wall_decal(l_hit_pos, m_ray.get_collision_normal())
				if l_main and l_main.has_method("log"):
					l_main.log("Hit world at %s" % str(l_hit_pos))
		else:
			# Ray didn’t hit anything — project forward
			var l_miss_pos: Vector3 = m_ray.global_transform.origin + m_ray.global_transform.basis.z * -20.0
			_spawn_hit_indicator(l_miss_pos, false)
			if l_main and l_main.has_method("log"):
				l_main.log("Shot missed; projected position %s" % str(l_miss_pos))

func _spawn_hit_indicator(l_position: Vector3, l_is_enemy: bool):
	var l_indicator: MeshInstance3D = MeshInstance3D.new()
	var l_mesh: SphereMesh = SphereMesh.new()
	l_mesh.radius = 0.05
	l_indicator.mesh = l_mesh

	var l_mat: StandardMaterial3D = StandardMaterial3D.new()
	l_mat.albedo_color = Color.RED if l_is_enemy else Color.YELLOW
	l_indicator.material_override = l_mat

	# Parent to scene before relying on tree transforms
	get_tree().current_scene.add_child(l_indicator)
	# Defer setting global transform until the node is in the scene tree
	l_indicator.call_deferred("set_global_transform", Transform3D(l_indicator.global_transform.basis, l_position))

	# Auto-remove after 0.5s using a timer that frees the indicator when it times out
	var l_timer := get_tree().create_timer(0.5)
	l_timer.timeout.connect(Callable(l_indicator, "queue_free"))


func _spawn_muzzle_flash():
	var l_flash := MeshInstance3D.new()
	var l_mesh := QuadMesh.new()
	l_mesh.size = Vector2(0.25, 0.25)
	l_flash.mesh = l_mesh
	var l_mat := StandardMaterial3D.new()
	l_mat.albedo_color = Color(1, 0.8, 0.3)
	# Reuse muzzle material
	if not m_muzzle_material:
		m_muzzle_material = StandardMaterial3D.new()
		m_muzzle_material.albedo_color = Color(1, 0.8, 0.3)
		m_muzzle_material.emission_enabled = true
		m_muzzle_material.emission = Color(1, 0.8, 0.4)
		m_muzzle_material.emission_energy = 3.0
		m_muzzle_material.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
		m_muzzle_material.flags_transparent = true
		m_muzzle_material.roughness = 1.0
	l_flash.material_override = m_muzzle_material
	# Place in front of camera
	# Parent to scene before manipulating global transform to avoid is_inside_tree errors
	get_tree().current_scene.add_child(l_flash)
	var l_transform := m_camera.global_transform
	l_transform.origin += l_transform.basis.z * -0.5
	l_flash.global_transform = l_transform
	# Remove quickly via timer connected to the flash's queue_free
	var l_timer2 := get_tree().create_timer(0.08)
	l_timer2.timeout.connect(Callable(l_flash, "queue_free"))
