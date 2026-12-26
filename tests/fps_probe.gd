extends SceneTree

func _initialize() -> void:
	_run.call_deferred()

func _measure(label: String, n: int = 90) -> void:
	await process_frame
	var t0 := Time.get_ticks_usec()
	for i in n:
		await process_frame
	var ms := float(Time.get_ticks_usec() - t0) / 1000.0 / float(n)
	print("FPS ", label, ": ", round(1000.0 / ms * 10.0) / 10.0, " fps  (", round(ms * 100.0) / 100.0, " ms/frame)")

func _run() -> void:
	var main: Node = load("res://scenes/main.tscn").instantiate()
	root.add_child(main)
	await process_frame
	await process_frame
	await _measure("title")
	main._fast_mode = true
	main._on_start_requested()
	main._skip_intro = true
	# wait for playing
	for i in 1000:
		if main.phase == "playing":
			break
		await process_frame
	await _measure("signal_room_off")
	main._apply_power_visuals(true)
	main.flags.power_on = true
	main.player.teleport(Vector3(-4.6, 0.06, 6.0), 20.0, 0.0)
	await _measure("hall_on")
	main.player.teleport(Vector3(-1.5, 0.06, 25.0), 190.0, 0.0)
	await _measure("platform_on")
	quit()
