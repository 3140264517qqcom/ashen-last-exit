extends CharacterBody3D

## First-person controller for Lin Qi: walk / sprint / flashlight / interaction ray.

signal prompt_changed(text: String, enabled: bool)
signal interact_requested(id: String)
signal flashlight_toggled(on: bool)

@export var walk_speed := 2.9
@export var sprint_speed := 5.05
@export var mouse_sensitivity := 0.0021
@export var gravity := 20.0
@export var head_height := 1.62
@export var interact_range := 3.15

var active := false
var camera: Camera3D
var head: Node3D
var flashlight: SpotLight3D
var interact_ray: RayCast3D
var hands_root: Node3D
var _step_player: AudioStreamPlayer

var _pitch := 0.0
var _flashlight_on := true
var _flashlight_enabled := true
var _flicker_left := 0.0
var _bob_time := 0.0
var _bob_amount := 0.0
var _step_distance := 0.0
var _shake := 0.0
var _shake_time := 0.0
var _current_id := ""
var _current_prompt := ""
var _current_enabled := true
var _current_surface := "tile"

var _foot_tile: Array = []
var _foot_metal: Array = []
var _foot_wet: Array = []
var _lens_mesh: MeshInstance3D

var _hands_base_pos := Vector3(0.165, -0.072, 0.018)
var _hands_base_rot := Vector3(0.0, 0.0, 0.0)
var _sway := Vector2.ZERO


func _ready() -> void:
	add_to_group("player")
	collision_layer = 1
	collision_mask = 1
	floor_max_angle = deg_to_rad(46.0)
	floor_snap_length = 0.35

	var shape := CollisionShape3D.new()
	var capsule := CapsuleShape3D.new()
	capsule.radius = 0.28
	capsule.height = 1.72
	shape.shape = capsule
	shape.position.y = 0.86
	add_child(shape)

	head = Node3D.new()
	head.name = "Head"
	head.position = Vector3(0, head_height, 0)
	add_child(head)

	camera = Camera3D.new()
	camera.name = "Camera3D"
	camera.current = true
	camera.fov = 72.0
	camera.near = 0.045
	camera.far = 120.0
	head.add_child(camera)

	flashlight = SpotLight3D.new()
	flashlight.name = "Flashlight"
	flashlight.position = Vector3(0.145, -0.085, -0.84)
	flashlight.rotation_degrees = Vector3(0.5, 0.8, 0.0)
	flashlight.light_color = Color(1.0, 0.87, 0.70)
	flashlight.light_energy = 7.4
	flashlight.spot_range = 23.0
	flashlight.spot_angle = 31.0
	flashlight.spot_attenuation = 0.85
	flashlight.spot_angle_attenuation = 0.9
	flashlight.shadow_enabled = true
	flashlight.shadow_bias = 0.04
	flashlight.light_volumetric_fog_energy = 2.2
	flashlight.light_specular = 1.0
	camera.add_child(flashlight)
	var hand_fill := OmniLight3D.new()
	hand_fill.name = "HandFill"
	hand_fill.position = Vector3(0.08, 0.02, 0.06)
	hand_fill.light_color = Color(1.0, 0.8, 0.62)
	hand_fill.light_energy = 0.12
	hand_fill.omni_range = 1.5
	hand_fill.light_specular = 0.15
	hand_fill.light_volumetric_fog_energy = 0.0
	camera.add_child(hand_fill)

	interact_ray = RayCast3D.new()
	interact_ray.name = "InteractRay"
	interact_ray.target_position = Vector3(0, 0, -interact_range)
	interact_ray.collision_mask = 2
	interact_ray.collide_with_bodies = true
	interact_ray.collide_with_areas = false
	interact_ray.enabled = true
	camera.add_child(interact_ray)

	var hands_scene: PackedScene = load("res://assets/models/fp_hands.glb")
	if hands_scene:
		hands_root = hands_scene.instantiate()
		hands_root.name = "Hands"
		hands_root.position = _hands_base_pos
		hands_root.rotation = _hands_base_rot
		hands_root.scale = Vector3(0.88, 0.88, 0.88)
		camera.add_child(hands_root)
		_setup_hands(hands_root)

	_step_player = AudioStreamPlayer.new()
	_step_player.name = "StepPlayer"
	_step_player.volume_db = -9.0
	_step_player.bus = "Master"
	add_child(_step_player)
	_foot_tile = [load("res://assets/audio/footstep_tile_1.wav"), load("res://assets/audio/footstep_tile_2.wav"), load("res://assets/audio/footstep_tile_3.wav"), load("res://assets/audio/footstep_tile_4.wav")]
	_foot_metal = [load("res://assets/audio/footstep_metal_1.wav"), load("res://assets/audio/footstep_metal_2.wav"), load("res://assets/audio/footstep_metal_3.wav")]
	_foot_wet = [load("res://assets/audio/footstep_wet_1.wav"), load("res://assets/audio/footstep_wet_2.wav"), load("res://assets/audio/footstep_wet_3.wav")]

	flashlight.visible = true
	set_process(true)


func _setup_hands(root: Node3D) -> void:
	_disable_shadows(root)
	_lens_mesh = root.find_child("FP_TorchLens", true, false) as MeshInstance3D
	if _lens_mesh:
		# The lens faces away from the camera; hide its emissive mesh so it never blooms in view.
		_lens_mesh.visible = false
	# Give the hand a dark tactical glove so it reads as a grip on the torch rather than a bare hand.
	var glove := StandardMaterial3D.new()
	glove.albedo_color = Color(0.16, 0.145, 0.125)
	glove.roughness = 0.72
	glove.metallic = 0.05
	_dress_glove(root, glove)


func _dress_glove(n: Node, mat: Material) -> void:
	if n is MeshInstance3D:
		var nm := String(n.name)
		if nm.begins_with("FP_Finger") or nm.begins_with("FP_Thumb") or nm == "FP_HandBack" or nm == "FP_Knuckles" or nm == "FP_Wrist":
			(n as MeshInstance3D).material_override = mat
	for c in n.get_children():
		_dress_glove(c, mat)


func _disable_shadows(n: Node) -> void:
	if n is GeometryInstance3D:
		(n as GeometryInstance3D).cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	for c in n.get_children():
		_disable_shadows(c)


func set_active(value: bool) -> void:
	active = value
	if not active:
		velocity = Vector3.ZERO
		_set_prompt("", true)
		_current_id = ""


func teleport(pos: Vector3, yaw_deg: float = 0.0, pitch_deg: float = 0.0) -> void:
	global_position = pos
	rotation.y = deg_to_rad(yaw_deg)
	_pitch = deg_to_rad(pitch_deg)
	head.rotation.x = _pitch
	velocity = Vector3.ZERO
	_bob_amount = 0.0
	_reset_camera_offsets()


func set_sensitivity(value: float) -> void:
	mouse_sensitivity = value


func get_camera() -> Camera3D:
	return camera


func is_flashlight_on() -> bool:
	return _flashlight_on and _flashlight_enabled


func set_flashlight_enabled(value: bool) -> void:
	_flashlight_enabled = value
	if not value:
		_apply_flashlight_visibility()
	else:
		_apply_flashlight_visibility()


func toggle_flashlight() -> void:
	if not _flashlight_enabled:
		return
	_flashlight_on = not _flashlight_on
	_apply_flashlight_visibility()
	flashlight_toggled.emit(_flashlight_on)


func _apply_flashlight_visibility() -> void:
	if flashlight:
		flashlight.visible = _flashlight_on and _flashlight_enabled


func flicker_flashlight(duration: float) -> void:
	_flicker_left = duration


func force_look_at(world_point: Vector3) -> void:
	var from := camera.global_position
	var dir := world_point - from
	if dir.length_squared() < 0.0001:
		return
	rotation.y = atan2(-dir.x, -dir.z)
	var horizontal := Vector2(dir.x, dir.z).length()
	_pitch = clampf(atan2(dir.y, horizontal), deg_to_rad(-80.0), deg_to_rad(80.0))
	head.rotation.x = _pitch


func add_shake(amount: float, duration: float = 0.45) -> void:
	_shake = maxf(_shake, amount)
	_shake_time = maxf(_shake_time, duration)


func trigger_interact() -> void:
	if active and _current_id != "" and _current_enabled:
		interact_requested.emit(_current_id)


func _reset_camera_offsets() -> void:
	if camera:
		camera.h_offset = 0.0
		camera.v_offset = 0.0


func _unhandled_input(event: InputEvent) -> void:
	if not active:
		return
	if event is InputEventMouseMotion and Input.mouse_mode == Input.MOUSE_MODE_CAPTURED:
		var mm := event as InputEventMouseMotion
		rotation.y -= mm.relative.x * mouse_sensitivity
		_pitch = clampf(_pitch - mm.relative.y * mouse_sensitivity, deg_to_rad(-82.0), deg_to_rad(82.0))
		head.rotation.x = _pitch
		_sway += mm.relative * 0.00055
	elif event is InputEventKey:
		var ke := event as InputEventKey
		if ke.pressed and not ke.echo:
			if ke.physical_keycode == KEY_F:
				toggle_flashlight()
				get_viewport().set_input_as_handled()
			elif ke.physical_keycode == KEY_E:
				trigger_interact()
				get_viewport().set_input_as_handled()


func _physics_process(delta: float) -> void:
	if not is_on_floor():
		velocity.y -= gravity * delta
	else:
		velocity.y = 0.0
	if not active:
		velocity.x = 0.0
		velocity.z = 0.0
		if not is_on_floor():
			move_and_slide()
		return

	var input_dir := Vector2.ZERO
	if Input.is_physical_key_pressed(KEY_W) or Input.is_physical_key_pressed(KEY_UP):
		input_dir.y -= 1.0
	if Input.is_physical_key_pressed(KEY_S) or Input.is_physical_key_pressed(KEY_DOWN):
		input_dir.y += 1.0
	if Input.is_physical_key_pressed(KEY_A) or Input.is_physical_key_pressed(KEY_LEFT):
		input_dir.x -= 1.0
	if Input.is_physical_key_pressed(KEY_D) or Input.is_physical_key_pressed(KEY_RIGHT):
		input_dir.x += 1.0
	if input_dir.length() > 1.0:
		input_dir = input_dir.normalized()
	var running := Input.is_physical_key_pressed(KEY_SHIFT) and input_dir.length() > 0.1
	var speed := sprint_speed if running else walk_speed
	var dir := (transform.basis * Vector3(input_dir.x, 0.0, input_dir.y))
	dir.y = 0.0
	if dir.length() > 0.001:
		dir = dir.normalized()
	velocity.x = dir.x * speed
	velocity.z = dir.z * speed
	move_and_slide()

	# interaction prompt
	interact_ray.force_raycast_update()
	var found_id := ""
	var found_prompt := ""
	var found_enabled := true
	if interact_ray.is_colliding():
		var col := interact_ray.get_collider()
		if col and col.has_meta("interact_id") and col.get_meta("enabled", true):
			var layer_ok := (col as CollisionObject3D).collision_layer & 2
			if layer_ok:
				found_id = String(col.get_meta("interact_id"))
				found_prompt = String(col.get_meta("prompt", "交互"))
				found_enabled = bool(col.get_meta("enabled", true))
	_set_current(found_id, found_prompt, found_enabled)

	# footsteps
	var moving := Vector2(velocity.x, velocity.z).length() > 0.5
	if moving and is_on_floor():
		_step_distance += speed * delta
		var stride := 2.25 if running else 1.75
		if _step_distance >= stride:
			_step_distance = 0.0
			_play_footstep(running)
	else:
		_step_distance = minf(_step_distance, 1.2)
	_current_surface = _surface_at(global_position)


func _set_current(id: String, prompt: String, enabled: bool) -> void:
	if id == _current_id and prompt == _current_prompt and enabled == _current_enabled:
		return
	_current_id = id
	_current_prompt = prompt
	_current_enabled = enabled
	prompt_changed.emit(_format_prompt(prompt, enabled), enabled)


func _set_prompt(text: String, enabled: bool) -> void:
	if text == _current_prompt and enabled == _current_enabled:
		return
	_current_prompt = text
	_current_enabled = enabled
	_current_id = ""
	prompt_changed.emit(text, enabled)


func _format_prompt(text: String, enabled: bool) -> String:
	if text == "":
		return ""
	if not enabled:
		return text
	return "E   " + text


func _surface_at(pos: Vector3) -> String:
	# wet / sticky zones around blood and the station exits
	if pos.z >= 23.0:
		if absf(pos.x - 2.4) < 1.4 and absf(pos.z - 30.0) < 2.2:
			return "metal"
		if pos.z > 46.5 and pos.x < 0.0:
			return "wet"
		return "tile"
	if pos.x > 7.2 and pos.z > -4.5 and pos.z < 3.0:
		return "metal"
	if pos.x < -7.2 and pos.z > 36.0 and pos.z < 43.0:
		return "metal"
	if pos.x > 3.2 and pos.x < 6.2 and pos.z > -1.0 and pos.z < 2.8:
		return "wet"
	if pos.z > 22.0:
		return "metal"
	return "tile"


func _play_footstep(running: bool) -> void:
	var arr: Array = _foot_tile
	if _current_surface == "metal":
		arr = _foot_metal
	elif _current_surface == "wet":
		arr = _foot_wet
	if arr.is_empty():
		return
	_step_player.stream = arr[randi() % arr.size()]
	_step_player.pitch_scale = randf_range(0.92, 1.08) * (1.07 if running else 1.0)
	_step_player.volume_db = (-6.0 if running else -10.0)
	_step_player.play()


func _process(delta: float) -> void:
	# FOV / bob / sway / shake / flashlight flicker
	var moving := Vector2(velocity.x, velocity.z).length() > 0.5
	var running := moving and Vector2(velocity.x, velocity.z).length() > 4.1
	var target_bob := 1.0 if (moving and is_on_floor() and active) else 0.0
	_bob_amount = lerpf(_bob_amount, target_bob, minf(1.0, delta * 8.0))
	if moving and active:
		_bob_time += delta * (12.3 if running else 8.6)
	var bob_y := sin(_bob_time * 2.0) * 0.024 * _bob_amount
	var bob_x := sin(_bob_time) * 0.017 * _bob_amount
	camera.position = Vector3(bob_x, bob_y, 0.0)
	var target_fov := 79.0 if running else 72.0
	camera.fov = lerpf(camera.fov, target_fov, minf(1.0, delta * 5.5))
	_sway = _sway.lerp(Vector2.ZERO, minf(1.0, delta * 7.0))
	if hands_root:
		hands_root.position = _hands_base_pos + Vector3(-_sway.x * 0.035 + sin(_bob_time) * 0.006 * _bob_amount, -_sway.y * 0.03 + bob_y * 0.55 - 0.006 * _bob_amount, 0.0)
		hands_root.rotation = _hands_base_rot + Vector3(-_sway.y * 0.05, -_sway.x * 0.06, sin(_bob_time) * 0.008 * _bob_amount)

	# shake
	if _shake_time > 0.0:
		_shake_time -= delta
		var k := clampf(_shake_time / 0.45, 0.0, 1.0)
		camera.h_offset = randf_range(-1.0, 1.0) * _shake * 0.05 * k
		camera.v_offset = randf_range(-1.0, 1.0) * _shake * 0.05 * k
		if _shake_time <= 0.0:
			_shake = 0.0
			_reset_camera_offsets()

	# flashlight flicker
	if _flicker_left > 0.0:
		_flicker_left -= delta
		var on := true
		if randf() < 0.45:
			on = randf() > 0.55
		flashlight.visible = on and _flashlight_on and _flashlight_enabled
		if _flicker_left <= 0.0:
			_apply_flashlight_visibility()
	else:
		flashlight.visible = _flashlight_on and _flashlight_enabled
