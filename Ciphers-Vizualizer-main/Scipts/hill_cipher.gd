extends Control

# Hill cipher visualizer.
# Key = 4 letters (2x2 matrix) or 9 letters (3x3 matrix), a = 0 ... z = 25.
# Encrypt: C = K x P (mod 26)       Decrypt: P = K^-1 x C (mod 26)

const FONT = preload("res://Assets/Pixel Game.otf")
const CELL := 150
const GAP := 16
const TEAL := Color(0, 0.745098, 0.721569, 1)
const ERROR_COLOR := Color(1, 0.45, 0.45, 1)

@onready var equation: Control = $Equation
@onready var info_box: VBoxContainer = $InfoBox
@onready var steps: Label = $Steps
@onready var status: Label = $Status
@onready var encrypt_btn: Button = $Encrypt
@onready var decrypt_btn: Button = $Decrypt

var normal_style: StyleBoxFlat
var highlight_style: StyleBoxFlat
var found_style: StyleBoxFlat

var n := 0
var key_letters := ""
var plain_letters := ""
var cipher_letters := ""
var key_nums: Array = []
var inv_nums: Array = []

var key_cells: Array = []   # n x n
var in_cells: Array = []    # n
var out_cells: Array = []   # n
var key_caption: Label

var key_value: Label
var plain_value: Label
var cipher_value: Label

var busy := false
var ready_to_run := false


func _ready() -> void:
	normal_style = _make_style(Color(0.03, 0.03, 0.03, 1))
	highlight_style = _make_style(Color(0.45, 0.30, 0.70, 1))
	found_style = _make_style(Color(0.30, 0.69, 0.45, 1))

	key_value = _add_info_row("Key :")
	plain_value = _add_info_row("Plain Text :")
	cipher_value = _add_info_row("Cipher Text :")

	encrypt_btn.disabled = true
	decrypt_btn.disabled = true
	_setup()


# ---------------------------------------------------------------- setup

func _setup() -> void:
	key_letters = _letters_only(Global.KEY)
	plain_letters = _letters_only(Global.PlainText)

	if key_letters.is_empty() or plain_letters.is_empty():
		_show_error("Go back and enter both a plain text and a key.")
		return

	key_value.text = key_letters
	plain_value.text = plain_letters

	if key_letters.length() == 4:
		n = 2
	elif key_letters.length() == 9:
		n = 3
	else:
		_show_error("Key must be 4 letters (2x2 matrix) or 9 letters (3x3 matrix). Yours has %d." % key_letters.length())
		return

	# key letters -> n x n matrix of numbers
	key_nums.clear()
	for i in n:
		key_nums.append([])
		for j in n:
			key_nums[i].append(Global.Alphabet.find(key_letters[i * n + j]))

	# the key must be invertible mod 26 so the text can be decrypted
	var det := posmod(_det(key_nums), 26)
	if _gcd(det, 26) != 1:
		_show_error("This key matrix cannot be inverted mod 26 (det = %d). Choose another key, for example: hill / ddcf" % det)
		return

	inv_nums = _inverse(key_nums, det)

	# pad the plain text so it fills whole blocks
	var padded := false
	while plain_letters.length() % n != 0:
		plain_letters += "x"
		padded = true
	plain_value.text = plain_letters

	_build_equation()
	_show_key(false)

	var msg := "Det = %d  (invertible mod 26)   |   %d blocks of %d letters" % [det, int(plain_letters.length() / float(n)), n]
	if padded:
		msg += "   |   padded with x"
	steps.text = msg + "\nPress Encrypt to start."

	ready_to_run = true
	encrypt_btn.disabled = false


func _show_error(msg: String) -> void:
	status.text = msg
	status.add_theme_color_override("font_color", ERROR_COLOR)
	encrypt_btn.disabled = true
	decrypt_btn.disabled = true


func _build_equation() -> void:
	for c in equation.get_children():
		c.queue_free()
	key_cells.clear()
	in_cells.clear()
	out_cells.clear()

	var step := CELL + GAP
	var size_px := n * CELL + (n - 1) * GAP
	var in_x := size_px + 120
	var out_x := in_x + CELL + 120

	key_caption = _make_label("Key Matrix", Vector2(0, -70), 45, TEAL)
	equation.add_child(key_caption)
	equation.add_child(_make_label("Block", Vector2(in_x, -70), 45, TEAL))
	equation.add_child(_make_label("Result", Vector2(out_x, -70), 45, TEAL))

	equation.add_child(_make_label("×", Vector2(size_px + 35, size_px / 2.0 - 55), 90, Color.WHITE))
	equation.add_child(_make_label("=", Vector2(in_x + CELL + 30, size_px / 2.0 - 55), 90, Color.WHITE))
	equation.add_child(_make_label("mod 26", Vector2(out_x + CELL + 30, size_px / 2.0 - 40), 60, Color.WHITE))

	for i in n:
		key_cells.append([])
		for j in n:
			var kc := _make_cell(Vector2(j * step, i * step))
			equation.add_child(kc)
			key_cells[i].append(kc)
		var ic := _make_cell(Vector2(in_x, i * step))
		equation.add_child(ic)
		in_cells.append(ic)
		var oc := _make_cell(Vector2(out_x, i * step))
		equation.add_child(oc)
		out_cells.append(oc)


# show the key matrix (inverse = false) or its inverse (inverse = true)
func _show_key(inverse: bool) -> void:
	var m: Array = inv_nums if inverse else key_nums
	key_caption.text = "Inverse Key" if inverse else "Key Matrix"
	for i in n:
		for j in n:
			var sub: String = "" if inverse else key_letters[i * n + j]
			_set_cell(key_cells[i][j], str(m[i][j]), sub)
			key_cells[i][j].add_theme_stylebox_override("panel", normal_style)


# ---------------------------------------------------------------- buttons

func _on_encrypt_pressed() -> void:
	if busy or not ready_to_run:
		return
	encrypt_btn.disabled = true
	decrypt_btn.disabled = true
	cipher_letters = ""
	cipher_value.text = ""
	plain_value.text = plain_letters
	_show_key(false)
	await _run(plain_letters, key_nums, cipher_value, true)
	if not is_inside_tree():
		return
	cipher_letters = cipher_value.text
	encrypt_btn.disabled = false
	decrypt_btn.disabled = false


func _on_decrypt_pressed() -> void:
	if busy or not ready_to_run or cipher_letters.is_empty():
		return
	encrypt_btn.disabled = true
	decrypt_btn.disabled = true
	plain_value.text = ""
	_show_key(true)
	await _run(cipher_letters, inv_nums, plain_value, false)
	if not is_inside_tree():
		return
	encrypt_btn.disabled = false
	decrypt_btn.disabled = false


func _on_back_pressed() -> void:
	get_tree().change_scene_to_file("res://Scenes/CipherScene.tscn")


# ---------------------------------------------------------------- animation

# Multiplies every block of `source` by `mat` (mod 26) and appends the result to `target`.
func _run(source: String, mat: Array, target: Label, encrypting: bool) -> void:
	busy = true
	var blocks := int(source.length() / float(n))

	for b in blocks:
		var block_text := source.substr(b * n, n)
		var vec: Array = []
		for j in n:
			vec.append(Global.Alphabet.find(block_text[j]))

		# load the block into the input vector, clear the result vector
		for j in n:
			_set_cell(in_cells[j], str(vec[j]), block_text[j])
			_set_cell(out_cells[j], "", "")
			out_cells[j].add_theme_stylebox_override("panel", normal_style)
		steps.text = "Block %d / %d :  %s" % [b + 1, blocks, block_text]
		if not await _wait(0.9):
			return

		var result_text := ""
		for i in n:
			# highlight row i of the matrix and the whole block
			for j in n:
				key_cells[i][j].add_theme_stylebox_override("panel", highlight_style)
				in_cells[j].add_theme_stylebox_override("panel", highlight_style)

			var terms: Array = []
			var values: Array = []
			var total := 0
			for j in n:
				terms.append("(%d×%d)" % [mat[i][j], vec[j]])
				values.append(str(mat[i][j] * vec[j]))
				total += mat[i][j] * vec[j]
			steps.text = "Block %d / %d :  %s\nRow %d :  %s = %s = %d" % [
				b + 1, blocks, block_text, i + 1, " + ".join(terms), " + ".join(values), total]
			if not await _wait(1.1):
				return

			var res := posmod(total, 26)
			var letter: String = Global.Alphabet[res]
			steps.text += "\n%d mod 26 = %d  =  %s" % [total, res, letter]
			_set_cell(out_cells[i], str(res), letter)
			out_cells[i].add_theme_stylebox_override("panel", found_style)
			result_text += letter
			if not await _wait(1.1):
				return

			for j in n:
				key_cells[i][j].add_theme_stylebox_override("panel", normal_style)
				in_cells[j].add_theme_stylebox_override("panel", normal_style)

		target.text += result_text
		var verb := "encrypts to" if encrypting else "decrypts to"
		steps.text = "Block %d / %d :  %s  %s  %s" % [b + 1, blocks, block_text, verb, result_text]
		if not await _wait(0.9):
			return

	steps.text = "Done!  " + ("Press Decrypt to go back to the plain text." if encrypting else "The plain text is back.")
	busy = false


func _wait(seconds: float) -> bool:
	await get_tree().create_timer(seconds).timeout
	return is_inside_tree()


# ---------------------------------------------------------------- UI helpers

func _make_style(bg: Color) -> StyleBoxFlat:
	var s := StyleBoxFlat.new()
	s.bg_color = bg
	s.set_border_width_all(4)
	s.border_color = Color.WHITE
	return s


func _make_label(text: String, pos: Vector2, font_size: int, color: Color) -> Label:
	var l := Label.new()
	l.text = text
	l.position = pos
	l.add_theme_font_override("font", FONT)
	l.add_theme_font_size_override("font_size", font_size)
	l.add_theme_color_override("font_color", color)
	return l


# a boxed cell: child 0 = main number, child 1 = small letter in the corner
func _make_cell(pos: Vector2) -> Panel:
	var p := Panel.new()
	p.position = pos
	p.size = Vector2(CELL, CELL)
	p.add_theme_stylebox_override("panel", normal_style)

	var main := Label.new()
	main.position = Vector2.ZERO
	main.size = Vector2(CELL, CELL)
	main.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	main.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	main.add_theme_font_override("font", FONT)
	main.add_theme_font_size_override("font_size", 65)
	p.add_child(main)

	var sub := Label.new()
	sub.position = Vector2(CELL - 56, CELL - 48)
	sub.size = Vector2(50, 44)
	sub.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT
	sub.add_theme_font_override("font", FONT)
	sub.add_theme_font_size_override("font_size", 36)
	sub.add_theme_color_override("font_color", TEAL)
	p.add_child(sub)
	return p


func _set_cell(p: Panel, main_text: String, sub_text: String) -> void:
	p.get_child(0).text = main_text
	p.get_child(1).text = sub_text


# one "Title : value" row in the info box on the right
func _add_info_row(title: String) -> Label:
	var row := HBoxContainer.new()
	row.add_theme_constant_override("separation", 20)

	var t := Label.new()
	t.text = title
	t.custom_minimum_size = Vector2(300, 0)
	t.add_theme_font_override("font", FONT)
	t.add_theme_font_size_override("font_size", 60)
	row.add_child(t)

	var v := Label.new()
	v.custom_minimum_size = Vector2(600, 0)
	v.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	v.add_theme_font_override("font", FONT)
	v.add_theme_font_size_override("font_size", 60)
	row.add_child(v)

	info_box.add_child(row)
	return v


# ---------------------------------------------------------------- math

func _letters_only(s: String) -> String:
	var out := ""
	for c in s.to_lower():
		if Global.Alphabet.contains(c):
			out += c
	return out


func _gcd(a: int, b: int) -> int:
	while b != 0:
		var t := b
		b = a % b
		a = t
	return a


func _minor(m: Array, row: int, col: int) -> Array:
	var out: Array = []
	for i in m.size():
		if i == row:
			continue
		var r: Array = []
		for j in m.size():
			if j != col:
				r.append(m[i][j])
		out.append(r)
	return out


func _det(m: Array) -> int:
	if m.size() == 1:
		return m[0][0]
	var d := 0
	for j in m.size():
		var sgn := 1 if j % 2 == 0 else -1
		d += sgn * m[0][j] * _det(_minor(m, 0, j))
	return d


# K^-1 = det^-1 * adj(K)  (mod 26)
func _inverse(m: Array, det_mod: int) -> Array:
	var det_inv := 1
	for k in range(1, 26):
		if (det_mod * k) % 26 == 1:
			det_inv = k
			break

	var inv: Array = []
	for i in m.size():
		inv.append([])
		for j in m.size():
			# adjugate = transpose of the cofactor matrix
			var sgn := 1 if (i + j) % 2 == 0 else -1
			var cofactor := sgn * _det(_minor(m, j, i))
			inv[i].append(posmod(det_inv * cofactor, 26))
	return inv
