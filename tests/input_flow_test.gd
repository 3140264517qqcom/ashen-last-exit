extends SceneTree

var main: Node
var fails := 0

func _initialize() -> void:
	_run.call_deferred()

func ck(cond: bool, name: String) -> void:
	if cond:
		print("PASS  ", name)
	else:
		fails += 1
		print("FAIL  ", name)

func _key(code: int) -> void:
	var ev := InputEventKey.new()
	ev.physical_keycode = code
	ev.keycode = code
	ev.pressed = true
	Input.parse_input_event(ev)
	await process_frame
	var up := InputEventKey.new()
	up.physical_keycode = code
	up.keycode = code
	up.pressed = false
	Input.parse_input_event(up)
	await process_frame

func _wait(n: int) -> void:
	for i in n:
		await process_frame

func _run() -> void:
	Engine.time_scale = 2.0
	main = load("res://scenes/main.tscn").instantiate()
	root.add_child(main)
	await process_frame
	await process_frame
	main._fast_mode = true
	main._on_start_requested()
	await _wait_until_playing()
	ck(main.phase == "playing", "playing after intro")
	if DisplayServer.get_name() != "headless":
		ck(Input.mouse_mode == Input.MOUSE_MODE_CAPTURED, "mouse captured while playing")

	# Stand in front of the radio and look at it.
	main.player.teleport(Vector3(-8.7, 0.06, 2.7), 0.0, 0.0)
	await physics_frame
	await physics_frame
	main.player.force_look_at(Vector3(-8.64, 1.15, 1.42))
	await physics_frame
	await physics_frame
	ck(main.player._current_id == "radio_console", "reticle points at radio console")
	await _key(KEY_E)
	await _wait(12)
	ck(main.ui.dialogue.active, "E opens radio dialogue")
	# advance lines until choices show
	var guard := 0
	while not main.ui.dialogue.choices_visible and guard < 80:
		await _key(KEY_E)
		await _wait(12)
		guard += 1
	ck(main.ui.dialogue.choices_visible, "keyboard advances to dialogue choice")
	await _wait(12)
	await _key(KEY_1)
	await _wait(10)
	ck(main.trust_zhou == 1, "number key chooses first option")
	guard = 0
	while main.ui.dialogue.active and guard < 30:
		await _key(KEY_E)
		await _wait(12)
		guard += 1
	await _wait(4)
	ck(main.phase == "playing", "dialogue finishes back to playing")
	ck(not main.ui.dialogue.active, "dialogue hidden")
	ck(bool(main.flags.radio_contacted), "radio flag set by real interaction")

	# Escape -> pause -> Escape -> resume
	await _key(KEY_ESCAPE)
	await _wait(4)
	ck(main.phase == "paused" and main.ui.pause_root.visible, "Esc opens pause")
	if DisplayServer.get_name() != "headless":
		ck(Input.mouse_mode == Input.MOUSE_MODE_VISIBLE, "mouse visible in pause")
	await _key(KEY_ESCAPE)
	await _wait(4)
	ck(main.phase == "playing" and not main.ui.pause_root.visible, "Esc resumes from pause")
	ck(main.player.active, "player active after pause")

	# Tab -> journal -> Tab -> resume
	await _key(KEY_TAB)
	await _wait(4)
	ck(main.phase == "journal" and main.ui.journal_root.visible, "Tab opens journal")
	await _key(KEY_TAB)
	await _wait(4)
	ck(main.phase == "playing" and not main.ui.journal_root.visible, "Tab closes journal")

	# F toggles flashlight
	var was_on: bool = main.player.is_flashlight_on()
	await _key(KEY_F)
	await _wait(2)
	ck(main.player.is_flashlight_on() != was_on, "F toggles flashlight")
	await _key(KEY_F)
	await _wait(2)

	# Read a note via E, close with E, and confirm journal recorded it.
	main.player.teleport(Vector3(-11.65, 0.06, 2.65), 0.0, 0.0)
	await physics_frame
	await physics_frame
	main.player.force_look_at(Vector3(-11.65, 0.98, 1.55))
	await physics_frame
	await physics_frame
	ck(main.player._current_id == "note_signal_log", "reticle points at signal log")
	await _key(KEY_E)
	await _wait(22)
	ck(main.ui.note_root.visible, "E opens note UI")
	await _key(KEY_E)
	await _wait(8)
	ck(not main.ui.note_root.visible, "E closes note UI")
	await _wait(8)
	ck(main.phase == "playing", "playing after note closed")
	ck(main.notes_read.has("signal_log"), "note recorded in journal")
	print("INPUT_RESULT fails=", fails)
	quit(0 if fails == 0 else 1)

func _wait_until_playing(max_frames: int = 3000) -> void:
	for i in max_frames:
		if main.phase == "intro":
			main._skip_intro = true
		if main.phase == "playing":
			return
		await process_frame
