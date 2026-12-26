extends Node3D

## Procedural animation + movement for the stalker ("回响者").
## The Blender model faces +Z, with named pivot empties for limbs and jaw.

signal footstep

const MODEL_PATH := "res://assets/models/echo.glb"

var _model: Node3D
var _torso: Node3D
var _head: Node3D
var _jaw: Node3D
var _arm_l: Node3D
var _arm_r: Node3D
var _elbow_l: Node3D
var _elbow_r: Node3D
var _leg_l: Node3D
var _leg_r: Node3D
var _knee_l: Node3D
var _knee_r: Node3D
var _hips: Node3D

var anim_phase := 0.0
var anim_rate := 8.5
var anim_amount := 0.0
var _time := 0.0
var _step_accum := 0.0
var scare_pose := false
var _model_y := 0.0

var BASE_TORSO_X := 0.30
var BASE_HEAD_X := 0.14
var BASE_ARM_X := -0.36
var BASE_ARM_Z := 0.12
var BASE_ELBOW_X := -0.58


func _ready() -> void:
	_model = load(MODEL_PATH).instantiate()
	add_child(_model)
	_torso = _find("Torso")
	_head = _find("Head")
	_jaw = _find("Jaw")
	_arm_l = _find("ArmL")
	_arm_r = _find("ArmR")
	_elbow_l = _find("ElbowL")
	_elbow_r = _find("ElbowR")
	_leg_l = _find("LegL")
	_leg_r = _find("LegR")
	_knee_l = _find("KneeL")
	_knee_r = _find("KneeR")
	_hips = _find("Hips")
	visible = false
	set_process(true)


func _find(n: String) -> Node3D:
	var node := _model.find_child(n, true, false)
	if node == null:
		push_warning("Echo part missing: %s" % n)
		return null
	return node as Node3D


func show_at(pos: Vector3, yaw: float = 0.0) -> void:
	global_position = pos
	rotation.y = yaw
	visible = true
	anim_phase = 0.0
	_step_accum = 0.0
	_time = 0.0
	scare_pose = false
	if _model:
		_model.position.y = 0.0
	reset_pose()


func hide_echo() -> void:
	visible = false
	anim_amount = 0.0


func face_position(pos: Vector3) -> void:
	var d := pos - global_position
	d.y = 0.0
	if d.length_squared() > 0.0001:
		rotation.y = atan2(d.x, d.z)


func set_scare_pose(on: bool) -> void:
	scare_pose = on
	if on:
		anim_amount = 0.0
		_apply(0.0)


func _apply(delta: float) -> void:
	if _torso == null:
		return
	_time += delta
	var walk := clampf(anim_amount, 0.0, 1.0)
	anim_phase += delta * anim_rate * (0.35 + 0.65 * walk)
	var s := sin(anim_phase)
	var c := cos(anim_phase)
	if scare_pose:
		_torso.rotation = Vector3(BASE_TORSO_X + 0.24, 0.04, 0.04)
		_head.rotation = Vector3(BASE_HEAD_X - 0.04, 0.0, 0.08)
		_jaw.rotation = Vector3(-0.62, 0.0, 0.0)
		_arm_l.rotation = Vector3(-1.28, 0.0, -0.48)
		_arm_r.rotation = Vector3(-1.20, 0.0, 0.48)
		_elbow_l.rotation = Vector3(-0.42, 0.0, 0.0)
		_elbow_r.rotation = Vector3(-0.48, 0.0, 0.0)
		_leg_l.rotation = Vector3(-0.18, 0.0, -0.05)
		_leg_r.rotation = Vector3(0.12, 0.0, 0.05)
		_knee_l.rotation = Vector3(0.28, 0.0, 0.0)
		_knee_r.rotation = Vector3(0.22, 0.0, 0.0)
		_model.position.y = 0.0
		return

	var idle_breath := sin(_time * 1.6) * 0.025
	var amp := 0.18 + 0.46 * walk
	_torso.rotation = Vector3(BASE_TORSO_X + idle_breath + 0.10 * walk + 0.035 * c * walk, 0.03 * sin(_time * 0.8), 0.035 * sin(_time * 0.9))
	_head.rotation = Vector3(BASE_HEAD_X + 0.06 * walk + 0.04 * s, 0.18 * sin(_time * 0.67) + 0.08 * s * walk, 0.07 * sin(_time * 1.13) + 0.04 * c)
	_jaw.rotation = Vector3(-0.10 - 0.14 * absf(sin(_time * 1.3)) - 0.22 * walk, 0.0, 0.0)
	_arm_l.rotation = Vector3(BASE_ARM_X - 0.24 * walk - s * amp * 0.72, 0.0, -BASE_ARM_Z - 0.08 * walk + 0.04 * sin(_time * 1.1))
	_arm_r.rotation = Vector3(BASE_ARM_X - 0.24 * walk + s * amp * 0.72, 0.0, BASE_ARM_Z + 0.08 * walk - 0.04 * sin(_time * 1.1))
	_elbow_l.rotation = Vector3(BASE_ELBOW_X - 0.18 * walk + 0.16 * s * walk, 0.0, 0.0)
	_elbow_r.rotation = Vector3(BASE_ELBOW_X - 0.18 * walk - 0.16 * s * walk, 0.0, 0.0)
	_leg_l.rotation = Vector3(-s * amp * 1.25, 0.0, 0.0)
	_leg_r.rotation = Vector3(s * amp * 1.25, 0.0, 0.0)
	_knee_l.rotation = Vector3(maxf(0.0, -c * 1.1 + 0.2) * (0.2 + 0.85 * walk), 0.0, 0.0)
	_knee_r.rotation = Vector3(maxf(0.0, c * 1.1 + 0.2) * (0.2 + 0.85 * walk), 0.0, 0.0)
	_model.position.y = 0.045 * absf(s) * walk
	# soft/hard footfall signal based on stride phase
	if walk > 0.4:
		var prev := _step_accum
		_step_accum += delta * anim_rate * 0.32
		if int(_step_accum) > int(prev):
			footstep.emit()


func _process(delta: float) -> void:
	if visible:
		_apply(delta)


func reset_pose() -> void:
	anim_amount = 0.0
	scare_pose = false
	_time = 0.0
	_apply(0.0)
	anim_phase = 0.0
