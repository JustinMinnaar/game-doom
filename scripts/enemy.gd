# res://scripts/enemy.gd

extends CharacterBody3D

@export var m_orbit_radius: float = 5.0
@export var m_orbit_speed: float = 0.0625  # slowed to ~1/8 of previous default (0.5 / 8)
@export var m_float_height_min: float = 0.5
@export var m_float_height_max: float = 1.5
@export var m_respawn_time: float = 30.0
@export var m_texture: Texture2D
@export var m_wounded_texture: Texture2D
@export var m_splat_texture: Texture2D
@export var m_splat_lifetime: float = 0.6
@export var m_max_hp: int = 10
@export var m_knockback_distance: float = 0.25   # meters per hit

var m_angle: float = 0.0
var m_alive: bool = true
var m_respawn_timer: Timer
var m_hp: int
var m_splat_material: StandardMaterial3D
var m_dead_on_floor_handled: bool = false
var m_sink_in_progress: bool = false
var m_is_falling_to_ground: bool = false
var m_collision: CollisionShape3D = null

@onready var m_sprite: Sprite3D = Sprite3D.new()

func _ready():
	# Visual
	m_sprite.texture = m_texture
	m_sprite.pixel_size = 0.001
	m_sprite.billboard = BaseMaterial3D.BILLBOARD_ENABLED
	add_child(m_sprite)

	# Collider (generous hitbox for sprites)
	var l_collision := CollisionShape3D.new()
	var l_shape := SphereShape3D.new()
	l_shape.radius = 0.75
	l_collision.shape = l_shape
	add_child(l_collision)
	# keep a reference so we can disable collisions while sinking
	m_collision = l_collision

	# Respawn timer
	m_respawn_timer = Timer.new()
	m_respawn_timer.wait_time = m_respawn_time
	m_respawn_timer.one_shot = true
	# Do not automatically connect respawn; we'll control respawn/death lifecycle manually
	# m_respawn_timer.timeout.connect(_on_respawn_timeout)
	add_child(m_respawn_timer)

	# Initialize HP
	m_hp = m_max_hp

	# Ensure this body is detectable by your RayCast3D (adjust as needed)
	# collision_layer = 1
	# collision_mask = 1


func _physics_process(l_delta: float):
	if m_alive:
		# Orbit target position
		m_angle += m_orbit_speed * l_delta
		var l_x := cos(m_angle) * m_orbit_radius
		var l_z := sin(m_angle) * m_orbit_radius
		var l_y: float = lerp(
			m_float_height_min,
			m_float_height_max,
			(sin(Time.get_ticks_msec() / 500.0) + 1.0) / 2.0
		)
		var l_target := Vector3(l_x, l_y, l_z)

		# Move smoothly toward target
		var l_desired_velocity := (l_target - global_transform.origin) / l_delta
		velocity = velocity.lerp(l_desired_velocity, 0.1)  # built-in CharacterBody3D velocity
	else:
		# When dead we either fall slowly to the ground, then sink by translation
		if m_is_falling_to_ground:
			# gentle descent controlled by a slower velocity so the body floats down
			# Use a small downward speed instead of a large instant drop
			velocity.x = 0
			velocity.z = 0
			# slowly approach terminal downward speed
			var target_down = -0.6
			velocity.y = lerp(velocity.y, target_down, 0.08)
		else:
			# not falling and not sinking: ensure no motion
			velocity = Vector3.ZERO

	# Apply physics movement (enables mutual pushing with player)
	move_and_slide()

	# After movement, if we are in falling-to-ground state and now on the floor,
	# finalize death landing and start sinking/fading.
	if not m_alive and m_is_falling_to_ground and is_on_floor():
		m_is_falling_to_ground = false
		# disable collisions so sinking isn't blocked by physics
		collision_layer = 0
		collision_mask = 0
		if is_instance_valid(m_collision):
			m_collision.disabled = true
		if not m_dead_on_floor_handled:
			m_dead_on_floor_handled = true
			var l_dead: Texture2D = null
			var l_main := get_tree().current_scene
			if l_main and l_main.has_method("_load_texture"):
				l_dead = l_main._load_texture("res://art/floatmonsterdead.png")
			else:
				var t = ResourceLoader.load("res://art/floatmonsterdead.png")
				if t and t is Texture2D:
					l_dead = t
			if l_dead:
				m_sprite.texture = l_dead
			# Fade out over 5 seconds (no translation)
			_start_sink(5.0)


func hit(l_from_direction: Vector3 = Vector3.ZERO, l_hit_pos = null):
	# Always spawn a splat visual when hit, even if the enemy is already dead
	var l_scene := get_tree().current_scene
	var l_stex := m_splat_texture
	if not l_stex:
		l_stex = ResourceLoader.load("res://art/floatmonstersplat1.png")
	if l_stex and l_scene:
		# Acquire pooled decal from main scene
		if l_scene.has_method("_acquire_decal"):
			var l_splat_sprite: Sprite3D = l_scene._acquire_decal()
			l_splat_sprite.texture = l_stex
			l_splat_sprite.billboard = BaseMaterial3D.BILLBOARD_ENABLED
			# Use pixel_size to make a predictable small decal for monsters
			var tex_size = l_stex.get_size()
			var desired_world_width = 0.28  # meters
			if tex_size.x > 0:
				l_splat_sprite.pixel_size = desired_world_width / float(max(tex_size.x, tex_size.y))
				l_splat_sprite.pixel_size = clamp(l_splat_sprite.pixel_size, 0.00001, 0.005)
			# small visual jitter
			l_splat_sprite.scale = Vector3.ONE * randf_range(0.9, 1.1)
			l_splat_sprite.rotation_degrees = Vector3(0, 0, randi() % 360)
			# _acquire_decal parents into live root; just set transform
			var l_pos := global_transform.origin + Vector3(0, 0, -0.2)
			if l_hit_pos != null:
				l_pos = l_hit_pos
			l_splat_sprite.call_deferred("set_global_transform", Transform3D(Basis(), l_pos))
			# Fade and then release to pool
			var l_t := l_scene.create_tween()
			l_t.tween_property(l_splat_sprite, "modulate:a", 0.0, 1.0)
			await l_t.finished
			l_scene._release_decal(l_splat_sprite)

	# If already dead, do not change HP or trigger death again
	if not m_alive:
		return

	# Reduce HP
	m_hp -= 1
	print("Enemy hit! HP left: ", m_hp)

	# Apply knockback away from the shooter
	if l_from_direction != Vector3.ZERO:
		var l_knockback_vec := l_from_direction.normalized() * (m_knockback_distance / get_physics_process_delta_time())
		velocity += l_knockback_vec

	# Death check
	if m_hp <= 0:
		_die()
	else:
		# Log hit
		if l_scene and l_scene.has_method("log"):
			l_scene.log("Enemy %s was hit. HP left: %d" % [name, m_hp])

		# Swap sprite texture if wounded
		if m_hp <= m_max_hp / 2.0 and m_wounded_texture:
			m_sprite.texture = m_wounded_texture


func _die():
	# Enter death state: stop normal behavior and let physics drop the body
	m_alive = false
	# Disable respawn behavior permanently
	if is_instance_valid(m_respawn_timer):
		m_respawn_timer.stop()
		m_respawn_timer.queue_free()
		m_respawn_timer = null

	# Notify main scene to increment score
	var l_main := get_tree().current_scene
	if l_main and l_main.has_method("increment_score"):
		l_main.increment_score()

	# Start falling slowly toward the ground; once on floor we'll switch texture and sink
	m_is_falling_to_ground = true
	# give an initial gentle downward velocity
	velocity = Vector3(0, -1.5, 0)


func _start_sink(duration: float) -> void:
	if m_sink_in_progress:
		return
	m_sink_in_progress = true
	# Only fade out the sprite over the given duration; do not translate/sink it.
	# This keeps the dead sprite visually stable while fading away.
	# Ensure modulate alpha starts at 1.0
	var start_mod := m_sprite.modulate
	start_mod.a = 1.0
	m_sprite.modulate = start_mod

	var tw = create_tween()
	tw.tween_property(m_sprite, "modulate:a", 0.0, duration).set_trans(Tween.TRANS_LINEAR).set_ease(Tween.EASE_IN_OUT)
	await tw.finished
	if is_instance_valid(self):
		queue_free()

func _on_death_stage_two():
	# Change to disappearing texture if available and schedule final removal
	var l_dis: Texture2D = null
	var l_main := get_tree().current_scene
	if l_main and l_main.has_method("_load_texture"):
		l_dis = l_main._load_texture("res://art/floatmonsterdisappearing.png")
	else:
		var t = ResourceLoader.load("res://art/floatmonsterdisappearing.png")
		if t and t is Texture2D:
			l_dis = t
	if l_dis:
		m_sprite.texture = l_dis
	# schedule final removal
	var l_t2 := get_tree().create_timer(10.0)
	l_t2.timeout.connect(Callable(self, "_on_death_stage_three"))

func _on_death_stage_three():
	# Remove the node entirely
	queue_free()


# enemy uses main scene loader when available


func _on_respawn_timeout():
	# Reset HP and revive
	m_hp = m_max_hp
	m_alive = true
	# Reset vertical position so it floats again
	var l_origin := global_transform.origin
	l_origin.y = m_float_height_max
	global_transform.origin = l_origin
