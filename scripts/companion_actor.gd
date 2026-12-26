extends Node3D

## Su Xiaoman — companion who follows the player's breadcrumb trail.

const MODEL_PATH := "res://assets/models/xiaoman.glb"

var _model: Node3D
var _hips: Node3D
var _torso: Node3D
var _head: Node3D
var _arm_l: Node3D
var _arm_r: Node3D
var _elbow_l: Node3D
var _elbow_r: Node3D
var _leg_l: Node3D
var _leg_r: Node3D
var _knee_l: Node3D
var _knee_r: Node3D

var following := false
var follow_paused := false
var crumbs: Array = []
var player_pos := Vector3.ZERO
var move_speed := 4.25
var _moving := false
var _anim_phase := 0.0
var _time := 0.0
var _move_accum := 0.0
var _sick := false
var _crouch := false
var _right_wounded_guard := false


func _ready() -> void:
	_model = load(MODEL_PATH).instantiate()
	add_child(_model)
	_hips = _find("XiaomanHips")
	_torso = _find("XiaomanTorso")
	_head = _find("XiaomanHead")
	_arm_l = _find("XiaomanArmL")
	_arm_r = _find("XiaomanArmR")
	_elbow_l = _find("XiaomanElbowL")
	_elbow_r = _find("XiaomanElbowR")
	_leg_l = _find("XiaomanLegL")
	_leg_r = _find("XiaomanLegR")
	_knee_l = _find("XiaomanKneeL")
	_knee_r = _find("XiaomanKneeR")
	visible = false
	set_process(true)


func _find(n: String) -> Node3D:
	var node := _model.find_child(n, true, false)
	if node == null:
		push_warning("Xiaoman part missing: %s" % n)
		return null
	return node as Node3D


func show_at(pos: Vector3, yaw: float = 0.0, crouch: bool = false) -> void:
	global_position = Vector3(pos.x, 0.0, pos.z)
	rotation.y = yaw
	visible = true
	_crouch = crouch
	_moving = false
	_time = 0.0
	_apply_pose(0.0)


func hide_actor() -> void:
	visible = false
	_moving = false


func face_point(p: Vector3) -> void:
	var d := p - global_position
	d.y = 0.0
	if d.length_squared() > 0.0001:
		rotation.y = atan2(d.x, d.z)


func set_sick(value: bool) -> void:
	_sick = value


func start_follow(pos: Vector3) -> void:
	following = true
	crumbs.clear()
	player_pos = pos
	var flat := Vector3(pos.x, 0.0, pos.z)
	var away := global_position - flat
	away.y = 0.0
	var gap := minf(1.65, away.length() * 0.6)
	if away.length() > 0.1 and gap > 0.1:
		crumbs.append(flat + away.normalized() * gap)
	else:
		crumbs.append(flat)


func stop_follow() -> void:
	following = false
	crumbs.clear()
	_moving = false


func notify_player_pos(pos: Vector3) -> void:
	player_pos = pos
	if not following:
		return
	var flat := Vector3(pos.x, 0.0, pos.z)
	if crumbs.is_empty():
		crumbs.append(flat)
	else:
		var last: Vector3 = crumbs[crumbs.size() - 1]
		if last.distance_to(flat) > 0.36:
			crumbs.append(flat)
			if crumbs.size() > 90:
				crumbs.pop_front()


func snap_behind(pos: Vector3) -> void:
	global_position = Vector3(pos.x, 0.0, pos.z)
	crumbs.clear()
	crumbs.append(global_position)
	player_pos = global_position


func _physics_process(delta: float) -> void:
	_moving = false
	if not visible or not following or follow_paused:
		_apply_pose(delta)
		return
	var distance_to_player := global_position.distance_to(Vector3(player_pos.x, 0.0, player_pos.z))
	# Drop crumbs we've reached.
	while crumbs.size() > 0:
		var c0: Vector3 = crumbs[0]
		if global_position.distance_to(c0) < 0.42:
			crumbs.pop_front()
		else:
			break
	if crumbs.is_empty():
		_apply_pose(delta)
		return
	# Hold a comfortable distance once we've caught up to the player's trail.
	if crumbs.size() <= 2 and distance_to_player < 2.4:
		_apply_pose(delta)
		return
	var target: Vector3 = crumbs[0]
	var d := target - global_position
	d.y = 0.0
	var dist := d.length()
	if dist > 0.05:
		var step := minf(dist, move_speed * delta)
		global_position += d.normalized() * step
		_moving = true
		_move_accum += step
		var desired_yaw := atan2(d.x, d.z)
		rotation.y = lerp_angle(rotation.y, desired_yaw, minf(1.0, delta * 11.0))
		# Hard safety snap if separated by a long distance
		if distance_to_player > 8.5 and crumbs.size() >= 1:
			var far_target: Vector3 = crumbs[crumbs.size() - 1]
			global_position = far_target + Vector3(0.35, 0, 0.35)
			crumbs.clear()
	_apply_pose(delta)


func _apply_pose(delta: float) -> void:
	if _torso == null:
		return
	_time += delta
	var walk := 1.0 if _moving else 0.0
	_anim_phase += delta * (10.0 if _moving else 1.8)
	var s := sin(_anim_phase)
	var amp := 0.52 * walk
	# smooth walk factor
	var current_walk := clampf(float(_torso.get_meta("walk", 0.0)) + delta * (8.0 if _moving else 5.0) * (1.0 if _moving else -1.0), 0.0, 1.0)
	_torso.set_meta("walk", current_walk)
	var w := current_walk
	_torso.rotation = Vector3(0.06 + (0.08 if _sick else 0.0) + 0.035 * sin(_time * 1.8) + 0.06 * w, 0.02 * s * w, 0.025 * sin(_time * 1.4))
	_head.rotation = Vector3(-0.04 + 0.03 * sin(_time * 1.5) + (0.12 if _sick else 0.0), 0.14 * sin(_time * 0.55) * (1.0 - w) + 0.08 * sin(_time * 1.1) + 0.08 * s * w, 0.03 * sin(_time * 0.9) - 0.05 * w)
	_arm_l.rotation = Vector3(-0.08 + 0.12 * sin(_time * 1.6) + s * amp * 0.75, 0.0, -0.10)
	# right arm is guarded because of the bandaged wound
	var guard := -0.14 if _sick or _right_wounded_guard else 0.0
	_arm_r.rotation = Vector3(-0.10 - guard - s * amp * 0.55, 0.0, 0.12 + (0.1 if _sick else 0.0))
	_elbow_l.rotation = Vector3(-0.18 - 0.16 * w + 0.1 * s * w, 0.0, 0.0)
	_elbow_r.rotation = Vector3(-0.28 - (0.55 if _sick else 0.0) - 0.12 * w - 0.08 * s * w, 0.0, 0.0)
	_leg_l.rotation = Vector3(-s * amp * 1.15, 0.0, 0.0)
	_leg_r.rotation = Vector3(s * amp * 1.15, 0.0, 0.0)
	_knee_l.rotation = Vector3(maxf(0.0, -cos(_anim_phase) * 0.95) * w * 1.2, 0.0, 0.0)
	_knee_r.rotation = Vector3(maxf(0.0, cos(_anim_phase) * 0.95) * w * 1.2, 0.0, 0.0)
	var bob := 0.035 * absf(s) * w
	var crouch_offset := -0.16 if _crouch else 0.0
	_model.position.y = crouch_offset + bob
	if _crouch:
		_hips.rotation = Vector3(0.25, 0.0, 0.0)
		_leg_l.rotation.x = -0.85
		_leg_r.rotation.x = -0.85
		_knee_l.rotation.x = 1.35
		_knee_r.rotation.x = 1.35
		_torso.rotation.x = 0.26
		_head.rotation.x = 0.12
	else:
		_hips.rotation = Vector3.ZERO
	# footsteps emit occasionally? handled silently.
