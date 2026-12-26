extends SceneTree

var main: Node
var fails := 0

func _initialize() -> void:
	_run.call_deferred()

func check(cond: bool, name: String) -> void:
	if cond:
		print("OK ", name)
	else:
		fails += 1
		print("SHOT_FAIL ", name)

func _run() -> void:
	main = load("res://scenes/main.tscn").instantiate()
	root.add_child(main)
	await process_frame
	await process_frame
	main._fast_mode = true
	main._on_start_requested()
	await _pump([])

	# --- 1. Radio dialogue with choice
	main._on_interact_requested("radio_console")
	await _until_choice(600)
	await _settle(8)
	await _save("res://tests/screenshots/ui_radio_choice.png")
	check(main.ui.dialogue.choices_visible, "radio choice visible")
	main.ui.dialogue.select_option_by_id("trust_zhou")
	await _pump([])

	# --- 2. Note reader
	main._on_interact_requested("note_signal_log")
	for i in 120:
		if main.ui.note_root.visible and main.ui._note_guard <= 0.0:
			break
		await process_frame
	await _settle(12)
	await _save("res://tests/screenshots/ui_note.png")
	check(main.ui.note_root.visible, "note visible")
	main.ui.close_note()
	await _pump([])

	# --- 3. Plain dialogue over 3D
	main.player.teleport(Vector3(1.0, 0.06, 3.2), 40.0, 2.0)
	main.flags.fuse_taken = true
	main._refresh_interactable_states()
	await _settle(10)
	main._on_interact_requested("hall_body")
	for i in 300:
		if main.ui.dialogue.active:
			break
		await process_frame
	main.ui.dialogue.advance()
	await _settle(20)
	await _save("res://tests/screenshots/ui_dialogue.png")
	check(main.ui.dialogue.active, "dialogue active")
	await _pump([])

	# --- 4. Xiaoman scene + dialogue
	main.player.teleport(Vector3(-9.25, 0.06, -4.05), 97.0, 2.0)
	await _settle(6)
	main._start_xiaoman_meet()
	for i in 600:
		if main.ui.dialogue.active:
			break
		await process_frame
	main.ui.dialogue.advance()
	await _settle(20)
	main.ui.dialogue.advance()
	await _settle(18)
	await _save("res://tests/screenshots/ui_xiaoman.png")
	check(main.companion.visible, "xiaoman visible during dialogue")
	await _pump(["promise_xiaoman"])

	# --- 5. Breaker puzzle
	main.player.teleport(Vector3(9.6, 0.06, -0.8), -90.0, 3.0)
	main.flags.fuse_taken = true
	main.flags.radio_contacted = true
	main.flags.power_on = false
	main._refresh_interactable_states()
	await _settle(10)
	main._on_interact_requested("breaker_panel")
	await _until_puzzle()
	await _settle(10)
	await _save("res://tests/screenshots/ui_breaker.png")
	check(main.ui.puzzle.visible, "breaker puzzle visible")
	main.ui.puzzle._request_close()
	await _pump([])

	# --- 6. Keypad
	main.player.teleport(Vector3(-9.0, 0.06, -4.2), 30.0, 2.0)
	await _settle(8)
	main._on_interact_requested("pharm_cabinet")
	await _until_puzzle()
	await _settle(10)
	main.ui.puzzle._keypad_press("1")
	main.ui.puzzle._keypad_press("9")
	main.ui.puzzle._keypad_press("0")
	await _settle(3)
	await _save("res://tests/screenshots/ui_keypad.png")
	check(main.ui.puzzle.visible, "keypad visible")
	main.ui.puzzle._request_close()
	await _pump([])

	# --- 7. Circuit puzzle
	main.player.teleport(Vector3(-10.1, 0.06, 39.5), 90.0, 5.0)
	main.flags.power_on = true
	main.flags.descended = true
	main.flags.relay_entered = true
	main.flags.platform_sighted = true
	main._apply_power_visuals(true)
	await _settle(10)
	main._on_interact_requested("relay_terminal")
	await _until_puzzle()
	await _settle(10)
	await _save("res://tests/screenshots/ui_circuit.png")
	check(main.ui.puzzle.visible, "circuit puzzle visible")
	# click one tile via helper to show lit path then screenshot again
	main.ui.puzzle._on_tile_pressed(Vector2i(0, 1))
	await _settle(4)
	await _save("res://tests/screenshots/ui_circuit_progress.png")
	main.ui.puzzle._request_close()
	await _pump([])

	# --- 8. Journal
	main.notes_read = {"signal_log": true, "missing_poster": true, "evac_poster": true, "whiteboard": true, "nurse_note": true, "drawing": true}
	main.flags.met_xiaoman = true
	main.flags.xiaoman_saved = true
	main.flags.xiaoman_left = true
	main.flags.cabinet_opened = true
	main.flags.power_on = true
	main._open_journal(false)
	await _settle(10)
	await _save("res://tests/screenshots/ui_journal.png")
	check(main.phase == "journal", "journal open")
	main._close_journal()
	await _settle(10)

	# --- 9. Pause
	main._open_pause()
	await _settle(10)
	await _save("res://tests/screenshots/ui_pause.png")
	check(main.phase == "paused", "pause open")
	# settings from pause
	main.ui._open_settings(true)
	await _settle(8)
	await _save("res://tests/screenshots/ui_settings.png")
	main.ui.close_settings()
	await _settle(4)
	await _save("res://tests/screenshots/ui_pause_after_settings.png")
	main._resume_from_pause()
	await _settle(8)

	print("SHOT_UI_DONE fails=", fails)
	quit(0 if fails == 0 else 1)


func _pump(plan: Array = [], stop_at_modal: bool = false, max_frames: int = 3000) -> void:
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
					var id: String = plan.pop_front()
					if not d.select_option_by_id(id):
						d.select_option_by_index(0)
				else:
					d.select_option_by_index(0)
			else:
				d.advance()
		elif main.phase == "ending":
			if main._ending_shown or main.ui.ending_root.visible:
				return
		elif stop_at_modal and main.phase == "modal" and main.ui.puzzle.visible:
			return
		elif main.phase == "playing" and not d.active and not main.ui.note_root.visible:
			return
		await process_frame
	print("PUMP_TIMEOUT phase=", main.phase)

func _until_choice(max_frames: int) -> void:
	for i in max_frames:
		var d = main.ui.dialogue
		if d.active and d.choices_visible:
			return
		if d.active and not d.choices_visible:
			if d._typing:
				d.advance()
			elif i % 4 == 0:
				d.advance()
		await process_frame

func _until_puzzle(max_frames: int = 600) -> void:
	for i in max_frames:
		if main.phase == "modal" and main.ui.puzzle.visible:
			return
		await process_frame

func _settle(frames: int) -> void:
	for i in frames:
		await process_frame

func _save(path: String) -> void:
	await RenderingServer.frame_post_draw
	var image := get_root().get_texture().get_image()
	image.save_png(ProjectSettings.globalize_path(path))
	print("saved ", path)
