extends Control

## Cinematic subtitle box with typewriter text and clickable choice cards.

signal finished(last_choice_id: String)
signal choice_made(id: String)
signal sfx_event(name: String)
signal blip(speaker: String)

const CHARS_PER_SECOND := 46.0

var active := false
var steps: Array = []
var step_index := -1
var current_step: Dictionary = {}
var choices_visible := false
var instant_mode := false
var auto_advance := false

var _typing := false
var _typed := 0.0
var _total_chars := 0
var _blip_timer := 0.0
var _guard := 0.0
var _auto_timer := 0.0
var _options: Array = []
var _selected_id := ""
var _finished_emitted := false

var _col: VBoxContainer
var _choices_box: VBoxContainer
var _panel: PanelContainer
var _accent: ColorRect
var _speaker_label: Label
var _role_label: Label
var _body: RichTextLabel
var _hint: Label
var _panel_hbox: HBoxContainer
var _channel_tag: Label
var _next_mark: Label

const SPEAKER_COLORS := {
	"周渡": Color("#7bd3c9"),
	"小满": Color("#f2c56a"),
	"林栖": Color("#ece3ce"),
	"林遥": Color("#e8b6aa"),
	"旁白": Color("#c8c2b2"),
	"广播": Color("#ff9148"),
}

const SPEAKER_ROLES := {
	"周渡": "澜城通讯站 · 应急频段 CH 07",
	"小满": "苏小满 · 11 岁",
	"林栖": "林栖 · 信号工程师",
	"林遥": "磁带录音 · 编号 07",
	"旁白": "",
	"广播": "应急广播 · CH 07",
}


func _ready() -> void:
	US.full_rect(self)
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	_build()
	_ignore_mouse_descendants(_panel)
	visible = false
	set_process(true)


func _ignore_mouse_descendants(node: Node) -> void:
	for c in node.get_children():
		if c is Control:
			(c as Control).mouse_filter = Control.MOUSE_FILTER_IGNORE
		_ignore_mouse_descendants(c)


func _build() -> void:
	# Bottom-anchored, horizontally centered dialogue column.
	var bottom_wrap := VBoxContainer.new()
	bottom_wrap.anchor_left = 0.0
	bottom_wrap.anchor_right = 1.0
	bottom_wrap.anchor_top = 1.0
	bottom_wrap.anchor_bottom = 1.0
	bottom_wrap.offset_top = -660
	bottom_wrap.offset_bottom = -22
	bottom_wrap.alignment = BoxContainer.ALIGNMENT_END
	bottom_wrap.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(bottom_wrap)
	var center_row := HBoxContainer.new()
	center_row.alignment = BoxContainer.ALIGNMENT_CENTER
	center_row.size_flags_vertical = Control.SIZE_SHRINK_END
	center_row.mouse_filter = Control.MOUSE_FILTER_IGNORE
	bottom_wrap.add_child(center_row)

	_col = VBoxContainer.new()
	_col.custom_minimum_size.x = 1160
	_col.size_flags_vertical = Control.SIZE_SHRINK_END
	_col.add_theme_constant_override("separation", 14)
	_col.mouse_filter = Control.MOUSE_FILTER_IGNORE
	center_row.add_child(_col)

	_choices_box = VBoxContainer.new()
	_choices_box.add_theme_constant_override("separation", 8)
	_choices_box.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_choices_box.visible = false
	_col.add_child(_choices_box)

	_panel = US.panel(Color(0.025, 0.058, 0.065, 0.955), Color(0.44, 0.58, 0.55, 0.42), 4, 1)
	_panel.mouse_filter = Control.MOUSE_FILTER_STOP
	_col.add_child(_panel)

	_panel_hbox = HBoxContainer.new()
	_panel_hbox.add_theme_constant_override("separation", 24)
	_panel.add_child(_panel_hbox)

	_accent = ColorRect.new()
	_accent.color = US.C_AMBER
	_accent.custom_minimum_size = Vector2(4, 0)
	_accent.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_panel_hbox.add_child(_accent)

	var margin := US.margin_box(0, 18, 30, 16)
	margin.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_panel_hbox.add_child(margin)

	var v := VBoxContainer.new()
	v.add_theme_constant_override("separation", 9)
	margin.add_child(v)

	var head := HBoxContainer.new()
	head.add_theme_constant_override("separation", 14)
	head.mouse_filter = Control.MOUSE_FILTER_IGNORE
	v.add_child(head)

	_speaker_label = US.label("林栖", 24, US.C_BONE, "bold")
	head.add_child(_speaker_label)

	_role_label = US.label("", 15, US.C_MUTED, "body")
	_role_label.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	head.add_child(_role_label)

	var expand := Control.new()
	expand.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	expand.mouse_filter = Control.MOUSE_FILTER_IGNORE
	head.add_child(expand)

	_channel_tag = US.label("REC  ●", 14, US.C_FAINT, "mono")
	_channel_tag.name = "ChannelTag"
	head.add_child(_channel_tag)

	_body = US.rich("", 24, US.C_BONE, "serif")
	_body.custom_minimum_size = Vector2(1078, 0)
	_body.fit_content = true
	_body.scroll_active = false
	_body.mouse_filter = Control.MOUSE_FILTER_IGNORE
	v.add_child(_body)

	var foot := HBoxContainer.new()
	foot.mouse_filter = Control.MOUSE_FILTER_IGNORE
	v.add_child(foot)

	_hint = US.label("按 E / 空格 继续", 14, US.C_FAINT, "body")
	foot.add_child(_hint)

	var expand2 := Control.new()
	expand2.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	expand2.mouse_filter = Control.MOUSE_FILTER_IGNORE
	foot.add_child(expand2)

	_next_mark = US.label("▼", 17, US.C_AMBER, "bold")
	_next_mark.name = "NextMark"
	foot.add_child(_next_mark)

	_panel.gui_input.connect(_on_panel_gui_input)


func run(lines: Array) -> String:
	steps = lines.duplicate(true)
	step_index = -1
	_selected_id = ""
	active = true
	visible = true
	modulate = Color(1, 1, 1, 1)
	_choices_box.visible = false
	choices_visible = false
	_guard = 0.14
	_emit_start_guard()
	_next()
	var result: Variant = await finished
	return String(result)


func close_now() -> void:
	active = false
	visible = false
	choices_visible = false
	_typing = false
	_choices_box.visible = false


func advance() -> void:
	if not active or choices_visible:
		return
	if _typing:
		_complete_typing()
	else:
		_next()


func select_option_by_id(id: String) -> bool:
	if not active or not choices_visible:
		return false
	for i in _options.size():
		if String(_options[i].get("id", "")) == id:
			_choose(i)
			return true
	return false


func select_option_by_index(i: int) -> bool:
	if not active or not choices_visible or i < 0 or i >= _options.size():
		return false
	_choose(i)
	return true


func _emit_start_guard() -> void:
	# guard is decremented in _process; main uses small real-time delays anyway
	pass


func _next() -> void:
	choices_visible = false
	_choices_box.visible = false
	_typing = false
	step_index += 1
	if step_index >= steps.size():
		_finish()
		return
	current_step = steps[step_index]
	var speaker := String(current_step.get("speaker", "旁白"))
	var text := String(current_step.get("text", ""))
	_options = current_step.get("options", [])
	var is_choice := bool(current_step.get("choice", false)) and _options.size() > 0
	_speaker_label.text = speaker
	_speaker_label.add_theme_color_override("font_color", SPEAKER_COLORS.get(speaker, US.C_BONE))
	_role_label.text = String(current_step.get("role", SPEAKER_ROLES.get(speaker, "")))
	_accent.color = SPEAKER_COLORS.get(speaker, US.C_AMBER)
	_body.text = text
	_total_chars = _body.get_total_character_count()
	_typed = 0.0
	_body.visible_characters = 0
	_typing = true
	_blip_timer = 0.0
	_auto_timer = 0.0
	_guard = maxf(_guard, 0.1)
	_speaker_label.visible = speaker != "" and speaker != "旁白"
	_role_label.visible = _speaker_label.visible and _role_label.text != ""
	_channel_tag.visible = speaker == "周渡" or speaker == "广播" or speaker == "林遥"
	_hint.text = "按 E / 空格 继续" if not (current_step.has("options") and _options.size() > 0) else "按数字键选择"
	_next_mark.visible = not (current_step.has("options") and _options.size() > 0)
	var sfx := String(current_step.get("sfx", ""))
	if sfx != "":
		sfx_event.emit(sfx)
	elif speaker == "周渡":
		sfx_event.emit("radio_squelch")
	if instant_mode or _total_chars <= 0:
		_complete_typing()
	elif auto_advance:
		_complete_typing()


func _complete_typing() -> void:
	_typed = float(_total_chars)
	_body.visible_characters = -1
	_typing = false
	if current_step.has("options") and _options.size() > 0:
		_show_choices()
		_auto_timer = -1.0
	else:
		_auto_timer = 0.0
		if auto_advance:
			_auto_timer = 0.046


func _show_choices() -> void:
	choices_visible = true
	# Guard against the E press that opened the conversation also selecting a card.
	_guard = maxf(_guard, 0.16)
	for c in _choices_box.get_children():
		c.queue_free()
	for i in _options.size():
		var opt: Dictionary = _options[i]
		var b := _make_option_button(opt, i)
		_choices_box.add_child(b)
	_choices_box.visible = true
	_body.visible_characters = -1
	_hint.text = "点击选项，或按数字键"
	_next_mark.visible = false


func _make_option_button(opt: Dictionary, index: int) -> Button:
	var text := String(opt.get("text", "…"))
	var desc := String(opt.get("desc", ""))
	var b := Button.new()
	b.focus_mode = Control.FOCUS_NONE
	b.custom_minimum_size = Vector2(1160, 70 if desc != "" else 54)
	b.mouse_default_cursor_shape = Control.CURSOR_POINTING_HAND
	var normal := US.painter_rect(Color(0.028, 0.065, 0.072, 0.94), 3, Color(0.4, 0.54, 0.51, 0.42), 1)
	normal.border_width_left = 3
	normal.border_color = Color(0.6, 0.72, 0.67, 0.4)
	var hover := normal.duplicate()
	hover.bg_color = Color(0.10, 0.17, 0.17, 0.98)
	hover.border_color = US.C_AMBER
	hover.border_width_left = 5
	hover.border_width_top = 1
	hover.border_width_right = 1
	hover.border_width_bottom = 1
	b.add_theme_stylebox_override("normal", normal)
	b.add_theme_stylebox_override("hover", hover)
	b.add_theme_stylebox_override("pressed", hover)
	b.add_theme_stylebox_override("focus", StyleBoxEmpty.new())
	b.pressed.connect(_choose.bind(index))
	var m := US.margin_box(20, 9, 22, 9)
	US.full_rect(m)
	m.mouse_filter = Control.MOUSE_FILTER_IGNORE
	b.add_child(m)
	var h := HBoxContainer.new()
	h.add_theme_constant_override("separation", 16)
	h.mouse_filter = Control.MOUSE_FILTER_IGNORE
	m.add_child(h)
	var num := US.label("%02d" % (index + 1), 20, US.C_AMBER, "mono")
	num.custom_minimum_size.x = 36
	num.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	h.add_child(num)
	var v := VBoxContainer.new()
	v.add_theme_constant_override("separation", 2)
	v.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	v.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	v.mouse_filter = Control.MOUSE_FILTER_IGNORE
	h.add_child(v)
	var title := US.label(text, 22 if desc == "" else 21, US.C_BONE, "bold")
	title.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	title.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	v.add_child(title)
	if desc != "":
		var d := US.label(desc, 16, US.C_MUTED, "body")
		d.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
		d.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		v.add_child(d)
	return b


func _choose(index: int) -> void:
	if index < 0 or index >= _options.size():
		return
	var opt: Dictionary = _options[index]
	var id := String(opt.get("id", str(index)))
	_selected_id = id
	choices_visible = false
	_choices_box.visible = false
	_options = []
	choice_made.emit(id)
	sfx_event.emit("ui_click")
	var reply: Array = opt.get("reply", [])
	if reply.size() > 0:
		var before := steps.slice(0, step_index + 1)
		var after := steps.slice(step_index + 1)
		steps = before + reply.duplicate(true) + after
	_next()


func _finish() -> void:
	if _finished_emitted:
		return
	_finished_emitted = true
	active = false
	visible = false
	choices_visible = false
	_typing = false
	_choices_box.visible = false
	finished.emit(_selected_id)
	_finished_emitted = false


func _process(delta: float) -> void:
	if not active or not visible:
		return
	_guard = maxf(0.0, _guard - delta)
	if _typing:
		_typed += CHARS_PER_SECOND * delta * (1.0 if not instant_mode else 1000.0)
		var shown := mini(int(_typed), _total_chars)
		_body.visible_characters = shown
		_blip_timer -= delta
		if _blip_timer <= 0.0:
			_blip_timer = 0.065
			blip.emit(String(current_step.get("speaker", "")))
		if shown >= _total_chars:
			_complete_typing()
	else:
		if _next_mark.visible:
			_next_mark.modulate.a = 0.25 + 0.75 * (0.5 + 0.5 * sin(Time.get_ticks_msec() / 170.0))
		if auto_advance and _auto_timer > 0.0 and not choices_visible:
			_auto_timer -= delta
			if _auto_timer <= 0.0 and _guard <= 0.0:
				_next()


func _unhandled_input(event: InputEvent) -> void:
	if not active or not visible or _guard > 0.0:
		return
	if event is InputEventKey:
		var ke := event as InputEventKey
		if not ke.pressed or ke.echo:
			return
		if choices_visible:
			if ke.keycode >= KEY_1 and ke.keycode <= KEY_9:
				var idx := int(ke.keycode - KEY_1)
				if idx < _options.size():
					get_viewport().set_input_as_handled()
					_choose(idx)
			elif ke.keycode >= KEY_KP_1 and ke.keycode <= KEY_KP_9:
				var idx2 := int(ke.keycode - KEY_KP_1)
				if idx2 < _options.size():
					get_viewport().set_input_as_handled()
					_choose(idx2)
		elif ke.keycode == KEY_E or ke.keycode == KEY_SPACE or ke.keycode == KEY_ENTER or ke.keycode == KEY_KP_ENTER:
			get_viewport().set_input_as_handled()
			advance()


func _on_panel_gui_input(event: InputEvent) -> void:
	if not active or _guard > 0.0 or choices_visible:
		return
	if event is InputEventMouseButton:
		var mb := event as InputEventMouseButton
		if mb.pressed and mb.button_index == MOUSE_BUTTON_LEFT:
			advance()
			accept_event()
