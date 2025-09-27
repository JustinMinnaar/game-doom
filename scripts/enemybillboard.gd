# res://scripts/enemybillboard.gd

extends CharacterBody3D

# Constants
const HEALTH_BAR_HEIGHT: float = 0.3
const HEALTH_BAR_WIDTH: float = 1.0
const DECAL_LIFETIME: float = 10.0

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
var m_health_bar_bg: MeshInstance3D
var m_health_bar_fill: MeshInstance3D
var m_hit_decal_material: StandardMaterial3D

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

	# Health bar setup
	_setup_health_bar()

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
	
	# Update health bar
	_update_health_bar()
	
	# Create hit decal on enemy
	_create_hit_decal(global_transform.origin)

	# Apply knockback
	if l_from_direction != Vector3.ZERO:
		var l_knockback_vec: Vector3 = l_from_direction.normalized() * (m_knockback_distance / get_physics_process_delta_time())
		velocity += l_knockback_vec

	if m_hp <= 0:
		_die()


func _die():
	m_alive = false
	m_respawn_timer.start()
	
	# Hide health bar
	if m_health_bar_bg:
		m_health_bar_bg.visible = false
	if m_health_bar_fill:
		m_health_bar_fill.visible = false
		
	# Notify main scene to increment score
	var l_main := get_tree().current_scene
	if l_main and l_main.has_method("increment_score"):
		l_main.increment_score()


func _on_respawn_timeout():
	# Reset HP and revive
	m_hp = m_max_hp
	m_alive = true
	
	# Show and update health bar
	if m_health_bar_bg:
		m_health_bar_bg.visible = true
	if m_health_bar_fill:
		m_health_bar_fill.visible = true
	_update_health_bar()
	
	# Reset vertical position so it floats again
	var l_origin := global_transform.origin
	l_origin.y = m_float_height_max
	global_transform.origin = l_origin


func _setup_health_bar():
	# Health bar background (red)
	m_health_bar_bg = MeshInstance3D.new()
	var l_bg_mesh := BoxMesh.new()
	l_bg_mesh.size = Vector3(HEALTH_BAR_WIDTH, HEALTH_BAR_HEIGHT, 0.05)
	m_health_bar_bg.mesh = l_bg_mesh
	
	var l_bg_material := StandardMaterial3D.new()
	l_bg_material.albedo_color = Color.RED
	l_bg_material.billboard_mode = BaseMaterial3D.BILLBOARD_ENABLED
	m_health_bar_bg.material_override = l_bg_material
	m_health_bar_bg.position = Vector3(0, 1.5, 0)
	add_child(m_health_bar_bg)
	
	# Health bar fill (green)
	m_health_bar_fill = MeshInstance3D.new()
	var l_fill_mesh := BoxMesh.new()
	l_fill_mesh.size = Vector3(HEALTH_BAR_WIDTH, HEALTH_BAR_HEIGHT, 0.06)
	m_health_bar_fill.mesh = l_fill_mesh
	
	var l_fill_material := StandardMaterial3D.new()
	l_fill_material.albedo_color = Color.GREEN
	l_fill_material.billboard_mode = BaseMaterial3D.BILLBOARD_ENABLED
	m_health_bar_fill.material_override = l_fill_material
	m_health_bar_fill.position = Vector3(0, 1.5, 0)
	add_child(m_health_bar_fill)


func _update_health_bar():
	if not m_health_bar_fill:
		return
		
	var l_health_ratio: float = float(m_hp) / float(m_max_hp)
	var l_fill_mesh := m_health_bar_fill.mesh as BoxMesh
	l_fill_mesh.size.x = HEALTH_BAR_WIDTH * l_health_ratio
	
	# Adjust position to keep bar aligned to left
	var l_offset: float = (HEALTH_BAR_WIDTH * (1.0 - l_health_ratio)) / 2.0
	m_health_bar_fill.position.x = -l_offset
	
	# Color transition from green to red based on health
	var l_material := m_health_bar_fill.material_override as StandardMaterial3D
	l_material.albedo_color = Color.GREEN.lerp(Color.RED, 1.0 - l_health_ratio)


func _create_hit_decal(l_position: Vector3):
	var l_decal := MeshInstance3D.new()
	var l_mesh := SphereMesh.new()
	l_mesh.radius = 0.1
	l_decal.mesh = l_mesh
	
	var l_material := StandardMaterial3D.new()
	l_material.albedo_color = Color.DARK_RED
	l_material.emission_enabled = true
	l_material.emission = Color.RED
	l_decal.material_override = l_material
	
	l_decal.global_transform.origin = l_position
	get_tree().current_scene.add_child(l_decal)
	
	# Auto-remove after delay
	var l_timer := get_tree().create_timer(DECAL_LIFETIME)
	l_timer.timeout.connect(Callable(l_decal, "queue_free"))

