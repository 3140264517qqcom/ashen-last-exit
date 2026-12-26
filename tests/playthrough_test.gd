extends SceneTree

## End-to-end story/logic test (fast mode + auto dialogue driver).

var main: Node
var fails := 0
var checks := 0

func _initialize() -> void:
	_run.call_deferred()

func check(cond: bool, name: String) -> void:
	checks += 1
	if cond:
		print("PASS  ", name)
	else:
		fails += 1
		print("FAIL  ", name)

func _run() -> void:
	Engine.time_scale = 3.0
	main = load("res://scenes/main.tscn").instantiate()
	root.add_child(main)
	await process_frame
	await process_frame
	main._fast_mode = true
	main._on_start_requested()
	await _pump([])
	check(main.phase == "playing", "start -> playing")
	check(main.player.active, "player active after intro")

	# radio
	main._on_interact_requested("radio_console")
	await _pump(["trust_zhou"])
	check(bool(main.flags.radio_contacted), "radio contacted")
	check(main.trust_zhou == 1, "trust choice recorded")
	check(main.phase == "playing", "back to playing after radio")

	# notes
	main._on_interact_requested("note_signal_log")
	await _pump([])
	check(main.notes_read.has("signal_log"), "read signal log")
	main._on_interact_requested("note_missing_poster")
	await _pump([])
	check(main.notes_read.has("missing_poster"), "read missing poster")

	# fuse
	main._on_interact_requested("fuse_pickup")
	await _pump([])
	check(bool(main.flags.fuse_taken), "fuse picked up")
	check(not main._fuse_mesh.visible, "fuse visual hidden")

	# xiaoman meeting
	main._start_xiaoman_meet()
	await _pump(["promise_xiaoman"])
	check(bool(main.flags.met_xiaoman), "met xiaoman")
	check(main.xiaoman_trust == 2, "xiaoman promise trust")
	check(main.companion.visible, "xiaoman visible in pharmacy")

	main._on_interact_requested("pharm_whiteboard")
	await _pump([])
	check(main.notes_read.has("whiteboard"), "read whiteboard")

	# cabinet keypad
	main._on_interact_requested("pharm_cabinet")
	await _pump([], true)
	check(main.phase == "modal" and main.ui.puzzle.visible, "cabinet keypad open")
	main.ui.puzzle.test_keypad_set("0000")
	check(not bool(main.flags.cabinet_opened) and main.ui.puzzle.visible, "wrong cabinet code rejected")
	main.ui.puzzle.test_keypad_set("1907")
	await _pump(["inject_xiaoman"])
	check(bool(main.flags.cabinet_opened), "cabinet opened")
	check(bool(main.flags.xiaoman_saved), "xiaoman injected")
	check(int(main.inventory.get("stabilizer", 0)) == 0, "stabilizer consumed")
	check(main.phase == "playing", "playing after cabinet flow")

	# ask xiaoman to follow
	main._on_interact_requested("pharm_xiaoman")
	await _pump(["follow_xiaoman"])
	check(bool(main.flags.xiaoman_following), "xiaoman following")
	check(main.companion.following, "companion actor following")

	# breaker puzzle
	main._on_interact_requested("breaker_panel")
	await _pump([], true)
	check(main.ui.puzzle.visible, "breaker puzzle open")
	main.ui.puzzle._execute_breaker()  # fails (incomplete)
	check(not bool(main.flags.power_on), "breaker incomplete rejected")
	main.ui.puzzle.test_toggle_feeder("B")
	main.ui.puzzle.test_toggle_feeder("G")
	main.ui.puzzle.test_toggle_feeder("V")
	main.ui.puzzle.test_toggle_feeder("S")
	main.ui.puzzle._execute_breaker()  # fails (wrong order)
	check(not bool(main.flags.power_on), "breaker wrong order rejected")
	main.ui.puzzle.test_toggle_feeder("B")
	main.ui.puzzle.test_toggle_feeder("B")
	main.ui.puzzle._execute_breaker()
	await _pump([])
	check(bool(main.flags.power_on), "breaker solved -> power on")
	check(main.phase == "playing", "playing after breaker flow")
	check(not main.echo_actor.visible, "echo hidden after jumpscare")

	# gate and descent
	main._on_interact_requested("gate_interact")
	await _pump(["descend_confirm"])
	check(bool(main.flags.gate_open), "gate opened")
	main.player.teleport(Vector3(0.0, 0.06, 12.9), 180.0, 0.0)
	main._close_gate_behind()
	check(bool(main.flags.descended), "descended flag set")
	await _wait(1.4)

	# platform sighting + relay entry
	main._play_platform_sighting()
	await _pump([])
	check(bool(main.flags.platform_sighted), "platform sighting done")
	main._start_relay_entry()
	await _pump([])
	check(bool(main.flags.relay_entered), "relay entered")

	# recorder
	main._on_interact_requested("relay_recorder")
	await _pump([])
	check(bool(main.flags.heard_yao), "heard yao recording")
	check(main.notes_read.has("yao_recording"), "yao recording in journal")
	check(main._yao_thought_done, "yao thought played")

	# circuit
	main._on_interact_requested("relay_terminal")
	await _pump([], true)
	check(main.phase == "modal" and main.ui.puzzle.visible, "circuit puzzle open")
	check(not main.ui.puzzle._evaluate_circuit()["connected"], "circuit starts unsolved")
	main.ui.puzzle.test_solve_circuit()
	await _pump([])
	check(bool(main.flags.relay_done), "relay done")
	check(bool(main.flags.chase_active), "chase started")
	check(bool(main.flags.truth_unlocked), "truth unlocked")
	check(main.notes_read.has("truth_archive"), "truth archive note unlocked")
	check(main.phase == "playing", "playing during chase")

	# death and retry
	main._on_chase_caught()
	await _pump([])
	await _wait_until(func(): return main.ui.ending_root.visible and main.ui._fade_rect.color.a < 0.03)
	check(main._last_ending == "caught", "caught ending shown")
	check(bool(main.endings_unlocked.get("caught", false)), "caught archived")
	check(main._retry_available, "retry available after chase death")
	main._on_ending_restart()
	await _wait_until(func(): return main.phase == "playing" and bool(main.flags.chase_active))
	check(main.phase == "playing" and bool(main.flags.chase_active), "retry resumes chase")
	check(main.player.global_position.x < -7.0, "retry placed in relay room")

	# departure console within chase
	main._on_interact_requested("departure_console")
	await _pump([], true)
	check(main.ui.puzzle.visible and main.phase == "modal", "departure keypad open")
	main.ui.puzzle.test_keypad_set("1234")
	check(not bool(main.flags.departure_code_ok), "wrong departure code rejected")
	main.ui.puzzle.test_keypad_set("4013")
	await _pump([])
	check(bool(main.flags.departure_code_ok), "departure code accepted")
	await _wait(1.5)
	check(main._train_door_open, "train door opened")
	check(main.phase == "playing", "playing after departure code")
	# stop echo from reaching player during the test
	main._chase_grace = 99.0

	main._on_interact_requested("train_door_enter")
	await _pump(["broadcast_leave"])
	await _wait_until(func(): return main.ui.ending_root.visible and main.ui._fade_rect.color.a < 0.03)
	check(main._last_ending == "dawn", "dawn ending resolved")
	check(bool(main.endings_unlocked.get("dawn", false)), "dawn archived")
	check(bool(main.flags.xiaoman_with_you), "xiaoman boarded with player")
	check(bool(main.flags.truth_broadcast), "truth broadcast flag set")

	main._on_ending_title()
	await _wait(0.6)
	check(main.phase == "menu", "back to title from ending")
	print("RESULT checks=", checks, " fails=", fails)
	quit(1 if fails > 0 else 0)


func _pump(plan: Array = [], stop_at_modal: bool = false, max_frames: int = 5000) -> void:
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
						print("WARN planned choice not found: ", id)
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
	print("PUMP_TIMEOUT phase=", main.phase, " dlg=", main.ui.dialogue.active, " note=", main.ui.note_root.visible)


func _wait(frames: int) -> void:
	for i in frames:
		await process_frame


func _wait_until(pred: Callable, max_frames: int = 2000) -> void:
	for i in max_frames:
		if pred.call():
			return
		await process_frame
	print("WAIT_TIMEOUT phase=", main.phase, " ending=", main._ending_shown)
