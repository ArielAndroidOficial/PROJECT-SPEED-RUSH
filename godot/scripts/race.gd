extends Node3D

const ROAD_HALF := 8.5
const ROAD_LENGTH := 720.0
const MAX_SPEED := 82.0

var speed := 0.0
var nitro := 100.0
var nitro_active := false
var steer_input := 0.0
var throttle := false
var brake := false
var lateral_velocity := 0.0
var distance := 0.0
var vertical_velocity := 0.0
var airborne := false
var jump_cooldown := 0.0
var race_time := 0.0
var ramp_zones := [-155.0, -365.0, -575.0]
var player: Node3D
var camera: Camera3D
var speed_label: Label
var distance_label: Label
var nitro_bar: ProgressBar
var message_label: Label
var opponents: Array[Node3D] = []

func _ready() -> void:
	_setup_environment()
	_build_track()
	_build_scenery()
	player = _make_car(Color(0.78, 0.035, 0.025))
	player.name = "PlayerCar"
	add_child(player)
	player.position = Vector3(0, 0.15, 0)
	_create_opponents()
	_setup_camera()
	_setup_hud()

func _physics_process(delta: float) -> void:
	race_time += delta
	_update_vehicle(delta)
	_update_opponents(delta)
	_update_camera(delta)
	_update_hud()

func _setup_environment() -> void:
	var world := WorldEnvironment.new()
	var env := Environment.new()
	env.background_mode = Environment.BG_SKY
	var sky := Sky.new()
	var sky_mat := ProceduralSkyMaterial.new()
	sky_mat.sky_top_color = Color(0.12, 0.30, 0.55)
	sky_mat.sky_horizon_color = Color(0.68, 0.78, 0.88)
	sky_mat.ground_bottom_color = Color(0.12, 0.16, 0.13)
	sky_mat.ground_horizon_color = Color(0.48, 0.55, 0.52)
	sky.sky_material = sky_mat
	env.sky = sky
	env.ambient_light_source = Environment.AMBIENT_SOURCE_SKY
	env.ambient_light_energy = 0.8
	env.tonemap_mode = Environment.TONE_MAPPER_FILMIC
	env.fog_enabled = true
	env.fog_light_color = Color(0.62, 0.70, 0.76)
	env.fog_density = 0.0018
	world.environment = env
	add_child(world)
	var sun := DirectionalLight3D.new()
	sun.rotation_degrees = Vector3(-42, -28, 0)
	sun.light_energy = 1.25
	sun.shadow_enabled = true
	add_child(sun)

func _road_center(z: float) -> float:
	return sin(z * 0.0045) * 5.0 + sin(z * 0.010) * 1.2

func _mat(color: Color, roughness := 0.82, metallic := 0.0) -> StandardMaterial3D:
	var material := StandardMaterial3D.new()
	material.albedo_color = color
	material.roughness = roughness
	material.metallic = metallic
	return material

func _box(parent: Node3D, size: Vector3, pos: Vector3, color: Color, material: Material = null) -> MeshInstance3D:
	var item := MeshInstance3D.new()
	var mesh := BoxMesh.new()
	mesh.size = size
	item.mesh = mesh
	item.position = pos
	item.material_override = material if material != null else _mat(color)
	parent.add_child(item)
	return item

func _cylinder(parent: Node3D, radius: float, height: float, pos: Vector3, color: Color, rotation := Vector3.ZERO) -> MeshInstance3D:
	var item := MeshInstance3D.new()
	var mesh := CylinderMesh.new()
	mesh.top_radius = radius
	mesh.bottom_radius = radius
	mesh.height = height
	mesh.radial_segments = 20
	item.mesh = mesh
	item.position = pos
	item.rotation = rotation
	item.material_override = _mat(color, 0.65)
	parent.add_child(item)
	return item

func _build_track() -> void:
	_box(self, Vector3(260, 0.3, ROAD_LENGTH + 100), Vector3(0, -0.48, -ROAD_LENGTH * 0.45), Color(0.12, 0.29, 0.16))
	var road_mesh := ArrayMesh.new()
	var vertices := PackedVector3Array()
	var indices := PackedInt32Array()
	for i in range(101):
		var z := 50.0 - float(i) * (ROAD_LENGTH / 100.0)
		var center := _road_center(z)
		vertices.append(Vector3(center - ROAD_HALF, -0.27, z))
		vertices.append(Vector3(center + ROAD_HALF, -0.27, z))
		if i < 100:
			var a := i * 2
			indices.append_array(PackedInt32Array([a, a + 2, a + 1, a + 1, a + 2, a + 3]))
	var arrays := []
	arrays.resize(Mesh.ARRAY_MAX)
	arrays[Mesh.ARRAY_VERTEX] = vertices
	arrays[Mesh.ARRAY_INDEX] = indices
	road_mesh.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, arrays)
	var road := MeshInstance3D.new()
	road.mesh = road_mesh
	road.material_override = _mat(Color(0.075, 0.085, 0.105), 0.94)
	add_child(road)
	for i in range(70):
		var z := 42.0 - float(i) * 10.0
		var center := _road_center(z)
		_box(self, Vector3(0.16, 0.035, 4.4), Vector3(center, -0.085, z), Color(0.92, 0.90, 0.72))
		for side in [-1.0, 1.0]:
			_box(self, Vector3(0.22, 0.12, 10.0), Vector3(center + side * (ROAD_HALF - 0.25), -0.12, z), Color(0.88, 0.12, 0.055))
			_box(self, Vector3(0.22, 0.75, 9.5), Vector3(center + side * (ROAD_HALF + 0.7), 0.20, z), Color(0.48, 0.53, 0.57), _mat(Color(0.48, 0.53, 0.57), 0.38, 0.65))
	for ramp_z in ramp_zones:
		var ramp_center := _road_center(ramp_z)
		var ramp := _box(self, Vector3(6.2, 0.48, 8.5), Vector3(ramp_center, 0.12, ramp_z), Color(0.12, 0.18, 0.24), _mat(Color(0.12, 0.18, 0.24), 0.32, 0.55))
		ramp.rotation.x = deg_to_rad(-8.0)
		for lane in [-2.0, 0.0, 2.0]:
			var stripe := _box(self, Vector3(0.16, 0.035, 7.6), Vector3(ramp_center + lane, 0.39, ramp_z - 0.15), Color(0.08, 0.78, 1.0), _mat(Color(0.05, 0.62, 1.0), 0.25, 0.35))
			stripe.rotation.x = deg_to_rad(-8.0)

func _build_scenery() -> void:
	var rng := RandomNumberGenerator.new()
	rng.seed = 24081
	for i in range(95):
		var z := 35.0 - float(i) * 7.5
		var center := _road_center(z)
		for side in [-1.0, 1.0]:
			var tree := Node3D.new()
			tree.position = Vector3(center + side * rng.randf_range(15.0, 34.0), 0, z + rng.randf_range(-3.0, 3.0))
			add_child(tree)
			var trunk_h := rng.randf_range(2.2, 3.6)
			_cylinder(tree, 0.22, trunk_h, Vector3(0, trunk_h * 0.5, 0), Color(0.24, 0.14, 0.08))
			var crown := MeshInstance3D.new()
			var crown_mesh := SphereMesh.new()
			crown_mesh.radius = rng.randf_range(1.2, 2.0)
			crown_mesh.height = crown_mesh.radius * 2.0
			crown.mesh = crown_mesh
			crown.position.y = trunk_h + crown_mesh.radius * 0.55
			crown.material_override = _mat(Color(0.08 + rng.randf() * 0.08, 0.25 + rng.randf() * 0.18, 0.10), 1.0)
			tree.add_child(crown)
	for i in range(16):
		var z := -35.0 - float(i) * 42.0
		var mountain := MeshInstance3D.new()
		var mesh := SphereMesh.new()
		mesh.radius = 18.0 + rng.randf_range(0, 14)
		mesh.height = mesh.radius * 1.6
		mountain.mesh = mesh
		mountain.position = Vector3(_road_center(z) + (65.0 if i % 2 == 0 else -65.0), 7.0, z)
		mountain.material_override = _mat(Color(0.20, 0.29, 0.31), 1.0)
		add_child(mountain)

func _make_car(body_color: Color) -> Node3D:
	var car := Node3D.new()
	var paint := _mat(body_color, 0.28, 0.72)
	var glass := _mat(Color(0.035, 0.10, 0.16), 0.18, 0.35)
	var rubber := _mat(Color(0.018, 0.02, 0.025), 0.95)
	var alloy := _mat(Color(0.52, 0.58, 0.62), 0.25, 0.85)
	_box(car, Vector3(2.0, 0.48, 4.35), Vector3(0, 0.72, 0), body_color, paint)
	_box(car, Vector3(1.72, 0.55, 2.05), Vector3(0, 1.20, 0.12), body_color, paint)
	_box(car, Vector3(1.53, 0.39, 1.82), Vector3(0, 1.24, 0.08), Color(0.04, 0.10, 0.16), glass)
	_box(car, Vector3(1.84, 0.10, 0.85), Vector3(0, 1.02, -1.48), body_color, paint)
	_box(car, Vector3(1.84, 0.10, 0.85), Vector3(0, 1.02, 1.48), body_color, paint)
	for side in [-1.0, 1.0]:
		for z in [-1.38, 1.38]:
			_cylinder(car, 0.43, 0.28, Vector3(side * 1.0, 0.48, z), Color.BLACK, Vector3(0, 0, PI / 2)).material_override = rubber
			_cylinder(car, 0.23, 0.30, Vector3(side * 1.0, 0.48, z), Color.WHITE, Vector3(0, 0, PI / 2)).material_override = alloy
		_box(car, Vector3(0.12, 0.18, 0.50), Vector3(side * 0.78, 0.85, -1.92), Color(0.96, 0.88, 0.68))
		_box(car, Vector3(0.12, 0.18, 0.50), Vector3(side * 0.78, 0.85, 1.92), Color(0.85, 0.025, 0.018))
	_box(car, Vector3(1.95, 0.12, 0.30), Vector3(0, 0.98, 2.12), Color(0.05, 0.05, 0.06))
	return car

func _create_opponents() -> void:
	var colors := [Color(0.03, 0.20, 0.75), Color(0.82, 0.72, 0.04), Color(0.08, 0.48, 0.25), Color(0.65, 0.65, 0.68)]
	var lanes := [-4.0, 3.8, -1.2, 1.5]
	for i in range(4):
		var rival := _make_car(colors[i])
		rival.name = "Rival_%d" % i
		add_child(rival)
		rival.set_meta("lane", lanes[i])
		rival.set_meta("z", -95.0 - i * 75.0)
		rival.position = Vector3(_road_center(rival.get_meta("z")) + lanes[i], 0.15, rival.get_meta("z"))
		opponents.append(rival)

func _setup_camera() -> void:
	camera = Camera3D.new()
	camera.current = true
	camera.fov = 72.0
	camera.position = Vector3(0, 5.3, 10.5)
	add_child(camera)

func _update_vehicle(delta: float) -> void:
	if throttle:
		speed += 28.0 * delta
	else:
		speed -= 9.0 * delta
	if brake:
		speed -= 52.0 * delta
	if nitro_active and nitro > 0.0 and throttle:
		speed += 34.0 * delta
		nitro = maxf(0.0, nitro - 25.0 * delta)
	else:
		nitro = minf(100.0, nitro + 5.0 * delta)
	speed = clampf(speed, 0.0, MAX_SPEED + (25.0 if nitro_active else 0.0))
	var steering_strength := (0.7 + speed / MAX_SPEED) * 10.0
	lateral_velocity = lerpf(lateral_velocity, steer_input * steering_strength, minf(1.0, delta * 5.0))
	var new_z := player.position.z - speed * delta
	var lane_offset := player.position.x - _road_center(player.position.z)
	var new_lane := clampf(lane_offset + lateral_velocity * delta, -ROAD_HALF + 1.35, ROAD_HALF - 1.35)
	var ground_y := 0.15
	if jump_cooldown > 0.0:
		jump_cooldown = maxf(0.0, jump_cooldown - delta)
	if not airborne and jump_cooldown <= 0.0 and speed > 34.0 and absf(steer_input) < 0.9:
		for ramp_z in ramp_zones:
			if absf(new_z - ramp_z) < 3.2 and absf(new_lane) < 3.1:
				airborne = true
				vertical_velocity = 10.5
				speed = minf(MAX_SPEED + 25.0, speed * 1.12)
				if message_label != null:
					message_label.text = "SALTO!"
				break
	if airborne:
		vertical_velocity -= 23.0 * delta
		ground_y += vertical_velocity * delta
		if ground_y <= 0.15:
			ground_y = 0.15
			airborne = false
			vertical_velocity = 0.0
			jump_cooldown = 1.0
	player.position = Vector3(_road_center(new_z) + new_lane, ground_y, new_z)
	player.rotation.y = lerp_angle(player.rotation.y, -steer_input * 0.16, delta * 5.0)
	player.rotation.x = lerpf(player.rotation.x, -0.16 if airborne else 0.0, delta * 5.0)
	distance += speed * delta
	if speed > 2.0 and not airborne:
		_check_collisions()

func _check_collisions() -> void:
	for rival in opponents:
		if absf(rival.position.z - player.position.z) < 3.8 and absf(rival.position.x - player.position.x) < 2.0:
			speed *= 0.72
			rival.position.z -= 9.0

func _update_opponents(delta: float) -> void:
	for i in range(opponents.size()):
		var rival := opponents[i]
		var rival_z: float = rival.get_meta("z") - (24.0 + float(i % 2) * 8.0) * delta
		if rival_z > player.position.z + 18.0:
			rival_z = player.position.z - 260.0 - randf() * 120.0
		rival.set_meta("z", rival_z)
		rival.position = Vector3(_road_center(rival_z) + float(rival.get_meta("lane")), 0.15, rival_z)

func _update_camera(delta: float) -> void:
	var desired := player.global_position + Vector3(0, 5.4, 10.8)
	camera.global_position = camera.global_position.lerp(desired, minf(1.0, delta * 4.5))
	camera.look_at(player.global_position + Vector3(0, 1.0, -10.0), Vector3.UP)

func _setup_hud() -> void:
	var layer := CanvasLayer.new()
	add_child(layer)
	var hud := Control.new()
	hud.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	layer.add_child(hud)
	speed_label = Label.new()
	speed_label.position = Vector2(34, 22)
	speed_label.add_theme_font_size_override("font_size", 42)
	speed_label.add_theme_color_override("font_color", Color.WHITE)
	hud.add_child(speed_label)
	distance_label = Label.new()
	distance_label.position = Vector2(38, 76)
	distance_label.add_theme_font_size_override("font_size", 19)
	distance_label.add_theme_color_override("font_color", Color(0.85, 0.91, 1.0))
	hud.add_child(distance_label)
	var title := Label.new()
	title.text = "NITRO"
	title.position = Vector2(38, 112)
	title.add_theme_font_size_override("font_size", 17)
	title.add_theme_color_override("font_color", Color(0.55, 0.85, 1.0))
	hud.add_child(title)
	nitro_bar = ProgressBar.new()
	nitro_bar.position = Vector2(38, 140)
	nitro_bar.size = Vector2(220, 18)
	nitro_bar.max_value = 100
	nitro_bar.show_percentage = false
	hud.add_child(nitro_bar)
	message_label = Label.new()
	message_label.anchor_left = 0.5
	message_label.anchor_right = 0.5
	message_label.offset_left = -360
	message_label.offset_right = 360
	message_label.offset_top = 25
	message_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	message_label.add_theme_font_size_override("font_size", 22)
	message_label.add_theme_color_override("font_color", Color.WHITE)
	hud.add_child(message_label)
	_add_touch_button(hud, "◀", Vector2(35, -120), Vector2(90, 90), "left")
	_add_touch_button(hud, "▶", Vector2(140, -120), Vector2(90, 90), "right")
	_add_touch_button(hud, "FREIO", Vector2(-250, -120), Vector2(105, 90), "brake")
	_add_touch_button(hud, "ACELERAR", Vector2(-135, -120), Vector2(125, 90), "accelerate")
	_add_touch_button(hud, "NITRO", Vector2(-135, -220), Vector2(125, 76), "nitro")

func _add_touch_button(parent: Control, caption: String, offset: Vector2, button_size: Vector2, action: String) -> void:
	var button := Button.new()
	button.text = caption
	button.size = button_size
	button.anchor_left = 1.0 if offset.x < 0 else 0.0
	button.anchor_right = 1.0 if offset.x < 0 else 0.0
	button.anchor_top = 1.0
	button.anchor_bottom = 1.0
	button.position = offset
	button.add_theme_font_size_override("font_size", 20)
	button.add_theme_color_override("font_color", Color.WHITE)
	button.add_theme_stylebox_override("normal", _button_style(Color(0.035, 0.07, 0.12, 0.78)))
	button.add_theme_stylebox_override("pressed", _button_style(Color(0.02, 0.55, 0.95, 0.9)))
	button.button_down.connect(_press_action.bind(action, true))
	button.button_up.connect(_press_action.bind(action, false))
	parent.add_child(button)

func _button_style(color: Color) -> StyleBoxFlat:
	var style := StyleBoxFlat.new()
	style.bg_color = color
	style.border_color = Color(0.35, 0.72, 0.95, 0.9)
	style.set_border_width_all(2)
	style.set_corner_radius_all(14)
	return style

func _press_action(action: String, pressed: bool) -> void:
	match action:
		"left": steer_input = -1.0 if pressed else 0.0
		"right": steer_input = 1.0 if pressed else 0.0
		"accelerate": throttle = pressed
		"brake": brake = pressed
		"nitro": nitro_active = pressed

func _update_hud() -> void:
	if speed_label == null:
		return
	speed_label.text = "%03d  KM/H" % int(speed * 3.6)
	distance_label.text = "DISTÂNCIA  %05d m" % int(distance)
	nitro_bar.value = nitro
	if speed < 1.0:
		message_label.text = "SPEED RUSH  •  ACELERE E ULTRAPASSE"
	elif not airborne and message_label.text == "SALTO!":
		message_label.text = ""
