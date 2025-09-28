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
var m_spark_material: StandardMaterial3D
var m_pool_root: Node3D
var m_decal_pool: Array = []
var m_muzzle_pool: Array = []
var m_live_root: Node3D
var m_texture_cache := {}
var m_prefer_resourceloader: bool = true
var m_file_mtime_cache := {}
const POOL_DECALS = 16
const POOL_MUZZLES = 8

func _ready():
	# Ensure this node continues to receive _process and input even when the scene tree is paused
	# Use PROCESS_MODE_ALWAYS so we can detect the pause key and toggle reliably
	process_mode = Node.PROCESS_MODE_ALWAYS

	_configure_game()
	_collect_enemies()
	_verify_collisions()
	_setup_pause_system()
	_setup_pools()

	# No programmatic InputMap creation here; we capture F5 in _input below for robustness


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

func _input(_event):
	# Input events are handled elsewhere; keep this empty to avoid calling
	# action methods on InputEvent instances (which causes errors when
	# mouse/button/motion events are passed in).
	# Intercept keyboard events to detect F5 and reload textures without relying on InputMap API
	if _event is InputEventKey and _event.pressed:
		# Check keycode and physical_keycode for F5 (116)
		if _event.keycode == 116 or _event.physical_keycode == 116:
			reload_textures()
	# otherwise ignore

func _configure_game():
	# Environment and level
	setup_environment()
	_setup_level_geometry()
	setup_hud()

	# Preload common art textures and record mtimes so modified files are auto-detected
	_preload_textures()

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
	var l_tex = _load_texture("res://art/floatmonster.png")  # base texture
	var l_wounded = _load_texture("res://art/floatmonsterwounded.png")
	var l_splat = _load_texture("res://art/floatmonstersplat1.png")
	for i in range(ENEMY_COUNT):
		var l_enemy: CharacterBody3D = l_enemy_script.new()
		l_enemy.m_texture = l_tex
		# Provide wounded and splat textures so the enemy switches visuals and spawns splats
		l_enemy.m_wounded_texture = l_wounded
		l_enemy.m_splat_texture = l_splat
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
	# Overlay: visible when paused (don't force pause_mode assignment to avoid runtime type issues)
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

	# Use `reload_textures()` callable to refresh art at runtime if needed.
	# Press F5 to force reload textures (developer convenience)
	if Input.is_action_just_pressed("reload_textures"):
		print("Reloading textures from disk...")
		reload_textures()


func create_wall_decal(l_position: Vector3, l_normal: Vector3):
	# Create a small quad decal (bullet mark) oriented to the hit normal
	# Use a Sprite3D for wall/floor decals (bloodsplat)
	var l_sprite := _acquire_decal()
	if l_sprite:
		var l_tex := _load_texture("res://art/bloodsplat.png")
		if l_tex:
			l_sprite.texture = l_tex
			# Compute pixel_size so the decal has a predictable world width
			var tex_size = l_tex.get_size()
			var desired_world_width = 0.4  # meters for wall/floor decals
			if tex_size.x > 0:
				l_sprite.pixel_size = desired_world_width / float(max(tex_size.x, tex_size.y))
				# clamp in case texture is tiny/huge
				l_sprite.pixel_size = clamp(l_sprite.pixel_size, 0.00005, 0.02)
		l_sprite.billboard = BaseMaterial3D.BILLBOARD_ENABLED
		# small jitter in rotation (use pixel_size scaling, avoid using .scale for final size)
		var jitter_scale = randf_range(0.9, 1.2)
		l_sprite.scale = Vector3.ONE * jitter_scale
		# _acquire_decal has already parented the sprite into a live root; just set transform
		l_sprite.call_deferred("set_global_transform", Transform3D(Basis(), l_position + l_normal * 0.01))

		# Fade out in the last second, then return to pool
		var l_t := create_tween()
		l_t.tween_property(l_sprite, "modulate:a", 0.0, DECAL_LIFETIME).set_trans(Tween.TRANS_LINEAR).set_ease(Tween.EASE_IN)
		await l_t.finished
		_release_decal(l_sprite)

	# Create sparks effect for impact feedback
	_create_spark_effect(l_position, l_normal)


func _load_texture(path: String) -> Texture2D:
	# Cached loader: prefer returning a cached Texture2D instance to avoid repeated GPU allocations
	# If cached, check the recorded mtime and reload if the file changed on disk
	if path in m_texture_cache:
		var current_mtime = _get_file_mtime(path)
		var prev_mtime = 0
		if path in m_file_mtime_cache:
			prev_mtime = m_file_mtime_cache[path]
		# If modified time differs, invalidate cache and continue to reload
		if current_mtime != prev_mtime:
			m_texture_cache.erase(path)
		else:
			return m_texture_cache[path]
	# For raw image files (PNG/WebP) prefer loading directly from disk so alpha is preserved
	var lpath_low := path.to_lower()
	if lpath_low.ends_with(".png") or lpath_low.ends_with(".webp") or lpath_low.ends_with(".jpg") or lpath_low.ends_with(".jpeg"):
		var file_path = path
		if not FileAccess.file_exists(file_path):
			file_path = ProjectSettings.globalize_path(path)
		if FileAccess.file_exists(file_path):
			var img := Image.new()
			var err := img.load(file_path)
			if err == OK:
				var tex := ImageTexture.create_from_image(img)
				m_texture_cache[path] = tex
				m_file_mtime_cache[path] = _get_file_mtime(path)
				return tex
			push_warning("Failed to create ImageTexture from: %s (err=%s)" % [file_path, str(err)])

	# Otherwise try ResourceLoader which uses imported resources (compressed, etc.)
	var t = ResourceLoader.load(path)
	if t and t is Texture2D:
		m_texture_cache[path] = t
		m_file_mtime_cache[path] = _get_file_mtime(path)
		return t
	# As a final fallback try raw image load if not tried above
	var file_path2 = path
	if not FileAccess.file_exists(file_path2):
		file_path2 = ProjectSettings.globalize_path(path)
	if FileAccess.file_exists(file_path2):
		var img2 := Image.new()
		var err2 := img2.load(file_path2)
		if err2 == OK:
			var tex2 := ImageTexture.create_from_image(img2)
			m_texture_cache[path] = tex2
			m_file_mtime_cache[path] = _get_file_mtime(path)
			return tex2
		push_warning("Failed to create ImageTexture from: %s (err=%s)" % [file_path2, str(err2)])
	push_warning("Texture not found or unsupported: %s" % path)
	return null


func _setup_pools():
	# Root node to hold pooled objects out of sight
	# Live root: holds active pooled objects while in use
	m_live_root = Node3D.new()
	m_live_root.name = "__live_root"
	add_child(m_live_root)

	m_pool_root = Node3D.new()
	m_pool_root.name = "__pool_root"
	add_child(m_pool_root)

	# Prepopulate decal pool
	for i in range(POOL_DECALS):
		var s := Sprite3D.new()
		s.visible = false
		s.modulate = Color(1,1,1,1)
		m_pool_root.add_child(s)
		m_decal_pool.append(s)

	# Prepopulate muzzle pool
	for i in range(POOL_MUZZLES):
		var m := Sprite3D.new()
		m.visible = false
		m.modulate = Color(1,1,1,1)
		m_pool_root.add_child(m)
		m_muzzle_pool.append(m)


func _get_file_mtime(path: String) -> int:
	# Return the file modified time (integer) or 0 if not found.
	var file_path = path
	if not FileAccess.file_exists(file_path):
		file_path = ProjectSettings.globalize_path(path)
	if not FileAccess.file_exists(file_path):
		return 0
	# FileAccess provides a static get_modified_time method that returns an int timestamp
	# Use FileAccess to query modified time
	var mtime = FileAccess.get_modified_time(file_path)
	return int(mtime)


func _preload_textures() -> void:
	# Preload a small list of commonly used art so cache and mtimes are populated before enemies spawn
	var assets = [
		"res://art/floatmonster.png",
		"res://art/floatmonsterwounded.png",
		"res://art/floatmonsterdead.png",
		"res://art/floatmonstersplat1.png",
		"res://art/bloodsplat.png",
		"res://art/smoke.png",
	]
	for a in assets:
		_load_texture(a)


func _acquire_decal() -> Sprite3D:
	if m_decal_pool.size() > 0:
		var s: Sprite3D = m_decal_pool.pop_back()
		# Remove from previous parent if any
		var p = s.get_parent()
		if p:
			p.remove_child(s)
		s.visible = true
		s.modulate = Color(1,1,1,1)
		# Ensure pixel size and default transform
		s.pixel_size = 0.005
		s.rotation_degrees = Vector3.ZERO
		# Parent into live root so it's managed while in use
		if is_instance_valid(m_live_root):
			m_live_root.add_child(s)
		else:
			add_child(s)
		return s
	# if pool empty create one
	var s2 := Sprite3D.new()
	s2.visible = true
	add_child(s2)
	return s2

func _release_decal(s: Sprite3D) -> void:
	if not is_instance_valid(s):
		return
	s.visible = false
	s.texture = null
	# move back to pool root (ensure removed from any parent first)
	var p = s.get_parent()
	if p:
		p.remove_child(s)
	if is_instance_valid(m_pool_root):
		m_pool_root.add_child(s)
	m_decal_pool.append(s)

func _acquire_muzzle() -> Sprite3D:
	if m_muzzle_pool.size() > 0:
		var s: Sprite3D = m_muzzle_pool.pop_back()
		var p = s.get_parent()
		if p:
			p.remove_child(s)
		s.visible = true
		s.modulate = Color(1,1,1,1)
		s.pixel_size = 0.006
		s.rotation_degrees = Vector3.ZERO
		if is_instance_valid(m_live_root):
			m_live_root.add_child(s)
		else:
			add_child(s)
		return s
	var s2 := Sprite3D.new()
	s2.visible = true
	add_child(s2)
	return s2

func _release_muzzle(s: Sprite3D) -> void:
	if not is_instance_valid(s):
		return
	s.visible = false
	s.texture = null
	var p = s.get_parent()
	if p:
		p.remove_child(s)
	if is_instance_valid(m_pool_root):
		m_pool_root.add_child(s)
	m_muzzle_pool.append(s)

func _create_spark_effect(_l_position: Vector3, _l_normal: Vector3):
	# Sparks disabled: pooling and decals cover impact feedback. Kept for future use.
	return


func _deferred_free_after_delay(node: Node, delay: float) -> void:
	# Helper: await a timer then free the node if still valid
	await get_tree().create_timer(delay).timeout
	if is_instance_valid(node):
		node.queue_free()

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


func reload_textures() -> void:
	"""
	Debug helper: clear the in-memory texture cache and reapply textures from disk to
	all spawned enemies. Useful when you edit art files externally and want to see
	changes without restarting the Godot editor/game.
	"""
	m_texture_cache.clear()
	# Load common enemy textures once
	var base_tex := _load_texture("res://art/floatmonster.png")
	var wounded_tex := _load_texture("res://art/floatmonsterwounded.png")
	var _dead_tex := _load_texture("res://art/floatmonsterdead.png")
	var splat_tex := _load_texture("res://art/floatmonstersplat1.png")

	for e in m_enemies:
		if not is_instance_valid(e):
			continue
		# Assign exported texture references so enemy logic uses fresh textures
		if "m_texture" in e:
			e.m_texture = base_tex
		if "m_wounded_texture" in e:
			e.m_wounded_texture = wounded_tex
		if "m_splat_texture" in e:
			e.m_splat_texture = splat_tex

		# Update the visible sprite if present
		if "m_sprite" in e and is_instance_valid(e.m_sprite):
			# Choose wounded or base based on current HP
			var use_tex: Texture2D = null
			if e.m_hp <= int(e.m_max_hp / 2.0) and e.m_wounded_texture:
				use_tex = e.m_wounded_texture
			else:
				use_tex = e.m_texture
			if use_tex:
				e.m_sprite.texture = use_tex
		else:
			# Fallback: try to find a Sprite3D child and reassign
			for c in e.get_children():
				if c is Sprite3D:
					if base_tex:
						c.texture = base_tex

			# Notify HUD that textures are being reloaded so user has feedback (3s)
			if is_instance_valid(m_hud) and m_hud.has_method("show_transient_message"):
				m_hud.show_transient_message("Reloading images...", 3.0)
