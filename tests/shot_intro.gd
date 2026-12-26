extends SceneTree

func _initialize() -> void:
	_run.call_deferred()

func _run() -> void:
	var main: Node = load("res://scenes/main.tscn").instantiate()
	root.add_child(main)
	await process_frame
	await process_frame
	main.ui.show_title(false)
	main.ui.show_intro(true)
	main.ui.set_intro_slide(StoryData.INTRO_SLIDES[2])
	for n in [main.ui._intro_title, main.ui._intro_body, main.ui._intro_eyebrow]:
		n.modulate = Color(1, 1, 1, 1)
	for i in 8:
		await process_frame
	await RenderingServer.frame_post_draw
	get_root().get_texture().get_image().save_png(ProjectSettings.globalize_path("res://tests/screenshots/intro_slide.png"))
	print("saved intro")
	quit()
