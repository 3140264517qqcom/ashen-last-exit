extends SceneTree

func _initialize() -> void:
	_run.call_deferred()

func _run() -> void:
	DirAccess.make_dir_recursive_absolute(ProjectSettings.globalize_path("res://tests/screenshots"))
	var main: Node = load("res://scenes/main.tscn").instantiate()
	root.add_child(main)
	await process_frame
	await process_frame
	for i in 12:
		await process_frame
	await RenderingServer.frame_post_draw
	await _save("res://tests/screenshots/title.png")
	main.ui.open_archive()
	await process_frame
	await RenderingServer.frame_post_draw
	await _save("res://tests/screenshots/archive.png")
	quit()

func _save(path: String) -> void:
	var image := get_root().get_texture().get_image()
	image.save_png(ProjectSettings.globalize_path(path))
	print("saved ", path, " ", image.get_size())
