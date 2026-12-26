extends Node3D

## 烬城：末班撤离 — main game flow, world building, lighting, audio, and story logic.

const UI_SCRIPT := preload("res://scripts/ui.gd")
const PLAYER_SCRIPT := preload("res://scripts/player.gd")
const ECHO_SCRIPT := preload("res://scripts/echo_actor.gd")
const COMPANION_SCRIPT := preload("res://scripts/companion_actor.gd")

const SAVE_PATH := "user://ashes_meta.cfg"
const SPAWN_POS := Vector3(-10.4, 0.06, 4.45)
const CHASE_SPAWN := Vector3(-1.25, 0.0, 46.8)
const ECHO_WAYPOINT := Vector3(-6.0, 0.0, 40.0)
const CHASE_SPEED := 3.85
const BASE_SENS := 0.0021

# story / progress
var phase := "boot"
var flags: Dictionary = {}
var inventory: Dictionary = {}
var notes_read: Dictionary = {}
var endings_unlocked: Dictionary = {}
var trust_zhou := 0
var xiaoman_trust := 0
var time_left := StoryData.TIMER_START_SECONDS
var _final_choice := ""
var _last_ending := ""
var _ending_shown := false
var _retry_available := false
var _has_checkpoint := false
var _dying := false
var _starting := false
var _fast_mode := false
var _last_location := ""
var _note_ctx := "play"
var _journal_from_pause := false
var _yao_thought_done := false
var _skip_intro := false
var _intro_mouse_skip := false
var _ending_restart_btn_label := ""

# settings
var _settings_volume := 0.8
var _settings_sens := 1.0
var _settings_fullscreen := false

# scene
var world: Node3D
var _interact_root: Node3D
var _col_root: Node3D
var _decor_root: Node3D
var _env: WorldEnvironment
var _environment: Environment
var ui: CanvasLayer
var player: CharacterBody3D
var echo_actor: Node3D
var companion: Node3D
var interactables: Dictionary = {}
var _lights: Array = []
var _chase_lights: Array = []
var _chase_light_cur := 0.0
var _gate_root: Node3D
var _gate_body: StaticBody3D
var _train_door_node: Node3D
var _train_door_open := false
var _fuse_mesh: Node3D
var _departure_screen_mat: StandardMaterial3D
var _fuse_light: OmniLight3D
var _echo_foot_acc := 0.0

# chase
var _echo_release := 0.0
var _echo_entered_room := false
var _chase_grace := 0.0

# fx
var _scare_fx_time := 0.0
var _scare_fx_total := 0.0
var _fx_danger := 0.0
var _fx_distortion := 0.0
var _fx_flash := 0.0
var _fx_darkness := 0.0
var _next_blip_ms := 0

# audio
var _audio_cache: Dictionary = {}
var _music: AudioStreamPlayer
var _amb_b1: AudioStreamPlayer
var _amb_electric: AudioStreamPlayer
var _amb_b2: AudioStreamPlayer
var _heartbeat: AudioStreamPlayer
var _alarm: AudioStreamPlayer
var _chase_music: AudioStreamPlayer
var _wind: AudioStreamPlayer
var _current_music := ""


func _ready() -> void:
	randomize()
	_load_meta()
	_build_environment()
	_build_world()
	_build_colliders()
	_build_player_actors()
	_build_lights()
	_build_audio()
	_init_ui_and_connect()
	_reset_progress_and_world()
	_show_title_screen()
	set_process(true)
	set_physics_process(true)


func _delay(seconds: float) -> void:
	if _fast_mode:
		await get_tree().process_frame
		return
	await get_tree().create_timer(maxf(0.0, seconds)).timeout


func _process(delta: float) -> void:
	# timer / gameplay
	if phase == "playing":
		time_left = maxf(0.0, time_left - delta)
		ui.set_countdown(time_left, time_left < 600.0)
		if time_left <= 0.0 and not _ending_shown and not _dying:
			_on_timeout()
			return
		# room location tracking
		var loc := _location_name(player.global_position)
		if loc != _last_location:
			_last_location = loc
			ui.set_location(loc)
		# companion following
		companion.follow_paused = false
		companion.notify_player_pos(player.global_position)
		# platform triggers
		_check_gameplay_triggers()
		# chase
		if bool(flags.get("chase_active", false)) and not bool(flags.get("boarded", false)):
			_update_chase(delta)
		elif bool(flags.get("gate_open", false)) and not bool(flags.get("descended", false)) and player.global_position.z > 12.45:
			_close_gate_behind()
	else:
		companion.follow_paused = true
		if phase == "cutscene":
			companion.notify_player_pos(player.global_position)
	# effects / lights / audio ticks
	_update_post_fx(delta)
	_update_lights(delta)
	_update_heartbeat()


func _physics_process(delta: float) -> void:
	if phase == "playing" and bool(flags.get("gate_unlocked", false)) and not bool(flags.get("descended", false)) and bool(flags.get("gate_open", false)):
		if player.global_position.z > 12.45:
			_close_gate_behind()


# ===========================================================================
# Environment
# ===========================================================================
func _build_environment() -> void:
	_environment = Environment.new()
	_environment.background_mode = Environment.BG_COLOR
	_environment.background_color = Color(0.004, 0.009, 0.012)
	_environment.ambient_light_source = Environment.AMBIENT_SOURCE_COLOR
	_environment.ambient_light_color = Color(0.34, 0.48, 0.47)
	_environment.ambient_light_energy = 0.22
	_environment.tonemap_mode = Environment.TONE_MAPPER_ACES
	_environment.tonemap_exposure = 1.05
	_environment.tonemap_white = 6.0
	_environment.glow_enabled = true
	_environment.glow_intensity = 0.82
	_environment.glow_strength = 0.95
	_environment.glow_bloom = 0.12
	_environment.glow_hdr_threshold = 1.05
	_environment.glow_hdr_scale = 2.0
	_environment.fog_enabled = true
	_environment.fog_mode = Environment.FOG_MODE_EXPONENTIAL
	_environment.fog_light_color = Color(0.17, 0.26, 0.26)
	_environment.fog_light_energy = 0.6
	_environment.fog_sun_scatter = 0.15
	_environment.fog_density = 0.006
	_environment.fog_aerial_perspective = 0.0
	_environment.fog_sky_affect = 0.5
	_environment.volumetric_fog_enabled = true
	_environment.volumetric_fog_density = 0.021
	_environment.volumetric_fog_albedo = Color(0.58, 0.71, 0.69)
	_environment.volumetric_fog_emission = Color(0.018, 0.032, 0.033)
	_environment.volumetric_fog_emission_energy = 0.35
	_environment.volumetric_fog_anisotropy = 0.38
	_environment.volumetric_fog_length = 70.0
	_environment.volumetric_fog_detail_spread = 2.2
	_environment.volumetric_fog_ambient_inject = 0.35
	_environment.volumetric_fog_sky_affect = 0.1
	_environment.volumetric_fog_temporal_reprojection_enabled = true
	_environment.volumetric_fog_temporal_reprojection_amount = 0.85
	_environment.ssao_enabled = true
	_environment.ssao_radius = 1.2
	_environment.ssao_intensity = 1.9
	_environment.ssao_power = 1.6
	_environment.ssao_detail = 0.5
	_environment.ssao_light_affect = 0.3
	_environment.adjustment_enabled = true
	_environment.adjustment_brightness = 1.0
	_environment.adjustment_contrast = 1.06
	_environment.adjustment_saturation = 1.02
	_env = WorldEnvironment.new()
	_env.environment = _environment
	add_child(_env)


# ===========================================================================
# World visuals
# ===========================================================================
func _build_world() -> void:
	world = Node3D.new()
	world.name = "World"
	add_child(world)

	for item in [["level_b1", "res://assets/models/level_b1.glb"], ["level_b2", "res://assets/models/level_b2.glb"], ["train", "res://assets/models/train.glb"], ["train_door", "res://assets/models/train_door.glb"]]:
		var scene: PackedScene = load(item[1])
		var inst := scene.instantiate()
		inst.name = item[0]
		world.add_child(inst)
		if item[0] == "train_door":
			_train_door_node = inst
	# Make the Blender environment collision-independent but avoid casting shadows from tiny props
	_tune_imported_materials(world)

	_decor_root = Node3D.new()
	_decor_root.name = "Decor"
	world.add_child(_decor_root)
	_build_gate()
	_build_departure_console()
	_build_pickup_visuals()
	_build_decals()
	_build_particles()
	_build_graffiti()


func _tune_imported_materials(node: Node) -> void:
	# Slightly desaturate the baked texture palette and boost emissive screens.
	if node is MeshInstance3D:
		var mi := node as MeshInstance3D
		var surface_count: int = mi.mesh.get_surface_count() if mi.mesh else 0
		for s in surface_count:
			var mat := mi.mesh.surface_get_material(s)
			if mat is StandardMaterial3D:
				var sm := mat as StandardMaterial3D
				if sm.resource_name.begins_with("SG_screen") or sm.resource_name.begins_with("SG_train_dest"):
					sm.emission_energy_multiplier = maxf(sm.emission_energy_multiplier, 2.2)
	for c in node.get_children():
		_tune_imported_materials(c)


func _std_mat(color: Color, rough: float = 0.6, metal: float = 0.0, emission: Color = Color.BLACK, emission_energy: float = 0.0) -> StandardMaterial3D:
	var m := StandardMaterial3D.new()
	m.albedo_color = color
	m.roughness = rough
	m.metallic = metal
	if emission_energy > 0.0:
		m.emission_enabled = true
		m.emission = emission
		m.emission_energy_multiplier = emission_energy
	return m


func _mesh_box(parent: Node, name: String, pos: Vector3, size: Vector3, mat: Material, rot: Vector3 = Vector3.ZERO) -> MeshInstance3D:
	var mi := MeshInstance3D.new()
	mi.name = name
	var bm := BoxMesh.new()
	bm.size = size
	mi.mesh = bm
	mi.material_override = mat
	mi.position = pos
	if rot != Vector3.ZERO:
		mi.rotation = rot
	parent.add_child(mi)
	return mi


func _quad_mesh(parent: Node, name: String, pos: Vector3, size: Vector2, mat: Material, rot_y: float = 0.0, rot_x: float = 0.0) -> MeshInstance3D:
	var mi := MeshInstance3D.new()
	mi.name = name
	var qm := QuadMesh.new()
	qm.size = size
	mi.mesh = qm
	mi.material_override = mat
	mi.position = pos
	mi.rotation = Vector3(rot_x, rot_y, 0.0)
	parent.add_child(mi)
	return mi


func _tex_mat(path: String, emit_energy: float = 0.0, alpha: bool = false, unshaded: bool = false, rough: float = 0.8) -> StandardMaterial3D:
	var m := StandardMaterial3D.new()
	var tex: Texture2D = load(path)
	m.albedo_texture = tex
	m.roughness = rough
	m.texture_filter = BaseMaterial3D.TEXTURE_FILTER_LINEAR_WITH_MIPMAPS_ANISOTROPIC
	if alpha:
		m.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
		m.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED if unshaded else BaseMaterial3D.SHADING_MODE_PER_PIXEL
		m.cull_mode = BaseMaterial3D.CULL_DISABLED
	if emit_energy > 0.0:
		m.emission_enabled = true
		m.emission = Color.WHITE
		m.emission_texture = tex
		m.emission_energy_multiplier = emit_energy
	return m


func _build_gate() -> void:
	_gate_root = Node3D.new()
	_gate_root.name = "B2Gate"
	_gate_root.position = Vector3(0, 0, 11.55)
	_decor_root.add_child(_gate_root)
	var steel := _std_mat(Color("#263a3c"), 0.42, 0.65)
	var slat := _std_mat(Color("#385355"), 0.46, 0.55)
	var edge := _std_mat(Color("#d6692e"), 0.45, 0.25, Color("#d6692e"), 0.3)
	var hazard := _tex_mat("res://assets/textures/hazard.png", 0.0, false, false, 0.65)
	# slats
	for i in 17:
		var b := _mesh_box(_gate_root, "Slat", Vector3(0, 0.24 + i * 0.172, 0), Vector3(3.68, 0.155, 0.065), slat if i % 2 == 0 else steel)
		b.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	_mesh_box(_gate_root, "GateBottom", Vector3(0, 0.075, -0.02), Vector3(3.72, 0.15, 0.11), hazard)
	_mesh_box(_gate_root, "GateMidRail", Vector3(0, 2.62, -0.045), Vector3(3.72, 0.09, 0.08), edge)
	# side guides
	for sx in [-1.0, 1.0]:
		_mesh_box(_gate_root, "GateGuide", Vector3(sx * 1.92, 1.55, 0.0), Vector3(0.18, 3.1, 0.32), steel)
		_mesh_box(_gate_root, "GateGuideGlow", Vector3(sx * 1.82, 1.5, -0.175), Vector3(0.035, 2.6, 0.035), edge)
	_mesh_box(_gate_root, "GateHousing", Vector3(0, 3.0, 0), Vector3(4.05, 0.28, 0.42), steel)
	# sign on the gate
	var sign_mat := _tex_mat("res://assets/signs/sign_platform.png", 0.6)
	_quad_mesh(_gate_root, "GateSign", Vector3(0, 1.9, -0.075), Vector2(1.85, 0.65), sign_mat, PI)
	var warn_mat := _std_mat(Color("#d9a432"), 0.55, 0.1, Color("#d9a432"), 0.2)
	_mesh_box(_gate_root, "GateWarn", Vector3(0, 1.45, -0.07), Vector3(1.25, 0.16, 0.03), warn_mat)
	# blocker body
	_gate_body = StaticBody3D.new()
	_gate_body.collision_layer = 1
	_gate_body.collision_mask = 0
	_gate_body.position = Vector3(0, 1.55, 11.55)
	var cs := CollisionShape3D.new()
	var shape := BoxShape3D.new()
	shape.size = Vector3(4.1, 3.1, 0.24)
	cs.shape = shape
	_gate_body.add_child(cs)
	world.add_child(_gate_body)


func _build_departure_console() -> void:
	var root := Node3D.new()
	root.name = "DepartureConsole"
	_decor_root.add_child(root)
	var steel := _std_mat(Color("#283b3d"), 0.42, 0.62)
	var bright := _std_mat(Color("#92a09b"), 0.32, 0.7)
	var orange := _std_mat(Color("#d1642c"), 0.45, 0.2, Color("#d1642c"), 0.3)
	_mesh_box(root, "Base", Vector3(2.45, 0.5, 31.8), Vector3(0.62, 1.0, 0.42), steel)
	_mesh_box(root, "Plinth", Vector3(2.45, 0.08, 31.8), Vector3(0.75, 0.12, 0.52), bright)
	_mesh_box(root, "Top", Vector3(2.45, 1.05, 31.8), Vector3(0.74, 0.1, 0.5), bright)
	_mesh_box(root, "ScreenHousing", Vector3(2.45, 1.41, 31.73), Vector3(0.66, 0.55, 0.16), steel, Vector3(deg_to_rad(-12.0), 0, 0))
	_mesh_box(root, "SideGlow", Vector3(2.45, 0.52, 31.58), Vector3(0.06, 0.72, 0.025), orange)
	var sm := _tex_mat("res://assets/signs/sign_departure.png", 1.4)
	_departure_screen_mat = sm
	_quad_mesh(root, "Screen", Vector3(2.45, 1.43, 31.635), Vector2(0.62, 0.31), sm, deg_to_rad(-25.0), deg_to_rad(-10.0))
	_mesh_box(root, "Keypad", Vector3(2.62, 1.09, 31.63), Vector3(0.18, 0.07, 0.2), steel, Vector3(deg_to_rad(20.0), 0, 0))
	# A small warm glow to make the console readable in the dark
	var l := OmniLight3D.new()
	l.light_color = Color(1.0, 0.58, 0.3)
	l.light_energy = 0.9
	l.omni_range = 3.2
	l.position = Vector3(2.4, 1.72, 31.45)
	root.add_child(l)


func _build_pickup_visuals() -> void:
	_fuse_mesh = Node3D.new()
	_fuse_mesh.name = "FusePickupVisual"
	_decor_root.add_child(_fuse_mesh)
	var ceramic := _std_mat(Color("#d8d2bd"), 0.38, 0.15)
	var cap := _std_mat(Color("#8e9b95"), 0.28, 0.8)
	var glow := _std_mat(Color("#ffb056"), 0.3, 0.1, Color("#ff8f3d"), 3.5)
	var body := MeshInstance3D.new()
	var cyl := CylinderMesh.new()
	cyl.top_radius = 0.052
	cyl.bottom_radius = 0.052
	cyl.height = 0.28
	cyl.radial_segments = 14
	body.mesh = cyl
	body.material_override = ceramic
	body.rotation.z = deg_to_rad(90.0)
	body.position = Vector3(5.0, 1.135, -5.30)
	_fuse_mesh.add_child(body)
	for dx in [-0.15, 0.15]:
		var c := MeshInstance3D.new()
		var cc := CylinderMesh.new()
		cc.top_radius = 0.06
		cc.bottom_radius = 0.06
		cc.height = 0.045
		cc.radial_segments = 14
		c.mesh = cc
		c.material_override = cap
		c.rotation.z = deg_to_rad(90.0)
		c.position = Vector3(5.0 + dx, 1.135, -5.30)
		_fuse_mesh.add_child(c)
	var band := MeshInstance3D.new()
	var bm := CylinderMesh.new()
	bm.top_radius = 0.055
	bm.bottom_radius = 0.055
	bm.height = 0.07
	bm.radial_segments = 14
	band.mesh = bm
	band.material_override = glow
	band.rotation.z = deg_to_rad(90.0)
	band.position = Vector3(5.0, 1.135, -5.30)
	_fuse_mesh.add_child(band)
	_fuse_light = OmniLight3D.new()
	_fuse_light.light_color = Color(1.0, 0.6, 0.3)
	_fuse_light.light_energy = 1.0
	_fuse_light.omni_range = 1.8
	_fuse_light.position = Vector3(5.0, 1.35, -5.15)
	_fuse_mesh.add_child(_fuse_light)


func _add_decal(tex_path: String, pos: Vector3, size: Vector3, normal: Vector3 = Vector3.UP, rot: float = 0.0) -> void:
	var decal := Decal.new()
	decal.texture_albedo = load(tex_path)
	decal.albedo_mix = 1.0
	decal.modulate = Color(1, 1, 1, 1)
	decal.size = size
	if normal.is_equal_approx(Vector3.UP) or normal.is_equal_approx(Vector3.DOWN):
		decal.transform = Transform3D(Basis(Vector3.UP, rot), pos)
	else:
		var up := Vector3.UP
		var x_axis := normal.cross(up).normalized()
		var basis := Basis(x_axis, normal, up)
		if not is_zero_approx(rot):
			basis = Basis(normal, rot) * basis
		decal.transform = Transform3D(basis, pos + normal * 0.05)
	_decor_root.add_child(decal)


func _add_puddle(pos: Vector3, w: float, d: float, rot: float = 0.0) -> void:
	var mi := MeshInstance3D.new()
	var pm := PlaneMesh.new()
	pm.size = Vector2(w, d)
	mi.mesh = pm
	var m := StandardMaterial3D.new()
	m.albedo_texture = load("res://assets/decals/puddle.png")
	m.albedo_color = Color(0.55, 0.72, 0.75, 0.6)
	m.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	m.roughness = 0.06
	m.metallic = 0.3
	m.specular_mode = BaseMaterial3D.SPECULAR_SCHLICK_GGX
	m.cull_mode = BaseMaterial3D.CULL_DISABLED
	mi.material_override = m
	mi.position = pos + Vector3(0, 0.018, 0)
	mi.rotation.y = rot
	mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	_decor_root.add_child(mi)


func _build_decals() -> void:
	# concourse
	_add_puddle(Vector3(-0.6, 0, 0.8), 4.6, 2.6, 0.2)
	_add_puddle(Vector3(2.2, 0, 3.7), 2.8, 1.8, -0.4)
	_add_puddle(Vector3(-1.8, 0, -4.6), 3.4, 2.0, 0.5)
	_add_decal("res://assets/decals/blood_floor.png", Vector3(4.55, 0.045, 1.45), Vector3(2.6, 0.12, 2.4), Vector3.UP, 0.4)
	_add_decal("res://assets/decals/blood_floor.png", Vector3(5.1, 0.045, 0.85), Vector3(1.4, 0.12, 1.3), Vector3.UP, 1.1)
	_add_decal("res://assets/decals/blood_drag.png", Vector3(5.45, 0.05, 0.25), Vector3(1.7, 0.12, 0.85), Vector3.UP, 0.9)
	_add_decal("res://assets/decals/handprint.png", Vector3(6.95, 1.22, 1.3), Vector3(0.62, 0.16, 0.82), Vector3(-1, 0, 0), 0.12)
	_add_decal("res://assets/decals/handprint.png", Vector3(6.95, 0.95, 1.75), Vector3(0.5, 0.16, 0.68), Vector3(-1, 0, 0), -0.3)
	_add_decal("res://assets/decals/mold.png", Vector3(-6.85, 1.9, -5.9), Vector3(2.2, 0.18, 2.6), Vector3(1, 0, 0), 0.2)
	_add_decal("res://assets/decals/mold.png", Vector3(6.85, 1.2, 5.7), Vector3(2.4, 0.18, 2.8), Vector3(-1, 0, 0), 0.6)
	_add_decal("res://assets/decals/mold.png", Vector3(3.2, 0.04, -4.2), Vector3(3.2, 0.12, 2.6), Vector3.UP, 0.8)
	_add_decal("res://assets/decals/spores_floor.png", Vector3(-6.25, 0.08, 6.2), Vector3(2.2, 0.2, 2.2), Vector3.UP, 0.4)
	_add_decal("res://assets/decals/spores_floor.png", Vector3(6.1, 0.08, 6.05), Vector3(2.1, 0.2, 2.1), Vector3.UP, 1.3)
	_add_decal("res://assets/decals/spores_wall.png", Vector3(6.95, 2.6, 6.2), Vector3(2.4, 0.2, 2.4), Vector3(-1, 0, 0), 0.3)
	_add_decal("res://assets/decals/spores_wall.png", Vector3(-6.95, 2.8, 5.0), Vector3(2.0, 0.2, 2.0), Vector3(1, 0, 0), 0.8)
	_add_decal("res://assets/decals/blood_small.png", Vector3(0.7, 0.05, 9.0), Vector3(1.25, 0.12, 1.25), Vector3.UP, 0.2)
	_add_decal("res://assets/decals/handprint.png", Vector3(-1.93, 1.22, 12.2), Vector3(0.55, 0.16, 0.74), Vector3(1, 0, 0), 0.25)
	_add_puddle(Vector3(0.1, 0, 10.4), 2.5, 2.1, 0.2)
	_add_puddle(Vector3(0.0, 0, 15.5), 2.2, 3.0, -0.3)
	_add_puddle(Vector3(-0.4, 0, 20.7), 2.0, 2.8, 0.4)
	_add_decal("res://assets/decals/spores_floor.png", Vector3(-1.45, 0.08, 16.2), Vector3(1.7, 0.2, 2.4), Vector3.UP, 0.1)
	_add_decal("res://assets/decals/spores_floor.png", Vector3(1.45, 0.08, 21.0), Vector3(1.8, 0.2, 2.2), Vector3.UP, 0.7)
	_add_decal("res://assets/decals/spores_wall.png", Vector3(-1.93, 2.0, 14.4), Vector3(2.1, 0.2, 2.1), Vector3(1, 0, 0), 0.6)
	_add_decal("res://assets/decals/spores_wall.png", Vector3(1.93, 2.2, 20.4), Vector3(2.0, 0.2, 2.0), Vector3(-1, 0, 0), 0.2)
	# signal room & pharmacy & power room accents
	_add_puddle(Vector3(-10.4, 0, 4.0), 2.0, 1.2, 0.4)
	_add_decal("res://assets/decals/mold.png", Vector3(-13.85, 1.7, 5.45), Vector3(1.7, 0.18, 2.0), Vector3(1, 0, 0), 0.3)
	_add_decal("res://assets/decals/blood_small.png", Vector3(12.0, 0.05, -0.8), Vector3(1.2, 0.12, 1.2), Vector3.UP, 0.4)
	_add_decal("res://assets/decals/spores_wall.png", Vector3(13.42, 1.2, 1.8), Vector3(1.7, 0.2, 1.8), Vector3(-1, 0, 0), 0.8)
	_add_decal("res://assets/decals/blood_small.png", Vector3(-10.9, 0.05, -2.35), Vector3(1.1, 0.12, 1.1), Vector3.UP, 0.3)
	# platform
	_add_puddle(Vector3(-1.6, 0, 28.3), 4.2, 3.2, 0.2)
	_add_puddle(Vector3(-0.4, 0, 34.2), 3.8, 3.0, -0.5)
	_add_puddle(Vector3(1.4, 0, 40.0), 2.4, 4.0, 0.1)
	_add_decal("res://assets/decals/blood_floor.png", Vector3(2.1, 0.05, 31.1), Vector3(2.4, 0.12, 2.2), Vector3.UP, 0.5)
	_add_decal("res://assets/decals/blood_drag.png", Vector3(1.1, 0.05, 30.6), Vector3(2.7, 0.12, 1.0), Vector3.UP, 0.25)
	_add_decal("res://assets/decals/handprint.png", Vector3(3.04, 1.7, 28.75), Vector3(0.62, 0.16, 0.82), Vector3(-1, 0, 0), 0.1)
	_add_decal("res://assets/decals/handprint.png", Vector3(3.04, 1.38, 28.9), Vector3(0.48, 0.16, 0.66), Vector3(-1, 0, 0), -0.35)
	_add_decal("res://assets/decals/spores_floor.png", Vector3(-5.9, 0.08, 47.5), Vector3(3.0, 0.2, 3.0), Vector3.UP, 0.3)
	_add_decal("res://assets/decals/spores_floor.png", Vector3(2.25, 0.08, 47.2), Vector3(2.4, 0.2, 2.4), Vector3.UP, 0.9)
	_add_decal("res://assets/decals/spores_floor.png", Vector3(2.3, 0.08, 24.3), Vector3(2.0, 0.2, 2.0), Vector3.UP, 0.2)
	_add_decal("res://assets/decals/spores_wall.png", Vector3(-5.2, 2.5, 48.92), Vector3(3.8, 0.2, 3.0), Vector3(0, 0, -1), 0.1)
	_add_decal("res://assets/decals/spores_wall.png", Vector3(-6.93, 2.0, 47.0), Vector3(3.0, 0.2, 2.8), Vector3(1, 0, 0), 0.7)
	_add_decal("res://assets/decals/mold.png", Vector3(-6.85, 2.0, 45.6), Vector3(2.5, 0.18, 3.0), Vector3(1, 0, 0), 0.2)
	_add_decal("res://assets/decals/mold.png", Vector3(2.45, 0.04, 35.2), Vector3(2.4, 0.12, 3.0), Vector3.UP, 0.6)
	_add_decal("res://assets/decals/blood_small.png", Vector3(-5.4, 0.05, 30.6), Vector3(1.4, 0.12, 1.3), Vector3.UP, 0.5)


func _make_particles(pos: Vector3, extents: Vector3, amount: int, tex_path: String, color: Color, size: float, speed_min: float, speed_max: float, lifetime: float, gravity_y: float = 0.01, additive: bool = false) -> GPUParticles3D:
	var particles := GPUParticles3D.new()
	particles.amount = amount
	particles.lifetime = lifetime
	particles.preprocess = lifetime * 0.6
	particles.randomness = 0.7
	particles.fixed_fps = 30
	particles.interpolate = true
	particles.local_coords = false
	particles.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	particles.visibility_aabb = AABB(-extents - Vector3(2, 2, 2), extents * 2.0 + Vector3(4, 4, 4))
	particles.position = pos
	var pm := ParticleProcessMaterial.new()
	pm.emission_shape = ParticleProcessMaterial.EMISSION_SHAPE_BOX
	pm.emission_box_extents = extents
	pm.direction = Vector3(0.2, 1, 0.1)
	pm.spread = 55.0
	pm.gravity = Vector3(0, gravity_y, 0)
	pm.initial_velocity_min = speed_min
	pm.initial_velocity_max = speed_max
	pm.scale_min = 0.6
	pm.scale_max = 1.35
	pm.color = color
	pm.turbulence_enabled = true
	pm.turbulence_noise_strength = 0.25
	pm.turbulence_noise_scale = 2.6
	pm.turbulence_influence_min = 0.02
	pm.turbulence_influence_max = 0.13
	particles.process_material = pm
	var quad := QuadMesh.new()
	quad.size = Vector2(size, size)
	var mat := StandardMaterial3D.new()
	mat.albedo_texture = load(tex_path)
	mat.albedo_color = Color(1, 1, 1, 1)
	mat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	mat.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	mat.blend_mode = BaseMaterial3D.BLEND_MODE_ADD if additive else BaseMaterial3D.BLEND_MODE_MIX
	mat.billboard_mode = BaseMaterial3D.BILLBOARD_ENABLED
	mat.billboard_keep_scale = true
	mat.vertex_color_use_as_albedo = true
	mat.depth_draw_mode = BaseMaterial3D.DEPTH_DRAW_DISABLED
	quad.material = mat
	particles.draw_pass_1 = quad
	_decor_root.add_child(particles)
	return particles


func _build_particles() -> void:
	_make_particles(Vector3(-0.5, 2.3, 0.0), Vector3(5.8, 2.0, 6.2), 60, "res://assets/textures/dust.png", Color(0.74, 0.82, 0.76, 0.42), 0.045, 0.02, 0.08, 16.0, 0.012)
	_make_particles(Vector3(0.0, 1.7, 15.2), Vector3(1.65, 1.3, 7.2), 50, "res://assets/textures/dust.png", Color(0.76, 0.84, 0.78, 0.45), 0.038, 0.02, 0.09, 14.0, 0.012)
	_make_particles(Vector3(-2.4, 2.2, 36.0), Vector3(4.2, 2.0, 11.0), 75, "res://assets/textures/dust.png", Color(0.7, 0.82, 0.77, 0.44), 0.055, 0.03, 0.13, 16.0, 0.015)
	_make_particles(Vector3(-4.8, 1.5, 46.6), Vector3(1.5, 1.3, 1.5), 30, "res://assets/textures/ember.png", Color(1.0, 0.6, 0.28, 0.8), 0.042, 0.05, 0.22, 8.0, 0.08, true)
	_make_particles(Vector3(0.0, 1.7, 22.2), Vector3(1.7, 1.3, 1.2), 24, "res://assets/textures/spore.png", Color(0.76, 0.86, 0.78, 0.6), 0.05, 0.04, 0.16, 9.0, 0.03, true)
	_make_particles(Vector3(-10.2, 1.7, 3.5), Vector3(2.6, 1.4, 1.8), 28, "res://assets/textures/dust.png", Color(0.78, 0.82, 0.74, 0.35), 0.036, 0.01, 0.05, 14.0, 0.008)
	_make_particles(Vector3(-10.5, 1.7, -3.8), Vector3(2.5, 1.4, 2.0), 24, "res://assets/textures/dust.png", Color(0.76, 0.82, 0.76, 0.32), 0.036, 0.01, 0.05, 14.0, 0.008)


func _build_graffiti() -> void:
	_add_alpha_quad("res://assets/signs/graffiti_broadcast.png", Vector3(1.93, 2.18, 16.1), Vector2(2.15, 1.0), Vector3(-1, 0, 0))
	_add_alpha_quad("res://assets/signs/graffiti_hear.png", Vector3(4.7, 2.25, 23.06), Vector2(2.45, 1.14), Vector3(0, 0, 1))
	_add_alpha_quad("res://assets/signs/graffiti_truth.png", Vector3(-6.93, 2.35, 43.1), Vector2(2.65, 1.16), Vector3(1, 0, 0))
	_add_alpha_quad("res://assets/signs/graffiti_sister.png", Vector3(-8.95, 1.75, 5.93), Vector2(2.5, 0.94), Vector3(0, 0, -1))


func _add_alpha_quad(path: String, pos: Vector3, size: Vector2, normal: Vector3) -> void:
	var mat := _tex_mat(path, 0.0, true, true)
	var yaw := atan2(normal.x, normal.z)
	var mi := _quad_mesh(_decor_root, "Graffiti", pos + normal * 0.035, size, mat, yaw)
	mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF


# ===========================================================================
# Colliders
# ===========================================================================
func _build_colliders() -> void:
	_col_root = Node3D.new()
	_col_root.name = "Colliders"
	world.add_child(_col_root)
	# floors
	_col_box(Vector3(0.0, -0.2, 0.0), Vector3(14.6, 0.4, 14.6))
	_col_box(Vector3(-10.5, -0.2, 3.25), Vector3(7.4, 0.4, 6.0))
	_col_box(Vector3(-10.5, -0.2, -3.75), Vector3(7.4, 0.4, 6.9))
	_col_box(Vector3(10.25, -0.2, -0.75), Vector3(6.9, 0.4, 8.0))
	_col_box(Vector3(0.0, -0.2, 15.0), Vector3(4.6, 0.4, 16.2))
	_col_box(Vector3(-2.0, -0.2, 36.0), Vector3(10.4, 0.4, 26.4))
	_col_box(Vector3(-10.0, -0.2, 39.5), Vector3(6.4, 0.4, 7.4))

	# concourse walls
	_col_box(Vector3(0.0, 2.8, -7.17), Vector3(14.6, 5.6, 0.34))
	_col_box(Vector3(-4.65, 2.8, 7.17), Vector3(5.3, 5.6, 0.34))
	_col_box(Vector3(4.65, 2.8, 7.17), Vector3(5.3, 5.6, 0.34))
	_col_box(Vector3(-7.17, 2.8, 5.75), Vector3(0.34, 5.6, 3.1))
	_col_box(Vector3(-7.17, 2.8, -0.4), Vector3(0.34, 5.6, 5.2))
	_col_box(Vector3(-7.17, 2.8, -6.15), Vector3(0.34, 5.6, 2.3))
	_col_box(Vector3(7.17, 2.8, 3.75), Vector3(0.34, 5.6, 7.1))
	_col_box(Vector3(7.17, 2.8, -4.55), Vector3(0.34, 5.6, 5.5))
	for pxz in [Vector2(-3.9, -2.2), Vector2(3.9, -2.2), Vector2(-3.9, 2.4), Vector2(3.9, 2.4)]:
		_col_box(Vector3(pxz.x, 2.4, pxz.y), Vector3(0.96, 4.8, 0.96))
	# concourse furniture
	_col_box(Vector3(-4.9, 0.85, -4.8), Vector3(1.55, 1.7, 0.9))
	_col_box(Vector3(5.35, 0.5, -5.45), Vector3(1.8, 1.0, 1.15))
	_col_box(Vector3(-5.95, 0.45, -5.95), Vector3(1.9, 0.9, 1.2))
	_col_box(Vector3(-4.55, 0.6, 5.55), Vector3(3.0, 1.2, 1.15))
	_col_box(Vector3(4.55, 0.6, 5.55), Vector3(3.0, 1.2, 1.15))

	# signal room
	_col_box(Vector3(-14.17, 1.8, 3.25), Vector3(0.34, 3.6, 6.2))
	_col_box(Vector3(-10.5, 1.8, 0.33), Vector3(7.4, 3.6, 0.34))
	_col_box(Vector3(-10.5, 1.8, 6.17), Vector3(7.4, 3.6, 0.34))
	_col_box(Vector3(-10.8, 0.55, 1.25), Vector3(5.05, 1.1, 1.15))
	_col_box(Vector3(-12.3, 0.6, 5.65), Vector3(3.1, 1.2, 0.55))
	_col_box(Vector3(-13.8, 0.55, 1.75), Vector3(0.45, 1.1, 1.6))

	# pharmacy
	_col_box(Vector3(-14.17, 1.7, -3.75), Vector3(0.34, 3.4, 6.9))
	_col_box(Vector3(-10.5, 1.7, -7.17), Vector3(7.4, 3.4, 0.34))
	_col_box(Vector3(-10.5, 1.7, -0.33), Vector3(7.4, 3.4, 0.34))
	_col_box(Vector3(-12.72, 0.55, -5.62), Vector3(2.05, 1.1, 0.95))
	_col_box(Vector3(-11.7, 0.35, -1.22), Vector3(2.55, 0.7, 0.95))
	_col_box(Vector3(-13.7, 0.75, -3.85), Vector3(0.55, 1.5, 5.5))
	_col_box(Vector3(-7.8, 0.4, -0.98), Vector3(0.85, 0.8, 0.7))

	# power room
	_col_box(Vector3(13.67, 2.0, -0.75), Vector3(0.34, 4.0, 8.0))
	_col_box(Vector3(10.25, 2.0, -4.67), Vector3(6.9, 4.0, 0.34))
	_col_box(Vector3(10.25, 2.0, 3.17), Vector3(6.9, 4.0, 0.34))
	_col_box(Vector3(10.35, 0.8, 2.45), Vector3(2.58, 1.6, 1.1))
	_col_box(Vector3(9.0, 0.72, -3.58), Vector3(2.45, 1.44, 1.28))
	_col_box(Vector3(11.55, 0.48, -4.12), Vector3(2.75, 0.96, 0.7))

	# corridor walls
	_col_box(Vector3(-2.17, 2.0, 15.0), Vector3(0.34, 4.0, 16.3))
	_col_box(Vector3(2.17, 2.0, 15.0), Vector3(0.34, 4.0, 16.3))

	# platform perimeter
	_col_box(Vector3(-7.17, 2.6, 30.9), Vector3(0.34, 5.2, 16.2))
	_col_box(Vector3(-7.17, 2.6, 45.1), Vector3(0.34, 5.2, 8.2))
	_col_box(Vector3(-4.65, 2.6, 23.17), Vector3(5.3, 5.2, 0.34))
	_col_box(Vector3(4.65, 2.6, 23.17), Vector3(5.3, 5.2, 0.34))
	_col_box(Vector3(0.5, 2.6, 49.17), Vector3(16.0, 5.2, 0.34))
	_col_box(Vector3(3.08, 1.6, 36.0), Vector3(0.16, 3.2, 26.4))
	# relay room
	_col_box(Vector3(-13.17, 1.8, 39.5), Vector3(0.34, 3.6, 7.6))
	_col_box(Vector3(-10.0, 1.8, 35.83), Vector3(6.8, 3.6, 0.34))
	_col_box(Vector3(-10.0, 1.8, 43.17), Vector3(6.8, 3.6, 0.34))
	# platform columns / furniture
	for p in [Vector2(-2.6, 28.5), Vector2(0.8, 28.5), Vector2(-2.6, 36.0), Vector2(0.8, 36.0), Vector2(-2.6, 43.5), Vector2(0.8, 43.5)]:
		_col_box(Vector3(p.x, 2.2, p.y), Vector3(0.88, 4.4, 0.88))
	_col_box(Vector3(-6.39, 0.6, 26.6), Vector3(0.72, 1.2, 2.6))
	_col_box(Vector3(-6.39, 0.6, 46.2), Vector3(0.72, 1.2, 2.5))
	_col_box(Vector3(-6.38, 1.15, 34.0), Vector3(0.98, 2.3, 1.38))
	_col_box(Vector3(-5.85, 1.1, 23.6), Vector3(1.08, 2.2, 0.75))
	_col_box(Vector3(-12.36, 0.55, 39.5), Vector3(1.05, 1.1, 3.3))
	_col_box(Vector3(-10.75, 1.2, 36.62), Vector3(3.8, 2.4, 0.8))
	_col_box(Vector3(-10.75, 1.2, 42.38), Vector3(3.8, 2.4, 0.8))
	_col_box(Vector3(2.45, 0.53, 31.8), Vector3(0.68, 1.06, 0.48))


func _col_box(center: Vector3, size: Vector3) -> void:
	var body := StaticBody3D.new()
	body.collision_layer = 1
	body.collision_mask = 0
	body.position = center
	var cs := CollisionShape3D.new()
	var sh := BoxShape3D.new()
	sh.size = size
	cs.shape = sh
	body.add_child(cs)
	_col_root.add_child(body)


# ===========================================================================
# Player, actors
# ===========================================================================
func _build_player_actors() -> void:
	player = PLAYER_SCRIPT.new()
	player.name = "Player"
	add_child(player)
	player.teleport(SPAWN_POS, 0.0, -2.0)
	player.prompt_changed.connect(_on_player_prompt_changed)
	player.interact_requested.connect(_on_interact_requested)
	player.flashlight_toggled.connect(_on_flashlight_toggled)
	player.set_process(true)

	echo_actor = ECHO_SCRIPT.new()
	echo_actor.name = "EchoActor"
	add_child(echo_actor)
	echo_actor.footstep.connect(_on_echo_footstep)

	companion = COMPANION_SCRIPT.new()
	companion.name = "Xiaoman"
	add_child(companion)


# ===========================================================================
# Lights
# ===========================================================================
func _add_light(name: String, pos: Vector3, color: Color, off_energy: float, on_energy: float, light_range: float, flicker: float = 0.0, shadows: bool = false, speed: float = 1.0) -> void:
	var l := OmniLight3D.new()
	l.name = name
	l.light_color = color
	l.light_energy = off_energy
	l.omni_range = light_range
	l.omni_attenuation = 1.0
	l.shadow_enabled = shadows
	l.light_volumetric_fog_energy = 1.25
	l.light_specular = 0.8
	l.position = pos
	world.add_child(l)
	_lights.append({"name": name, "node": l, "off": off_energy, "on": on_energy, "flicker": flicker, "phase": float(_lights.size()) * 1.73, "speed": speed})


func _build_lights() -> void:
	# signal room
	_add_light("SignalEmergency", Vector3(-10.8, 2.75, 3.4), Color("#ff9b54"), 1.65, 0.0, 7.8, 0.08)
	_add_light("SignalMonitors", Vector3(-10.7, 1.55, 2.0), Color("#68cfc9"), 0.75, 0.35, 4.0, 0.04)
	_add_light("SignalDeskLamp", Vector3(-9.6, 1.65, 1.55), Color("#ffd3a2"), 1.25, 0.6, 3.2)
	_add_light("SignalMain", Vector3(-10.6, 3.0, 3.55), Color("#c7f3e6"), 0.0, 2.35, 8.6, 0.18, true)
	# pharmacy
	_add_light("PharmEmergency", Vector3(-11.8, 2.35, -4.0), Color("#ff9d58"), 0.58, 0.0, 5.8, 0.1)
	_add_light("PharmMain", Vector3(-10.5, 2.9, -3.45), Color("#c6f3e9"), 0.0, 2.1, 8.0, 0.12)
	_add_light("PharmCabinetGlow", Vector3(-10.45, 2.35, -6.15), Color("#86e6a8"), 0.15, 0.9, 2.2)
	# power room
	_add_light("PowerHazard", Vector3(12.45, 2.65, -0.8), Color("#ff9d4b"), 1.75, 0.0, 7.2, 0.16)
	_add_light("PowerMain", Vector3(10.4, 3.5, -1.5), Color("#c7f2e6"), 0.0, 2.45, 8.8, 0.2, true)
	_add_light("PowerBench", Vector3(11.4, 3.3, 1.0), Color("#ffd1a1"), 0.0, 1.45, 6.2, 0.08)
	_add_light("PowerGeneratorLed", Vector3(9.65, 1.55, -2.2), Color("#ff6940"), 0.45, 0.25, 2.7, 0.3)
	# concourse
	_add_light("HallNorthEmergency", Vector3(-4.6, 3.6, -5.5), Color("#ff5738"), 2.25, 0.0, 10.0, 0.28, true)
	_add_light("HallSouthEmergency", Vector3(4.6, 3.5, 4.7), Color("#ff9f56"), 1.8, 0.0, 9.5, 0.12)
	_add_light("HallToolGlow", Vector3(4.7, 2.9, -4.65), Color("#ffd2a1"), 2.1, 0.55, 6.5, 0.05)
	_add_light("HallCenterDim", Vector3(-1.2, 4.2, 0.5), Color("#6ac5bf"), 1.15, 0.0, 11.5, 0.04)
	_add_light("HallMainA", Vector3(-1.6, 4.75, -4.8), Color("#c7f4e7"), 0.0, 3.0, 11.0, 0.2, true)
	_add_light("HallMainB", Vector3(1.5, 4.75, -1.2), Color("#ffe1b6"), 0.0, 2.65, 10.5, 0.05)
	_add_light("HallMainC", Vector3(-1.6, 4.75, 2.2), Color("#c7f4e7"), 0.0, 2.95, 11.0, 0.22)
	_add_light("HallMainD", Vector3(1.5, 4.75, 5.0), Color("#ffe1b6"), 0.0, 2.5, 10.0, 0.06)
	_add_light("HallSignGlow", Vector3(0.0, 3.55, -6.05), Color("#ffb264"), 0.65, 1.05, 5.4)
	# corridor
	_add_light("CorridorEmergencyA", Vector3(0, 2.5, 8.9), Color("#ff9a52"), 1.35, 0.0, 6.8, 0.1)
	_add_light("CorridorEmergencyB", Vector3(0, 2.45, 15.2), Color("#ff7a3b"), 0.85, 0.0, 8.0, 0.28)
	_add_light("CorridorMainA", Vector3(0, 2.85, 8.5), Color("#ffe4bd"), 0.0, 1.8, 7.2, 0.28)
	_add_light("CorridorMainB", Vector3(0, 2.85, 14.8), Color("#c8f5e9"), 0.0, 1.75, 7.1, 0.34)
	_add_light("CorridorMainC", Vector3(0, 2.85, 17.6), Color("#ffb77d"), 0.0, 1.45, 7.2, 0.22)
	_add_light("CorridorMainD", Vector3(0, 2.85, 20.6), Color("#ffddb2"), 0.0, 1.8, 7.4, 0.16)
	_add_light("GateRedBeacon", Vector3(0, 2.95, 11.25), Color("#ff4a32"), 0.85, 0.25, 3.3, 0.35)
	# platform & relay
	_add_light("PlatformEntry", Vector3(-1.0, 4.1, 25.8), Color("#c6f3e8"), 0.0, 2.1, 9.4, 0.22, true)
	_add_light("PlatformMidA", Vector3(-2.8, 4.0, 30.8), Color("#ffe0b5"), 0.0, 2.45, 10.5, 0.05)
	_add_light("PlatformMidB", Vector3(-0.2, 4.1, 36.2), Color("#c3f1e7"), 0.0, 2.25, 10.5, 0.16)
	_add_light("PlatformDoorWarm", Vector3(2.35, 2.95, 30.0), Color("#ffb066"), 0.0, 2.2, 6.2, 0.04)
	_add_light("PlatformRelayDoor", Vector3(-5.55, 3.15, 40.0), Color("#ffc08c"), 0.0, 1.6, 6.6, 0.06)
	_add_light("PlatformSouth", Vector3(-3.6, 4.1, 42.5), Color("#ffe0b6"), 0.0, 2.15, 10.0, 0.09)
	_add_light("PlatformFar", Vector3(-0.9, 4.1, 46.2), Color("#c5f0e7"), 0.0, 1.85, 9.5, 0.26)
	_add_light("TrainInteriorWarm", Vector3(4.08, 2.38, 30.0), Color("#ffb66c"), 0.0, 1.1, 4.2, 0.02)
	_add_light("RelayMain", Vector3(-10.0, 2.95, 39.5), Color("#c5f2e8"), 0.0, 2.2, 7.8, 0.18, true)
	_add_light("RelayMonitor", Vector3(-11.6, 2.25, 39.5), Color("#66d3cd"), 0.0, 1.4, 5.8, 0.1)
	# emergency red wash used only during the chase
	for p in [Vector3(-1.8, 3.25, 38.2), Vector3(1.2, 2.7, 30.8), Vector3(-4.6, 2.6, 34.6)]:
		var cl := OmniLight3D.new()
		cl.light_color = Color("#ff3a1e")
		cl.light_energy = 0.0
		cl.omni_range = 11.5
		cl.omni_attenuation = 1.25
		cl.light_volumetric_fog_energy = 1.4
		cl.position = p
		world.add_child(cl)
		_chase_lights.append(cl)


func _update_lights(delta: float) -> void:
	var t := Time.get_ticks_msec() / 1000.0
	var powered := bool(flags.get("power_on", false))
	for e in _lights:
		var node: OmniLight3D = e["node"]
		var base: float = float(e["on"]) if powered else float(e["off"])
		var flick: float = float(e["flicker"])
		if base > 0.0 and flick > 0.0:
			var ph: float = float(e["phase"])
			var sp: float = float(e["speed"])
			var n := 0.5 + 0.5 * sin(t * 11.0 * sp + ph) * sin(t * 3.7 * sp + ph * 0.7)
			var spike := 0.0
			if sin(t * 1.9 * sp + ph * 2.3) > 0.86:
				spike = 0.25 + 0.25 * absf(sin(t * 37.0 + ph))
			base *= 1.0 - flick * (0.55 * n + spike)
		node.light_energy = maxf(0.0, base)
	var chase_target := 1.0 if (bool(flags.get("chase_active", false)) and phase == "playing") else 0.0
	_chase_light_cur = move_toward(_chase_light_cur, chase_target, delta * 1.6)
	for i in _chase_lights.size():
		var cl: OmniLight3D = _chase_lights[i]
		var pulse := 0.86 + 0.14 * sin(t * (7.0 + i * 1.3) + i)
		cl.light_energy = _chase_light_cur * (2.6 if i == 0 else 2.0) * pulse


func _update_heartbeat() -> void:
	if _heartbeat == null:
		return
	var target_db := -50.0
	if phase == "playing" and bool(flags.get("chase_active", false)):
		var d := player.global_position.distance_to(echo_actor.global_position) if echo_actor.visible else 20.0
		var k := clampf(1.0 - d / 10.0, 0.0, 1.0)
		target_db = lerpf(-25.0, -4.0, k * k)
	elif _scare_fx_time > 0.0:
		target_db = -5.0
	_heartbeat.volume_db = lerpf(_heartbeat.volume_db, target_db, 0.08)


# ===========================================================================
# Audio
# ===========================================================================
func _stream(name: String) -> AudioStream:
	if not _audio_cache.has(name):
		_audio_cache[name] = load("res://assets/audio/" + name)
	return _audio_cache[name]


func _make_loop_player(name: String, file: String, db: float = -4.0) -> AudioStreamPlayer:
	var p := AudioStreamPlayer.new()
	p.name = name
	p.stream = _stream(file)
	p.volume_db = db
	add_child(p)
	p.finished.connect(_on_loop_finished.bind(p))
	return p


func _on_loop_finished(p: AudioStreamPlayer) -> void:
	if p.has_meta("loop") and bool(p.get_meta("loop")):
		p.play()


func _play_loop(p: AudioStreamPlayer, file: String = "", db: float = -4.0, loop: bool = true) -> void:
	if p == null:
		return
	if file != "":
		p.stream = _stream(file)
	p.volume_db = db
	p.set_meta("loop", loop)
	if not p.playing:
		p.play()


func _stop_player(p: AudioStreamPlayer) -> void:
	if p:
		p.set_meta("loop", false)
		p.stop()


func _build_audio() -> void:
	_music = AudioStreamPlayer.new()
	_music.name = "Music"
	add_child(_music)
	_music.finished.connect(_on_loop_finished.bind(_music))
	_amb_b1 = _make_loop_player("AmbB1", "ambient_b1.wav", -60.0)
	_amb_electric = _make_loop_player("AmbElectric", "ambient_electric.wav", -60.0)
	_amb_b2 = _make_loop_player("AmbB2", "ambient_b2.wav", -60.0)
	_heartbeat = _make_loop_player("Heartbeat", "heartbeat_loop.wav", -50.0)
	_alarm = _make_loop_player("Alarm", "alarm_loop.wav", -50.0)
	_chase_music = _make_loop_player("ChaseMusic", "chase_theme.wav", -50.0)
	_wind = _make_loop_player("Wind", "ambient_b2.wav", -50.0)


func _play_music(file: String, db: float = -4.0, loop: bool = true) -> void:
	_current_music = file
	_music.stream = _stream(file)
	_music.volume_db = db
	_music.set_meta("loop", loop)
	_music.play()


func _stop_all_audio_loops() -> void:
	for p in [_music, _amb_b1, _amb_electric, _amb_b2, _heartbeat, _alarm, _chase_music, _wind]:
		_stop_player(p)
	_current_music = ""


func _play_title_audio() -> void:
	_stop_all_audio_loops()
	_play_music("title_theme.wav", -4.5, true)


func _audio_intro_to_game() -> void:
	var tw := create_tween()
	tw.tween_property(_music, "volume_db", -45.0, 0.8)
	await tw.finished
	_stop_player(_music)
	if bool(flags.get("descended", false)):
		_start_ambience_b2()
	else:
		_play_loop(_amb_b1, "ambient_b1.wav", -6.0, true)
		if bool(flags.get("power_on", false)):
			_play_loop(_amb_electric, "ambient_electric.wav", -15.0, true)


func _start_ambience_b2() -> void:
	_play_loop(_amb_b2, "ambient_b2.wav", -3.0, true)
	_play_loop(_amb_electric, "ambient_electric.wav", -16.0, true)
	var tw := create_tween()
	tw.tween_property(_amb_b1, "volume_db", -45.0, 1.2)
	await tw.finished
	_stop_player(_amb_b1)


func _power_on_audio() -> void:
	_play_loop(_amb_b1, "ambient_b1.wav", -8.0, true)
	_play_loop(_amb_electric, "ambient_electric.wav", -10.0, true)


func _start_chase_audio() -> void:
	_stop_player(_amb_b1)
	_stop_player(_amb_electric)
	_stop_player(_amb_b2)
	_play_loop(_chase_music, "chase_theme.wav", -3.0, true)
	_play_loop(_alarm, "alarm_loop.wav", -12.0, true)
	_play_loop(_heartbeat, "heartbeat_loop.wav", -22.0, true)


func _stop_chase_audio() -> void:
	_stop_player(_chase_music)
	_stop_player(_alarm)
	_stop_player(_heartbeat)


func _restore_platform_audio() -> void:
	_stop_chase_audio()
	_play_loop(_amb_b2, "ambient_b2.wav", -3.0, true)
	_play_loop(_amb_electric, "ambient_electric.wav", -16.0, true)


func _play_sfx(name: String, db: float = 0.0, pitch: float = 1.0) -> void:
	var stream := _stream(name)
	if stream == null:
		push_warning("Missing sound: " + name)
		return
	var p := AudioStreamPlayer.new()
	p.stream = stream
	p.volume_db = db
	p.pitch_scale = pitch
	add_child(p)
	p.play()
	p.finished.connect(p.queue_free)


func _on_ui_sound(name: String) -> void:
	if name == "radio_squelch":
		_play_sfx("radio_squelch_%d.wav" % (randi() % 3 + 1), -10.0, randf_range(0.92, 1.08))
		return
	if name == "text_blip" or name == "text_blip_radio":
		var now := Time.get_ticks_msec()
		if now < _next_blip_ms:
			return
		_next_blip_ms = now + (78 if name == "text_blip_radio" else 52)
		_play_sfx("text_blip.wav", -17.0 if name == "text_blip_radio" else -20.0, 0.72 if name == "text_blip_radio" else 1.0)
		return
	if name == "keypad_press":
		_play_sfx(name + ".wav", -6.0)
		return
	if name == "ui_back":
		_play_sfx("ui_click.wav", -6.0, 0.78)
		return
	_play_sfx(name + ".wav", -1.0)


func _on_echo_footstep() -> void:
	if not echo_actor.visible:
		return
	var d := player.global_position.distance_to(echo_actor.global_position)
	var db := clampf(lerpf(-14.0, -1.0, 1.0 - d / 14.0), -18.0, -1.0)
	_play_sfx("echo_step_%d.wav" % (randi() % 3 + 1), db, randf_range(0.9, 1.05))


# ===========================================================================
# UI setup & simple handlers
# ===========================================================================
func _init_ui_and_connect() -> void:
	ui = UI_SCRIPT.new()
	ui.name = "UI"
	add_child(ui)
	ui.start_requested.connect(_on_start_requested)
	ui.quit_requested.connect(_on_quit_requested)
	ui.sound_requested.connect(_on_ui_sound)
	ui.settings_changed.connect(_on_settings_changed)
	ui.note_closed.connect(_on_note_closed_signal)
	ui.pause_resume.connect(_resume_from_pause)
	ui.pause_journal.connect(_on_pause_journal)
	ui.pause_title.connect(_on_pause_title)
	ui.pause_quit.connect(_on_quit_requested)
	ui.journal_closed.connect(_close_journal)
	ui.journal_note_requested.connect(_on_journal_note_requested)
	ui.ending_restart.connect(_on_ending_restart)
	ui.ending_title.connect(_on_ending_title)
	ui.puzzle_closed.connect(_on_puzzle_closed)
	ui.puzzle_solved.connect(_on_puzzle_solved)
	ui.dialogue.choice_made.connect(_on_dialogue_choice)
	ui.intro_root.gui_input.connect(_on_intro_gui_input)
	ui.apply_settings_values(_settings_volume, _settings_sens, _settings_fullscreen)
	ui.set_archive(endings_unlocked)


func _on_intro_gui_input(event: InputEvent) -> void:
	if event is InputEventMouseButton and (event as InputEventMouseButton).pressed and (event as InputEventMouseButton).button_index == MOUSE_BUTTON_LEFT:
		_skip_intro = true


func _on_settings_changed(volume: float, sens_scale: float, fullscreen: bool) -> void:
	_settings_volume = clampf(volume, 0.0, 1.0)
	_settings_sens = clampf(sens_scale, 0.35, 1.8)
	_settings_fullscreen = fullscreen
	_apply_settings(false)
	_save_meta()


func _apply_settings(apply_window: bool = true) -> void:
	var vol_db := -80.0 if _settings_volume <= 0.001 else linear_to_db(_settings_volume)
	AudioServer.set_bus_volume_db(0, vol_db)
	if player:
		player.set_sensitivity(BASE_SENS * _settings_sens)
	if apply_window and DisplayServer.get_name() != "headless":
		DisplayServer.window_set_mode(DisplayServer.WINDOW_MODE_FULLSCREEN if _settings_fullscreen else DisplayServer.WINDOW_MODE_WINDOWED)


func _load_meta() -> void:
	var cfg := ConfigFile.new()
	if cfg.load(SAVE_PATH) == OK:
		for id in StoryData.ARCHIVE_ORDER:
			if bool(cfg.get_value("archive", id, false)):
				endings_unlocked[id] = true
		_settings_volume = float(cfg.get_value("settings", "volume", 0.8))
		_settings_sens = float(cfg.get_value("settings", "sens", 1.0))
		_settings_fullscreen = bool(cfg.get_value("settings", "fullscreen", false))
	_apply_settings(false)


func _save_meta() -> void:
	var cfg := ConfigFile.new()
	for id in endings_unlocked.keys():
		cfg.set_value("archive", id, bool(endings_unlocked[id]))
	cfg.set_value("settings", "volume", _settings_volume)
	cfg.set_value("settings", "sens", _settings_sens)
	cfg.set_value("settings", "fullscreen", _settings_fullscreen)
	cfg.save(SAVE_PATH)


func _on_player_prompt_changed(text: String, enabled: bool) -> void:
	if phase == "playing":
		ui.set_prompt_text(text if (text == "" or enabled) else ("· " + text))
	else:
		ui.set_prompt_text("")


func _on_flashlight_toggled(on: bool) -> void:
	_play_sfx("flashlight_click.wav", -4.0)


func _on_quit_requested() -> void:
	get_tree().quit()


func _on_puzzle_closed() -> void:
	if phase == "modal":
		_resume_play()


func _unhandled_input(event: InputEvent) -> void:
	if event is InputEventMouseButton and (event as InputEventMouseButton).pressed and phase == "playing":
		if Input.mouse_mode != Input.MOUSE_MODE_CAPTURED:
			Input.mouse_mode = Input.MOUSE_MODE_CAPTURED
	if not (event is InputEventKey):
		return
	var ke := event as InputEventKey
	if not ke.pressed or ke.echo:
		return
	if phase == "intro" and ke.keycode == KEY_E:
		_skip_intro = true
		get_viewport().set_input_as_handled()
		return
	if ke.keycode == KEY_ESCAPE:
		if phase == "playing":
			_open_pause()
			get_viewport().set_input_as_handled()
		elif phase == "paused":
			_resume_from_pause()
			get_viewport().set_input_as_handled()
	elif ke.keycode == KEY_TAB:
		if phase == "playing":
			_open_journal(false)
			get_viewport().set_input_as_handled()
		elif phase == "journal":
			_close_journal()
			get_viewport().set_input_as_handled()


# ===========================================================================
# Pause / journal
# ===========================================================================
func _open_pause() -> void:
	if phase != "playing":
		return
	phase = "paused"
	_enter_ui_mode()
	ui.show_pause(true)
	_play_sfx("ui_click.wav", -6.0)
	_set_gameplay_audio_paused(true)


func _resume_from_pause() -> void:
	if phase != "paused":
		return
	ui.show_pause(false)
	_set_gameplay_audio_paused(false)
	_resume_play()


func _set_gameplay_audio_paused(paused: bool) -> void:
	for p in [_amb_b1, _amb_electric, _amb_b2, _chase_music, _alarm, _heartbeat]:
		if p:
			p.stream_paused = paused


func _on_pause_journal() -> void:
	if phase != "paused":
		return
	_open_journal(true)


func _on_pause_title() -> void:
	if phase != "paused":
		return
	ui.show_pause(false)
	_set_gameplay_audio_paused(false)
	_show_title_screen()


func _journal_data() -> Dictionary:
	var status: Array = []
	status.append("位置：" + _location_name(player.global_position))
	var mm := int(time_left) / 60
	var ss := int(time_left) % 60
	status.append("距净化协议：%02d:%02d" % [mm, ss])
	var comp := "无"
	if bool(flags.get("xiaoman_following", false)) and bool(flags.get("xiaoman_saved", false)):
		comp = "小满 · 同行中"
	elif bool(flags.get("xiaoman_saved", false)) and bool(flags.get("xiaoman_left", false)):
		comp = "小满 · 留在药房"
	elif bool(flags.get("met_xiaoman", false)):
		comp = "小满 · 尚未安定"
	status.append("同行者：" + comp)
	status.append("真相：" + ("已上传 / 可广播" if bool(flags.get("truth_unlocked", false)) else ("已听到录音" if bool(flags.get("heard_yao", false)) else "尚未触及")))
	status.append("读数：%d / %d 份记录" % [notes_read.size(), StoryData.TOTAL_NOTES])
	var note_list: Array = []
	for id in StoryData.NOTE_ORDER:
		var data: Dictionary = StoryData.NOTES[id]
		note_list.append({"id": id, "title": data["title"], "tag": data["tag"], "read": notes_read.has(id)})
	return {
		"objective": _objective_main(),
		"optional": _objective_optional(),
		"status": status,
		"notes": note_list,
	}


func _open_journal(from_pause: bool) -> void:
	if phase != "playing" and not (phase == "paused" and from_pause):
		return
	_journal_from_pause = from_pause
	if from_pause:
		ui.show_pause(false)
	else:
		_enter_ui_mode()
	phase = "journal"
	ui.show_journal(_journal_data())
	_play_sfx("ui_click.wav", -7.0)


func _close_journal() -> void:
	if phase != "journal":
		return
	ui.hide_journal_only()
	if _journal_from_pause:
		phase = "paused"
		ui.show_pause(true)
	else:
		_resume_play()


func _on_journal_note_requested(id: String) -> void:
	if phase != "journal":
		return
	ui.hide_journal_only()
	await _read_note(id, "journal")
	if _ending_shown:
		return
	phase = "journal"
	ui.show_journal(_journal_data())


# ===========================================================================
# Game start / reset
# ===========================================================================
func _default_flags() -> Dictionary:
	return {
		"radio_contacted": false, "fuse_taken": false, "power_on": false, "gate_unlocked": false,
		"gate_open": false, "descended": false, "platform_sighted": false, "relay_entered": false,
		"relay_done": false, "truth_unlocked": false, "heard_yao": false, "met_xiaoman": false,
		"cabinet_opened": false, "xiaoman_saved": false, "xiaoman_following": false, "xiaoman_left": false,
		"promised": false, "departure_code_ok": false, "chase_active": false, "boarded": false,
		"xiaoman_with_you": false, "truth_broadcast": false,
	}


func _reset_progress_and_world() -> void:
	flags = _default_flags()
	inventory.clear()
	notes_read.clear()
	trust_zhou = 0
	xiaoman_trust = 0
	time_left = StoryData.TIMER_START_SECONDS
	_final_choice = ""
	_last_ending = ""
	_ending_shown = false
	_retry_available = false
	_has_checkpoint = false
	_dying = false
	_starting = false
	_last_location = ""
	_note_ctx = "play"
	_journal_from_pause = false
	_yao_thought_done = false
	_skip_intro = false
	_chase_grace = 0.0
	_echo_release = 0.0
	_echo_entered_room = false
	_scare_fx_time = 0.0
	_scare_fx_total = 0.0
	_scare_fx_reset()
	# actors
	echo_actor.hide_echo()
	echo_actor.reset_pose()
	companion.stop_follow()
	companion.hide_actor()
	companion.set_sick(false)
	companion.crumbs.clear()
	companion.follow_paused = true
	# gate & train door
	_gate_root.position.y = 0.0
	_gate_root.visible = true
	_gate_body.collision_layer = 1
	_train_door_node.position.z = 0.0
	_train_door_open = false
	_fuse_mesh.visible = true
	if _departure_screen_mat:
		_departure_screen_mat.emission_energy_multiplier = 0.35
	if _fuse_light:
		_fuse_light.light_energy = 1.0
	# ui
	if ui:
		ui.dialogue.close_now()
		ui.puzzle.close()
		ui.note_root.visible = false
		ui.ending_root.visible = false
		ui.finale_root.visible = false
		ui.pause_root.visible = false
		ui.journal_root.visible = false
		ui.settings_root.visible = false
		ui.archive_root.visible = false
		ui.show_intro(false)
		ui.show_title(false)
		ui.show_hud(false)
		ui.set_fade(0.0)
		ui.set_prompt_text("")
		ui.set_post_fx({"danger": 0.0, "distortion": 0.0, "flash": 0.0, "darkness": 0.0, "grain_strength": 0.065, "vignette_strength": 0.56, "saturation": 0.93})
	_apply_power_visuals(false)
	_rebuild_interactables()
	_update_lights(0.016)


func _apply_power_visuals(on: bool) -> void:
	if _environment:
		_environment.ambient_light_energy = 0.34 if on else 0.2
		_environment.volumetric_fog_density = 0.015 if on else 0.021
		_environment.fog_light_energy = 0.8 if on else 0.55
		_environment.adjustment_contrast = 1.04 if on else 1.07


func _show_title_screen() -> void:
	phase = "menu"
	Input.mouse_mode = Input.MOUSE_MODE_VISIBLE
	player.set_active(false)
	player.teleport(SPAWN_POS, 0.0, -2.0)
	_stop_all_audio_loops()
	_play_title_audio()
	ui.show_pause(false)
	ui.hide_ending()
	ui.hide_journal_only()
	ui.note_root.visible = false
	ui.finale_root.visible = false
	ui.dialogue.close_now()
	ui.puzzle.close()
	ui.show_hud(false)
	ui.show_intro(false)
	ui.set_fade(0.0)
	ui.show_title(true)
	ui.set_archive(endings_unlocked)
	ui.set_post_fx({"danger": 0.0, "distortion": 0.0, "flash": 0.0, "darkness": 0.0, "grain_strength": 0.035, "vignette_strength": 0.5, "saturation": 0.95})


func _on_start_requested() -> void:
	if phase != "menu" or _starting:
		return
	_starting = true
	await _start_new_game()
	_starting = false


func _start_new_game() -> void:
	ui.show_title(false)
	ui.archive_root.visible = false
	ui.ending_root.visible = false
	ui.settings_root.visible = false
	_reset_progress_and_world()
	phase = "intro"
	Input.mouse_mode = Input.MOUSE_MODE_VISIBLE
	player.set_active(false)
	_skip_intro = false
	ui.show_hud(false)
	ui.set_fade(0.0)
	# music fades out, intro ambience
	var tw := create_tween()
	tw.tween_property(_music, "volume_db", -30.0, 0.7)
	_play_loop(_wind, "ambient_b2.wav", -18.0, true)
	await _fade_overlay(1.0, 0.35)
	ui.show_intro(true)
	for i in StoryData.INTRO_SLIDES.size():
		if _skip_intro:
			break
		ui.set_intro_slide(StoryData.INTRO_SLIDES[i])
		ui._intro_body.modulate = Color(1, 1, 1, 0)
		ui._intro_title.modulate = Color(1, 1, 1, 0)
		var t1 := create_tween().set_parallel(true)
		t1.tween_property(ui._intro_body, "modulate", Color(1, 1, 1, 1), 0.45)
		t1.tween_property(ui._intro_title, "modulate", Color(1, 1, 1, 1), 0.45)
		_play_sfx("ui_hover.wav", -14.0)
		await _delay(0.4)
		var waited := 0.0
		while waited < 3.25 and not _skip_intro:
			await get_tree().create_timer(0.1).timeout
			waited += 0.1
		if _skip_intro:
			break
		var t2 := create_tween().set_parallel(true)
		t2.tween_property(ui._intro_body, "modulate", Color(1, 1, 1, 0), 0.3)
		t2.tween_property(ui._intro_title, "modulate", Color(1, 1, 1, 0), 0.3)
		await _delay(0.32)
	# transition into the station
	await _fade_overlay(1.0, 0.35)
	ui.show_intro(false)
	_stop_player(_wind)
	if _music.playing:
		_stop_player(_music)
	_play_loop(_amb_b1, "ambient_b1.wav", -6.0, true)
	player.teleport(SPAWN_POS, 0.0, -2.0)
	ui.show_hud(true)
	_refresh_hud_full()
	ui.set_countdown(time_left, false)
	_resume_play()
	await _fade_overlay(0.0, 0.85)
	# small opening beat
	ui.toast("封城第 19 日 · 23:54  /  归鸿站 B1", US.C_AMBER, 3.2)


func _enter_ui_mode() -> void:
	Input.mouse_mode = Input.MOUSE_MODE_VISIBLE
	player.set_active(false)
	ui.set_prompt_text("")


func _resume_play() -> void:
	if _ending_shown:
		return
	phase = "playing"
	Input.mouse_mode = Input.MOUSE_MODE_CAPTURED
	player.set_active(true)
	ui.set_prompt_text("")
	_refresh_hud_full()


func _fade_overlay(alpha: float, duration: float) -> void:
	var tw := create_tween()
	tw.tween_method(ui.set_fade, ui._fade_rect.color.a, alpha, maxf(0.01, duration))
	await tw.finished


# ===========================================================================
# Interactables construction & state
# ===========================================================================
func _make_interactable(id: String, center: Vector3, size: Vector3, prompt: String, enabled: bool = true) -> void:
	var body := StaticBody3D.new()
	body.name = "Int_" + id
	body.collision_layer = 2 if enabled else 0
	body.collision_mask = 0
	body.position = center
	body.set_meta("interact_id", id)
	body.set_meta("prompt", prompt)
	body.set_meta("enabled", enabled)
	var cs := CollisionShape3D.new()
	var sh := BoxShape3D.new()
	sh.size = size
	cs.shape = sh
	body.add_child(cs)
	_interact_root.add_child(body)
	interactables[id] = body


func _rebuild_interactables() -> void:
	if _interact_root and is_instance_valid(_interact_root):
		world.remove_child(_interact_root)
		_interact_root.queue_free()
	_interact_root = Node3D.new()
	_interact_root.name = "Interactables"
	world.add_child(_interact_root)
	interactables.clear()
	# signal room
	_make_interactable("radio_console", Vector3(-8.64, 1.15, 1.38), Vector3(0.95, 0.55, 0.72), "查看 · 应急电台")
	_make_interactable("note_signal_log", Vector3(-11.65, 0.98, 1.55), Vector3(0.62, 0.3, 0.5), "阅读 · 值班日志")
	_make_interactable("note_missing_poster", Vector3(-13.05, 1.95, 0.78), Vector3(1.2, 1.6, 0.42), "阅读 · 寻人启事")
	_make_interactable("note_evac_signal", Vector3(-13.72, 1.95, 4.4), Vector3(0.32, 1.8, 1.4), "阅读 · 撤离通告")
	# pharmacy
	_make_interactable("pharm_whiteboard", Vector3(-7.23, 2.05, -1.75), Vector3(0.3, 1.6, 2.25), "阅读 · 临时医务点观察记录")
	_make_interactable("pharm_cabinet", Vector3(-10.45, 1.7, -6.36), Vector3(1.95, 1.95, 0.36), "检查 · 药品柜")
	_make_interactable("pharm_note", Vector3(-12.48, 1.14, -5.56), Vector3(0.58, 0.25, 0.48), "阅读 · 压在药盒下的便条")
	_make_interactable("pharm_drawing", Vector3(-10.95, 0.72, -1.32), Vector3(0.55, 0.28, 0.5), "查看 · 蜡笔画")
	_make_interactable("pharm_xiaoman", Vector3(-12.55, 1.1, -3.6), Vector3(0.95, 1.8, 0.75), "和小满说话", false)
	# concourse
	_make_interactable("fuse_pickup", Vector3(5.0, 1.16, -5.30), Vector3(0.55, 0.42, 0.48), "拾取 · 保险丝")
	_make_interactable("note_evac_hall", Vector3(6.68, 2.15, 4.2), Vector3(0.34, 2.0, 1.55), "阅读 · 最后一班撤离通告")
	_make_interactable("poster_quarantine_hall", Vector3(-4.45, 2.2, -6.66), Vector3(1.65, 2.05, 0.38), "阅读 · 净化协议公告")
	_make_interactable("hall_body", Vector3(4.95, 0.55, 1.55), Vector3(1.9, 0.62, 1.65), "检查 · 防疫人员")
	_make_interactable("hall_exit_shutter", Vector3(0, 1.5, -6.55), Vector3(3.5, 2.7, 0.36), "检查 · 出站卷帘门")
	# power room
	_make_interactable("breaker_panel", Vector3(12.72, 1.68, -0.8), Vector3(0.85, 2.15, 1.95), "操作 · 主配电柜")
	# corridor gate
	_make_interactable("gate_interact", Vector3(0, 1.4, 11.26), Vector3(3.5, 2.65, 0.3), "检查 · B2 卷帘门")
	# platform & relay room
	_make_interactable("relay_terminal", Vector3(-12.43, 1.68, 39.5), Vector3(0.9, 1.7, 2.75), "操作 · 中继终端")
	_make_interactable("relay_recorder", Vector3(-11.9, 1.28, 38.25), Vector3(0.45, 0.4, 0.58), "播放 · 磁带录音机")
	_make_interactable("departure_console", Vector3(2.45, 1.34, 31.68), Vector3(0.82, 1.15, 0.8), "操作 · 发车台")
	_make_interactable("train_door_enter", Vector3(2.94, 1.55, 30.0), Vector3(0.42, 2.4, 1.85), "检查 · 归鸿号车门")


func _set_int_prompt(id: String, prompt: String) -> void:
	if interactables.has(id):
		interactables[id].set_meta("prompt", prompt)


func _set_int_enabled(id: String, enabled: bool) -> void:
	if not interactables.has(id):
		return
	var b: StaticBody3D = interactables[id]
	b.set_meta("enabled", enabled)
	b.collision_layer = 2 if enabled else 0


func _refresh_interactable_states() -> void:
	if interactables.is_empty():
		return
	# radio
	_set_int_prompt("radio_console", "查看 · 应急电台" if not bool(flags.get("radio_contacted", false)) else "重听 · 应急电台提示")
	# fuse
	_set_int_enabled("fuse_pickup", not bool(flags.get("fuse_taken", false)))
	_fuse_mesh.visible = not bool(flags.get("fuse_taken", false))
	# breaker
	if bool(flags.get("power_on", false)):
		_set_int_prompt("breaker_panel", "检查 · 主配电柜（运行中）")
	else:
		_set_int_prompt("breaker_panel", "操作 · 主配电柜")
	# pharmacy
	if bool(flags.get("cabinet_opened", false)):
		_set_int_prompt("pharm_cabinet", "检查 · 药品柜（已打开）")
	else:
		_set_int_prompt("pharm_cabinet", "检查 · 药品柜")
	var xm_enabled := bool(flags.get("met_xiaoman", false)) and not bool(flags.get("xiaoman_following", false))
	_set_int_enabled("pharm_xiaoman", xm_enabled and not bool(flags.get("descended", false)))
	if xm_enabled:
		if not bool(flags.get("xiaoman_saved", false)) and bool(flags.get("cabinet_opened", false)) and int(inventory.get("stabilizer", 0)) > 0:
			_set_int_prompt("pharm_xiaoman", "为小满注射稳定剂")
		elif bool(flags.get("xiaoman_saved", false)) and bool(flags.get("xiaoman_left", false)):
			_set_int_prompt("pharm_xiaoman", "和小满说话 · 改变主意")
		else:
			_set_int_prompt("pharm_xiaoman", "和小满说话")
	# gate
	if bool(flags.get("descended", false)):
		_set_int_enabled("gate_interact", false)
	elif bool(flags.get("gate_open", false)):
		_set_int_enabled("gate_interact", false)
	elif bool(flags.get("power_on", false)):
		_set_int_prompt("gate_interact", "前往 · B2 站台")
		_set_int_enabled("gate_interact", true)
	else:
		_set_int_prompt("gate_interact", "检查 · B2 卷帘门")
		_set_int_enabled("gate_interact", true)
	# relay recorder
	_set_int_prompt("relay_recorder", "重听 · 林遥的录音" if bool(flags.get("heard_yao", false)) else "播放 · 磁带录音机")
	# departure console
	if bool(flags.get("departure_code_ok", false)):
		_set_int_prompt("departure_console", "检查 · 发车台（已授权）")
	elif bool(flags.get("relay_done", false)):
		_set_int_prompt("departure_console", "操作 · 发车台（输入授权码）")
	else:
		_set_int_prompt("departure_console", "操作 · 发车台")
	# train door
	if bool(flags.get("departure_code_ok", false)):
		_set_int_prompt("train_door_enter", "登上 · 归鸿号")
	elif bool(flags.get("chase_active", false)):
		_set_int_prompt("train_door_enter", "检查 · 归鸿号车门（锁闭）")
	else:
		_set_int_prompt("train_door_enter", "检查 · 归鸿号车门")


# ===========================================================================
# HUD helpers
# ===========================================================================
func _location_name(pos: Vector3) -> String:
	if pos.z > 30.0 and pos.x < -6.9:
		return "B2 · 信号中继室"
	if pos.x > 7.0:
		return "B1 · 配电室"
	if pos.x < -6.9:
		if pos.z > 0.4:
			return "B1 · 信号调度室"
		return "B1 · 临时医务点"
	if pos.z > 23.0:
		return "B2 · 站台层"
	if pos.z > 7.0:
		return "B1 · 南侧通道"
	return "B1 · 站厅"


func _inventory_chips() -> Array:
	var arr: Array = []
	if bool(flags.get("fuse_taken", false)) and not bool(flags.get("power_on", false)):
		arr.append("保险丝")
	if int(inventory.get("stabilizer", 0)) > 0:
		arr.append("稳定剂 ×1")
	if bool(flags.get("departure_code_ok", false)):
		arr.append("发车授权")
	if bool(flags.get("heard_yao", false)) or bool(notes_read.has("yao_recording")):
		arr.append("磁带 07")
	return arr


func _companion_label() -> String:
	if bool(flags.get("xiaoman_following", false)) and bool(flags.get("xiaoman_saved", false)):
		return "同行中"
	return ""


func _refresh_hud_full() -> void:
	if ui == null:
		return
	var loc := _location_name(player.global_position)
	_last_location = loc
	ui.set_location(loc)
	ui.set_objectives(_objective_main(), _objective_optional())
	ui.set_inventory(_inventory_chips(), _companion_label())
	ui.set_countdown(time_left, time_left < 600.0)
	_refresh_interactable_states()


func _objective_main() -> String:
	if not bool(flags.get("radio_contacted", false)):
		return "查看调度台上的应急电台"
	if not bool(flags.get("fuse_taken", false)):
		return "在站厅找到一枚保险丝（东北角工具车）"
	if not bool(flags.get("power_on", false)):
		return "进入配电室，把保险丝装进主配电柜"
	if not bool(flags.get("descended", false)):
		if bool(flags.get("gate_open", false)):
			return "穿过卷帘门，下到 B2 站台"
		return "前往南侧通道，打开卷帘门下到 B2 站台"
	if not bool(flags.get("relay_done", false)):
		return "进入 B2 信号中继室，接通中继回路"
	if bool(flags.get("chase_active", false)) and not bool(flags.get("boarded", false)):
		if bool(flags.get("departure_code_ok", false)):
			return "车门已解锁 —— 登上归鸿号！"
		return "逃向归鸿号！在发车台输入授权码"
	if bool(flags.get("boarded", false)):
		return "最终抉择"
	if bool(flags.get("departure_code_ok", false)):
		return "登上归鸿号"
	return "在发车台输入授权码，登上归鸿号"


func _objective_optional() -> String:
	if not bool(flags.get("radio_contacted", false)):
		return ""
	if bool(flags.get("met_xiaoman", false)) and not bool(flags.get("xiaoman_saved", false)) and not bool(flags.get("descended", false)):
		return "可选 · 用白板上的取药码打开药柜，为小满找稳定剂"
	if bool(flags.get("xiaoman_saved", false)) and not bool(flags.get("xiaoman_following", false)) and not bool(flags.get("descended", false)):
		return "可选 · 回药房看看小满，决定是否带她同行"
	if bool(flags.get("descended", false)) and not bool(flags.get("relay_entered", false)):
		return "可选 · 先找到信号中继室 B2-01"
	if bool(flags.get("relay_entered", false)) and not bool(flags.get("relay_done", false)) and not bool(flags.get("heard_yao", false)):
		return "可选 · 听一听中继台上的录音"
	return ""


# ===========================================================================
# UI flows: notes & dialogue primitives
# ===========================================================================
func _play_dialogue(lines: Array) -> String:
	phase = "dialogue"
	_enter_ui_mode()
	var result: String = await ui.dialogue.run(lines)
	ui.set_prompt_text("")
	return result


func _resume_play_after_dialogue() -> void:
	_resume_play()


func _read_note(id: String, ctx: String = "play") -> void:
	# ctx: "play" or "journal"
	var first := not notes_read.has(id)
	notes_read[id] = true
	if id == "yao_recording":
		flags["heard_yao"] = true
		_play_sfx("tape_click.wav", -5.0)
	if ctx == "play":
		phase = "modal"
		_enter_ui_mode()
	else:
		phase = "modal"
		_enter_ui_mode()
	_note_ctx = ctx
	ui.show_note(id)
	_refresh_hud_full()
	if first and ctx == "play":
		ui.toast("新记录 · " + String(StoryData.note(id)["title"]), US.C_AMBER, 2.4)
	await ui.note_closed
	if _ending_shown:
		return
	if ctx == "journal":
		return
	# reading a moving recording triggers a short inner monologue once
	if id == "yao_recording" and not _yao_thought_done:
		_yao_thought_done = true
		await _play_dialogue([
			{"speaker": "林栖", "text": "……遥遥。"},
			{"speaker": "林栖", "text": "「把灯点亮。」……好。我答应你。"},
		])
	_resume_play()


func _on_note_closed_signal() -> void:
	# The awaiting _read_note coroutine handles the actual flow.
	pass


func _on_dialogue_choice(id: String) -> void:
	match id:
		"trust_zhou":
			trust_zhou += 1
		"wary_zhou":
			trust_zhou -= 1
		"promise_xiaoman":
			xiaoman_trust += 2
			flags["promised"] = true
		"ask_mother":
			xiaoman_trust += 1
		"hush_xiaoman":
			pass
		"inject_xiaoman":
			_apply_injection()
		"keep_stabilizer":
			pass
		"follow_xiaoman":
			_set_xiaoman_following()
		"leave_xiaoman":
			flags["xiaoman_left"] = true
			flags["xiaoman_following"] = false
			companion.stop_follow()
			_refresh_interactable_states()
		"descend_confirm":
			pass
		"leave_now", "broadcast_leave", "give_seat":
			_final_choice = id


func _apply_injection() -> void:
	if bool(flags.get("xiaoman_saved", false)):
		return
	if int(inventory.get("stabilizer", 0)) <= 0:
		return
	inventory["stabilizer"] = int(inventory.get("stabilizer", 0)) - 1
	if int(inventory["stabilizer"]) <= 0:
		inventory.erase("stabilizer")
	flags["xiaoman_saved"] = true
	flags["xiaoman_left"] = not bool(flags.get("xiaoman_following", false))
	xiaoman_trust += 2
	companion.set_sick(false)
	_play_sfx("pill_rattle.wav", -4.0)
	_refresh_interactable_states()


func _set_xiaoman_following() -> void:
	flags["xiaoman_following"] = true
	flags["xiaoman_left"] = false
	companion.follow_paused = true
	companion.start_follow(player.global_position)
	_refresh_interactable_states()


# ===========================================================================
# Interaction dispatcher
# ===========================================================================
func _on_interact_requested(id: String) -> void:
	if phase != "playing":
		return
	match id:
		"radio_console": _interact_radio()
		"note_signal_log": _read_note("signal_log")
		"note_missing_poster": _read_note("missing_poster")
		"note_evac_signal": _read_note("evac_poster")
		"pharm_whiteboard": _read_note("whiteboard")
		"pharm_note": _read_note("nurse_note")
		"pharm_drawing": _read_note("drawing")
		"note_evac_hall": _read_note("evac_poster")
		"poster_quarantine_hall": _read_note("quarantine_poster")
		"fuse_pickup": _interact_fuse()
		"pharm_cabinet": _interact_cabinet()
		"pharm_xiaoman": _interact_xiaoman()
		"breaker_panel": _interact_breaker()
		"hall_body": _interact_body()
		"hall_exit_shutter": _interact_hall_exit()
		"gate_interact": _interact_gate()
		"relay_terminal": _interact_relay_terminal()
		"relay_recorder": _read_note("yao_recording")
		"departure_console": _interact_departure()
		"train_door_enter": _interact_train_door()
		_:
			pass


func _simple_thought(text: String) -> void:
	await _play_dialogue([{"speaker": "林栖", "text": text}])
	_resume_play()


func _interact_radio() -> void:
	if bool(flags.get("radio_contacted", false)):
		await _play_dialogue([
			{"speaker": "林栖", "text": "电台还亮着。周渡说，先找保险丝，再给配电室合闸。"},
			{"speaker": "林栖", "text": "……如果他还活着的话。"},
		])
		_resume_play()
		return
	flags["radio_contacted"] = true
	_play_sfx("radio_on.wav", -3.0)
	await _play_dialogue([
		{"speaker": "广播", "text": "……沙沙……能听见吗？这里是应急频段 CH 07。"},
		{"speaker": "周渡", "text": "信号调度室，B1-03。林栖，对吗？"},
		{"speaker": "林栖", "text": "……你是谁？"},
		{"speaker": "周渡", "text": "周渡，通讯站值夜员。听好了：零点四十，归鸿站有一班撤离列车去北岸。"},
		{"speaker": "周渡", "text": "但整层楼的卷帘门、闸机、广播，全都断电了。你得先恢复应急供电。"},
		{"speaker": "周渡", "text": "配电室在站厅东侧。主配电柜少一枚保险丝——站厅东北角的工具车上应该还有。"},
		{"speaker": "林栖", "text": "（他连我工牌上的名字都知道。……我该信他吗？）"},
		{"choice": true, "speaker": "林栖", "text": "", "options": [
			{"id": "trust_zhou", "text": "「教我怎么做。」", "reply": [
				{"speaker": "周渡", "text": "先找保险丝，再合闸。等你把灯点亮，我告诉你下一步。"}]},
			{"id": "wary_zhou", "text": "「我凭什么相信你？」", "reply": [
				{"speaker": "周渡", "text": "……因为我也被困在这里。你没有别的选择，我也没有。"}]},
		]},
	])
	_resume_play()
	ui.toast("新目标 · 恢复 B1 应急供电")
	_refresh_hud_full()


func _interact_fuse() -> void:
	if bool(flags.get("fuse_taken", false)):
		return
	flags["fuse_taken"] = true
	_play_sfx("pickup.wav", -2.0)
	ui.toast("获得 · 保险丝", US.C_AMBER, 2.2)
	_refresh_interactable_states()
	_refresh_hud_full()
	await _play_dialogue([
		{"speaker": "林栖", "text": "保险丝。还是温的。"},
		{"speaker": "周渡", "text": "配电室在站厅东侧。动作快一点——灯灭之后，它们会更活跃。"},
	])
	_resume_play()


func _interact_body() -> void:
	await _play_dialogue([
		{"speaker": "林栖", "text": "防疫人员……面罩里全是灰白色的菌丝。"},
		{"speaker": "林栖", "text": "他没能走到配电室。手却一直指着那个方向。"},
	])
	_resume_play()


func _interact_hall_exit() -> void:
	await _play_dialogue([
		{"speaker": "林栖", "text": "出站口从外面焊死了。只剩南边的 B2 站台。"},
		{"speaker": "林栖", "text": "……还有那班列车。"},
	])
	_resume_play()


func _interact_breaker() -> void:
	if bool(flags.get("power_on", false)):
		await _play_dialogue([{"speaker": "林栖", "text": "回路运行正常。灯光、闸机、卷帘门，都恢复了。"}])
		_resume_play()
		return
	if not bool(flags.get("fuse_taken", false)):
		await _play_dialogue([
			{"speaker": "林栖", "text": "主回路缺一枚保险丝。站厅东北角的工具车上应该还有。"},
		])
		_resume_play()
		return
	if not bool(flags.get("radio_contacted", false)):
		# The player is allowed to solve it before listening to the radio, but give the clue note hint.
		pass
	phase = "modal"
	_enter_ui_mode()
	ui.puzzle.open_breaker()


func _interact_gate() -> void:
	if not bool(flags.get("power_on", false)):
		await _play_dialogue([{"speaker": "林栖", "text": "卷帘门没有电。得先恢复 B1 的主配电。"}])
		_resume_play()
		return
	if bool(flags.get("gate_open", false)):
		return
	var lines: Array = [
		{"speaker": "林栖", "text": "卷帘门后面就是站台层。下去之后，门会落锁——上面的事，就再也管不了了。"},
	]
	if bool(flags.get("xiaoman_saved", false)) and not bool(flags.get("xiaoman_following", false)):
		lines.append({"speaker": "林栖", "text": "小满还在药房。她说过，会等我回去。"})
	elif not bool(flags.get("met_xiaoman", false)):
		lines.append({"speaker": "林栖", "text": "……药房那边，好像一直有哭声。"})
	lines.append({"choice": true, "speaker": "林栖", "text": "", "options": [
		{"id": "descend_confirm", "text": "「下到站台层。」", "desc": "卷帘门会在身后落锁，无法再回到 B1。"},
		{"id": "stay_above", "text": "「我再看看。」", "desc": "留在 B1，把还没做完的事做完。"},
	]})
	var result := await _play_dialogue(lines)
	if result == "descend_confirm":
		await _open_gate()
	else:
		_resume_play()


func _open_gate() -> void:
	phase = "cutscene"
	Input.mouse_mode = Input.MOUSE_MODE_CAPTURED
	player.set_active(false)
	flags["gate_unlocked"] = true
	ui.set_prompt_text("")
	_refresh_interactable_states()
	_play_sfx("gate_open.wav", 0.0)
	var tw := create_tween()
	tw.tween_property(_gate_root, "position:y", 3.05, 1.65).set_trans(Tween.TRANS_CUBIC).set_ease(Tween.EASE_IN_OUT)
	_gate_body.collision_layer = 0
	# Red beacon flashes
	ui.set_post_fx({"flash": 0.22})
	var waited := 0.0
	while waited < 1.15:
		await _delay(0.15)
		waited += 0.15
	ui.set_post_fx({"flash": 0.0})
	await tw.finished
	_gate_root.visible = false
	flags["gate_open"] = true
	_resume_play()
	ui.toast("卷帘门已升起 · 下去之后无法回头", US.C_AMBER, 3.0)


func _close_gate_behind() -> void:
	if bool(flags.get("descended", false)):
		return
	flags["descended"] = true
	flags["gate_open"] = false
	_gate_body.collision_layer = 1
	_gate_root.visible = true
	_gate_root.position.y = 3.05
	_play_sfx("gate_open.wav", -4.0, 0.82)
	var tw := create_tween()
	tw.tween_property(_gate_root, "position:y", 0.0, 1.15).set_trans(Tween.TRANS_CUBIC).set_ease(Tween.EASE_IN)
	_refresh_hud_full()
	_play_loop(_amb_b2, "ambient_b2.wav", -3.0, true)
	_play_loop(_amb_electric, "ambient_electric.wav", -16.0, true)
	var tw2 := create_tween()
	tw2.tween_property(_amb_b1, "volume_db", -50.0, 1.2)
	ui.toast("卷帘门在身后落锁 · B2 站台层", US.C_AMBER, 3.2)
	_play_sfx("door_locked.wav", -6.0, 0.7)


func _interact_departure() -> void:
	if not bool(flags.get("relay_done", false)):
		await _play_dialogue([{"speaker": "林栖", "text": "发车台没有供电。先让中继室恢复线路。"}])
		_resume_play()
		return
	if bool(flags.get("departure_code_ok", false)):
		await _play_dialogue([{"speaker": "林栖", "text": "授权码已经确认，车门正在解锁。快上车！" if not bool(flags.get("chase_active", false)) else "授权码已确认！车门开了——快上车！"}])
		_resume_play()
		return
	phase = "modal"
	_enter_ui_mode()
	ui.puzzle.open_keypad("departure", "发车授权", "零点四十分 · 第十三号车门", "4013",
		"授权通过 · 第十三号车门正在解锁", "DEPARTURE CONTROL // 4013")


func _interact_train_door() -> void:
	if bool(flags.get("departure_code_ok", false)):
		_begin_boarding()
		return
	if bool(flags.get("chase_active", false)):
		await _play_dialogue([{"speaker": "林栖", "text": "车门锁着！得先去旁边的发车台输入授权码！"}])
	else:
		await _play_dialogue([{"speaker": "林栖", "text": "车门锁闭。旁边的发车台应该能解锁它——如果还有电的话。"}])
	_resume_play()


func _interact_relay_terminal() -> void:
	if bool(flags.get("relay_done", false)):
		await _play_dialogue([{"speaker": "林栖", "text": "载波回路运行正常。终端上显示：发信端最高权限，全城应急频段。"}])
		_resume_play()
		return
	phase = "modal"
	_enter_ui_mode()
	ui.puzzle.open_circuit()


func _interact_cabinet() -> void:
	if bool(flags.get("cabinet_opened", false)):
		var txt := "药柜已经空了。"
		if bool(flags.get("xiaoman_saved", false)):
			txt = "药柜空了。最后一支稳定剂，已经在小满身体里。"
		elif int(inventory.get("stabilizer", 0)) > 0:
			txt = "稳定剂还在口袋里。得找个合适的时候给小满打一针。"
		await _play_dialogue([{"speaker": "林栖", "text": txt}])
		_resume_play()
		return
	phase = "modal"
	_enter_ui_mode()
	ui.puzzle.open_keypad("cabinet", "药品柜 · 稳定剂", "取药码 ＝ 封城日数 ＋ 观察床号", "1907",
		"«咔哒» 柜门弹开了 · 里面只剩一支稳定剂", "MEDICINE CABINET // 取药码")


func _interact_xiaoman() -> void:
	if not bool(flags.get("met_xiaoman", false)):
		return
	if not bool(flags.get("xiaoman_saved", false)):
		if bool(flags.get("cabinet_opened", false)) and int(inventory.get("stabilizer", 0)) > 0:
			await _xiaoman_inject_dialogue()
		else:
			await _play_dialogue([
				{"speaker": "小满", "text": "取药码写在妈妈的白板上……十九，加七。你去拿吧，我等你。", "sfx": "child_whimper"},
				{"speaker": "林栖", "text": "十九加七……我知道了。别出声，我很快回来。"},
			])
			_resume_play()
		return
	if not bool(flags.get("xiaoman_following", false)):
		await _xiaoman_follow_dialogue()
		return
	await _play_dialogue([{"speaker": "小满", "text": "我走得动。你别一直回头看我呀。"}])
	_resume_play()


# ===========================================================================
# Xiaoman encounters
# ===========================================================================
func _start_xiaoman_meet() -> void:
	if bool(flags.get("met_xiaoman", false)):
		return
	flags["met_xiaoman"] = true
	echo_actor.hide_echo()
	phase = "cutscene"
	Input.mouse_mode = Input.MOUSE_MODE_CAPTURED
	player.set_active(false)
	ui.set_prompt_text("")
	# Xiaoman is revealed in the corner of the pharmacy.
	companion.set_sick(true)
	companion.show_at(Vector3(-12.55, 0.0, -3.65), deg_to_rad(70.0))
	companion.face_point(player.global_position)
	_play_sfx("child_whimper.wav", -5.0)
	player.force_look_at(Vector3(-12.55, 1.05, -3.65))
	await _delay(0.55)
	await _play_dialogue([
		{"speaker": "小满", "text": "……别开灯。它会看见的。", "sfx": "child_whimper"},
		{"speaker": "林栖", "text": "我不开灯。你叫什么名字？"},
		{"speaker": "小满", "text": "苏小满……大家都叫我小满。"},
		{"speaker": "周渡", "text": "林栖，别在一个孩子身上浪费时间。列车不等人。"},
		{"speaker": "小满", "text": "妈妈说，药柜里有稳定剂。她说打了针，我就不会变成那种东西……"},
		{"speaker": "林栖", "text": "（她的右臂缠着绷带，血已经渗出来了。）"},
		{"choice": true, "speaker": "林栖", "text": "", "options": [
			{"id": "promise_xiaoman", "text": "「别怕。我会带你一起走。」", "reply": [
				{"speaker": "小满", "text": "……真的？那你得先让我不变成那种东西。"}]},
			{"id": "ask_mother", "text": "「你妈妈呢？」", "reply": [
				{"speaker": "小满", "text": "她去找药了。白板上有取药码，可我够不到药柜……"},
				{"speaker": "林栖", "text": "我去拿。你待在这里，别出声。"}]},
			{"id": "hush_xiaoman", "text": "「躲好，别出声。」", "reply": [
				{"speaker": "小满", "text": "……你也觉得我会咬人，对吗？"},
				{"speaker": "林栖", "text": "不是。我只是……不想再失去谁了。"}]},
		]},
	])
	# she waits in the pharmacy, sick and exhausted
	companion.set_sick(true)
	companion.global_position = Vector3(-12.55, 0.0, -3.65)
	companion.face_point(Vector3(-7.5, 1.0, -4.0))
	_refresh_hud_full()
	_resume_play()
	ui.toast("新支线 · 小满的药", US.C_YELLOW, 2.8)


func _xiaoman_inject_dialogue() -> void:
	await _play_dialogue([
		{"speaker": "小满", "text": "那是……稳定剂？妈妈说，打一针就不疼了。"},
		{"choice": true, "speaker": "林栖", "text": "（药柜里只剩这一支。要给小满吗？）", "options": [
			{"id": "inject_xiaoman", "text": "「把手伸出来。会有一点凉。」", "desc": "使用稳定剂，小满会暂时稳定下来。", "reply": [
				{"speaker": "小满", "text": "……栖栖姐，你的手好暖。"}]},
			{"id": "keep_stabilizer", "text": "「先放在我这里。等会儿再打。」", "desc": "把稳定剂留在身上，之后还可以再决定。", "reply": [
				{"speaker": "林栖", "text": "（我先把稳定剂收进口袋。）"}]},
		]},
	])
	_resume_play()


func _xiaoman_follow_dialogue() -> void:
	var lines: Array = [
		{"speaker": "小满", "text": "……不疼了。栖栖姐，我们要走了吗？"},
		{"choice": true, "speaker": "林栖", "text": "（把她一个人留在这里，我不放心。可下面的路，不会好走。）", "options": [
			{"id": "follow_xiaoman", "text": "「牵住我的手。跟紧我，别出声。」", "desc": "小满会跟在你身后，一起前往 B2 站台。"},
			{"id": "leave_xiaoman", "text": "「你留在这里，锁好门。姐姐一定回来。」", "desc": "把小满留在药房。下到站台层后无法返回。"},
		]},
	]
	if bool(flags.get("xiaoman_left", false)):
		lines[0] = {"speaker": "小满", "text": "你回来了……我就知道你会回来。"}
		lines[1]["options"][0]["text"] = "「跟我走。这一次，别再松手了。」"
	var res := await _play_dialogue(lines)
	if res == "follow_xiaoman":
		# update paused following visuals before dialogue closes? already handled by choice callback
		ui.toast("小满加入了队伍", US.C_YELLOW, 2.4)
	elif res == "leave_xiaoman":
		companion.set_sick(false)
		companion.face_point(Vector3(-7.5, 1.0, -4.0))
	# ensure her resting pose/position if she isn't following
	if not bool(flags.get("xiaoman_following", false)):
		companion.global_position = Vector3(-12.55, 0.0, -3.65)
		companion.set_sick(false)
	_resume_play()


# ===========================================================================
# Puzzle flows
# ===========================================================================
func _on_puzzle_solved(context: String) -> void:
	match context:
		"breaker":
			_flow_breaker_solved()
		"cabinet":
			_flow_cabinet_solved()
		"circuit":
			_flow_circuit_solved()
		"departure":
			_flow_departure_solved()


func _flow_breaker_solved() -> void:
	if bool(flags.get("power_on", false)):
		return
	phase = "cutscene"
	Input.mouse_mode = Input.MOUSE_MODE_CAPTURED
	player.set_active(false)
	ui.set_prompt_text("")
	await _delay(0.4)
	ui.puzzle.close()
	flags["power_on"] = true
	_apply_power_visuals(true)
	_refresh_interactable_states()
	# power-up surge
	_play_sfx("glass_break.wav", -5.0)
	player.flicker_flashlight(0.6)
	ui.set_post_fx({"flash": 0.35})
	_power_on_audio()
	if _departure_screen_mat:
		_departure_screen_mat.emission_energy_multiplier = 1.4
	if _fuse_light:
		_fuse_light.light_energy = 0.0
	await _delay(0.35)
	ui.set_post_fx({"flash": 0.0})
	await _delay(0.55)
	# First proper jump scare: when the player lowers their hand from the breaker.
	await _run_echo_scare(0.9)
	await _play_dialogue([
		{"speaker": "周渡", "text": "……灯亮了。干得好，林栖。"},
		{"speaker": "林栖", "text": "刚才……配电室门口站着什么东西。它没有眼睛。"},
		{"speaker": "周渡", "text": "那是『回响者』。它们看不见，但听得见。别跑，别喊，先回站厅。"},
		{"speaker": "周渡", "text": "卷帘门已经解锁。下站台之前，把上面的事处理完。"},
		{"speaker": "周渡", "text": "……药房那边一直有哭声。别让她拖累你。"},
	])
	_refresh_hud_full()
	_resume_play()
	ui.toast("应急供电已恢复 · B2 卷帘门解锁", US.C_GREEN, 3.0)


func _flow_cabinet_solved() -> void:
	if bool(flags.get("cabinet_opened", false)):
		return
	phase = "cutscene"
	Input.mouse_mode = Input.MOUSE_MODE_CAPTURED
	player.set_active(false)
	ui.set_prompt_text("")
	await _delay(0.55)
	ui.puzzle.close()
	flags["cabinet_opened"] = true
	inventory["stabilizer"] = 1
	_play_sfx("pill_rattle.wav", -3.0)
	_refresh_interactable_states()
	_refresh_hud_full()
	await _delay(0.25)
	if bool(flags.get("met_xiaoman", false)):
		ui.set_prompt_text("")
		Input.mouse_mode = Input.MOUSE_MODE_VISIBLE
		await _play_dialogue([
			{"speaker": "林栖", "text": "……只剩最后一支。"},
			{"speaker": "小满", "text": "妈妈说，打一针就不疼了。"},
			{"speaker": "林栖", "text": "（药柜里只剩一支稳定剂。要给小满吗？）"},
			{"choice": true, "speaker": "林栖", "text": "", "options": [
				{"id": "inject_xiaoman", "text": "「把手伸出来。会有一点凉。」", "desc": "使用稳定剂，小满会暂时稳定下来。", "reply": [
					{"speaker": "小满", "text": "……栖栖姐，你的手好暖。"}]},
				{"id": "keep_stabilizer", "text": "「先放在我这里。等会儿再打。」", "desc": "把稳定剂留在身上，之后还可以再决定。", "reply": [
					{"speaker": "林栖", "text": "（我先把稳定剂收进口袋。）"}]},
			]},
		])
	else:
		await _play_dialogue([{"speaker": "林栖", "text": "只剩一支稳定剂。先收好。"}])
	_refresh_hud_full()
	_resume_play()


func _flow_circuit_solved() -> void:
	if bool(flags.get("relay_done", false)):
		return
	phase = "cutscene"
	Input.mouse_mode = Input.MOUSE_MODE_CAPTURED
	player.set_active(false)
	ui.set_prompt_text("")
	await _delay(0.55)
	ui.puzzle.close()
	flags["relay_done"] = true
	flags["truth_unlocked"] = true
	notes_read["truth_archive"] = true
	_play_sfx("revelation_sting.wav", -4.0)
	_refresh_hud_full()
	ui.toast("新记录 · 真相档案 07", US.C_AMBER, 2.6)
	await _delay(0.4)
	# total blackout in the relay room, then the second jumpscare
	player.flicker_flashlight(1.3)
	await _run_echo_scare(0.95)
	_play_sfx("power_down.wav", -6.0)
	await _delay(0.25)
	Input.mouse_mode = Input.MOUSE_MODE_VISIBLE
	await _play_dialogue([
		{"speaker": "周渡", "text": "……它醒了。听我说，林栖，时间不多。"},
		{"speaker": "周渡", "text": "归鸿计划从来不是解药。稳定剂来自你妹妹的抗体，第一批接种的人，全都变成了『回响者』。"},
		{"speaker": "林栖", "text": "你早就知道。"},
		{"speaker": "周渡", "text": "我是通讯站的值班员。也是把那份公告念了十九天的人。"},
		{"speaker": "周渡", "text": "终端能把你妹妹留下的录音发出去——发信端已经接通了。全城都会听见。"},
		{"speaker": "周渡", "text": "但现在，它已经在门口了。发车台在列车门边。授权码：零点四十分，十三号门。"},
		{"speaker": "林栖", "text": "4013。"},
		{"speaker": "周渡", "text": "去吧。别回头。"},
	])
	_start_chase()


func _flow_departure_solved() -> void:
	if bool(flags.get("departure_code_ok", false)):
		return
	phase = "cutscene"
	Input.mouse_mode = Input.MOUSE_MODE_CAPTURED
	player.set_active(false)
	ui.set_prompt_text("")
	await _delay(0.55)
	ui.puzzle.close()
	flags["departure_code_ok"] = true
	_chase_grace = 1.8 if bool(flags.get("chase_active", false)) else 0.0
	_open_train_door()
	_play_sfx("train_chime.wav", -5.0)
	_play_sfx("train_door.wav", -3.0)
	_refresh_interactable_states()
	_refresh_hud_full()
	_resume_play()
	ui.toast("发车授权通过 · 第十三号车门已解锁", US.C_GREEN, 2.5)


func _open_train_door() -> void:
	if _train_door_open:
		return
	_train_door_open = true
	var tw := create_tween()
	tw.tween_property(_train_door_node, "position:z", 1.86, 1.1).set_trans(Tween.TRANS_CUBIC).set_ease(Tween.EASE_IN_OUT)


# ===========================================================================
# Triggered events
# ===========================================================================
func _check_gameplay_triggers() -> void:
	if _ending_shown or _dying:
		return
	var p := player.global_position
	if not bool(flags.get("met_xiaoman", false)) and p.x < -8.0 and p.x > -13.6 and p.z > -6.7 and p.z < -0.9:
		_start_xiaoman_meet()
		return
	if bool(flags.get("descended", false)) and not bool(flags.get("platform_sighted", false)) and p.z > 24.1 and p.z < 45.0:
		_play_platform_sighting()
		return
	if bool(flags.get("descended", false)) and not bool(flags.get("relay_entered", false)) and p.x < -7.7 and p.x > -12.1 and p.z > 36.5 and p.z < 42.5:
		_start_relay_entry()
		return


func _play_platform_sighting() -> void:
	if bool(flags.get("platform_sighted", false)):
		return
	flags["platform_sighted"] = true
	phase = "cutscene"
	Input.mouse_mode = Input.MOUSE_MODE_CAPTURED
	player.set_active(false)
	ui.set_prompt_text("")
	play_platform_sighting_visual()
	await _delay(0.35)
	ui.set_post_fx({"distortion": 0.15})
	_play_sfx("echo_sighting.wav", -3.0)
	_play_sfx("wind_gust.wav", -10.0)
	await _delay(1.55)
	echo_actor.hide_echo()
	await _delay(0.35)
	ui.set_post_fx({"distortion": 0.0})
	Input.mouse_mode = Input.MOUSE_MODE_VISIBLE
	if bool(flags.get("xiaoman_following", false)) and bool(flags.get("xiaoman_saved", false)):
		await _play_dialogue([
			{"speaker": "小满", "text": "栖栖姐……那边站着的，是人吗？"},
			{"speaker": "林栖", "text": "别看它。抓紧我，跟着我走。"},
		])
	else:
		await _play_dialogue([
			{"speaker": "林栖", "text": "……有什么东西站在灯下。它没有眼睛。"},
			{"speaker": "林栖", "text": "可它刚才，分明朝这边偏了一下头。"},
		])
	_refresh_hud_full()
	_resume_play()
	ui.toast("中继室在站台西侧 · B2-01")


func play_platform_sighting_visual() -> void:
	echo_actor.show_at(Vector3(-1.2, 0.0, 46.35), 0.0)
	echo_actor.face_position(player.global_position)
	echo_actor.anim_amount = 0.0


func _start_relay_entry() -> void:
	if bool(flags.get("relay_entered", false)):
		return
	flags["relay_entered"] = true
	_play_sfx("radio_on.wav", -5.0)
	Input.mouse_mode = Input.MOUSE_MODE_VISIBLE
	await _play_dialogue([
		{"speaker": "周渡", "text": "中继终端在你面前。把发信端和主机接成一条完整回路。"},
		{"speaker": "林栖", "text": "接通之后呢？"},
		{"speaker": "周渡", "text": "列车就能发车。还有一份……必须被听见的档案。等你接通，我再解释。"},
	])
	_refresh_hud_full()
	_resume_play()


# ===========================================================================
# Jumpscares, chase, death
# ===========================================================================
func _scare_fx_reset() -> void:
	_fx_danger = 0.0
	_fx_distortion = 0.0
	_fx_flash = 0.0
	_fx_darkness = 0.0
	if ui:
		ui.set_post_fx({"danger": 0.0, "distortion": 0.0, "flash": 0.0, "darkness": 0.0, "grain_strength": 0.065, "vignette_strength": 0.56, "saturation": 0.93})


func _run_echo_scare(hold: float = 0.85, death: bool = false) -> void:
	# Put the Echo directly in front of the camera, force the look, and let it rush in.
	if not death:
		phase = "cutscene"
	phase = "cutscene"
	player.set_active(false)
	Input.mouse_mode = Input.MOUSE_MODE_CAPTURED
	ui.set_prompt_text("")
	ui.show_hud(false)
	_scare_fx_total = hold + 0.55
	_scare_fx_time = _scare_fx_total
	var cam: Camera3D = player.camera
	var cam_pos: Vector3 = cam.global_position
	var fwd := -player.global_transform.basis.z
	fwd.y = 0.0
	if fwd.length_squared() < 0.01:
		fwd = Vector3(0, 0, -1)
	fwd = fwd.normalized()
	# With the scare hunch the head sits around 1.75m above the root and ~0.7m forward.
	# Keep the root far enough away that the face ends up roughly 0.45m from the lens.
	var start := Vector3(player.global_position.x, player.global_position.y - 0.15, player.global_position.z) + fwd * 2.35
	var finish := Vector3(player.global_position.x, player.global_position.y - 0.15, player.global_position.z) + fwd * 1.22
	echo_actor.show_at(start, 0.0)
	echo_actor.face_position(cam_pos)
	echo_actor.set_scare_pose(true)
	player.force_look_at(Vector3(finish.x, cam_pos.y + 0.01, finish.z))
	_play_sfx("echo_scare.wav", 0.0)
	if death:
		_play_sfx("echo_roar.wav", -3.0)
	player.add_shake(1.25, hold + 0.35)
	var tw := create_tween()
	tw.tween_property(echo_actor, "global_position", finish, 0.12).set_trans(Tween.TRANS_EXPO).set_ease(Tween.EASE_IN)
	var elapsed := 0.0
	while elapsed < hold:
		await get_tree().process_frame
		elapsed += get_process_delta_time()
		# keep facing the moving camera target
		echo_actor.face_position(cam_pos)
		player.force_look_at(Vector3(echo_actor.global_position.x, cam_pos.y + 0.01, echo_actor.global_position.z))
	var back := finish + fwd * 1.2
	var tw2 := create_tween()
	tw2.tween_property(echo_actor, "global_position", back, 0.16)
	await _delay(0.16)
	echo_actor.set_scare_pose(false)
	echo_actor.hide_echo()
	_scare_fx_time = 0.0
	if not death:
		# restore the HUD for the dialogue that follows; the caller decides what happens next.
		if not _ending_shown:
			ui.show_hud(true)
			_refresh_hud_full()


func _start_chase() -> void:
	flags["chase_active"] = true
	flags["chase_started"] = true
	_has_checkpoint = true
	_retry_available = false
	_dying = false
	_echo_release = 1.25
	_echo_entered_room = false
	_chase_grace = 0.0
	echo_actor.show_at(CHASE_SPAWN, PI)
	echo_actor.face_position(player.global_position)
	echo_actor.anim_amount = 0.0
	_scare_fx_time = 0.0
	phase = "playing"
	Input.mouse_mode = Input.MOUSE_MODE_CAPTURED
	player.set_active(true)
	_start_chase_audio()
	_refresh_interactable_states()
	_refresh_hud_full()
	ui.toast("它来了 —— 跑！", US.C_RED, 2.0)
	_play_sfx("echo_roar.wav", -7.0)
	_play_sfx("scare_riser.wav", -9.0)


func _update_chase(delta: float) -> void:
	if _dying or _ending_shown or not echo_actor.visible:
		return
	if _chase_grace > 0.0:
		_chase_grace = maxf(0.0, _chase_grace - delta)
		echo_actor.anim_amount = 0.05
		echo_actor.face_position(player.global_position)
		return
	if _echo_release > 0.0:
		_echo_release = maxf(0.0, _echo_release - delta)
		echo_actor.anim_amount = 0.25
		echo_actor.face_position(player.global_position)
		return
	echo_actor.anim_amount = 1.0
	var target: Vector3 = player.global_position
	if not _echo_entered_room:
		var wp := ECHO_WAYPOINT
		var d2 := Vector2(echo_actor.global_position.x - wp.x, echo_actor.global_position.z - wp.z).length()
		if d2 < 0.55:
			_echo_entered_room = true
		else:
			target = Vector3(wp.x, 0, wp.z)
	var flat := Vector3(target.x - echo_actor.global_position.x, 0.0, target.z - echo_actor.global_position.z)
	var dist := flat.length()
	if dist > 0.02:
		var step := minf(dist, CHASE_SPEED * delta)
		var dir := flat / dist
		echo_actor.global_position += dir * step
		echo_actor.global_position.x = clampf(echo_actor.global_position.x, -6.25, 2.55)
		echo_actor.global_position.z = clampf(echo_actor.global_position.z, 23.8, 48.4)
		echo_actor.rotation.y = lerp_angle(echo_actor.rotation.y, atan2(dir.x, dir.z), minf(1.0, delta * 9.0))
	var pd := Vector2(echo_actor.global_position.x - player.global_position.x, echo_actor.global_position.z - player.global_position.z).length()
	if pd < 1.15:
		_on_chase_caught()


func _on_chase_caught() -> void:
	if _dying or _ending_shown:
		return
	_dying = true
	flags["chase_active"] = false
	_stop_chase_audio()
	_retry_available = true
	await _death_sequence("caught")


func _death_sequence(reason: String, retry: bool = true) -> void:
	_dying = true
	flags["chase_active"] = false
	phase = "cutscene"
	_stop_chase_audio()
	await _run_echo_scare(1.05, true)
	# fade to black and show the failure ending
	ui.dialogue.close_now()
	ui.set_prompt_text("")
	ui.show_hud(false)
	await _fade_overlay(1.0, 0.35)
	await _finish_ending("caught", retry, reason)


func _on_timeout() -> void:
	if _ending_shown or _dying:
		return
	_dying = true
	flags["chase_active"] = false
	phase = "cutscene"
	_stop_chase_audio()
	_enter_ui_mode()
	ui.set_prompt_text("")
	await _fade_overlay(1.0, 0.6)
	await _finish_ending("timeout", false, "timeout")


func _retry_chase() -> void:
	ui.hide_ending()
	_ending_shown = false
	_dying = false
	_last_ending = ""
	_ending_restart_btn_label = ""
	ui.show_finale_bg(false)
	ui.show_hud(true)
	echo_actor.hide_echo()
	echo_actor.reset_pose()
	# Return to just inside the relay doorway, facing east toward the platform.
	player.teleport(Vector3(-8.7, 0.06, 40.0), -90.0, 0.0)
	if bool(flags.get("xiaoman_following", false)) and bool(flags.get("xiaoman_saved", false)):
		companion.show_at(Vector3(-9.8, 0.0, 40.2), -90.0)
		companion.set_sick(false)
		companion.follow_paused = true
		companion.start_follow(player.global_position)
	_refresh_interactable_states()
	_refresh_hud_full()
	ui.set_fade(1.0)
	_resume_chase_after_retry.call_deferred()


func _resume_chase_after_retry() -> void:
	# deferred so the ending overlay has fully disappeared
	await get_tree().process_frame
	_scare_fx_time = 0.0
	phase = "playing"
	Input.mouse_mode = Input.MOUSE_MODE_CAPTURED
	player.set_active(true)
	if bool(flags.get("departure_code_ok", false)):
		if not _train_door_open:
			_train_door_open = true
			_train_door_node.position.z = 1.86
	else:
		_train_door_open = false
		_train_door_node.position.z = 0.0
	# Reopen the chase
	flags["chase_active"] = true
	_echo_release = 1.3
	_echo_entered_room = false
	_chase_grace = 1.4
	echo_actor.show_at(CHASE_SPAWN, PI)
	echo_actor.face_position(player.global_position)
	echo_actor.anim_amount = 0.0
	_start_chase_audio()
	_refresh_interactable_states()
	_refresh_hud_full()
	var tw := create_tween()
	tw.tween_method(ui.set_fade, 1.0, 0.0, 0.6)


# ===========================================================================
# Finale & endings
# ===========================================================================
func _begin_boarding() -> void:
	if bool(flags.get("boarded", false)) or _ending_shown:
		return
	flags["boarded"] = true
	flags["chase_active"] = false
	flags["xiaoman_with_you"] = bool(flags.get("xiaoman_following", false)) and bool(flags.get("xiaoman_saved", false))
	phase = "cutscene"
	Input.mouse_mode = Input.MOUSE_MODE_CAPTURED
	player.set_active(false)
	ui.set_prompt_text("")
	echo_actor.hide_echo()
	_stop_chase_audio()
	_chase_grace = 0.0
	_retry_available = false
	_play_sfx("train_door.wav", -3.0)
	_play_sfx("train_horn.wav", -7.0)
	await _delay(0.2)
	await _fade_overlay(1.0, 0.55)
	ui.show_hud(false)
	ui.show_finale_bg(true)
	ui.set_fade(0.0)
	# fade in from the warm cab backdrop
	ui.set_fade(1.0)
	await _fade_overlay(0.0, 0.7)
	var lines: Array = [
		{"speaker": "旁白", "text": "车门在身后合拢。有什么东西重重撞在玻璃上，然后，一切安静下来。"},
	]
	if bool(flags.get("xiaoman_with_you", false)):
		lines.append({"speaker": "小满", "text": "……它进不来，对吗？"})
	lines.append({"speaker": "林栖", "text": "进不来。坐好，抓紧扶手。"})
	lines.append({"speaker": "周渡", "text": "列车已经拿到授权。还有三分钟，归鸿号就能驶出站台。"})
	lines.append({"speaker": "林栖", "text": "你在通讯站……会怎么样？"})
	lines.append({"speaker": "周渡", "text": "我可以把林遥的录音接进全城应急频段。可一旦广播，他们就会知道通讯站还有人。"})
	lines.append({"speaker": "林栖", "text": "你会死。"})
	lines.append({"speaker": "周渡", "text": "我念了十九天的通告。最后一句，让我念点真的。"})
	lines.append({"speaker": "周渡", "text": "不过……中继台的手动换频只能再撑一轮。要是有人留下来守着它，这段声音就能一直响到天亮。"})
	if bool(flags.get("xiaoman_with_you", false)):
		lines.append({"speaker": "小满", "text": "栖栖姐，你的手好冰。"})
	var opts: Array = [
		{"id": "leave_now", "text": "「拉下牵引杆，立刻发车。」", "desc": "不问真相，不等天亮。" + ("你带走了小满。" if bool(flags.get("xiaoman_with_you", false)) else "你一个人离开。")},
		{"id": "broadcast_leave", "text": "「把真相发出去，然后发车。」", "desc": "让全城听见林遥的录音。周渡会替你们争取这三分钟。"},
	]
	if bool(flags.get("xiaoman_with_you", false)):
		opts.append({"id": "give_seat", "text": "「把座位留给小满。我留在发信台。」", "desc": "列车带走小满。你留下来，把归鸿站的声音守到天亮。"})
	lines.append({"choice": true, "speaker": "林栖", "text": "（列车在站台尽头低鸣。窗外的灰，还没有停。）", "options": opts})
	ui.set_fade(0.0)
	Input.mouse_mode = Input.MOUSE_MODE_VISIBLE
	_final_choice = ""
	phase = "dialogue"
	var result := await _play_dialogue(lines)
	var choice := _final_choice if _final_choice != "" else result
	await _resolve_finale(choice)


func _resolve_finale(choice: String) -> void:
	var ending := "alone"
	if choice == "leave_now":
		ending = "ash" if bool(flags.get("xiaoman_with_you", false)) else "alone"
	elif choice == "broadcast_leave":
		ending = "dawn" if bool(flags.get("xiaoman_with_you", false)) else "witness"
		if ending == "dawn":
			flags["truth_broadcast"] = true
		else:
			flags["truth_broadcast"] = true
	elif choice == "give_seat":
		ending = "echo"
		flags["truth_broadcast"] = true
	else:
		ending = "ash" if bool(flags.get("xiaoman_with_you", false)) else "alone"
	await _delay(0.35)
	await _finish_ending(ending, false, ending)


func _stats_line(archive_id: String) -> String:
	var comp := "小满（同行）" if bool(flags.get("xiaoman_with_you", false)) else "无"
	if archive_id == "echo":
		comp = "小满（已登车）"
	var truth := "已广播" if bool(flags.get("truth_broadcast", false)) else "被掩埋"
	if archive_id == "caught" or archive_id == "timeout":
		comp = "小满（同行）" if bool(flags.get("xiaoman_with_you", false)) else ("小满（留在 B1）" if bool(flags.get("xiaoman_saved", false)) else "无")
		truth = "未完成" if archive_id == "timeout" else "未广播"
	var zhou_val := ("%+d" % trust_zhou) if trust_zhou != 0 else "±0"
	var xm_val := ("%+d" % xiaoman_trust) if bool(flags.get("met_xiaoman", false)) else "—"
	return "记录 %d / %d   ·   同行者：%s   ·   真相：%s   ·   信任：周渡 %s / 小满 %s" % [
		notes_read.size(), StoryData.TOTAL_NOTES, comp, truth, zhou_val, xm_val]


func _finish_ending(display_id: String, retry: bool, archive_id: String) -> void:
	var archive_key := archive_id if archive_id != "" else display_id
	if display_id == "timeout":
		archive_key = "caught"
	if archive_key == "":
		archive_key = display_id
	_ending_shown = true
	_dying = false
	_retry_available = retry and archive_key == "caught"
	_last_ending = archive_key
	_last_ending = archive_key
	flags["chase_active"] = false
	phase = "ending"
	Input.mouse_mode = Input.MOUSE_MODE_VISIBLE
	player.set_active(false)
	ui.dialogue.close_now()
	ui.puzzle.close()
	ui.hide_journal_only()
	ui.show_pause(false)
	ui.show_finale_bg(false)
	ui.show_hud(false)
	ui.set_prompt_text("")
	echo_actor.hide_echo()
	_stop_chase_audio()
	_stop_all_audio_loops()
	# unlock archive
	endings_unlocked[archive_key] = true
	_save_meta()
	ui.set_archive(endings_unlocked)
	# fade to black, show the ending, fade in
	await _fade_overlay(1.0, 0.45)
	var data: Dictionary = StoryData.ENDINGS.get(display_id, StoryData.ENDINGS["alone"])
	_play_music(String(data.get("music", "ending_echo.wav")), -3.0, true)
	ui.set_ending_restart_label("再次醒来" if _retry_available else "重新开始")
	ui.show_ending(display_id, _stats_line(display_id))
	_scare_fx_reset()
	await _fade_overlay(0.0, 0.9)


func _on_ending_restart() -> void:
	if _last_ending == "caught" and _retry_available:
		_ending_shown = false
		ui.hide_ending()
		_retry_chase()
		return
	ui.hide_ending()
	await _start_new_game()


func _on_ending_title() -> void:
	ui.hide_ending()
	_ending_shown = false
	_show_title_screen()


# ===========================================================================
# Post processing
# ===========================================================================
func _update_post_fx(delta: float) -> void:
	var target_danger := 0.0
	var target_distort := 0.0
	var target_flash := 0.0
	var target_dark := 0.0
	if bool(flags.get("chase_active", false)) and phase == "playing":
		var d := player.global_position.distance_to(echo_actor.global_position) if echo_actor.visible else 20.0
		var prox := clampf(1.0 - d / 11.0, 0.0, 1.0)
		target_danger = 0.15 + 0.22 * prox
		target_distort = 0.07 + 0.16 * prox
	if _scare_fx_time > 0.0:
		_scare_fx_time = maxf(0.0, _scare_fx_time - delta)
		var k := clampf(_scare_fx_time / maxf(0.01, _scare_fx_total), 0.0, 1.0)
		target_distort = maxf(target_distort, k * 0.95)
		target_danger = maxf(target_danger, k * 1.0)
		target_flash = k * k * 0.55
	_fx_danger = lerpf(_fx_danger, target_danger, minf(1.0, delta * 9.0))
	_fx_distortion = lerpf(_fx_distortion, target_distort, minf(1.0, delta * 10.0))
	_fx_flash = lerpf(_fx_flash, target_flash, minf(1.0, delta * 18.0))
	_fx_darkness = lerpf(_fx_darkness, target_dark, minf(1.0, delta * 8.0))
	if ui:
		ui.set_post_fx({"danger": _fx_danger, "distortion": _fx_distortion, "flash": _fx_flash, "darkness": _fx_darkness})
