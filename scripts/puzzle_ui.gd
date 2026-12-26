extends Control

## In-world terminals: breaker logic puzzle, relay circuit rotation puzzle, keypads.

signal closed
signal solved(context: String)
signal sfx(name: String)

const N := 1
const E := 2
const S := 4
const W := 8

const FEEDERS := [
	{"k": "L", "name": "站厅照明", "en": "LIGHTING", "note": "照明回路 / 非必要"},
	{"k": "V", "name": "排烟风机", "en": "VENTILATION", "note": "排风回路 / 非必要"},
	{"k": "G", "name": "检票闸机", "en": "FARE GATES", "note": "卷帘门必要回路"},
	{"k": "B", "name": "应急广播", "en": "EMERGENCY PA", "note": "卷帘门必要回路"},
	{"k": "S", "name": "屏蔽门电源", "en": "SCREEN DOORS", "note": "必须断开"},
]

const CIRCUIT_COLS := 5
const CIRCUIT_ROWS := 4
const CIRCUIT_SOLUTION := {
	Vector2i(0, 1): 12, Vector2i(0, 2): 3,
	Vector2i(1, 2): 12, Vector2i(1, 3): 3,
	Vector2i(2, 3): 10, Vector2i(3, 3): 9,
	Vector2i(3, 2): 6, Vector2i(4, 2): 10,
}
const CIRCUIT_DECOYS := [10, 3, 6, 12, 10, 3, 10, 9, 6, 12, 6, 12, 10, 3, 9, 9, 6, 3, 10, 6]
const CIRCUIT_PATH := [Vector2i(0, 1), Vector2i(0, 2), Vector2i(1, 2), Vector2i(1, 3), Vector2i(2, 3), Vector2i(3, 3), Vector2i(3, 2), Vector2i(4, 2)]
const CIRCUIT_INITIAL_ROT := [1, 3, 2, 1, 3, 2, 1, 2, 3, 1, 2, 1, 3, 2, 1, 3, 1, 2, 3, 2]


class CircuitTile extends Button:
	var cell := Vector2i.ZERO
	var mask := 0
	var energized := false
	var hint_time := 0.0
	var solved_glow := false
	var _t := 0.0

	func _init(p_cell: Vector2i = Vector2i.ZERO, p_mask: int = 0) -> void:
		cell = p_cell
		mask = p_mask
		focus_mode = Control.FOCUS_NONE
		flat = true
		custom_minimum_size = Vector2(80, 80)
		mouse_default_cursor_shape = Control.CURSOR_POINTING_HAND
		text = ""

	func _process(delta: float) -> void:
		if hint_time > 0.0 or energized or solved_glow:
			_t += delta
			if hint_time > 0.0:
				hint_time = maxf(0.0, hint_time - delta)
			queue_redraw()

	func _draw() -> void:
		var s := size
		var c := s * 0.5
		var bg := Color("#0c1d20")
		var border := Color(0.30, 0.45, 0.43, 0.72)
		if is_hovered():
			bg = Color("#142d30")
			border = Color("#ff9148")
		if hint_time > 0.0 and fmod(_t, 0.45) < 0.28:
			border = Color("#ffd27a")
		draw_rect(Rect2(Vector2.ZERO, s), bg, true)
		draw_rect(Rect2(Vector2.ZERO, s), border, false, 2.0 if is_hovered() else 1.4)
		# tiny corner ticks
		for corner in [Vector2(5, 5), Vector2(s.x - 5, 5), Vector2(5, s.y - 5), Vector2(s.x - 5, s.y - 5)]:
			draw_circle(corner, 1.6, Color(0.55, 0.7, 0.66, 0.4))
		var active_col := Color("#ffb45a") if not solved_glow else Color("#ffe0a3")
		if solved_glow:
			active_col = active_col.lerp(Color("#ffffff"), 0.3 + 0.25 * sin(_t * 8.0))
		var dim_col := Color("#3e7772")
		var line_col := active_col if energized else dim_col
		var base_w := 8.0 if energized else 6.0
		var stubs: Array = []
		if mask & N:
			stubs.append(Vector2(c.x, 0.0))
		if mask & E:
			stubs.append(Vector2(s.x, c.y))
		if mask & S:
			stubs.append(Vector2(c.x, s.y))
		if mask & W:
			stubs.append(Vector2(0.0, c.y))
		for p in stubs:
			if energized:
				draw_line(c, p, Color(1.0, 0.58, 0.27, 0.16 + 0.05 * sin(_t * 6.0)), base_w + 12.0, true)
				draw_line(c, p, Color(1.0, 0.64, 0.32, 0.24), base_w + 5.0, true)
			draw_line(c, p, line_col, base_w, true)
			draw_circle(p, 4.2, line_col)
		draw_circle(c, 14.0, bg)
		draw_arc(c, 14.0, 0.0, TAU, 24, Color(0.46, 0.61, 0.57, 0.5), 1.5, true)
		draw_circle(c, 8.5, line_col)
		if energized:
			draw_circle(c, 3.5, Color("#fff1d2"))


var _mode := ""
var _guard := 0.0
var _solved_once := false
var _panel: PanelContainer
var _eyebrow: Label
var _title: Label
var _subtitle: Label
var _content: VBoxContainer
var _status: Label
var _hint: Label
var _btn_left: Button
var _btn_alt: Button
var _btn_main: Button

# breaker
var _breaker_state: Dictionary = {}
var _breaker_on_order: Array = []
var _feeder_buttons: Dictionary = {}
var _feeder_lamps: Dictionary = {}
var _breaker_locked := false

# circuit
var _tiles: Dictionary = {}
var _tile_rot: Dictionary = {}
var _circuit_initial: Dictionary = {}
var _circuit_solved := false
var _hint_cursor := 0

# keypad
var _key_context := ""
var _key_expected := ""
var _key_digits := ""
var _key_success := ""
var _key_locked := false
var _digit_labels: Array = []
var _key_buttons: Array = []


func _ready() -> void:
	US.full_rect(self)
	mouse_filter = Control.MOUSE_FILTER_STOP
	_build_shell()
	visible = false
	set_process(true)


func _build_shell() -> void:
	var dim := ColorRect.new()
	dim.color = Color(0.008, 0.018, 0.02, 0.86)
	dim.mouse_filter = Control.MOUSE_FILTER_STOP
	US.full_rect(dim)
	add_child(dim)

	var center := CenterContainer.new()
	US.full_rect(center)
	add_child(center)

	_panel = US.panel(Color(0.025, 0.057, 0.063, 0.985), Color(0.45, 0.6, 0.57, 0.54), 6, 1)
	_panel.custom_minimum_size = Vector2(980, 0)
	center.add_child(_panel)

	var margin := US.margin_box(38, 28, 38, 26)
	_panel.add_child(margin)
	var root := VBoxContainer.new()
	root.add_theme_constant_override("separation", 14)
	margin.add_child(root)

	var header := HBoxContainer.new()
	header.add_theme_constant_override("separation", 18)
	root.add_child(header)
	var hv := VBoxContainer.new()
	hv.add_theme_constant_override("separation", 2)
	hv.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	header.add_child(hv)
	_eyebrow = US.label("B1 主配电柜 // MANUAL BYPASS", 14, US.C_AMBER, "mono")
	hv.add_child(_eyebrow)
	_title = US.label("应急回路", 34, US.C_BONE, "bold")
	hv.add_child(_title)
	_subtitle = US.label("", 17, US.C_MUTED, "body")
	_subtitle.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	hv.add_child(_subtitle)
	var code_tag := US.label("CH 07\nTERMINAL", 13, US.C_FAINT, "mono")
	code_tag.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT
	header.add_child(code_tag)

	root.add_child(US.hline(US.C_LINE))

	_content = VBoxContainer.new()
	_content.add_theme_constant_override("separation", 12)
	root.add_child(_content)

	root.add_child(US.hline(Color(0.4, 0.55, 0.52, 0.2)))

	var status_row := HBoxContainer.new()
	status_row.add_theme_constant_override("separation", 14)
	root.add_child(status_row)
	_status = US.label("", 18, US.C_BONE_DIM, "bold")
	_status.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_status.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	status_row.add_child(_status)
	_hint = US.label("Esc 离开", 15, US.C_FAINT, "body")
	_hint.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	status_row.add_child(_hint)

	var footer := HBoxContainer.new()
	footer.add_theme_constant_override("separation", 12)
	root.add_child(footer)
	_btn_left = US.button("离开面板", 19)
	_btn_left.custom_minimum_size = Vector2(180, 48)
	_btn_left.pressed.connect(_on_left_pressed)
	footer.add_child(_btn_left)
	var exp := Control.new()
	exp.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	footer.add_child(exp)
	_btn_alt = US.button("线路提示", 20, "bold", HORIZONTAL_ALIGNMENT_CENTER)
	_btn_alt.custom_minimum_size = Vector2(180, 48)
	_btn_alt.pressed.connect(_on_alt_pressed)
	footer.add_child(_btn_alt)
	_btn_main = US.button("执行操作", 21, "bold", HORIZONTAL_ALIGNMENT_CENTER)
	_btn_main.custom_minimum_size = Vector2(230, 48)
	_btn_main.pressed.connect(_on_main_pressed)
	_style_primary(_btn_main)
	footer.add_child(_btn_main)


func _style_primary(b: Button) -> void:
	var normal := US.painter_rect(Color("#c45728"), 3, Color("#ffb071"), 1)
	US.set_margins(normal, 22, 12, 22, 12)
	var hover := US.painter_rect(Color("#e16a33"), 3, Color("#ffe0b4"), 1)
	US.set_margins(hover, 22, 12, 22, 12)
	b.add_theme_stylebox_override("normal", normal)
	b.add_theme_stylebox_override("hover", hover)
	b.add_theme_stylebox_override("pressed", hover)
	b.add_theme_color_override("font_color", Color("#150e0a"))
	b.add_theme_color_override("font_hover_color", Color("#150e0a"))
	b.add_theme_color_override("font_pressed_color", Color("#150e0a"))


func _clear(node: Node) -> void:
	for c in node.get_children():
		node.remove_child(c)
		c.queue_free()


# ---------------------------------------------------------------------------
# Breaker
# ---------------------------------------------------------------------------
func open_breaker() -> void:
	_mode = "breaker"
	_guard = 0.2
	_breaker_locked = false
	_breaker_state = {"L": false, "V": true, "G": false, "B": false, "S": true}
	_breaker_on_order = ["V", "S"]
	_eyebrow.text = "B1 主配电柜 // MANUAL BYPASS"
	_title.text = "应急回路"
	_subtitle.text = "目标：仅保留 [检票闸机 G] 与 [应急广播 B] 合闸。合闸顺序与安全规程见《值班日志》。"
	_clear(_content)
	_feeder_buttons.clear()
	_feeder_lamps.clear()
	_status.add_theme_color_override("font_color", US.C_BONE_DIM)
	_status.text = "等待操作：切掉多余负载，再按规程合闸。"
	_hint.text = "数字键 1–5 切换  ·  Enter 执行  ·  Esc 离开"
	_btn_left.text = "离开面板"
	_btn_left.visible = true
	_btn_alt.visible = false
	_btn_main.visible = true
	_btn_main.text = "执行合闸"
	_btn_main.disabled = false
	for i in FEEDERS.size():
		var f: Dictionary = FEEDERS[i]
		var k: String = f["k"]
		var row_panel := US.panel(Color(0.04, 0.085, 0.09, 0.9), Color(0.32, 0.47, 0.45, 0.36), 3, 1)
		var m := US.margin_box(18, 9, 16, 9)
		row_panel.add_child(m)
		var h := HBoxContainer.new()
		h.add_theme_constant_override("separation", 16)
		m.add_child(h)
		var key_box := US.panel(Color(0.12, 0.2, 0.19, 0.95), Color(0.5, 0.66, 0.61, 0.5), 3, 1)
		key_box.custom_minimum_size = Vector2(46, 46)
		var kl := US.label(k, 26, US.C_BONE, "mono")
		kl.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
		kl.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
		key_box.add_child(kl)
		h.add_child(key_box)
		var nv := VBoxContainer.new()
		nv.add_theme_constant_override("separation", 0)
		nv.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		h.add_child(nv)
		var nrow := HBoxContainer.new()
		nrow.add_theme_constant_override("separation", 12)
		nv.add_child(nrow)
		nrow.add_child(US.label(f["name"], 23, US.C_BONE, "bold"))
		var en := US.label(f["en"], 13, US.C_FAINT, "mono")
		en.size_flags_vertical = Control.SIZE_SHRINK_CENTER
		nrow.add_child(en)
		nv.add_child(US.label(f["note"], 15, US.C_MUTED, "body"))
		var lamp := US.label("● 合闸", 19, US.C_ORANGE, "bold")
		lamp.custom_minimum_size.x = 108
		lamp.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT
		h.add_child(lamp)
		_feeder_lamps[k] = lamp
		var b := US.button("分闸", 20, "bold", HORIZONTAL_ALIGNMENT_CENTER)
		b.custom_minimum_size = Vector2(132, 46)
		b.pressed.connect(_toggle_feeder.bind(k, true))
		h.add_child(b)
		_feeder_buttons[k] = b
		_content.add_child(row_panel)
	_refresh_breaker()
	visible = true


func _toggle_feeder(k: String, play_sfx: bool = true) -> void:
	if _breaker_locked or not _breaker_state.has(k):
		return
	var new_state := not bool(_breaker_state[k])
	_breaker_state[k] = new_state
	if new_state:
		_breaker_on_order.erase(k)
		_breaker_on_order.append(k)
	else:
		_breaker_on_order.erase(k)
	if play_sfx:
		sfx.emit("breaker_toggle")
	_refresh_breaker()


func _refresh_breaker() -> void:
	for f in FEEDERS:
		var k: String = f["k"]
		var on: bool = _breaker_state.get(k, false)
		var lamp: Label = _feeder_lamps.get(k)
		var b: Button = _feeder_buttons.get(k)
		if lamp:
			lamp.text = "● 合闸" if on else "○ 分闸"
			lamp.add_theme_color_override("font_color", US.C_ORANGE if on else US.C_FAINT)
		if b:
			b.text = "切 断" if on else "合 闸"
			b.add_theme_color_override("font_color", US.C_AMBER if on else US.C_BONE)
			b.add_theme_color_override("font_hover_color", US.C_AMBER if on else Color("#fff3db"))


func _execute_breaker() -> void:
	if _mode != "breaker" or _breaker_locked:
		return
	var missing: Array = []
	for k in ["G", "B"]:
		if not bool(_breaker_state.get(k, false)):
			missing.append(_feeder_name(k))
	var extra: Array = []
	for k in ["L", "V", "S"]:
		if bool(_breaker_state.get(k, false)):
			extra.append(_feeder_name(k))
	if missing.size() > 0:
		_fail("回路不完整：还需合上 " + "、".join(missing) + "。")
		return
	if extra.size() > 0:
		_fail("回路错误：" + "、".join(extra) + " 不应合闸。先切断多余负载。")
		return
	if _breaker_on_order.find("G") < 0 or _breaker_on_order.find("B") < 0 or _breaker_on_order.find("G") > _breaker_on_order.find("B"):
		_fail("相序闭锁：必须先合闸机 G，再合应急广播 B。切断 G 后重新合闸即可。")
		return
	_breaker_locked = true
	_status.add_theme_color_override("font_color", US.C_GREEN)
	_status.text = "回路锁定 · 相序正确 · 应急供电恢复"
	sfx.emit("breaker_success")
	for b in _feeder_buttons.values():
		b.disabled = true
	_btn_main.disabled = true
	solved.emit("breaker")


func _feeder_name(k: String) -> String:
	for f in FEEDERS:
		if f["k"] == k:
			return String(f["name"])
	return k


func _fail(msg: String) -> void:
	_status.add_theme_color_override("font_color", US.C_RED)
	_status.text = msg
	sfx.emit("breaker_fail")


# ---------------------------------------------------------------------------
# Circuit rotation puzzle
# ---------------------------------------------------------------------------
func _rot_mask(mask: int, times: int) -> int:
	var m := mask
	for i in range(times % 4):
		var n := 0
		if m & N:
			n |= E
		if m & E:
			n |= S
		if m & S:
			n |= W
		if m & W:
			n |= N
		m = n
	return m


func _base_mask(cell: Vector2i) -> int:
	if CIRCUIT_SOLUTION.has(cell):
		return int(CIRCUIT_SOLUTION[cell])
	var idx := cell.y * CIRCUIT_COLS + cell.x
	return int(CIRCUIT_DECOYS[idx % CIRCUIT_DECOYS.size()])


func _initial_rot(cell: Vector2i) -> int:
	var idx := cell.y * CIRCUIT_COLS + cell.x
	return int(CIRCUIT_INITIAL_ROT[idx % CIRCUIT_INITIAL_ROT.size()])


func open_circuit() -> void:
	_mode = "circuit"
	_guard = 0.2
	_circuit_solved = false
	_hint_cursor = 0
	_eyebrow.text = "B2 中继终端 // CARRIER LINK"
	_title.text = "接通载波回路"
	_subtitle.text = "把左侧「发信端 IN」与右侧「主机 OUT」连成一条完整回路。点击模块，线路顺时针旋转 90°。"
	_clear(_content)
	_tiles.clear()
	_tile_rot.clear()
	_circuit_initial.clear()
	_status.add_theme_color_override("font_color", US.C_BONE_DIM)
	_hint.text = "点击 / 旋转模块  ·  Esc 离开"
	_btn_left.text = "重置线路"
	_btn_left.visible = true
	_btn_alt.visible = true
	_btn_alt.text = "线路提示"
	_btn_alt.disabled = false
	_btn_main.visible = true
	_btn_main.text = "接通测试"
	_btn_main.disabled = false

	var top := HBoxContainer.new()
	top.add_theme_constant_override("separation", 12)
	top.alignment = BoxContainer.ALIGNMENT_CENTER
	var side_a := US.label("IN  ▸\n发信端", 17, US.C_TEAL, "bold")
	side_a.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT
	side_a.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	top.add_child(side_a)
	var grid := GridContainer.new()
	grid.columns = CIRCUIT_COLS
	grid.add_theme_constant_override("h_separation", 8)
	grid.add_theme_constant_override("v_separation", 8)
	top.add_child(grid)
	var side_b := US.label("▸  OUT\n主机", 17, US.C_AMBER, "bold")
	side_b.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	top.add_child(side_b)
	_content.add_child(top)

	for y in CIRCUIT_ROWS:
		for x in CIRCUIT_COLS:
			var cell := Vector2i(x, y)
			var base := _base_mask(cell)
			var rot := _initial_rot(cell)
			_circuit_initial[cell] = rot
			var m := _rot_mask(base, rot)
			var tile := CircuitTile.new(cell, m)
			_tile_rot[cell] = rot
			tile.pressed.connect(_on_tile_pressed.bind(cell))
			grid.add_child(tile)
			_tiles[cell] = tile

	# Guarantee the board is not solved on arrival.
	var probe := _evaluate_circuit()
	if bool(probe["connected"]):
		_rotate_cell(Vector2i(0, 1), 1)

	var legend := HBoxContainer.new()
	legend.alignment = BoxContainer.ALIGNMENT_CENTER
	legend.add_theme_constant_override("separation", 26)
	var l1 := US.label("● 已通电载波", 15, US.C_AMBER, "body")
	var l2 := US.label("● 未接通线路", 15, US.C_MUTED, "body")
	legend.add_child(l1)
	legend.add_child(l2)
	_content.add_child(legend)
	_refresh_circuit()
	visible = true


func _on_tile_pressed(cell: Vector2i) -> void:
	if _mode != "circuit" or _circuit_solved:
		return
	_rotate_cell(cell, 1)
	sfx.emit("keypad_press")
	var ev := _evaluate_circuit()
	if bool(ev["connected"]):
		_circuit_solved = true
		_status.add_theme_color_override("font_color", US.C_GREEN)
		_status.text = "载波已锁定 · 发信端与主机回路接通"
		for tile in _tiles.values():
			(tile as CircuitTile).solved_glow = true
		_btn_alt.disabled = true
		_btn_main.disabled = true
		sfx.emit("lock_success")
		solved.emit("circuit")
	else:
		_refresh_circuit()


func _rotate_cell(cell: Vector2i, times: int) -> void:
	if not _tiles.has(cell):
		return
	var tile: CircuitTile = _tiles[cell]
	_tile_rot[cell] = (int(_tile_rot[cell]) + times) % 4
	tile.mask = _rot_mask(_base_mask(cell), int(_tile_rot[cell]))
	tile.queue_redraw()


func _evaluate_circuit() -> Dictionary:
	var energized: Dictionary = {}
	var parents: Dictionary = {}
	if _tiles.is_empty():
		return {"connected": false, "energized": energized, "path": []}
	var start := Vector2i(0, 1)
	var goal := Vector2i(4, 2)
	var st: CircuitTile = _tiles[start]
	if not (st.mask & W):
		return {"connected": false, "energized": energized, "path": []}
	var queue: Array = [start]
	energized[start] = true
	var dirs := [
		{"bit": N, "opp": S, "d": Vector2i(0, -1)},
		{"bit": E, "opp": W, "d": Vector2i(1, 0)},
		{"bit": S, "opp": N, "d": Vector2i(0, 1)},
		{"bit": W, "opp": E, "d": Vector2i(-1, 0)},
	]
	while queue.size() > 0:
		var cur: Vector2i = queue.pop_front()
		var ct: CircuitTile = _tiles[cur]
		for dd in dirs:
			if ct.mask & int(dd["bit"]):
				var nb: Vector2i = cur + dd["d"]
				if _tiles.has(nb) and not energized.has(nb):
					var nt: CircuitTile = _tiles[nb]
					if nt.mask & int(dd["opp"]):
						energized[nb] = true
						parents[nb] = cur
						queue.append(nb)
	var gt: CircuitTile = _tiles[goal]
	var connected := energized.has(goal) and bool(gt.mask & E)
	var path: Array = []
	if connected:
		var p := goal
		while true:
			path.append(p)
			if p == start:
				break
			if not parents.has(p):
				break
			p = parents[p]
		path.reverse()
	return {"connected": connected, "energized": energized, "path": path}


func _refresh_circuit() -> void:
	if _tiles.is_empty():
		return
	var ev := _evaluate_circuit()
	var energized: Dictionary = ev["energized"]
	var path: Array = ev["path"]
	var connected: bool = ev["connected"]
	var lit_set := energized
	if connected and path.size() > 0:
		lit_set = {}
		for p in path:
			lit_set[p] = true
	for cell in _tiles.keys():
		var tile: CircuitTile = _tiles[cell]
		tile.energized = lit_set.has(cell)
		tile.queue_redraw()
	var count := path.size() if connected else energized.size()
	_status.add_theme_color_override("font_color", US.C_BONE_DIM)
	if connected:
		_status.text = "载波已接通 · %d 个节点" % count
	else:
		_status.text = "载波：未接通 · 已点亮 %d 个节点（目标 8 节点）" % count


func _reset_circuit() -> void:
	if _mode != "circuit" or _circuit_solved:
		return
	for cell in _circuit_initial.keys():
		_tile_rot[cell] = _circuit_initial[cell]
		var tile: CircuitTile = _tiles[cell]
		tile.mask = _rot_mask(_base_mask(cell), int(_tile_rot[cell]))
		tile.hint_time = 0.0
		tile.solved_glow = false
		tile.queue_redraw()
	sfx.emit("breaker_toggle")
	_refresh_circuit()


func _circuit_hint() -> void:
	if _mode != "circuit" or _circuit_solved:
		return
	var wrong: Array = []
	for cell in CIRCUIT_PATH:
		var tile: CircuitTile = _tiles[cell]
		if tile.mask != int(CIRCUIT_SOLUTION[cell]):
			wrong.append(cell)
	if wrong.size() == 0:
		_status.add_theme_color_override("font_color", US.C_GREEN)
		_status.text = "所有通路模块都已就位。按下「接通测试」或再检查一次线路。"
		return
	var cell2: Vector2i = wrong[_hint_cursor % wrong.size()]
	_hint_cursor += 1
	var tile2: CircuitTile = _tiles[cell2]
	tile2.hint_time = 2.4
	tile2.queue_redraw()
	_status.add_theme_color_override("font_color", US.C_YELLOW)
	_status.text = "提示：闪烁的模块属于主通路。把它旋转到正确的方向。"
	sfx.emit("clue_sting")


func _test_circuit() -> void:
	if _mode != "circuit" or _circuit_solved:
		return
	var ev := _evaluate_circuit()
	if bool(ev["connected"]):
		_circuit_solved = true
		_status.add_theme_color_override("font_color", US.C_GREEN)
		_status.text = "载波已锁定 · 发信端与主机回路接通"
		sfx.emit("lock_success")
		solved.emit("circuit")
	else:
		_status.add_theme_color_override("font_color", US.C_RED)
		_status.text = "回路未闭合：载波在 %d 个节点处中断。" % int(ev["energized"].size())
		sfx.emit("breaker_fail")


# ---------------------------------------------------------------------------
# Keypad
# ---------------------------------------------------------------------------
func open_keypad(context: String, title: String, hint: String, expected: String, success_msg: String, eyebrow: String = "KEYPAD // 密码校验") -> void:
	_mode = "keypad"
	_guard = 0.2
	_key_context = context
	_key_expected = expected
	_key_digits = ""
	_key_success = success_msg
	_key_locked = false
	_digit_labels.clear()
	_key_buttons.clear()
	_eyebrow.text = eyebrow
	_title.text = title
	_subtitle.text = hint
	_clear(_content)
	_status.add_theme_color_override("font_color", US.C_BONE_DIM)
	_status.text = "等待输入 · 共 %d 位" % expected.length()
	_hint.text = "数字键输入  ·  Backspace 退格  ·  Enter 确认  ·  Esc 离开"
	_btn_left.visible = false
	_btn_alt.visible = false
	_btn_main.visible = false

	var display_row := HBoxContainer.new()
	display_row.alignment = BoxContainer.ALIGNMENT_CENTER
	display_row.add_theme_constant_override("separation", 12)
	for i in expected.length():
		var slot := US.panel(Color(0.015, 0.036, 0.04, 0.96), Color(0.42, 0.58, 0.54, 0.52), 4, 1)
		slot.custom_minimum_size = Vector2(78, 90)
		var dl := US.label("·", 48, US.C_FAINT, "mono")
		dl.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
		dl.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
		slot.add_child(dl)
		display_row.add_child(slot)
		_digit_labels.append(dl)
	_content.add_child(display_row)
	_content.add_child(US.spacer(0, 4))

	var pad_wrap := CenterContainer.new()
	var pad := GridContainer.new()
	pad.columns = 3
	pad.add_theme_constant_override("h_separation", 10)
	pad.add_theme_constant_override("v_separation", 10)
	pad_wrap.add_child(pad)
	_content.add_child(pad_wrap)
	for key in ["1", "2", "3", "4", "5", "6", "7", "8", "9", "清除", "0", "确认"]:
		var b := US.button(key, 25 if key.length() == 1 else 20, "mono" if key.length() == 1 else "bold", HORIZONTAL_ALIGNMENT_CENTER)
		b.custom_minimum_size = Vector2(122, 54)
		b.pressed.connect(_keypad_press.bind(key))
		pad.add_child(b)
		if key == "确认":
			_style_primary(b)
		_key_buttons.append(b)
	_keypad_update_display()
	visible = true


func _keypad_update_display() -> void:
	for i in _digit_labels.size():
		var l: Label = _digit_labels[i]
		if i < _key_digits.length():
			l.text = _key_digits[i]
			l.add_theme_color_override("font_color", US.C_BONE)
		else:
			l.text = "·"
			l.add_theme_color_override("font_color", US.C_FAINT)


func _keypad_press(key: String) -> void:
	if _mode != "keypad" or _key_locked:
		return
	match key:
		"0", "1", "2", "3", "4", "5", "6", "7", "8", "9":
			if _key_digits.length() < _key_expected.length():
				_key_digits += key
				sfx.emit("keypad_press")
				if _status.text.begins_with("验证失败") or _status.text.begins_with("输入错误"):
					_status.add_theme_color_override("font_color", US.C_BONE_DIM)
					_status.text = "等待输入 · 共 %d 位" % _key_expected.length()
			_keypad_update_display()
		"清除":
			_key_digits = ""
			sfx.emit("ui_click")
			_status.add_theme_color_override("font_color", US.C_BONE_DIM)
			_status.text = "已清除 · 请重新输入"
			_keypad_update_display()
		"确认":
			_keypad_submit()
		"退格":
			if _key_digits.length() > 0:
				_key_digits = _key_digits.substr(0, _key_digits.length() - 1)
				sfx.emit("ui_click")
				_keypad_update_display()


func _keypad_submit() -> void:
	if _mode != "keypad" or _key_locked:
		return
	if _key_digits.length() < _key_expected.length():
		_status.add_theme_color_override("font_color", US.C_YELLOW)
		_status.text = "输入错误：还需要 %d 位数字。" % (_key_expected.length() - _key_digits.length())
		sfx.emit("lock_fail")
		return
	if _key_digits == _key_expected:
		_key_locked = true
		_status.add_theme_color_override("font_color", US.C_GREEN)
		_status.text = _key_success
		for b in _key_buttons:
			(b as Button).disabled = true
		sfx.emit("lock_success")
		solved.emit(_key_context)
	else:
		_key_digits = ""
		_keypad_update_display()
		_status.add_theme_color_override("font_color", US.C_RED)
		_status.text = "验证失败 · 密码错误。仔细核对线索后再试一次。"
		sfx.emit("lock_fail")


# ---------------------------------------------------------------------------
# Shared input / buttons
# ---------------------------------------------------------------------------
func _on_left_pressed() -> void:
	if _mode == "circuit":
		_reset_circuit()
	elif _mode == "breaker":
		_request_close()


func _on_alt_pressed() -> void:
	if _mode == "circuit":
		_circuit_hint()


func _on_main_pressed() -> void:
	if _mode == "breaker":
		_execute_breaker()
	elif _mode == "circuit":
		_test_circuit()


func _request_close() -> void:
	if _mode == "keypad" and _key_locked:
		return
	close()
	closed.emit()


func close() -> void:
	visible = false
	_mode = ""
	_key_locked = true


func _process(delta: float) -> void:
	if _guard > 0.0:
		_guard = maxf(0.0, _guard - delta)


func _input(event: InputEvent) -> void:
	if not visible or _guard > 0.0:
		return
	if not (event is InputEventKey):
		return
	var ke := event as InputEventKey
	if not ke.pressed or ke.echo:
		return
	if ke.keycode == KEY_ESCAPE:
		_request_close()
		get_viewport().set_input_as_handled()
		return
	if _mode == "breaker":
		var code := int(ke.keycode)
		if ke.keycode >= KEY_1 and ke.keycode <= KEY_5:
			var idx := int(ke.keycode - KEY_1)
			_toggle_feeder(String(FEEDERS[idx]["k"]))
			get_viewport().set_input_as_handled()
		elif ke.keycode == KEY_ENTER or ke.keycode == KEY_KP_ENTER:
			_execute_breaker()
			get_viewport().set_input_as_handled()
	elif _mode == "circuit":
		if ke.keycode == KEY_ENTER or ke.keycode == KEY_KP_ENTER:
			_test_circuit()
			get_viewport().set_input_as_handled()
	elif _mode == "keypad":
		if ke.keycode >= KEY_0 and ke.keycode <= KEY_9:
			_keypad_press(str(int(ke.keycode - KEY_0)))
			get_viewport().set_input_as_handled()
		elif ke.keycode >= KEY_KP_0 and ke.keycode <= KEY_KP_9:
			_keypad_press(str(int(ke.keycode - KEY_KP_0)))
			get_viewport().set_input_as_handled()
		elif ke.keycode == KEY_BACKSPACE:
			_keypad_press("退格")
			get_viewport().set_input_as_handled()
		elif ke.keycode == KEY_ENTER or ke.keycode == KEY_KP_ENTER:
			_keypad_submit()
			get_viewport().set_input_as_handled()


# ---- test helpers -----------------------------------------------------------
func test_toggle_feeder(k: String) -> void:
	_toggle_feeder(k)


func test_solve_circuit() -> void:
	if _mode != "circuit":
		return
	for cell in CIRCUIT_SOLUTION.keys():
		_tile_rot[cell] = 0
		var tile: CircuitTile = _tiles[cell]
		tile.mask = int(CIRCUIT_SOLUTION[cell])
		tile.queue_redraw()
	var ev := _evaluate_circuit()
	if bool(ev["connected"]):
		_circuit_solved = true
		_status.add_theme_color_override("font_color", US.C_GREEN)
		_status.text = "载波已锁定 · 发信端与主机回路接通"
		sfx.emit("lock_success")
		solved.emit("circuit")
	else:
		_refresh_circuit()


func test_keypad_set(code: String) -> void:
	if _mode == "keypad":
		_key_digits = code
		_keypad_update_display()
		_keypad_submit()


func test_keypad_digits() -> String:
	return _key_digits
