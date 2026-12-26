extends SceneTree

var main: Node

func _initialize() -> void:
	_run.call_deferred()

func _run() -> void:
	var t0 := Time.get_ticks_msec()
	main = load("res://scenes/main.tscn").instantiate()
	root.add_child(main)
	await process_frame
	await process_frame
	print("BOOT_MS=", Time.get_ticks_msec() - t0)
	main._fast_mode = true
	main._skip_intro = true
	await main._start_new_game()
	await _settle(20)
	await _save("res://tests/screenshots/g_signal_start.png")

	# hall, power off
	main.player.teleport(Vector3(-4.9, 0.06, 6.2), 18.0, 0.0)
	await _settle(12)
	await _save("res://tests/screenshots/g_hall_off.png")

	# pharmacy, power off
	main.flags["met_xiaoman"] = true
	main.flags["radio_contacted"] = true
	await _settle(2)
	main.player.teleport(Vector3(-8.6, 0.06, -4.0), 32.0, 2.0)
	await _settle(12)
	await _save("res://tests/screenshots/g_pharmacy_off.png")

	# power on visual pass
	main.flags["power_on"] = true
	main._apply_power_visuals(true)
	await _settle(12)
	main.player.teleport(Vector3(-4.6, 0.06, 6.0), 20.0, 1.0)
	await _settle(16)
	await _save("res://tests/screenshots/g_hall_on.png")
	main.player.teleport(Vector3(8.5, 0.06, -2.6), -113.0, 2.0)
	await _settle(16)
	await _save("res://tests/screenshots/g_power_room.png")
	# corridor view
	main.player.teleport(Vector3(0.0, 0.06, 8.0), 180.0, 0.0)
	await _settle(16)
	await _save("res://tests/screenshots/g_corridor.png")

	# platform, power on
	main.flags["descended"] = true
	main.flags["gate_open"] = false
	main.flags["gate_unlocked"] = true
	main.flags["platform_sighted"] = true
	main._gate_root.visible = false
	main._gate_body.collision_layer = 0
	main.player.teleport(Vector3(-1.4, 0.06, 24.8), 190.0, 1.0)
	await _settle(20)
	await _save("res://tests/screenshots/g_platform.png")
	main.player.teleport(Vector3(-4.2, 0.06, 38.6), 117.0, 0.0)
	await _settle(16)
	await _save("res://tests/screenshots/g_platform_west.png")
	main.player.teleport(Vector3(-2.3, 0.06, 31.6), -74.0, 2.0)
	await _settle(16)
	await _save("res://tests/screenshots/g_train_door.png")
	print("DONE_MS=", Time.get_ticks_msec() - t0)
	quit()

func _settle(frames: int) -> void:
	for i in frames:
		await process_frame

func _save(path: String) -> void:
	await RenderingServer.frame_post_draw
	var image := get_root().get_texture().get_image()
	image.save_png(ProjectSettings.globalize_path(path))
	print("saved ", path)
