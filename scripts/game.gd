# res://scripts/game.gd

extends Node3D

var hud: CanvasLayer

var m_player: CharacterBody3D
var m_enemies: Array = []

func _ready():
	_configure_game()
	_collect_enemies()
	_verify_collisions()

func _configure_game():
	# Environment and level
	setup_environment()
	_setup_level_geometry()
	setup_hud()

	# Add player (prefer scene over bare script)
	var player : CharacterBody3D = preload("res://scripts/Player.gd").new()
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
	hud = preload("res://scripts/HUD.gd").new()
	add_child(hud)


func spawn_enemies():
	var enemy_script = preload("res://scripts/enemy.gd")
	var tex = preload("res://art/floatmonster.png")  # replace with a real texture path
	for i in range(5):
		var enemy: CharacterBody3D = enemy_script.new()
		enemy.m_texture = tex
		enemy.m_orbit_radius = 5.0
		enemy.m_angle = i * (TAU / 5.0)
		enemy.add_to_group("enemies")
		add_child(enemy)
		m_enemies.append(enemy)
		print("Spawned enemy at angle %f" % enemy.m_angle)


func increment_score():
	hud.add_point()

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
	var afloor := create_floor(20.0, 20.0, Color.DARK_GREEN)
	add_child(afloor)

	# Walls (north, south, west, east)
	var wall_length := 20.0
	var wall_height := 4.0
	var wall_thickness := 0.5

	add_child(create_wall(Vector3(0, wall_height / 2.0, -wall_length / 2.0), wall_length, wall_height, wall_thickness, Color.RED))    # North
	add_child(create_wall(Vector3(0, wall_height / 2.0, wall_length / 2.0), wall_length, wall_height, wall_thickness, Color.BLUE))   # South
	add_child(create_wall(Vector3(-wall_length / 2.0, wall_height / 2.0, 0), wall_thickness, wall_height, wall_length, Color.GREEN)) # West
	add_child(create_wall(Vector3(wall_length / 2.0, wall_height / 2.0, 0), wall_thickness, wall_height, wall_length, Color.PERU))   # East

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

func spawn_billboard_enemy(aPosition: Vector3):
	var enemy_scene := preload("res://EnemyBillboard.tscn")
	var enemy := enemy_scene.instantiate()
	enemy.global_transform.origin = aPosition
	add_child(enemy)
	m_enemies.append(enemy)
