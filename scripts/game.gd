# res://scripts/game.gd

extends Node3D

# Constants
const DECAL_LIFETIME: float = 10.0
const WALL_LENGTH: float = 20.0
const WALL_HEIGHT: float = 4.0
const WALL_THICKNESS: float = 0.5
const ENEMY_COUNT: int = 5
const ENEMY_ORBIT_RADIUS: float = 5.0
const HIT_INDICATOR_LIFETIME: float = 0.5
const PAUSE_FONT_SIZE: int = 48
const PAUSE_MODE_PROCESS: int = 2

var m_hud: CanvasLayer
var m_player: CharacterBody3D
var m_enemies: Array = []
var m_is_paused: bool = false
var m_pause_overlay: CanvasLayer

func _ready():
	# Ensure this node continues to receive _process and input even when the scene tree is paused
	# Use PROCESS_MODE_ALWAYS so we can detect the pause key and toggle reliably
	process_mode = Node.PROCESS_MODE_ALWAYS

	_configure_game()
	_collect_enemies()
	_verify_collisions()
	_setup_pause_system()


func log(l_message: String) -> void:
	# Print to stdout and append to user://game.log so we can review later
	print(l_message)
	var l_path := "user://game.log"
	var l_f := FileAccess.open(l_path, FileAccess.WRITE_READ)
	if l_f:
		l_f.seek_end()
		l_f.store_line(l_message)
		l_f.close()
		return
	l_f = FileAccess.open(l_path, FileAccess.WRITE)
	if l_f:
		l_f.store_line(l_message)
		l_f.close()

func _input(l_event):
	if l_event.is_action_just_pressed("pause"):
		_toggle_pause()

func _configure_game():
	# Environment and level
	setup_environment()
	_setup_level_geometry()
	setup_hud()

	# Add player (prefer scene over bare script)
	var player : CharacterBody3D = preload("res://scripts/player.gd").new()
	player.name = "Player"
	add_child(player)
	player.global_transform.origin = Vector3(0, 1.6, 0)
	m_player = player

	# Enemies
	spawn_enemies()

func _collect_enemies():
	# If you use groups, you can also do:
	# m_enemies = get_tree().get_nodes_in_group("enemies")
	# Here we collect direct children that are CharacterBody3D with the enemy script.
	m_enemies = []
	for c in get_children():
		if c is CharacterBody3D:
			m_enemies.append(c)

func _verify_collisions():
	if not m_player:
		_show_error("❌ Player node not found in world!")
		return

	if m_enemies.is_empty():
		_show_error("❌ No enemies found in world!")
		return

	for l_enemy in m_enemies:
		if not (l_enemy is CharacterBody3D):
			_show_error("❌ Enemy is not a CharacterBody3D: %s" % l_enemy.name)
			return

		var l_player_mask: int = m_player.collision_mask
		var l_enemy_layer: int = l_enemy.collision_layer
		var l_enemy_mask: int = l_enemy.collision_mask
		var l_player_layer: int = m_player.collision_layer

		var l_player_hits_enemy := (l_player_mask & l_enemy_layer) != 0
		var l_enemy_hits_player := (l_enemy_mask & l_player_layer) != 0

		if not (l_player_hits_enemy and l_enemy_hits_player):
			_show_error("❌ Collision mismatch: Player and %s cannot collide!" % l_enemy.name)
			return

	print("✅ Collision sanity check passed: Player and enemies are collidable.")

func _show_error(l_message: String):
	# Create a CanvasLayer overlay
	var l_layer := CanvasLayer.new()
	add_child(l_layer)

	# Create a Label to show the error
	var l_label := Label.new()
	l_label.text = l_message
	l_label.add_theme_color_override("font_color", Color.RED)
	l_label.add_theme_font_size_override("font_size", 32)
	l_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	l_label.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	l_label.anchor_left = 0.0
	l_label.anchor_top = 0.0
	l_label.anchor_right = 1.0
	l_label.anchor_bottom = 1.0
	l_label.grow_horizontal = Control.GROW_DIRECTION_BOTH
	l_label.grow_vertical = Control.GROW_DIRECTION_BOTH

	l_layer.add_child(l_label)
	push_error(l_message)

func setup_hud():
	m_hud = preload("res://scripts/hud.gd").new()
	add_child(m_hud)


func spawn_enemies():
	var l_enemy_script = preload("res://scripts/enemy.gd")
	var l_tex = preload("res://art/floatmonster.png")  # replace with a real texture path
	for i in range(ENEMY_COUNT):
		var l_enemy: CharacterBody3D = l_enemy_script.new()
		l_enemy.m_texture = l_tex
		l_enemy.m_orbit_radius = ENEMY_ORBIT_RADIUS
		l_enemy.m_angle = i * (TAU / ENEMY_COUNT)
		l_enemy.add_to_group("enemies")
		add_child(l_enemy)
		m_enemies.append(l_enemy)
		print("Spawned enemy at angle %f" % l_enemy.m_angle)


func increment_score():
	m_hud.add_point()


func _setup_pause_system():
	m_pause_overlay = CanvasLayer.new()
	# Ensure overlay still processes while the scene tree is paused
	m_pause_overlay.pause_mode = PAUSE_MODE_PROCESS
	m_pause_overlay.visible = false
	add_child(m_pause_overlay)
	
	# Semi-transparent background
	var l_bg := ColorRect.new()
	l_bg.color = Color(0, 0, 0, 0.5)
	l_bg.anchor_left = 0.0
	l_bg.anchor_top = 0.0
	l_bg.anchor_right = 1.0
	l_bg.anchor_bottom = 1.0
	m_pause_overlay.add_child(l_bg)
	
	# Pause text
	var l_pause_label := Label.new()
	l_pause_label.text = "PAUSED\nPress ESC to resume"
	l_pause_label.add_theme_font_size_override("font_size", PAUSE_FONT_SIZE)
	l_pause_label.add_theme_color_override("font_color", Color.WHITE)
	l_pause_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	l_pause_label.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	l_pause_label.anchor_left = 0.0
	l_pause_label.anchor_top = 0.0
	l_pause_label.anchor_right = 1.0
	l_pause_label.anchor_bottom = 1.0
	m_pause_overlay.add_child(l_pause_label)


func _toggle_pause():
	m_is_paused = not m_is_paused
	
	if m_is_paused:
		get_tree().paused = true
		m_pause_overlay.visible = true
		Input.set_mouse_mode(Input.MOUSE_MODE_VISIBLE)
	else:
		get_tree().paused = false
		m_pause_overlay.visible = false
		Input.set_mouse_mode(Input.MOUSE_MODE_CAPTURED)


func _process(_delta: float) -> void:
	# Listen for the pause action here so this node can toggle pause even while paused
	if Input.is_action_just_pressed("pause"):
		_toggle_pause()


func create_wall_decal(l_position: Vector3, l_normal: Vector3):
	# Create a small flat decal (plane) oriented to the hit normal
	var l_decal := MeshInstance3D.new()
	var l_mesh := PlaneMesh.new()
	l_mesh.size = Vector2(0.12, 0.12)
	l_decal.mesh = l_mesh

	var l_material := StandardMaterial3D.new()
	l_material.albedo_color = Color(0.1, 0.1, 0.1)
	l_material.emission_enabled = false
	l_material.roughness = 1.0
	l_decal.material_override = l_material

	# Slightly offset from the surface to avoid z-fighting
	l_decal.global_transform.origin = l_position + l_normal * 0.01
	# Orient the decal so it faces the surface normal
	l_decal.look_at(l_position + l_normal, Vector3.UP)
	# Add a small random yaw so multiple bullets don't perfectly overlap
	l_decal.rotate_y(randf_range(0.0, TAU))

	add_child(l_decal)

	# Create sparks effect for impact feedback
	_create_spark_effect(l_position, l_normal)

	# Auto-remove after delay
	var l_timer := get_tree().create_timer(DECAL_LIFETIME)
	l_timer.timeout.connect(func(): l_decal.queue_free())

func _create_spark_effect(l_position: Vector3, l_normal: Vector3):
	# Create multiple small sparks
	for i in range(5):
		var l_spark := MeshInstance3D.new()
		var l_mesh := SphereMesh.new()
		l_mesh.radius = 0.02
		l_spark.mesh = l_mesh
		
		var l_material := StandardMaterial3D.new()
		l_material.albedo_color = Color.WHITE
		l_material.emission_enabled = true
		l_material.emission_color = Color.YELLOW
		l_spark.material_override = l_material
		
		# Random position near hit point
		var l_offset := Vector3(
			randf_range(-0.1, 0.1),
			randf_range(-0.1, 0.1), 
			randf_range(-0.1, 0.1)
		)
		l_spark.global_transform.origin = l_position + l_normal * 0.03 + l_offset
		add_child(l_spark)
		
		# Remove sparks quickly
		var l_timer := get_tree().create_timer(0.2)
		l_timer.timeout.connect(func(): l_spark.queue_free())

func setup_environment():
	var env := WorldEnvironment.new()
	var environment := Environment.new()

	# --- Ambient light ---
	environment.ambient_light_color = Color(0.3, 0.3, 0.3)
	environment.ambient_light_energy = 1.0

	# --- Sky setup ---
	var sky := Sky.new()
	var sky_material := ProceduralSkyMaterial.new()
	sky_material.sky_top_color = Color(0.2, 0.4, 0.8)
	sky_material.sky_horizon_color = Color(0.6, 0.7, 0.9)
	sky_material.ground_horizon_color = Color(0.3, 0.25, 0.2)
	sky_material.ground_bottom_color = Color(0.1, 0.1, 0.1)
	sky.sky_material = sky_material

	environment.background_mode = Environment.BG_SKY
	environment.sky = sky

	env.environment = environment
	add_child(env)

func _setup_level_geometry():
	# Floor
	var afloor := create_floor(WALL_LENGTH, WALL_LENGTH, Color.DARK_GREEN)
	add_child(afloor)

	# Walls (north, south, west, east)
	add_child(create_wall(Vector3(0, WALL_HEIGHT / 2.0, -WALL_LENGTH / 2.0), WALL_LENGTH, WALL_HEIGHT, WALL_THICKNESS, Color.RED))    # North
	add_child(create_wall(Vector3(0, WALL_HEIGHT / 2.0, WALL_LENGTH / 2.0), WALL_LENGTH, WALL_HEIGHT, WALL_THICKNESS, Color.BLUE))   # South
	add_child(create_wall(Vector3(-WALL_LENGTH / 2.0, WALL_HEIGHT / 2.0, 0), WALL_THICKNESS, WALL_HEIGHT, WALL_LENGTH, Color.GREEN)) # West
	add_child(create_wall(Vector3(WALL_LENGTH / 2.0, WALL_HEIGHT / 2.0, 0), WALL_THICKNESS, WALL_HEIGHT, WALL_LENGTH, Color.PERU))   # East

	# Light
	var light := DirectionalLight3D.new()
	light.rotation_degrees = Vector3(-30, 0, 0)
	add_child(light)

func create_floor(width: float, depth: float, color: Color) -> Node3D:
	@warning_ignore("shadowed_global_identifier")
	var floor := StaticBody3D.new()
	var mesh_instance := MeshInstance3D.new()
	var mesh := PlaneMesh.new()
	mesh.size = Vector2(width, depth)
	mesh_instance.mesh = mesh

	var mat := StandardMaterial3D.new()
	mat.albedo_color = color
	mesh_instance.material_override = mat

	var collision := CollisionShape3D.new()
	var shape := BoxShape3D.new()
	shape.size = Vector3(width, 0.1, depth)
	collision.shape = shape

	floor.add_child(mesh_instance)
	floor.add_child(collision)
	return floor

func create_wall(aposition: Vector3, width: float, height: float, depth: float, color: Color) -> Node3D:
	var wall := StaticBody3D.new()
	wall.position = aposition

	var mesh_instance := MeshInstance3D.new()
	var mesh := BoxMesh.new()
	mesh.size = Vector3(width, height, depth)
	mesh_instance.mesh = mesh

	var mat := StandardMaterial3D.new()
	mat.albedo_color = color
	mesh_instance.material_override = mat

	var collision := CollisionShape3D.new()
	var shape := BoxShape3D.new()
	shape.size = Vector3(width, height, depth)
	collision.shape = shape

	wall.add_child(mesh_instance)
	wall.add_child(collision)
	return wall

func spawn_billboard_enemy(l_position: Vector3):
	var l_enemy_scene := preload("res://EnemyBillboard.tscn")
	var l_enemy := l_enemy_scene.instantiate()
	l_enemy.global_transform.origin = l_position
	add_child(l_enemy)
	m_enemies.append(l_enemy)
