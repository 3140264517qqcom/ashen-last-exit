extends SceneTree

var main: Node

func _initialize() -> void:
	_run.call_deferred()

func _run() -> void:
	main = load("res://scenes/main.tscn").instantiate()
	root.add_child(main)
	await process_frame
	await process_frame
	main._fast_mode = true
	main._on_start_requested()
	await _pump([])
	# speed through objective resets; now prime an endgame state for visual checks
	main.flags.radio_contacted = true
	main.flags.fuse_taken = true
	main.flags.power_on = true
	main.flags.gate_unlocked = true
	main.flags.gate_open = false
	main.flags.descended = true
	main.flags.platform_sighted = true
	main.flags.relay_entered = true
	main.flags.relay_done = true
	main.flags.truth_unlocked = true
	main.flags.met_xiaoman = true
	main.flags.cabinet_opened = true
	main.flags.xiaoman_saved = true
	main.flags.xiaoman_following = true
	main.flags.departure_code_ok = true
	main.flags.heard_yao = true
	main.notes_read = {"signal_log": true, "missing_poster": true, "evac_poster": true, "quarantine_poster": true, "whiteboard": true, "nurse_note": true, "drawing": true, "yao_recording": true, "truth_archive": true}
	main._apply_power_visuals(true)
	main._gate_root.visible = false
	main._gate_body.collision_layer = 0

	# ---- chase screenshot ----
	main.player.teleport(Vector3(-3.4, 0.06, 40.3), -61.0, 2.0)
	main._train_door_node.position.z = 1.86
	main._train_door_open = true
	main._start_chase()
	main._echo_release = 99.0
	main._chase_grace = 99.0
	main.echo_actor.show_at(Vector3(0.2, 0.0, 37.8), 0.0)
	main.echo_actor.face_position(main.player.global_position)
	main.echo_actor.anim_amount = 0.8
	main.player.force_look_at(Vector3(0.2, 1.55, 37.8))
	await _wait(24)
	await _save("res://tests/screenshots/g_chase.png")
	main.flags.chase_active = false
	main.echo_actor.hide_echo()
	main._stop_chase_audio()
	main._chase_grace = 0.0
	main._echo_release = 0.0
	main.phase = "playing"
	main.player.set_active(true)

	# ---- jumpscare frame ----
	main.player.teleport(Vector3(10.3, 0.06, -0.8), -90.0, 2.0)
	await _wait(8)
	main._run_echo_scare(1.3, false)
	await _wait(18)
	await _save("res://tests/screenshots/g_jumpscare.png")
	await _wait(110)
	main._scare_fx_time = 0.0
	main._resume_play()

	# ---- finale dialogue + choice ----
	main.player.teleport(Vector3(0.8, 0.06, 30.0), -90.0, 0.0)
	main.flags.boarded = false
	main.flags.chase_active = false
	main._train_door_node.position.z = 1.86
	main._train_door_open = true
	main.flags.departure_code_ok = true
	main._begin_boarding()
	await _until_choice(1500)
	await _wait(16)
	await _save("res://tests/screenshots/ui_finale_choice.png")
	print("finale choice visible=", main.ui.dialogue.choices_visible, " options=", main.ui.dialogue._options.size())
	main.ui.dialogue.select_option_by_id("broadcast_leave")
	await _pump([])
	await _wait_until(func(): return main.ui.ending_root.visible and main.ui._fade_rect.color.a < 0.03)
	await _wait(20)
	await _save("res://tests/screenshots/ending_dawn_screen.png")

	# ---- other endings visual check ----
	for id in ["echo", "ash", "alone", "witness"]:
		await main._finish_ending(id, false, id)
		await _wait(18)
		await _save("res://tests/screenshots/ending_%s_screen.png" % id)
	print("FINALE_SHOTS_DONE")
	quit()

func _pump(plan: Array = [], max_frames: int = 4000) -> void:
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
		elif main.phase == "ending":
			if main._ending_shown or main.ui.ending_root.visible:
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
			elif i % 3 == 0:
				d.advance()
		await process_frame

func _wait(frames: int) -> void:
	for i in frames:
		await process_frame

func _wait_until(pred: Callable, max_frames: int = 3000) -> void:
	for i in max_frames:
		if pred.call():
			return
		await process_frame

func _save(path: String) -> void:
	await RenderingServer.frame_post_draw
	var image := get_root().get_texture().get_image()
	image.save_png(ProjectSettings.globalize_path(path))
	print("saved ", path)
