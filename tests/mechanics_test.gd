extends SceneTree

## Raycast-interaction reachability + movement/collision doorway tests.

var main: Node
var fails := 0
var checks := 0

func _initialize() -> void:
	_run.call_deferred()

func ck(cond: bool, name: String) -> void:
	checks += 1
	if cond:
		print("PASS  ", name)
	else:
		fails += 1
		print("FAIL  ", name)

func _run() -> void:
	main = load("res://scenes/main.tscn").instantiate()
	root.add_child(main)
	await process_frame
	await process_frame
	main._fast_mode = true
	main._skip_intro = true
	main._on_start_requested()
	await _pump([])
	# suppress automatic cutscene triggers during the spatial tests
	main.flags.met_xiaoman = true
	main.flags.platform_sighted = true
	main.flags.relay_entered = true
	main.flags.radio_contacted = true
	main.flags.power_on = true
	main.flags.gate_open = false
	main.flags.xiaoman_left = true
	main._refresh_interactable_states()
	await _wait(4)

	var cases := [
		["radio_console", Vector3(-8.7, 0.06, 2.7), Vector3(-8.64, 1.15, 1.42)],
		["note_signal_log", Vector3(-11.65, 0.06, 2.65), Vector3(-11.65, 0.98, 1.55)],
		["note_missing_poster", Vector3(-12.5, 0.06, 2.1), Vector3(-13.05, 1.95, 0.84)],
		["note_evac_signal", Vector3(-12.0, 0.06, 4.4), Vector3(-13.68, 1.95, 4.4)],
		["pharm_xiaoman", Vector3(-10.7, 0.06, -3.8), Vector3(-12.55, 1.1, -3.6)],
		["pharm_cabinet", Vector3(-10.45, 0.06, -4.85), Vector3(-10.45, 1.7, -6.36)],
		["pharm_whiteboard", Vector3(-8.9, 0.06, -1.75), Vector3(-7.25, 2.05, -1.75)],
		["pharm_note", Vector3(-10.95, 0.06, -4.55), Vector3(-12.48, 1.14, -5.56)],
		["pharm_drawing", Vector3(-10.95, 0.06, -2.75), Vector3(-10.95, 0.72, -1.32)],
		["fuse_pickup", Vector3(5.0, 0.06, -3.75), Vector3(5.0, 1.16, -5.30)],
		["note_evac_hall", Vector3(4.9, 0.06, 4.2), Vector3(6.68, 2.15, 4.2)],
		["poster_quarantine_hall", Vector3(-3.7, 0.06, -5.0), Vector3(-4.45, 2.2, -6.66)],
		["hall_body", Vector3(3.9, 0.06, 2.85), Vector3(4.95, 0.55, 1.55)],
		["hall_exit_shutter", Vector3(0.0, 0.06, -5.05), Vector3(0.0, 1.5, -6.55)],
		["breaker_panel", Vector3(10.8, 0.06, -0.8), Vector3(12.72, 1.68, -0.8)],
		["gate_interact", Vector3(0.0, 0.06, 9.5), Vector3(0.0, 1.4, 11.26)],
		["relay_terminal", Vector3(-10.4, 0.06, 39.5), Vector3(-12.43, 1.68, 39.5)],
		["relay_recorder", Vector3(-10.4, 0.06, 38.25), Vector3(-11.9, 1.28, 38.25)],
		["departure_console", Vector3(0.6, 0.06, 32.0), Vector3(2.45, 1.34, 31.68)],
		["train_door_enter", Vector3(1.2, 0.06, 30.0), Vector3(2.94, 1.55, 30.0)],
	]
	for c in cases:
		var id: String = c[0]
		main.player.teleport(c[1], 0.0, 0.0)
		await physics_frame
		await physics_frame
		main.player.force_look_at(c[2])
		await physics_frame
		await physics_frame
		var hit_id := ""
		if main.player.interact_ray.is_colliding():
			var col = main.player.interact_ray.get_collider()
			if col and col.has_meta("interact_id"):
				hit_id = String(col.get_meta("interact_id"))
		ck(hit_id == id, "ray %s (got %s)" % [id, hit_id])

	# ---------- movement / doorways ----------
	Engine.time_scale = 2.0
	# Gate closed: walking south should stop at the shutter.
	main.player.teleport(Vector3(0.0, 0.06, 10.0), 180.0, 0.0)
	await _wait(4)
	await _hold_key(KEY_W, 80)
	var z_closed: float = main.player.global_position.z
	ck(z_closed < 11.55, "closed gate blocks player (z=%.2f)" % z_closed)

	# Gate open: walking south should enter the tunnel.
	main._gate_root.visible = false
	main._gate_body.collision_layer = 0
	main.player.teleport(Vector3(0.0, 0.06, 10.0), 180.0, 0.0)
	await _wait(4)
	await _hold_key(KEY_W, 150)
	var z_open: float = main.player.global_position.z
	ck(z_open > 13.2, "open gate allows tunnel passage (z=%.2f)" % z_open)

	# doorways
	main._gate_body.collision_layer = 1
	# signal room -> hall via east door
	main.player.teleport(Vector3(-9.2, 0.06, 3.2), -90.0, 0.0)
	await _wait(3)
	await _hold_key(KEY_W, 110)
	ck(main.player.global_position.x > -6.5, "signal room -> hall doorway (x=%.2f)" % main.player.global_position.x)
	# hall -> pharmacy via west door
	main.player.teleport(Vector3(-5.9, 0.06, -4.0), 90.0, 0.0)
	await _wait(3)
	await _hold_key(KEY_W, 80)
	ck(main.player.global_position.x < -8.1, "hall -> pharmacy doorway (x=%.2f)" % main.player.global_position.x)
	# hall -> power room via east door
	main.player.teleport(Vector3(5.9, 0.06, -0.8), -90.0, 0.0)
	await _wait(3)
	await _hold_key(KEY_W, 80)
	ck(main.player.global_position.x > 8.1, "hall -> power room doorway (x=%.2f)" % main.player.global_position.x)
	# platform -> relay room via west door
	main.player.teleport(Vector3(-5.6, 0.06, 40.0), 90.0, 0.0)
	await _wait(3)
	await _hold_key(KEY_W, 100)
	ck(main.player.global_position.x < -8.4, "platform -> relay room doorway (x=%.2f)" % main.player.global_position.x)
	print("RESULT checks=", checks, " fails=", fails)
	quit(0 if fails == 0 else 1)


func _hold_key(code: int, physics_frames: int) -> void:
	var ev := InputEventKey.new()
	ev.physical_keycode = code
	ev.keycode = code
	ev.pressed = true
	Input.parse_input_event(ev)
	for i in physics_frames:
		await physics_frame
	var up := InputEventKey.new()
	up.physical_keycode = code
	up.keycode = code
	up.pressed = false
	Input.parse_input_event(up)
	await physics_frame
	main.player.velocity = Vector3.ZERO

func _pump(plan: Array = [], max_frames: int = 3000) -> void:
	for i in max_frames:
		if main.phase == "intro":
			main._skip_intro = true
		var d = main.ui.dialogue
		if main.ui.note_root.visible:
			if main.ui._note_guard <= 0.0:
				main.ui.close_note()
		elif d.active:
			if d.choices_visible:
				if plan.size() > 0:
					d.select_option_by_id(plan.pop_front())
				else:
					d.select_option_by_index(0)
			else:
				d.advance()
		elif main.phase == "playing" and not d.active and not main.ui.note_root.visible:
			return
		await process_frame

func _wait(n: int) -> void:
	for i in n:
		await physics_frame
