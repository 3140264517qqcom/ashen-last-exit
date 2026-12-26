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

func _run() -> void:
	Engine.time_scale = 3.0
	main = load("res://scenes/main.tscn").instantiate()
	root.add_child(main)
	await process_frame
	await process_frame
	main._fast_mode = true
	main._on_start_requested()
	await _pump([])
	ck(main.phase == "playing", "new game reaches playing")

	var routes := [
		["alone", "leave_now", false],
		["ash", "leave_now", true],
		["witness", "broadcast_leave", false],
		["echo", "give_seat", true],
		["dawn", "broadcast_leave", true],
	]
	for r in routes:
		var expected: String = r[0]
		main.flags["boarded"] = true
		main.flags["xiaoman_with_you"] = bool(r[2])
		main.flags["truth_broadcast"] = false
		_resolve(expected, r[1])
		await _pump([])
		await _wait_until(func(): return main.ui.ending_root.visible and main.ui._fade_rect.color.a < 0.03)
		ck(main._last_ending == expected, "route %s via %s/xiaoman=%s -> %s" % [expected, r[1], r[2], main._last_ending])
		ck(bool(main.endings_unlocked.get(expected, false)), "archive unlocked %s" % expected)
		if expected == "witness":
			ck(bool(main.flags.truth_broadcast), "witness sets truth_broadcast")
		if expected == "echo":
			ck(bool(main.flags.truth_broadcast), "echo sets truth_broadcast")
		if expected == "ash" or expected == "alone":
			ck(not bool(main.flags.truth_broadcast), "no broadcast for %s" % expected)
		# restart into a fresh game for the next route (also tests the restart button path)
		main._on_ending_restart()
		await _pump([])
		ck(main.phase == "playing" and not bool(main.flags.boarded) and not bool(main.flags.met_xiaoman), "restart resets progress for next route")
		ck(not main.companion.visible and not main.echo_actor.visible, "actors reset after restart")
	print("ROUTING_RESULT fails=", fails)
	quit(0 if fails == 0 else 1)

func _resolve(expected: String, choice: String) -> void:
	# Jump to finale resolution without replaying the whole route.
	main._final_choice = choice
	main._resolve_finale(choice)

func _pump(plan: Array = [], max_frames: int = 6000) -> void:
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

func _wait_until(pred: Callable, max_frames: int = 4000) -> void:
	for i in max_frames:
		if pred.call():
			return
		await process_frame
	print("WAIT_TIMEOUT phase=", main.phase)
