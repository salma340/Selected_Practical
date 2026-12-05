extends Node2D

# Key-schedule ("key state") part of a single DES round:
#   C(i-1), D(i-1) -> Left shift(s) -> C(i), D(i) -> Permuted Choice 2 -> K(i)
# It is drawn to the right of the F box and K(i) feeds the existing XOR arrow.
# Positions are in the same local coordinates as the rest of DesCipher.tscn.

const FONT = preload("res://Assets/Pixel Game.otf")
const HIGHLIGHT := Color("#b89ffd")

const C_X := 1620.0
const D_X := 1980.0
const BOX_W := 270.0
const BOX_H := 60.0
const PC2_POS := Vector2(1800, 960)

# y positions of the rows
const Y_TITLE := 478.0
const Y_CAP1 := 528.0
const Y_BOX1 := 560.0
const Y_SHIFT := 660.0
const Y_CAP2 := 758.0
const Y_BOX2 := 790.0

var running := false

var c_prev: Panel
var d_prev: Panel
var c_shift: Panel
var d_shift: Panel
var c_new: Panel
var d_new: Panel
var cap_c_prev: Label
var cap_d_prev: Label
var cap_c_new: Label
var cap_d_new: Label

var pc2: Polygon2D
var key_line: Line2D          # line from PC-2 to the existing key arrow
var arrows_prev_shift: Array = []
var arrows_shift_new: Array = []
var arrows_to_pc2: Array = []


func _ready() -> void:
	add_child(_make_label("Key Schedule", Vector2(C_X - BOX_W / 2.0, Y_TITLE), 40, Color.WHITE))

	cap_c_prev = _make_label("C", Vector2(C_X - BOX_W / 2.0, Y_CAP1), 30, Color.WHITE)
	cap_d_prev = _make_label("D", Vector2(D_X - BOX_W / 2.0, Y_CAP1), 30, Color.WHITE)
	cap_c_new = _make_label("C", Vector2(C_X - BOX_W / 2.0, Y_CAP2), 30, Color.WHITE)
	cap_d_new = _make_label("D", Vector2(D_X - BOX_W / 2.0, Y_CAP2), 30, Color.WHITE)
	for l in [cap_c_prev, cap_d_prev, cap_c_new, cap_d_new]:
		add_child(l)

	c_prev = _make_box(Vector2(C_X, Y_BOX1), 40)
	d_prev = _make_box(Vector2(D_X, Y_BOX1), 40)
	c_shift = _make_box(Vector2(C_X, Y_SHIFT), 30)
	d_shift = _make_box(Vector2(D_X, Y_SHIFT), 30)
	c_new = _make_box(Vector2(C_X, Y_BOX2), 40)
	d_new = _make_box(Vector2(D_X, Y_BOX2), 40)

	# arrows C/D(i-1) -> shift -> C/D(i) -> PC-2
	for x in [C_X, D_X]:
		var a1 := _make_arrow(Vector2(x, Y_BOX1 + BOX_H), Vector2(x, Y_SHIFT - 2))
		var a2 := _make_arrow(Vector2(x, Y_SHIFT + BOX_H), Vector2(x, Y_BOX2 - 2))
		var a3 := _make_arrow(Vector2(x, Y_BOX2 + BOX_H), Vector2(x, PC2_POS.y - 36 - 2))
		arrows_prev_shift.append(a1)
		arrows_shift_new.append(a2)
		arrows_to_pc2.append(a3)
		add_child(a1)
		add_child(a2)
		add_child(a3)

	# Permuted Choice 2 (same inverted-trapezoid look as the S-box)
	pc2 = Polygon2D.new()
	pc2.position = PC2_POS
	pc2.polygon = PackedVector2Array([Vector2(-260, -36), Vector2(260, -36), Vector2(218, 36), Vector2(-218, 36)])
	pc2.color = Color.WHITE
	add_child(pc2)
	var pc2_label := _make_label("Permuted Choice 2", Vector2(-260, -22), 28, Color.BLACK)
	pc2_label.size = Vector2(520, 44)
	pc2_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	pc2_label.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	pc2.add_child(pc2_label)

	# K(i) leaves PC-2 on the left and joins the existing arrow into the XOR
	key_line = Line2D.new()
	key_line.points = PackedVector2Array([Vector2(1455, PC2_POS.y), Vector2(PC2_POS.x - 238, PC2_POS.y)])
	key_line.width = 6
	key_line.default_color = Color.WHITE
	key_line.antialiased = true
	add_child(key_line)

	reset()


# empty everything (called at the start of encrypt / decrypt)
func reset() -> void:
	for p in [c_prev, d_prev, c_new, d_new, c_shift, d_shift]:
		_set_box(p, "")
	for l in [cap_c_prev, cap_d_prev, cap_c_new, cap_d_new]:
		l.text = ""


# st = { idx, c_prev, d_prev, c_new, d_new, shift }  (hex strings, idx = key number 1..16)
func start(st: Dictionary) -> void:
	running = true
	_animate(st)


func wait_done() -> void:
	while running:
		await get_tree().process_frame


func _animate(st: Dictionary) -> void:
	var idx: int = st["idx"]
	cap_c_prev.text = "C%d" % (idx - 1)
	cap_d_prev.text = "D%d" % (idx - 1)
	cap_c_new.text = "C%d" % idx
	cap_d_new.text = "D%d" % idx
	_set_box(c_prev, st["c_prev"])
	_set_box(d_prev, st["d_prev"])
	_set_box(c_shift, "")
	_set_box(d_shift, "")
	_set_box(c_new, "")
	_set_box(d_new, "")

	# 1) previous C / D
	_tint([c_prev, d_prev] + arrows_prev_shift, true)
	await get_tree().create_timer(0.4).timeout
	_tint([c_prev, d_prev] + arrows_prev_shift, false)

	# 2) left shift
	var txt := "Left shift x%d" % st["shift"]
	_set_box(c_shift, txt)
	_set_box(d_shift, txt)
	_tint([c_shift, d_shift] + arrows_shift_new, true)
	await get_tree().create_timer(0.4).timeout
	_set_box(c_new, st["c_new"])
	_set_box(d_new, st["d_new"])
	_tint([c_shift, d_shift] + arrows_shift_new, false)

	# 3) new C / D go through PC-2 and become K(i)
	_tint([c_new, d_new, pc2] + arrows_to_pc2, true)
	await get_tree().create_timer(0.5).timeout
	_tint([c_new, d_new, pc2] + arrows_to_pc2, false)
	running = false


func _tint(items: Array, on: bool) -> void:
	for item in items:
		item.modulate = HIGHLIGHT if on else Color.WHITE


# ---------------------------------------------------------------- helpers

func _make_label(text: String, pos: Vector2, font_size: int, color: Color) -> Label:
	var l := Label.new()
	l.text = text
	l.position = pos
	l.add_theme_font_override("font", FONT)
	l.add_theme_font_size_override("font_size", font_size)
	l.add_theme_color_override("font_color", color)
	return l


# white box (like the L / R boxes) with a black text label, centred on `center_x`
func _make_box(pos: Vector2, font_size: int) -> Panel:
	var p := Panel.new()
	p.position = Vector2(pos.x - BOX_W / 2.0, pos.y)
	p.size = Vector2(BOX_W, BOX_H)
	var style := StyleBoxFlat.new()
	style.bg_color = Color.WHITE
	style.set_corner_radius_all(6)
	p.add_theme_stylebox_override("panel", style)

	var l := Label.new()
	l.size = Vector2(BOX_W, BOX_H)
	l.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	l.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	l.add_theme_font_override("font", FONT)
	l.add_theme_font_size_override("font_size", font_size)
	l.add_theme_color_override("font_color", Color.BLACK)
	p.add_child(l)
	add_child(p)
	return p


func _set_box(p: Panel, text: String) -> void:
	p.get_child(0).text = text


# thin white arrow with an open "V" head, like the other arrows in the scene
func _make_arrow(from: Vector2, to: Vector2) -> Node2D:
	var n := Node2D.new()
	var dir := (to - from).normalized()

	var shaft := Line2D.new()
	shaft.points = PackedVector2Array([from, to - dir * 4.0])
	shaft.width = 6
	shaft.default_color = Color.WHITE
	shaft.antialiased = true
	n.add_child(shaft)

	for side in [-1.0, 1.0]:
		var head := Line2D.new()
		head.points = PackedVector2Array([to, to - dir.rotated(side * 0.5) * 28.0])
		head.width = 6
		head.default_color = Color.WHITE
		head.antialiased = true
		n.add_child(head)
	return n
