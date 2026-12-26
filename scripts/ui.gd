extends CanvasLayer

## All menus, HUD, notes, journal, ending screens, and the 2D post-process.

signal start_requested
signal quit_requested
signal sound_requested(name: String)
signal settings_changed(volume: float, sens_scale: float, fullscreen: bool)
signal note_closed
signal pause_resume
signal pause_journal
signal pause_title
signal pause_quit
signal journal_closed
signal journal_note_requested(id: String)
signal ending_restart
signal ending_title

const DialogueBox := preload("res://scripts/dialogue_box.gd")
const PuzzleUI := preload("res://scripts/puzzle_ui.gd")
const POST_SHADER := preload("res://shaders/post_process.gdshader")

var dialogue: Control
var puzzle: Control

var _post_layer: CanvasLayer
var _post_mat: ShaderMaterial
var _post_rect: ColorRect
var _fade_rect: ColorRect
var _flash_rect: ColorRect

var title_root: Control
var intro_root: Control
var hud_root: Control
var note_root: Control
var pause_root: Control
var journal_root: Control
var ending_root: Control
var finale_root: Control
var archive_root: Control
var settings_root: Control

# title
var _title_archive_count: Label
var _archive_grid: GridContainer
var _archive_count_label: Label
# hud
var _hud_location: Label
var _hud_objective: Label
var _hud_optional: Label
var _hud_optional_panel: PanelContainer
var _hud_timer: Label
var _hud_timer_caption: Label
var _hud_signal: Label
var _hud_inventory: HBoxContainer
var _hud_prompt: PanelContainer
var _hud_prompt_label: Label
var _hud_crosshair: Label
var _hud_toast: PanelContainer
var _hud_toast_label: Label
var _hud_controls: Label
var _toast_time := 0.0
var _hud_obj_panel: PanelContainer
# intro
var _intro_eyebrow: Label
var _intro_title: Label
var _intro_body: Label
var _intro_accent: ColorRect
# note
var _note_eyebrow: Label
var _note_title: Label
var _note_tag: Label
var _note_body: RichTextLabel
var _note_scroll: ScrollContainer
var _note_hint: Label
var _note_guard := 0.0
var _note_sfx_done := false
# pause / settings
var _settings_from_pause := false
var _vol_slider: HSlider
var _sens_slider: HSlider
var _fullscreen_toggle: CheckButton
var _vol_value_label: Label
var _sens_value_label: Label
var _pause_resume_btn: Button
# journal
var _journal_objective: Label
var _journal_optional: Label
var _journal_status: VBoxContainer
var _journal_list: VBoxContainer
var _journal_count: Label
# ending
var _ending_bg: TextureRect
var _ending_tag: Label
var _ending_title: Label
var _ending_english: Label
var _ending_body: RichTextLabel
var _ending_stats: Label
var _ending_block: Control
var _ending_restart_btn: Button
# finale
var _finale_title: Label
# archive/settings persistent
var _archive_unlocked: Dictionary = {}
var _archive_seen := 0
var _settings_volume := 0.8
var _settings_sens := 1.0
var _settings_fullscreen := false
var _journal_mode := false


func _ready() -> void:
	layer = 10
	process_mode = Node.PROCESS_MODE_ALWAYS
	_build_post_layer()
	_build_title()
	_build_intro()
	_build_hud()
	_build_finale()
	_build_journal()
	_build_pause()
	_build_note()
	_build_ending()
	_build_archive()
	_build_settings()

	dialogue = DialogueBox.new()
	dialogue.name = "Dialogue"
	dialogue.z_index = 15
	add_child(dialogue)
	dialogue.sfx_event.connect(_on_sfx_event)
	dialogue.blip.connect(_on_dialogue_blip)

	puzzle = PuzzleUI.new()
	puzzle.name = "Puzzle"
	puzzle.z_index = 18
	add_child(puzzle)
	puzzle.sfx.connect(_on_sfx_event)
	puzzle.closed.connect(_on_puzzle_closed)
	puzzle.solved.connect(_on_puzzle_solved_internal)

	_flash_rect = ColorRect.new()
	_flash_rect.color = Color(1.0, 0.32, 0.16, 0.0)
	_flash_rect.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_flash_rect.z_index = 90
	US.full_rect(_flash_rect)
	add_child(_flash_rect)

	_fade_rect = ColorRect.new()
	_fade_rect.color = Color(0.004, 0.009, 0.011, 0.0)
	_fade_rect.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_fade_rect.z_index = 100
	US.full_rect(_fade_rect)
	add_child(_fade_rect)
	set_process(true)


func _on_sfx_event(name: String) -> void:
	sound_requested.emit(name)


func _on_dialogue_blip(speaker: String) -> void:
	var nm := "text_blip"
	if speaker == "周渡":
		nm = "text_blip_radio"
	if not dialogue.instant_mode:
		sound_requested.emit(nm)


func _on_puzzle_closed() -> void:
	sound_requested.emit("ui_back")
	puzzle_closed.emit()


signal puzzle_closed
signal puzzle_solved(context: String)


func _on_puzzle_solved_internal(context: String) -> void:
	puzzle_solved.emit(context)


# ===========================================================================
# Post-processing layer
# ===========================================================================
func _build_post_layer() -> void:
	_post_layer = CanvasLayer.new()
	_post_layer.layer = 3
	add_child(_post_layer)
	var bbc := BackBufferCopy.new()
	bbc.copy_mode = BackBufferCopy.COPY_MODE_VIEWPORT
	_post_layer.add_child(bbc)
	_post_rect = ColorRect.new()
	_post_rect.mouse_filter = Control.MOUSE_FILTER_IGNORE
	US.full_rect(_post_rect)
	_post_mat = ShaderMaterial.new()
	_post_mat.shader = POST_SHADER
	_post_rect.material = _post_mat
	_post_layer.add_child(_post_rect)


func set_post_fx(params: Dictionary) -> void:
	if _post_mat == null:
		return
	for k in params.keys():
		_post_mat.set_shader_parameter(k, params[k])


func set_fade(alpha: float) -> void:
	_fade_rect.color.a = clampf(alpha, 0.0, 1.0)


func set_letterbox(on: bool) -> void:
	# Reserved for cutscenes: soft dark bands via post process darkness is enough.
	pass


# ===========================================================================
# Title
# ===========================================================================
func _build_title() -> void:
	title_root = Control.new()
	title_root.name = "Title"
	title_root.z_index = 2
	US.full_rect(title_root)
	add_child(title_root)

	var bg := TextureRect.new()
	bg.texture = load("res://assets/renders/title_bg.png")
	bg.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	bg.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_COVERED
	bg.mouse_filter = Control.MOUSE_FILTER_IGNORE
	bg.modulate = Color(0.88, 0.9, 0.9)
	US.full_rect(bg)
	title_root.add_child(bg)

	# left readability gradient
	var left := US.gradient_rect(
		[Color(0.012, 0.026, 0.031, 0.97), Color(0.012, 0.026, 0.031, 0.88), Color(0.012, 0.026, 0.031, 0.42), Color(0.012, 0.026, 0.031, 0.0)],
		[0.0, 0.3, 0.58, 0.82], Vector2(0, 0.5), Vector2(1, 0.5), true)
	US.full_rect(left)
	title_root.add_child(left)

	# bottom vignette gradient
	var bottom := US.gradient_rect(
		[Color(0.006, 0.016, 0.019, 0.0), Color(0.006, 0.016, 0.019, 0.5), Color(0.006, 0.016, 0.019, 0.93)],
		[0.0, 0.55, 1.0], Vector2(0, 0), Vector2(0, 1), false)
	US.full_rect(bottom)
	title_root.add_child(bottom)

	# embers rising over the key art
	var p := CPUParticles2D.new()
	p.amount = 38
	p.lifetime = 14.0
	p.preprocess = 14.0
	p.emission_shape = CPUParticles2D.EMISSION_SHAPE_RECTANGLE
	p.emission_rect_extents = Vector2(650, 290)
	p.position = Vector2(640, 520)
	p.direction = Vector2(0.35, -1.0)
	p.spread = 28.0
	p.gravity = Vector2(2, -5)
	p.initial_velocity_min = 8.0
	p.initial_velocity_max = 30.0
	p.scale_amount_min = 0.05
	p.scale_amount_max = 0.16
	p.color = Color(1.0, 0.64, 0.31, 0.65)
	p.texture = load("res://assets/textures/ember.png")
	title_root.add_child(p)

	# Hero typography, top-left
	var hero := MarginContainer.new()
	hero.anchor_left = 0.0
	hero.anchor_top = 0.0
	hero.anchor_right = 0.0
	hero.anchor_bottom = 0.0
	hero.offset_left = 86
	hero.offset_top = 46
	hero.offset_right = 770
	hero.offset_bottom = 430
	hero.mouse_filter = Control.MOUSE_FILTER_IGNORE
	title_root.add_child(hero)
	var hv := VBoxContainer.new()
	hv.add_theme_constant_override("separation", 0)
	hv.mouse_filter = Control.MOUSE_FILTER_IGNORE
	hero.add_child(hv)

	var series := HBoxContainer.new()
	series.add_theme_constant_override("separation", 12)
	hv.add_child(series)
	var bar := ColorRect.new()
	bar.color = US.C_ORANGE
	bar.custom_minimum_size = Vector2(4, 18)
	bar.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	series.add_child(bar)
	series.add_child(US.label("澜城地铁 · 13 号线  /  应急频段 CH 07", 16, US.C_AMBER, "bold"))
	hv.add_child(US.spacer(0, 12))

	var title_row := HBoxContainer.new()
	title_row.add_theme_constant_override("separation", 22)
	hv.add_child(title_row)
	var big := US.label("烬城", 152, US.C_BONE, "heavy")
	big.add_theme_color_override("font_shadow_color", Color(0, 0, 0, 0.7))
	big.add_theme_constant_override("shadow_offset_x", 0)
	big.add_theme_constant_override("shadow_offset_y", 6)
	big.add_theme_constant_override("shadow_outline_size", 10)
	title_row.add_child(big)

	var sub_col := VBoxContainer.new()
	sub_col.add_theme_constant_override("separation", 2)
	sub_col.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	title_row.add_child(sub_col)
	var sub_mid := HBoxContainer.new()
	sub_mid.add_theme_constant_override("separation", 14)
	sub_col.add_child(sub_mid)
	sub_mid.add_child(US.label("末班撤离", 58, US.C_BONE, "heavy"))
	var tag_box := VBoxContainer.new()
	tag_box.add_theme_constant_override("separation", 0)
	tag_box.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	sub_mid.add_child(tag_box)
	tag_box.add_child(US.label("ASHFALL", 17, US.C_AMBER, "mono"))
	tag_box.add_child(US.label("LAST EXIT", 17, US.C_MUTED, "mono"))
	sub_col.add_child(US.spacer(0, 6))
	sub_col.add_child(US.label("零点四十，别回头。", 21, US.C_BONE_DIM, "serif"))

	hv.add_child(US.spacer(0, 14))
	var rule := HBoxContainer.new()
	rule.add_theme_constant_override("separation", 10)
	hv.add_child(rule)
	var rule_line := ColorRect.new()
	rule_line.color = Color(US.C_AMBER.r, US.C_AMBER.g, US.C_AMBER.b, 0.75)
	rule_line.custom_minimum_size = Vector2(62, 2)
	rule_line.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	rule.add_child(rule_line)
	rule.add_child(US.label("第一人称 3D 恐怖末日逃杀  /  单人  /  中文", 16, US.C_MUTED, "body"))

	# Menu, bottom-left
	var menu := VBoxContainer.new()
	menu.anchor_left = 0.0
	menu.anchor_top = 1.0
	menu.anchor_right = 0.0
	menu.anchor_bottom = 1.0
	menu.offset_left = 88
	menu.offset_top = -428
	menu.offset_right = 520
	menu.offset_bottom = -36
	menu.alignment = BoxContainer.ALIGNMENT_END
	menu.add_theme_constant_override("separation", 9)
	title_root.add_child(menu)

	var start_btn := US.menu_button("开始逃亡", 420)
	start_btn.pressed.connect(_on_start_pressed)
	menu.add_child(start_btn)
	var archive_btn := US.menu_button("结局档案", 420)
	archive_btn.name = "ArchiveButton"
	archive_btn.pressed.connect(open_archive)
	menu.add_child(archive_btn)
	_title_archive_count = US.label("0 / 6", 18, US.C_AMBER, "mono")
	_title_archive_count.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT
	_title_archive_count.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	_title_archive_count.anchor_left = 1.0
	_title_archive_count.anchor_right = 1.0
	_title_archive_count.anchor_top = 0.0
	_title_archive_count.anchor_bottom = 1.0
	_title_archive_count.offset_left = -100
	_title_archive_count.offset_right = -24
	_title_archive_count.mouse_filter = Control.MOUSE_FILTER_IGNORE
	archive_btn.add_child(_title_archive_count)
	var settings_btn := US.menu_button("设置", 420)
	settings_btn.pressed.connect(_on_title_settings_pressed)
	menu.add_child(settings_btn)
	var quit_btn := US.menu_button("退出", 420)
	quit_btn.pressed.connect(_on_quit_pressed)
	menu.add_child(quit_btn)
	menu.add_child(US.spacer(0, 6))
	menu.add_child(US.label("WASD 移动  ·  鼠标视角  ·  E 交互  ·  F 手电  ·  Shift 奔跑", 14, US.C_FAINT, "body"))

	# bottom-right state card
	var card := VBoxContainer.new()
	card.anchor_left = 1.0
	card.anchor_top = 1.0
	card.anchor_right = 1.0
	card.anchor_bottom = 1.0
	card.offset_left = -360
	card.offset_top = -142
	card.offset_right = -34
	card.offset_bottom = -28
	card.alignment = BoxContainer.ALIGNMENT_END
	card.add_theme_constant_override("separation", 3)
	title_root.add_child(card)
	var state_top := US.label("澜城 · 封城第 19 日", 15, US.C_AMBER, "bold")
	state_top.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT
	card.add_child(state_top)
	var state_mid := US.label("距净化协议  00:40", 24, US.C_BONE, "bold")
	state_mid.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT
	card.add_child(state_mid)
	var state_bot := US.label("V1.0  /  ASHFALL: LAST EXIT", 13, US.C_FAINT, "mono")
	state_bot.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT
	card.add_child(state_bot)


func set_archive(unlocked: Dictionary) -> void:
	_archive_unlocked = unlocked.duplicate()
	_archive_seen = 0
	for k in StoryData.ARCHIVE_ORDER:
		if bool(_archive_unlocked.get(k, false)):
			_archive_seen += 1
	if _title_archive_count:
		_title_archive_count.text = "%d / %d" % [_archive_seen, StoryData.ARCHIVE_ORDER.size()]
	if _archive_grid:
		_rebuild_archive_cards()
	if _archive_count_label:
		_archive_count_label.text = "%d / %d" % [_archive_seen, StoryData.ARCHIVE_ORDER.size()]


func _on_start_pressed() -> void:
	sound_requested.emit("ui_click")
	start_requested.emit()


func _on_quit_pressed() -> void:
	quit_requested.emit()


func _on_title_settings_pressed() -> void:
	sound_requested.emit("ui_click")
	_open_settings(false)


func show_title(visible_flag: bool = true) -> void:
	title_root.visible = visible_flag
	if not visible_flag:
		archive_root.visible = false
		settings_root.visible = false


func show_hud(flag: bool) -> void:
	hud_root.visible = flag
	if not flag:
		set_prompt_text("")


# ===========================================================================
# Archive overlay
# ===========================================================================
func _build_archive() -> void:
	archive_root = Control.new()
	archive_root.name = "Archive"
	archive_root.z_index = 30
	US.full_rect(archive_root)
	add_child(archive_root)
	var dim := ColorRect.new()
	dim.color = Color(0.006, 0.015, 0.018, 0.9)
	US.full_rect(dim)
	archive_root.add_child(dim)
	var center := CenterContainer.new()
	US.full_rect(center)
	archive_root.add_child(center)
	var panel := US.panel(Color(0.022, 0.052, 0.058, 0.985), Color(0.45, 0.6, 0.57, 0.5), 6, 1)
	panel.custom_minimum_size = Vector2(1120, 0)
	center.add_child(panel)
	var m := US.margin_box(36, 26, 36, 24)
	panel.add_child(m)
	var v := VBoxContainer.new()
	v.add_theme_constant_override("separation", 12)
	m.add_child(v)
	var h := HBoxContainer.new()
	v.add_child(h)
	var title_v := VBoxContainer.new()
	title_v.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	h.add_child(title_v)
	title_v.add_child(US.label("ENDINGS ARCHIVE // 终点档案", 14, US.C_AMBER, "mono"))
	title_v.add_child(US.label("结局档案", 36, US.C_BONE, "bold"))
	_archive_count_label = US.label("0 / 6", 30, US.C_AMBER, "mono")
	_archive_count_label.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	h.add_child(_archive_count_label)
	v.add_child(US.hline(US.C_LINE))
	_archive_grid = GridContainer.new()
	_archive_grid.columns = 2
	_archive_grid.add_theme_constant_override("h_separation", 14)
	_archive_grid.add_theme_constant_override("v_separation", 12)
	v.add_child(_archive_grid)
	_rebuild_archive_cards()
	var foot := HBoxContainer.new()
	foot.add_theme_constant_override("separation", 14)
	v.add_child(foot)
	var tip := US.label("不同选择会通向不同的零点四十。已解锁的结局会永久保存在档案中。", 15, US.C_MUTED, "body")
	tip.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	foot.add_child(tip)
	var close_b := US.button("返回  [Esc]", 18, "bold", HORIZONTAL_ALIGNMENT_CENTER)
	close_b.custom_minimum_size = Vector2(170, 44)
	close_b.pressed.connect(close_archive)
	foot.add_child(close_b)
	archive_root.visible = false


func _rebuild_archive_cards() -> void:
	if _archive_grid == null:
		return
	for c in _archive_grid.get_children():
		_archive_grid.remove_child(c)
		c.queue_free()
	for id in StoryData.ARCHIVE_ORDER:
		var data: Dictionary = StoryData.ENDINGS[id]
		var unlocked := bool(_archive_unlocked.get(id, false))
		var panel := US.panel(Color(0.032, 0.073, 0.08, 0.9) if unlocked else Color(0.022, 0.045, 0.05, 0.7),
			Color(US.C_AMBER.r, US.C_AMBER.g, US.C_AMBER.b, 0.42) if unlocked else Color(0.3, 0.42, 0.4, 0.26), 3, 1)
		panel.custom_minimum_size = Vector2(514, 128)
		var m := US.margin_box(18, 12, 18, 12)
		panel.add_child(m)
		var h := HBoxContainer.new()
		h.add_theme_constant_override("separation", 16)
		m.add_child(h)
		var idx_text := ("%02d" % int(data["index"])) if int(data["index"]) > 0 else "✕"
		var num := US.label(idx_text, 30, US.C_AMBER if unlocked else US.C_FAINT, "mono")
		num.custom_minimum_size.x = 52
		num.size_flags_vertical = Control.SIZE_SHRINK_CENTER
		h.add_child(num)
		var v := VBoxContainer.new()
		v.add_theme_constant_override("separation", 2)
		v.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		h.add_child(v)
		if unlocked:
			var tr := HBoxContainer.new()
			tr.add_theme_constant_override("separation", 12)
			v.add_child(tr)
			tr.add_child(US.label(String(data["title"]), 25, US.C_BONE, "bold"))
			var en := US.label(String(data["english"]), 13, US.C_AMBER, "mono")
			en.size_flags_vertical = Control.SIZE_SHRINK_CENTER
			tr.add_child(en)
			var sum: Label = US.label(String(data["summary"]), 16, US.C_BONE_DIM, "body")
			sum.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
			sum.custom_minimum_size.x = 380
			v.add_child(sum)
		else:
			v.add_child(US.label("？？？  ·  未解锁", 25, US.C_MUTED, "bold"))
			var hint: Label = US.label("线索：" + String(data["hint"]), 16, US.C_FAINT, "body")
			hint.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
			hint.custom_minimum_size.x = 380
			v.add_child(hint)
		_archive_grid.add_child(panel)


func open_archive() -> void:
	sound_requested.emit("ui_click")
	_rebuild_archive_cards()
	archive_root.visible = true


func close_archive() -> void:
	sound_requested.emit("ui_back")
	archive_root.visible = false


# ===========================================================================
# Settings overlay
# ===========================================================================
func _build_settings() -> void:
	settings_root = Control.new()
	settings_root.name = "Settings"
	settings_root.z_index = 60
	US.full_rect(settings_root)
	add_child(settings_root)
	var dim := ColorRect.new()
	dim.color = Color(0.006, 0.015, 0.018, 0.82)
	US.full_rect(dim)
	settings_root.add_child(dim)
	var center := CenterContainer.new()
	US.full_rect(center)
	settings_root.add_child(center)
	var panel := US.panel(Color(0.024, 0.055, 0.061, 0.99), Color(0.45, 0.6, 0.57, 0.52), 6, 1)
	panel.custom_minimum_size = Vector2(620, 0)
	center.add_child(panel)
	var m := US.margin_box(34, 26, 34, 24)
	panel.add_child(m)
	var v := VBoxContainer.new()
	v.add_theme_constant_override("separation", 14)
	m.add_child(v)
	v.add_child(US.label("SETTINGS // 系统", 14, US.C_AMBER, "mono"))
	v.add_child(US.label("设置", 34, US.C_BONE, "bold"))
	v.add_child(US.hline(US.C_LINE))

	var vol_row := VBoxContainer.new()
	vol_row.add_theme_constant_override("separation", 2)
	v.add_child(vol_row)
	var vol_head := HBoxContainer.new()
	vol_row.add_child(vol_head)
	var vl := US.label("主音量", 19, US.C_BONE, "bold")
	vl.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	vol_head.add_child(vl)
	_vol_value_label = US.label("80%", 17, US.C_AMBER, "mono")
	vol_head.add_child(_vol_value_label)
	_vol_slider = HSlider.new()
	_vol_slider.min_value = 0.0
	_vol_slider.max_value = 1.0
	_vol_slider.step = 0.05
	_vol_slider.custom_minimum_size = Vector2(540, 28)
	_vol_slider.value_changed.connect(_on_volume_changed)
	vol_row.add_child(_vol_slider)

	var sens_row := VBoxContainer.new()
	sens_row.add_theme_constant_override("separation", 2)
	v.add_child(sens_row)
	var sens_head := HBoxContainer.new()
	sens_row.add_child(sens_head)
	var sl := US.label("鼠标灵敏度", 19, US.C_BONE, "bold")
	sl.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	sens_head.add_child(sl)
	_sens_value_label = US.label("1.00×", 17, US.C_AMBER, "mono")
	sens_head.add_child(_sens_value_label)
	_sens_slider = HSlider.new()
	_sens_slider.min_value = 0.35
	_sens_slider.max_value = 1.8
	_sens_slider.step = 0.05
	_sens_slider.custom_minimum_size = Vector2(540, 28)
	_sens_slider.value_changed.connect(_on_sens_changed)
	sens_row.add_child(_sens_slider)

	_fullscreen_toggle = CheckButton.new()
	_fullscreen_toggle.text = "全屏显示"
	_fullscreen_toggle.focus_mode = Control.FOCUS_NONE
	_fullscreen_toggle.add_theme_font_override("font", US.font("bold"))
	_fullscreen_toggle.add_theme_font_size_override("font_size", 18)
	_fullscreen_toggle.add_theme_color_override("font_color", US.C_BONE)
	_fullscreen_toggle.toggled.connect(_on_fullscreen_toggled)
	v.add_child(_fullscreen_toggle)

	var foot := HBoxContainer.new()
	foot.add_theme_constant_override("separation", 12)
	v.add_child(US.spacer(0, 4))
	v.add_child(foot)
	var note := US.label("设置会立即生效，并保存在本机。", 15, US.C_MUTED, "body")
	note.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	foot.add_child(note)
	var close_b := US.button("完成  [Esc]", 18, "bold", HORIZONTAL_ALIGNMENT_CENTER)
	close_b.custom_minimum_size = Vector2(160, 44)
	close_b.pressed.connect(close_settings)
	foot.add_child(close_b)
	settings_root.visible = false


func _open_settings(from_pause: bool) -> void:
	_settings_from_pause = from_pause
	_vol_slider.set_value_no_signal(_settings_volume)
	_sens_slider.set_value_no_signal(_settings_sens)
	_fullscreen_toggle.set_pressed_no_signal(_settings_fullscreen)
	_vol_value_label.text = "%d%%" % int(round(_settings_volume * 100.0))
	_sens_value_label.text = "%.2f×" % _settings_sens
	settings_root.visible = true


func close_settings() -> void:
	sound_requested.emit("ui_back")
	settings_root.visible = false


func _on_volume_changed(value: float) -> void:
	_settings_volume = value
	_vol_value_label.text = "%d%%" % int(round(value * 100.0))
	settings_changed.emit(_settings_volume, _settings_sens, _settings_fullscreen)


func _on_sens_changed(value: float) -> void:
	_settings_sens = value
	_sens_value_label.text = "%.2f×" % value
	settings_changed.emit(_settings_volume, _settings_sens, _settings_fullscreen)


func _on_fullscreen_toggled(value: bool) -> void:
	_settings_fullscreen = value
	settings_changed.emit(_settings_volume, _settings_sens, _settings_fullscreen)


func apply_settings_values(volume: float, sens_scale: float, fullscreen: bool) -> void:
	_settings_volume = clampf(volume, 0.0, 1.0)
	_settings_sens = clampf(sens_scale, 0.35, 1.8)
	_settings_fullscreen = fullscreen
	if _vol_slider:
		_vol_slider.set_value_no_signal(_settings_volume)
		_sens_slider.set_value_no_signal(_settings_sens)
		_fullscreen_toggle.set_pressed_no_signal(_settings_fullscreen)
		_vol_value_label.text = "%d%%" % int(round(_settings_volume * 100.0))
		_sens_value_label.text = "%.2f×" % _settings_sens


# ===========================================================================
# Intro
# ===========================================================================
func _build_intro() -> void:
	intro_root = Control.new()
	intro_root.name = "Intro"
	intro_root.z_index = 25
	intro_root.mouse_filter = Control.MOUSE_FILTER_STOP
	US.full_rect(intro_root)
	add_child(intro_root)
	var bg := TextureRect.new()
	bg.texture = load("res://assets/ui/ui_bg_teal.png")
	bg.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	bg.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_COVERED
	bg.mouse_filter = Control.MOUSE_FILTER_IGNORE
	US.full_rect(bg)
	intro_root.add_child(bg)
	var dim := ColorRect.new()
	dim.color = Color(0.0, 0.01, 0.012, 0.5)
	dim.mouse_filter = Control.MOUSE_FILTER_IGNORE
	US.full_rect(dim)
	intro_root.add_child(dim)

	var margin := US.margin_box(104, 120, 104, 60)
	US.full_rect(margin)
	margin.mouse_filter = Control.MOUSE_FILTER_IGNORE
	intro_root.add_child(margin)
	var v := VBoxContainer.new()
	v.add_theme_constant_override("separation", 16)
	v.size_flags_vertical = Control.SIZE_EXPAND_FILL
	margin.add_child(v)
	var top_space := Control.new()
	top_space.custom_minimum_size.y = 102
	v.add_child(top_space)
	_intro_eyebrow = US.label("ASHFALL // 封城第 19 日", 19, US.C_AMBER, "mono")
	v.add_child(_intro_eyebrow)
	var row := HBoxContainer.new()
	row.add_theme_constant_override("separation", 22)
	v.add_child(row)
	_intro_accent = ColorRect.new()
	_intro_accent.color = US.C_AMBER
	_intro_accent.custom_minimum_size = Vector2(5, 88)
	row.add_child(_intro_accent)
	_intro_title = US.label("澜城 · 归鸿站", 66, US.C_BONE, "heavy")
	row.add_child(_intro_title)
	v.add_child(US.spacer(0, 4))
	_intro_body = US.label("灰潮爆发的第十九天。整座城市被划为净化区。", 27, US.C_BONE_DIM, "serif")
	v.add_child(_intro_body)
	var exp := Control.new()
	exp.size_flags_vertical = Control.SIZE_EXPAND_FILL
	v.add_child(exp)
	var hint := US.label("点击画面 / 按 E 跳过序章", 15, US.C_FAINT, "body")
	hint.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT
	v.add_child(hint)
	var footer := US.label("澜城地铁 · 归鸿站  /  应急频段 CH 07", 14, US.C_FAINT, "mono")
	v.add_child(footer)
	intro_root.visible = false


func set_intro_slide(slide: Dictionary) -> void:
	_intro_eyebrow.text = String(slide.get("eyebrow", ""))
	_intro_title.text = String(slide.get("title", ""))
	_intro_body.text = String(slide.get("body", ""))
	var accent := String(slide.get("accent", "amber"))
	var col := US.C_AMBER
	if accent == "teal":
		col = US.C_TEAL
	elif accent == "bone":
		col = US.C_BONE
	_intro_eyebrow.add_theme_color_override("font_color", col)
	_intro_accent.color = col


func show_intro(flag: bool) -> void:
	intro_root.visible = flag
	if flag:
		intro_root.modulate = Color(1, 1, 1, 1)


# ===========================================================================
# HUD
# ===========================================================================
func _build_hud() -> void:
	hud_root = Control.new()
	hud_root.name = "HUD"
	hud_root.z_index = 4
	US.full_rect(hud_root)
	hud_root.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(hud_root)

	# Top bar: left objective, right timer
	var top_margin := MarginContainer.new()
	top_margin.anchor_left = 0.0
	top_margin.anchor_right = 1.0
	top_margin.anchor_top = 0.0
	top_margin.anchor_bottom = 0.0
	top_margin.offset_top = 22
	top_margin.offset_bottom = 330
	top_margin.add_theme_constant_override("margin_left", 30)
	top_margin.add_theme_constant_override("margin_right", 30)
	top_margin.mouse_filter = Control.MOUSE_FILTER_IGNORE
	hud_root.add_child(top_margin)
	var top_bar := HBoxContainer.new()
	top_bar.add_theme_constant_override("separation", 20)
	top_bar.mouse_filter = Control.MOUSE_FILTER_IGNORE
	top_margin.add_child(top_bar)

	var left := VBoxContainer.new()
	left.add_theme_constant_override("separation", 10)
	left.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	left.mouse_filter = Control.MOUSE_FILTER_IGNORE
	top_bar.add_child(left)
	var loc_row := HBoxContainer.new()
	loc_row.add_theme_constant_override("separation", 10)
	left.add_child(loc_row)
	var loc_bar := ColorRect.new()
	loc_bar.color = US.C_AMBER
	loc_bar.custom_minimum_size = Vector2(3, 16)
	loc_bar.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	loc_row.add_child(loc_bar)
	_hud_location = US.label("B1 · 信号调度室", 16, US.C_AMBER, "bold")
	loc_row.add_child(_hud_location)
	loc_row.add_child(US.label("林栖 // 信号工程师", 13, US.C_FAINT, "mono"))

	_hud_obj_panel = US.panel(Color(0.022, 0.053, 0.06, 0.78), Color(0.4, 0.54, 0.51, 0.28), 3, 1)
	_hud_obj_panel.size_flags_horizontal = Control.SIZE_SHRINK_BEGIN
	left.add_child(_hud_obj_panel)
	var om := US.margin_box(16, 10, 20, 10)
	_hud_obj_panel.add_child(om)
	var ov := VBoxContainer.new()
	ov.add_theme_constant_override("separation", 3)
	om.add_child(ov)
	ov.add_child(US.label("当前目标 // OBJECTIVE", 12, US.C_AMBER, "mono"))
	_hud_objective = US.label("", 21, US.C_BONE, "bold")
	_hud_objective.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	_hud_objective.custom_minimum_size.x = 500
	ov.add_child(_hud_objective)
	_hud_optional_panel = US.panel(Color(0.16, 0.11, 0.045, 0.66), Color(0.95, 0.65, 0.28, 0.4), 2, 1)
	_hud_optional_panel.size_flags_horizontal = Control.SIZE_SHRINK_BEGIN
	left.add_child(_hud_optional_panel)
	var omm := US.margin_box(14, 6, 18, 6)
	_hud_optional_panel.add_child(omm)
	_hud_optional = US.label("", 15, US.C_YELLOW, "bold")
	_hud_optional.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	_hud_optional.custom_minimum_size.x = 500
	omm.add_child(_hud_optional)
	_hud_optional_panel.visible = false

	var right := VBoxContainer.new()
	right.custom_minimum_size.x = 236
	right.add_theme_constant_override("separation", 8)
	right.mouse_filter = Control.MOUSE_FILTER_IGNORE
	top_bar.add_child(right)
	var timer_panel := US.panel(Color(0.022, 0.053, 0.06, 0.82), Color(0.4, 0.54, 0.51, 0.3), 3, 1)
	right.add_child(timer_panel)
	var tm := US.margin_box(16, 9, 16, 10)
	timer_panel.add_child(tm)
	var tv := VBoxContainer.new()
	tv.add_theme_constant_override("separation", 0)
	tm.add_child(tv)
	var cap := US.label("距净化协议 // PURGE", 11, US.C_AMBER, "mono")
	cap.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT
	tv.add_child(cap)
	_hud_timer = US.label("46:00", 38, US.C_BONE, "mono")
	_hud_timer.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT
	tv.add_child(_hud_timer)
	_hud_timer_caption = US.label("封城第 19 日 · 00:40 执行", 13, US.C_MUTED, "body")
	_hud_timer_caption.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT
	tv.add_child(_hud_timer_caption)
	_hud_signal = US.label("◉  应急频段 CH 07", 13, US.C_TEAL, "mono")
	_hud_signal.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT
	right.add_child(_hud_signal)

	# inventory bottom-left
	var inv_wrap := MarginContainer.new()
	inv_wrap.anchor_left = 0.0
	inv_wrap.anchor_right = 0.0
	inv_wrap.anchor_top = 1.0
	inv_wrap.anchor_bottom = 1.0
	inv_wrap.offset_left = 30
	inv_wrap.offset_top = -78
	inv_wrap.offset_right = 760
	inv_wrap.offset_bottom = -24
	inv_wrap.mouse_filter = Control.MOUSE_FILTER_IGNORE
	hud_root.add_child(inv_wrap)
	var inv_v := VBoxContainer.new()
	inv_v.alignment = BoxContainer.ALIGNMENT_END
	inv_v.mouse_filter = Control.MOUSE_FILTER_IGNORE
	inv_wrap.add_child(inv_v)
	_hud_inventory = HBoxContainer.new()
	_hud_inventory.add_theme_constant_override("separation", 8)
	_hud_inventory.mouse_filter = Control.MOUSE_FILTER_IGNORE
	inv_v.add_child(_hud_inventory)

	# bottom right controls reminder
	_hud_controls = US.label("WASD 移动  ·  E 交互  ·  F 手电  ·  Shift 奔跑  ·  Tab 手记  ·  Esc 暂停", 13, Color(0.6, 0.68, 0.65, 0.66), "body")
	_hud_controls.anchor_left = 1.0
	_hud_controls.anchor_top = 1.0
	_hud_controls.anchor_right = 1.0
	_hud_controls.anchor_bottom = 1.0
	_hud_controls.offset_left = -600
	_hud_controls.offset_top = -38
	_hud_controls.offset_right = -26
	_hud_controls.offset_bottom = -16
	_hud_controls.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT
	hud_root.add_child(_hud_controls)

	# prompt bottom-center
	var prompt_center := CenterContainer.new()
	prompt_center.anchor_left = 0.0
	prompt_center.anchor_right = 1.0
	prompt_center.anchor_top = 1.0
	prompt_center.anchor_bottom = 1.0
	prompt_center.offset_top = -174
	prompt_center.offset_bottom = -116
	prompt_center.mouse_filter = Control.MOUSE_FILTER_IGNORE
	hud_root.add_child(prompt_center)
	_hud_prompt = US.panel(Color(0.018, 0.043, 0.05, 0.92), Color(0.42, 0.58, 0.54, 0.52), 4, 1)
	_hud_prompt.visible = false
	prompt_center.add_child(_hud_prompt)
	var pm := US.margin_box(14, 8, 20, 8)
	_hud_prompt.add_child(pm)
	var ph := HBoxContainer.new()
	ph.add_theme_constant_override("separation", 10)
	pm.add_child(ph)
	ph.add_child(US.keycap("E", US.C_AMBER))
	_hud_prompt_label = US.label("", 20, US.C_BONE, "bold")
	_hud_prompt_label.custom_minimum_size.x = 20
	ph.add_child(_hud_prompt_label)

	# crosshair
	var ch_center := CenterContainer.new()
	US.full_rect(ch_center)
	ch_center.mouse_filter = Control.MOUSE_FILTER_IGNORE
	hud_root.add_child(ch_center)
	_hud_crosshair = US.label("·", 30, Color(0.92, 0.89, 0.8, 0.66), "bold")
	_hud_crosshair.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_hud_crosshair.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	ch_center.add_child(_hud_crosshair)

	# toast top-center
	var toast_center := CenterContainer.new()
	toast_center.anchor_left = 0.0
	toast_center.anchor_right = 1.0
	toast_center.anchor_top = 0.0
	toast_center.anchor_bottom = 0.0
	toast_center.offset_top = 28
	toast_center.offset_bottom = 76
	toast_center.mouse_filter = Control.MOUSE_FILTER_IGNORE
	hud_root.add_child(toast_center)
	_hud_toast = US.panel(Color(0.035, 0.07, 0.074, 0.94), Color(0.95, 0.58, 0.3, 0.55), 3, 1)
	_hud_toast.visible = false
	toast_center.add_child(_hud_toast)
	var ttm := US.margin_box(18, 7, 18, 7)
	_hud_toast.add_child(ttm)
	_hud_toast_label = US.label("", 17, US.C_BONE, "bold")
	ttm.add_child(_hud_toast_label)

	hud_root.visible = false


func set_location(text: String) -> void:
	_hud_location.text = text


func set_objectives(main_text: String, optional_text: String = "") -> void:
	_hud_objective.text = main_text
	_hud_optional_panel.visible = optional_text != ""
	_hud_optional.text = optional_text


func set_countdown(seconds: float, alert: bool = false) -> void:
	var s := maxf(0.0, seconds)
	var mm := int(s) / 60
	var ss := int(s) % 60
	_hud_timer.text = "%02d:%02d" % [mm, ss]
	if alert:
		_hud_timer.add_theme_color_override("font_color", US.C_RED if int(s) % 2 == 0 else US.C_AMBER)
	else:
		_hud_timer.add_theme_color_override("font_color", US.C_BONE)


func set_inventory(items: Array, companion_text: String = "") -> void:
	for c in _hud_inventory.get_children():
		_hud_inventory.remove_child(c)
		c.queue_free()
	for item in items:
		_hud_inventory.add_child(US.chip(String(item), US.C_AMBER, 15))
	if companion_text != "":
		_hud_inventory.add_child(US.chip("小满 · " + companion_text, US.C_YELLOW, 15))


func set_prompt_text(text: String) -> void:
	if text == "":
		_hud_prompt.visible = false
		_hud_crosshair.add_theme_color_override("font_color", Color(0.92, 0.89, 0.8, 0.6))
		return
	var disabled := text.begins_with("✕") or text.begins_with("—") or text.begins_with("·")
	var clean := text
	var prefix := text.substr(0, 2)
	if prefix == "E " or prefix == "E  ":
		clean = text.substr(2).strip_edges()
	elif text.begins_with("E   "):
		clean = text.substr(4).strip_edges()
	_hud_prompt_label.text = clean
	_hud_prompt_label.add_theme_color_override("font_color", US.C_MUTED if disabled else US.C_BONE)
	_hud_prompt.visible = true
	_hud_crosshair.add_theme_color_override("font_color", Color(1.0, 0.64, 0.33, 0.95))


func toast(text: String, color: Color = US.C_AMBER, duration: float = 2.6) -> void:
	_hud_toast_label.text = text
	_hud_toast_label.add_theme_color_override("font_color", color)
	_hud_toast.visible = true
	_hud_toast.modulate = Color(1, 1, 1, 1)
	_toast_time = duration


# ===========================================================================
# Note reader
# ===========================================================================
func _build_note() -> void:
	note_root = Control.new()
	note_root.name = "Note"
	note_root.z_index = 20
	note_root.mouse_filter = Control.MOUSE_FILTER_STOP
	US.full_rect(note_root)
	add_child(note_root)
	var dim := ColorRect.new()
	dim.color = Color(0.006, 0.015, 0.018, 0.82)
	dim.mouse_filter = Control.MOUSE_FILTER_STOP
	US.full_rect(dim)
	note_root.add_child(dim)
	var center := CenterContainer.new()
	US.full_rect(center)
	note_root.add_child(center)
	var panel := US.panel(Color(0.026, 0.056, 0.062, 0.988), Color(0.48, 0.62, 0.59, 0.5), 5, 1)
	panel.custom_minimum_size = Vector2(950, 0)
	center.add_child(panel)
	var m := US.margin_box(38, 26, 38, 20)
	panel.add_child(m)
	var v := VBoxContainer.new()
	v.add_theme_constant_override("separation", 11)
	m.add_child(v)
	var head := HBoxContainer.new()
	head.add_theme_constant_override("separation", 16)
	v.add_child(head)
	var bar := ColorRect.new()
	bar.color = US.C_AMBER
	bar.custom_minimum_size = Vector2(4, 72)
	head.add_child(bar)
	var hv := VBoxContainer.new()
	hv.add_theme_constant_override("separation", 1)
	hv.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	head.add_child(hv)
	_note_eyebrow = US.label("", 14, US.C_AMBER, "mono")
	hv.add_child(_note_eyebrow)
	_note_title = US.label("", 35, US.C_BONE, "serif")
	hv.add_child(_note_title)
	var tag_wrap := VBoxContainer.new()
	tag_wrap.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	head.add_child(tag_wrap)
	_note_tag = US.label("", 15, US.C_AMBER, "bold")
	_note_tag.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT
	tag_wrap.add_child(_note_tag)
	tag_wrap.add_child(US.label("已记入手记", 13, US.C_FAINT, "body"))
	tag_wrap.get_child(1).horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT
	v.add_child(US.hline(US.C_LINE))

	_note_scroll = ScrollContainer.new()
	_note_scroll.custom_minimum_size = Vector2(876, 418)
	_note_scroll.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	_note_scroll.vertical_scroll_mode = ScrollContainer.SCROLL_MODE_AUTO
	v.add_child(_note_scroll)
	_note_body = US.rich("", 21, US.C_BONE_DIM, "serif")
	_note_body.custom_minimum_size = Vector2(852, 0)
	_note_body.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_note_body.fit_content = true
	_note_scroll.add_child(_note_body)

	v.add_child(US.hline(Color(0.4, 0.55, 0.52, 0.24)))
	var foot := HBoxContainer.new()
	foot.add_theme_constant_override("separation", 12)
	v.add_child(foot)
	_note_hint = US.label("E / Esc 放下记录  ·  滚轮阅读", 15, US.C_MUTED, "body")
	_note_hint.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	foot.add_child(_note_hint)
	var close_b := US.button("放回原处", 18, "bold", HORIZONTAL_ALIGNMENT_CENTER)
	close_b.custom_minimum_size = Vector2(170, 43)
	close_b.pressed.connect(close_note)
	foot.add_child(close_b)
	note_root.visible = false


func show_note(id: String) -> void:
	var data: Dictionary = StoryData.note(id)
	_note_eyebrow.text = String(data.get("eyebrow", ""))
	_note_title.text = String(data.get("title", ""))
	_note_tag.text = String(data.get("tag", ""))
	_note_body.text = String(data.get("body", ""))
	_note_guard = 0.22
	_note_sfx_done = false
	note_root.visible = true
	note_root.modulate = Color(1, 1, 1, 0)
	var tw := create_tween()
	tw.tween_property(note_root, "modulate", Color(1, 1, 1, 1), 0.16)
	await get_tree().process_frame
	await get_tree().process_frame
	if _note_scroll:
		_note_scroll.scroll_vertical = 0
	sound_requested.emit("note_open")


func close_note() -> void:
	if not note_root.visible or _note_guard > 0.0:
		return
	note_root.visible = false
	sound_requested.emit("note_close")
	note_closed.emit()


# ===========================================================================
# Pause
# ===========================================================================
func _build_pause() -> void:
	pause_root = Control.new()
	pause_root.name = "Pause"
	pause_root.z_index = 28
	pause_root.mouse_filter = Control.MOUSE_FILTER_STOP
	US.full_rect(pause_root)
	add_child(pause_root)
	var dim := ColorRect.new()
	dim.color = Color(0.006, 0.015, 0.018, 0.8)
	US.full_rect(dim)
	pause_root.add_child(dim)
	var center := CenterContainer.new()
	US.full_rect(center)
	pause_root.add_child(center)
	var panel := US.panel(Color(0.024, 0.053, 0.06, 0.975), Color(0.45, 0.6, 0.57, 0.5), 5, 1)
	panel.custom_minimum_size = Vector2(560, 0)
	center.add_child(panel)
	var m := US.margin_box(42, 30, 42, 26)
	panel.add_child(m)
	var v := VBoxContainer.new()
	v.add_theme_constant_override("separation", 12)
	m.add_child(v)
	v.add_child(US.label("PAUSED // 暂停", 14, US.C_AMBER, "mono"))
	var tr := HBoxContainer.new()
	v.add_child(tr)
	var tv := VBoxContainer.new()
	tv.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	tr.add_child(tv)
	tv.add_child(US.label("喘口气。", 38, US.C_BONE, "heavy"))
	tv.add_child(US.label("归鸿站 · 第 19 日 · 零点四十分之前", 15, US.C_MUTED, "body"))
	var clock := US.label("00:40", 30, US.C_AMBER, "mono")
	clock.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	tr.add_child(clock)
	v.add_child(US.hline(US.C_LINE))
	_pause_resume_btn = US.menu_button("继续逃亡  [Esc]", 470)
	_pause_resume_btn.pressed.connect(_on_pause_resume)
	v.add_child(_pause_resume_btn)
	var b_journal := US.menu_button("手记  [Tab]", 470)
	b_journal.pressed.connect(_on_pause_journal)
	v.add_child(b_journal)
	var b_settings := US.menu_button("设置", 470)
	b_settings.pressed.connect(_on_pause_settings)
	v.add_child(b_settings)
	var b_title := US.menu_button("返回标题", 470)
	b_title.pressed.connect(_on_pause_title)
	v.add_child(b_title)
	var b_quit := US.menu_button("退出游戏", 470)
	b_quit.pressed.connect(_on_pause_quit)
	v.add_child(b_quit)
	v.add_child(US.hline(Color(0.4, 0.55, 0.52, 0.22)))
	v.add_child(US.label("WASD 移动  ·  鼠标视角  ·  E 交互  ·  F 手电  ·  Shift 奔跑", 14, US.C_FAINT, "body"))
	pause_root.visible = false


func _on_pause_resume() -> void:
	sound_requested.emit("ui_click")
	pause_resume.emit()


func _on_pause_journal() -> void:
	sound_requested.emit("ui_click")
	pause_journal.emit()


func _on_pause_settings() -> void:
	sound_requested.emit("ui_click")
	_open_settings(true)


func _on_pause_title() -> void:
	sound_requested.emit("ui_click")
	pause_title.emit()


func _on_pause_quit() -> void:
	pause_quit.emit()


func show_pause(flag: bool) -> void:
	pause_root.visible = flag
	if not flag:
		settings_root.visible = false


# ===========================================================================
# Journal
# ===========================================================================
func _build_journal() -> void:
	journal_root = Control.new()
	journal_root.name = "Journal"
	journal_root.z_index = 27
	journal_root.mouse_filter = Control.MOUSE_FILTER_STOP
	US.full_rect(journal_root)
	add_child(journal_root)
	var dim := ColorRect.new()
	dim.color = Color(0.006, 0.015, 0.018, 0.86)
	US.full_rect(dim)
	journal_root.add_child(dim)
	var center := CenterContainer.new()
	US.full_rect(center)
	journal_root.add_child(center)
	var panel := US.panel(Color(0.024, 0.054, 0.06, 0.985), Color(0.45, 0.6, 0.57, 0.5), 5, 1)
	panel.custom_minimum_size = Vector2(1120, 0)
	center.add_child(panel)
	var m := US.margin_box(34, 25, 34, 22)
	panel.add_child(m)
	var v := VBoxContainer.new()
	v.add_theme_constant_override("separation", 11)
	m.add_child(v)
	var head := HBoxContainer.new()
	v.add_child(head)
	var hv := VBoxContainer.new()
	hv.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	hv.add_theme_constant_override("separation", 0)
	head.add_child(hv)
	hv.add_child(US.label("FIELD NOTES // 林栖的手记", 14, US.C_AMBER, "mono"))
	hv.add_child(US.label("手记", 36, US.C_BONE, "bold"))
	_journal_count = US.label("记录 0 / 9", 19, US.C_AMBER, "mono")
	_journal_count.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	head.add_child(_journal_count)
	v.add_child(US.hline(US.C_LINE))

	var body := HBoxContainer.new()
	body.add_theme_constant_override("separation", 30)
	body.size_flags_vertical = Control.SIZE_EXPAND_FILL
	v.add_child(body)
	var left := VBoxContainer.new()
	left.custom_minimum_size.x = 350
	left.add_theme_constant_override("separation", 8)
	body.add_child(left)
	left.add_child(US.label("当前目标 // OBJECTIVE", 12, US.C_AMBER, "mono"))
	_journal_objective = US.label("", 22, US.C_BONE, "bold")
	_journal_objective.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	_journal_objective.custom_minimum_size.x = 340
	left.add_child(_journal_objective)
	_journal_optional = US.label("", 16, US.C_YELLOW, "bold")
	_journal_optional.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	_journal_optional.custom_minimum_size.x = 340
	left.add_child(_journal_optional)
	left.add_child(US.spacer(0, 6))
	left.add_child(US.separator_label("状态 // STATUS", US.C_MUTED))
	_journal_status = VBoxContainer.new()
	_journal_status.add_theme_constant_override("separation", 6)
	left.add_child(_journal_status)

	var right := VBoxContainer.new()
	right.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	right.add_theme_constant_override("separation", 7)
	body.add_child(right)
	right.add_child(US.separator_label("记录 // RECORDS", US.C_MUTED))
	var list_scroll := ScrollContainer.new()
	list_scroll.custom_minimum_size = Vector2(0, 382)
	list_scroll.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	list_scroll.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	right.add_child(list_scroll)
	_journal_list = VBoxContainer.new()
	_journal_list.add_theme_constant_override("separation", 6)
	_journal_list.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	list_scroll.add_child(_journal_list)

	v.add_child(US.hline(Color(0.4, 0.55, 0.52, 0.24)))
	var foot := HBoxContainer.new()
	foot.add_theme_constant_override("separation", 12)
	v.add_child(foot)
	var tip := US.label("点击已发现的记录可重新阅读。  Tab / Esc 收起手记", 15, US.C_MUTED, "body")
	tip.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	foot.add_child(tip)
	var close_b := US.button("收起手记  [Tab]", 18, "bold", HORIZONTAL_ALIGNMENT_CENTER)
	close_b.custom_minimum_size = Vector2(200, 42)
	close_b.pressed.connect(_on_journal_close)
	foot.add_child(close_b)
	journal_root.visible = false


func _on_journal_close() -> void:
	sound_requested.emit("ui_back")
	journal_closed.emit()


func show_journal(data: Dictionary) -> void:
	_journal_objective.text = String(data.get("objective", ""))
	var opt := String(data.get("optional", ""))
	_journal_optional.visible = opt != ""
	_journal_optional.text = opt
	for c in _journal_status.get_children():
		_journal_status.remove_child(c)
		c.queue_free()
	for line in data.get("status", []):
		var l: Label = US.label(String(line), 16, US.C_BONE_DIM, "body")
		l.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
		l.custom_minimum_size.x = 330
		_journal_status.add_child(l)
	for c in _journal_list.get_children():
		_journal_list.remove_child(c)
		c.queue_free()
	var read_count := 0
	for n in data.get("notes", []):
		var nd: Dictionary = n
		var read := bool(nd.get("read", false))
		if read:
			read_count += 1
		var b := Button.new()
		b.focus_mode = Control.FOCUS_NONE
		b.custom_minimum_size = Vector2(0, 52)
		b.disabled = not read
		b.mouse_default_cursor_shape = Control.CURSOR_POINTING_HAND if read else Control.CURSOR_ARROW
		var normal := US.painter_rect(Color(0.033, 0.075, 0.08, 0.8), 2, Color(0.4, 0.54, 0.51, 0.3), 1)
		var hover := normal.duplicate()
		hover.bg_color = Color(0.09, 0.16, 0.16, 0.95)
		hover.border_color = US.C_AMBER
		hover.border_width_left = 3
		var disabled_sb := US.painter_rect(Color(0.02, 0.04, 0.045, 0.4), 2, Color(0.3, 0.4, 0.38, 0.15), 1)
		b.add_theme_stylebox_override("normal", normal)
		b.add_theme_stylebox_override("hover", hover)
		b.add_theme_stylebox_override("pressed", hover)
		b.add_theme_stylebox_override("disabled", disabled_sb)
		b.add_theme_stylebox_override("focus", StyleBoxEmpty.new())
		if read:
			b.pressed.connect(_on_journal_note_pressed.bind(String(nd["id"])))
		var m := US.margin_box(16, 6, 14, 6)
		US.full_rect(m)
		m.mouse_filter = Control.MOUSE_FILTER_IGNORE
		b.add_child(m)
		var h := HBoxContainer.new()
		h.add_theme_constant_override("separation", 12)
		h.mouse_filter = Control.MOUSE_FILTER_IGNORE
		m.add_child(h)
		var dot := US.label("●" if read else "○", 17, US.C_AMBER if read else US.C_FAINT, "bold")
		dot.size_flags_vertical = Control.SIZE_SHRINK_CENTER
		h.add_child(dot)
		var title: Label = US.label(String(nd["title"]) if read else "未发现的记录", 19, US.C_BONE if read else US.C_FAINT, "bold")
		title.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		title.size_flags_vertical = Control.SIZE_SHRINK_CENTER
		title.clip_text = true
		h.add_child(title)
		var tag := US.label(String(nd.get("tag", "")) if read else "—", 14, US.C_MUTED, "body")
		tag.size_flags_vertical = Control.SIZE_SHRINK_CENTER
		h.add_child(tag)
		_journal_list.add_child(b)
	_journal_count.text = "记录 %d / %d" % [read_count, StoryData.TOTAL_NOTES]
	journal_root.visible = true


func hide_journal_only() -> void:
	journal_root.visible = false


func _on_journal_note_pressed(id: String) -> void:
	sound_requested.emit("ui_click")
	journal_note_requested.emit(id)


# ===========================================================================
# Finale backdrop
# ===========================================================================
func _build_finale() -> void:
	finale_root = Control.new()
	finale_root.name = "Finale"
	finale_root.z_index = 8
	finale_root.mouse_filter = Control.MOUSE_FILTER_IGNORE
	US.full_rect(finale_root)
	add_child(finale_root)
	var bg := TextureRect.new()
	bg.name = "Bg"
	bg.texture = load("res://assets/renders/ending_alone.png")
	bg.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	bg.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_COVERED
	bg.modulate = Color(0.72, 0.76, 0.80)
	bg.mouse_filter = Control.MOUSE_FILTER_IGNORE
	US.full_rect(bg)
	finale_root.add_child(bg)
	var left := US.gradient_rect([Color(0.008, 0.02, 0.023, 0.9), Color(0.008, 0.02, 0.023, 0.38), Color(0.008, 0.02, 0.023, 0.1)], [0.0, 0.5, 1.0])
	US.full_rect(left)
	finale_root.add_child(left)
	var bottom := US.gradient_rect([Color(0.008, 0.02, 0.023, 0.0), Color(0.008, 0.02, 0.023, 0.9)], [0.3, 1.0], Vector2(0, 0), Vector2(0, 1), false)
	US.full_rect(bottom)
	finale_root.add_child(bottom)
	var tm := MarginContainer.new()
	tm.anchor_left = 0.0
	tm.anchor_top = 0.0
	tm.anchor_right = 0.65
	tm.anchor_bottom = 0.0
	tm.offset_left = 54
	tm.offset_top = 42
	tm.offset_bottom = 160
	tm.mouse_filter = Control.MOUSE_FILTER_IGNORE
	finale_root.add_child(tm)
	var tv := VBoxContainer.new()
	tv.add_theme_constant_override("separation", 4)
	tm.add_child(tv)
	tv.add_child(US.label("归鸿号 · 第十三号车门 // FINAL DECISION", 15, US.C_AMBER, "mono"))
	_finale_title = US.label("最终抉择", 44, US.C_BONE, "heavy")
	_finale_title.add_theme_color_override("font_shadow_color", Color(0, 0, 0, 0.6))
	tv.add_child(_finale_title)
	finale_root.visible = false


func show_finale_bg(flag: bool) -> void:
	finale_root.visible = flag


# ===========================================================================
# Ending screen
# ===========================================================================
func _build_ending() -> void:
	ending_root = Control.new()
	ending_root.name = "Ending"
	ending_root.z_index = 35
	ending_root.mouse_filter = Control.MOUSE_FILTER_STOP
	US.full_rect(ending_root)
	add_child(ending_root)
	_ending_bg = TextureRect.new()
	_ending_bg.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	_ending_bg.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_COVERED
	_ending_bg.mouse_filter = Control.MOUSE_FILTER_IGNORE
	US.full_rect(_ending_bg)
	ending_root.add_child(_ending_bg)
	var left := US.gradient_rect(
		[Color(0.006, 0.017, 0.02, 0.97), Color(0.006, 0.017, 0.02, 0.9), Color(0.006, 0.017, 0.02, 0.52), Color(0.006, 0.017, 0.02, 0.08)],
		[0.0, 0.38, 0.62, 0.86])
	US.full_rect(left)
	ending_root.add_child(left)
	var bottom := US.gradient_rect([Color(0.006, 0.017, 0.02, 0.0), Color(0.006, 0.017, 0.02, 0.78)], [0.45, 1.0], Vector2(0, 0), Vector2(0, 1), false)
	US.full_rect(bottom)
	ending_root.add_child(bottom)

	var block := VBoxContainer.new()
	block.anchor_left = 0.0
	block.anchor_top = 0.0
	block.anchor_right = 0.0
	block.anchor_bottom = 1.0
	block.offset_left = 54
	block.offset_top = 24
	block.offset_right = 816
	block.offset_bottom = -16
	block.add_theme_constant_override("separation", 6)
	ending_root.add_child(block)
	_ending_block = block

	var top_row := HBoxContainer.new()
	top_row.add_theme_constant_override("separation", 12)
	block.add_child(top_row)
	var bar := ColorRect.new()
	bar.color = US.C_AMBER
	bar.custom_minimum_size = Vector2(4, 18)
	bar.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	top_row.add_child(bar)
	_ending_tag = US.label("ENDING 01 / 05   ·   已收入结局档案", 15, US.C_AMBER, "mono")
	top_row.add_child(_ending_tag)
	_ending_title = US.label("长夜将尽", 64, US.C_BONE, "heavy")
	_ending_title.add_theme_color_override("font_shadow_color", Color(0, 0, 0, 0.65))
	_ending_title.add_theme_constant_override("shadow_offset_x", 0)
	_ending_title.add_theme_constant_override("shadow_offset_y", 4)
	_ending_title.add_theme_constant_override("shadow_outline_size", 8)
	block.add_child(_ending_title)
	_ending_english = US.label("DAWN", 15, US.C_AMBER, "mono")
	block.add_child(_ending_english)
	block.add_child(US.spacer(0, 2))
	_ending_body = US.rich("", 17, US.C_BONE_DIM, "serif")
	_ending_body.custom_minimum_size = Vector2(744, 0)
	_ending_body.add_theme_constant_override("line_separation", 5)
	_ending_body.fit_content = true
	block.add_child(_ending_body)
	_ending_stats = US.label("", 14, US.C_MUTED, "body")
	block.add_child(_ending_stats)
	var exp := Control.new()
	exp.size_flags_vertical = Control.SIZE_EXPAND_FILL
	block.add_child(exp)
	var buttons := HBoxContainer.new()
	buttons.add_theme_constant_override("separation", 12)
	block.add_child(buttons)
	_ending_restart_btn = US.button("重新开始", 21, "bold", HORIZONTAL_ALIGNMENT_CENTER)
	_ending_restart_btn.custom_minimum_size = Vector2(190, 44)
	_ending_restart_btn.pressed.connect(_on_ending_restart)
	_style_primary(_ending_restart_btn)
	buttons.add_child(_ending_restart_btn)
	var tb := US.button("返回标题", 20, "bold", HORIZONTAL_ALIGNMENT_CENTER)
	tb.custom_minimum_size = Vector2(170, 44)
	tb.pressed.connect(_on_ending_title)
	buttons.add_child(tb)
	ending_root.visible = false


func _style_primary(b: Button) -> void:
	var normal := US.painter_rect(Color("#c45728"), 3, Color("#ffb071"), 1)
	US.set_margins(normal, 22, 11, 22, 11)
	var hover := US.painter_rect(Color("#e16a33"), 3, Color("#ffe0b4"), 1)
	US.set_margins(hover, 22, 11, 22, 11)
	b.add_theme_stylebox_override("normal", normal)
	b.add_theme_stylebox_override("hover", hover)
	b.add_theme_stylebox_override("pressed", hover)
	b.add_theme_color_override("font_color", Color("#150e0a"))
	b.add_theme_color_override("font_hover_color", Color("#150e0a"))
	b.add_theme_color_override("font_pressed_color", Color("#150e0a"))


func _on_ending_restart() -> void:
	sound_requested.emit("ui_click")
	ending_restart.emit()


func _on_ending_title() -> void:
	sound_requested.emit("ui_click")
	ending_title.emit()


func set_ending_restart_label(text: String) -> void:
	if _ending_restart_btn:
		_ending_restart_btn.text = text


func show_ending(ending_id: String, stats_text: String) -> void:
	var data: Dictionary = StoryData.ENDINGS.get(ending_id, StoryData.ENDINGS["alone"])
	var tex_path := String(data.get("image", "res://assets/renders/ending_alone.png"))
	_ending_bg.texture = load(tex_path)
	_ending_bg.modulate = data.get("tint", Color(1, 1, 1))
	var tag_text := String(data.get("tag", "ENDING"))
	if int(data.get("index", 0)) > 0:
		_ending_tag.text = "%s  /  05   ·   已收入结局档案" % tag_text
	else:
		_ending_tag.text = "%s  ·   已记入失败档案" % tag_text
	_ending_title.text = String(data.get("title", ""))
	_ending_english.text = "%s   —   %s" % [String(data.get("english", "")), String(data.get("summary", ""))]
	_ending_body.text = String(data.get("body", ""))
	_ending_body.custom_minimum_size = Vector2(744, 0)
	_ending_stats.text = stats_text
	dialogue.close_now()
	puzzle.close()
	note_root.visible = false
	pause_root.visible = false
	journal_root.visible = false
	hud_root.visible = false
	finale_root.visible = false
	ending_root.visible = true
	ending_root.modulate = Color(1, 1, 1, 0)
	var tw := create_tween()
	tw.tween_property(ending_root, "modulate", Color(1, 1, 1, 1), 1.1)
	_ending_block.position.y = 16
	var tw2 := create_tween()
	tw2.tween_property(_ending_block, "position:y", 0.0, 0.7).set_trans(Tween.TRANS_CUBIC).set_ease(Tween.EASE_OUT)


func hide_ending() -> void:
	ending_root.visible = false


# ===========================================================================
# Frame updates / modal input
# ===========================================================================
func _process(delta: float) -> void:
	_note_guard = maxf(0.0, _note_guard - delta)
	if _toast_time > 0.0:
		_toast_time -= delta
		if _toast_time < 0.45:
			_hud_toast.modulate.a = clampf(_toast_time / 0.45, 0.0, 1.0)
		if _toast_time <= 0.0:
			_hud_toast.visible = false
	# Radio signal pulse when dialogue is active
	if _hud_signal and dialogue and dialogue.visible:
		_hud_signal.modulate.a = 0.55 + 0.4 * absf(sin(Time.get_ticks_msec() / 210.0))


func _unhandled_input(event: InputEvent) -> void:
	if not (event is InputEventKey):
		return
	var ke := event as InputEventKey
	if not ke.pressed or ke.echo or ke.keycode != KEY_ESCAPE:
		return
	if settings_root.visible:
		close_settings()
		get_viewport().set_input_as_handled()
		return
	if archive_root.visible:
		close_archive()
		get_viewport().set_input_as_handled()
		return
	if note_root.visible:
		if _note_guard <= 0.0:
			note_root.visible = false
			sound_requested.emit("note_close")
			note_closed.emit()
			get_viewport().set_input_as_handled()
		return
	if ending_root.visible:
		get_viewport().set_input_as_handled()
		return


func _input(event: InputEvent) -> void:
	if not (event is InputEventKey):
		return
	var ke := event as InputEventKey
	if not ke.pressed or ke.echo:
		return
	if note_root.visible:
		if ke.keycode == KEY_E and _note_guard <= 0.0:
			note_root.visible = false
			sound_requested.emit("note_close")
			note_closed.emit()
			get_viewport().set_input_as_handled()
		elif ke.keycode == KEY_ESCAPE and _note_guard <= 0.0:
			note_root.visible = false
			sound_requested.emit("note_close")
			note_closed.emit()
			get_viewport().set_input_as_handled()


# test helpers
func test_set_ending(ending_id: String) -> void:
	var data: Dictionary = StoryData.ENDINGS.get(ending_id, StoryData.ENDINGS["alone"])
	_ending_bg.texture = load(String(data["image"]))
	_ending_title.text = String(data["title"])
	_ending_english.text = String(data["english"])
	_ending_body.text = String(data["body"])
	_ending_tag.text = String(data["tag"])
	ending_root.visible = true
	ending_root.modulate = Color(1, 1, 1, 1)
	hud_root.visible = false
	title_root.visible = false
