extends Control
## Game di HP (main di kamar). Tiga mini-game:
## 1. Tangkap Gorengan  – geser keranjang, tangkap gorengan, hindari cabe.
## 2. Kartu Kembar      – cari pasangan kartu bergambar khas Jakarta.
## 3. Ojol Ngebut       – pindah lajur, hindari lubang & mobil, ambil koin.

signal finished(game_id: String, score: int)
signal closed

const ICON_DIR := "res://assets/icons/"
const SCREEN := Vector2(960, 470)
var GAMES := [
	["gorengan", "Tangkap Gorengan", "basket", Color("f59e0b"), "Geser keranjang, tangkap gorengan. Awas cabe rawit!"],
	["kartu", "Kartu Kembar", "cards", Color("8b5cf6"), "Buka 2 kartu, cari yang sama. Makin cepat makin tinggi skornya."],
	["ojol", "Ojol Ngebut", "motorbike", Color("16a34a"), "Pindah lajur, hindari lubang dan mobil, ambil koin."],
]

var font_bold: Font
var font_heavy: Font
var screen: Panel
var top_label: Label
var score_label: Label
var timer_label: Label
var area: Control
var mode := "hub"
var score := 0
var time_left := 0.0
var _icons := {}

# Gorengan
var basket: Panel
var basket_x := 480.0
var falling: Array = []   # [node, speed, good]
var spawn_t := 0.0
# Kartu
var cards: Array = []     # [button, icon, matched]
var flipped: Array = []
var pairs_found := 0
var moves := 0
var lock_t := 0.0
# Ojol
var lane := 1
var rider: Panel
var road_items: Array = []   # [node, lane, kind]
var lives := 3
var road_t := 0.0
var stripes: Array = []
var hit_flash := 0.0


func _ready() -> void:
	font_bold = _font("res://assets/fonts/Barlow-700.woff2")
	font_heavy = _font("res://assets/fonts/Barlow-800.woff2")
	set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	var dim := ColorRect.new()
	dim.color = Color(0.05, 0.06, 0.1, 0.8)
	add_child(dim)
	dim.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	var center := CenterContainer.new()
	add_child(center)
	center.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	# Bingkai HP posisi miring (landscape)
	var frame := PanelContainer.new()
	frame.add_theme_stylebox_override("panel", _sb(Color("111318"), 44, 22, 0, Color.BLACK))
	center.add_child(frame)
	var v := VBoxContainer.new()
	v.add_theme_constant_override("separation", 8)
	frame.add_child(v)
	var bar := HBoxContainer.new()
	bar.add_theme_constant_override("separation", 14)
	v.add_child(bar)
	var back := _button(bar, "Kembali", Color("374151"))
	back.pressed.connect(_on_back)
	top_label = _label(bar, "GAME HP", 22, Color.WHITE, true)
	top_label.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	var sp := Control.new()
	sp.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	bar.add_child(sp)
	score_label = _label(bar, "", 22, Color("fde68a"), true)
	score_label.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	timer_label = _label(bar, "", 22, Color("bfdbfe"), true)
	timer_label.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	screen = Panel.new()
	screen.custom_minimum_size = SCREEN
	screen.clip_contents = true
	screen.add_theme_stylebox_override("panel", _sb(Color("1e293b"), 18, 0))
	v.add_child(screen)
	area = Control.new()
	area.size = SCREEN
	area.mouse_filter = Control.MOUSE_FILTER_PASS
	screen.add_child(area)
	show_hub()


# ---------- Menu pilih game ----------

func show_hub() -> void:
	mode = "hub"
	_clear()
	top_label.text = "GAME HP"
	score_label.text = ""
	timer_label.text = ""
	var h := HBoxContainer.new()
	h.add_theme_constant_override("separation", 18)
	h.position = Vector2(30, 40)
	area.add_child(h)
	for g in GAMES:
		var card := PanelContainer.new()
		card.custom_minimum_size = Vector2(284, 380)
		card.add_theme_stylebox_override("panel", _sb(Color("f8fafc"), 18, 18))
		h.add_child(card)
		var cv := VBoxContainer.new()
		cv.add_theme_constant_override("separation", 10)
		card.add_child(cv)
		var ic := PanelContainer.new()
		ic.add_theme_stylebox_override("panel", _sb((g[3] as Color).lerp(Color.WHITE, 0.8), 22, 18))
		ic.size_flags_horizontal = Control.SIZE_SHRINK_CENTER
		cv.add_child(ic)
		_icon_rect(ic, g[2], 64, g[3])
		var t := _label(cv, g[1], 26, Color("0f172a"), true)
		t.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
		var d := _label(cv, g[4], 16, Color("64748b"))
		d.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
		d.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
		d.custom_minimum_size = Vector2(240, 66)
		var best := int(GameState.highscores.get(g[0], 0))
		var bl := _label(cv, "Rekor: %d" % best, 17, Color("b45309"), true)
		bl.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
		var play := _button(cv, "Main", g[3])
		play.custom_minimum_size = Vector2(0, 54)
		play.pressed.connect(start_game.bind(String(g[0])))


func start_game(id: String) -> void:
	_clear()
	score = 0
	mode = id
	for g in GAMES:
		if g[0] == id:
			top_label.text = String(g[1])
	match id:
		"gorengan": _start_gorengan()
		"kartu": _start_kartu()
		"ojol": _start_ojol()
	_update_bar()


func _end_game() -> void:
	var id := mode
	mode = "result"
	_clear()
	var best := int(GameState.highscores.get(id, 0))
	var record := score > best
	if record:
		GameState.highscores[id] = score
	var box := VBoxContainer.new()
	box.add_theme_constant_override("separation", 12)
	box.size = Vector2(500, 360)
	box.position = Vector2(230, 50)
	box.alignment = BoxContainer.ALIGNMENT_CENTER
	area.add_child(box)
	var t := _label(box, "REKOR BARU!" if record else "SELESAI", 44, Color("fde68a") if record else Color.WHITE, true)
	t.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	var s := _label(box, "Skor kamu: %d" % score, 30, Color.WHITE, true)
	s.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	var b := _label(box, "Rekor: %d" % maxi(best, score), 20, Color("94a3b8"))
	b.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	var row := HBoxContainer.new()
	row.alignment = BoxContainer.ALIGNMENT_CENTER
	row.add_theme_constant_override("separation", 14)
	box.add_child(row)
	var again := _button(row, "Main lagi", Color("2563eb"))
	again.custom_minimum_size = Vector2(180, 54)
	again.pressed.connect(start_game.bind(id))
	var menu := _button(row, "Ganti game", Color("475569"))
	menu.custom_minimum_size = Vector2(180, 54)
	menu.pressed.connect(show_hub)
	finished.emit(id, score)


func _on_back() -> void:
	if mode == "hub" or mode == "result":
		closed.emit()
		queue_free()
	else:
		show_hub()


func _update_bar() -> void:
	match mode:
		"gorengan":
			score_label.text = "Skor %d" % score
			timer_label.text = "%ds" % ceili(time_left)
		"kartu":
			score_label.text = "Pasangan %d/6 · Langkah %d" % [pairs_found, moves]
			timer_label.text = "%ds" % ceili(time_left)
		"ojol":
			score_label.text = "Koin %d · Nyawa %d" % [score, lives]
			timer_label.text = "%ds" % ceili(time_left)


func _process(delta: float) -> void:
	match mode:
		"gorengan": _tick_gorengan(delta)
		"kartu": _tick_kartu(delta)
		"ojol": _tick_ojol(delta)


func _input(event: InputEvent) -> void:
	if mode != "gorengan" and mode != "ojol":
		return
	var pos := Vector2(-1, -1)
	var pressed := false
	var t := event as InputEventScreenTouch
	var d := event as InputEventScreenDrag
	var mb := event as InputEventMouseButton
	var mm := event as InputEventMouseMotion
	if t:
		pos = t.position
		pressed = t.pressed
	elif d:
		pos = d.position
	elif mb and mb.pressed:
		pos = mb.position
		pressed = true
	elif mm and mm.button_mask != 0:
		pos = mm.position
	if pos.x < 0:
		return
	var r := screen.get_global_rect()
	if not r.has_point(pos):
		return
	pos -= r.position
	if mode == "gorengan":
		basket_x = clampf(pos.x, 70.0, SCREEN.x - 70.0)
	elif mode == "ojol" and pressed:
		set_lane(lane + (1 if pos.x > SCREEN.x / 2.0 else -1))


func _unhandled_key_input(event: InputEvent) -> void:
	var k := event as InputEventKey
	if not k or not k.pressed:
		return
	if mode == "ojol":
		if k.keycode == KEY_LEFT:
			set_lane(lane - 1)
		elif k.keycode == KEY_RIGHT:
			set_lane(lane + 1)


# ---------- 1. Tangkap Gorengan ----------

func _start_gorengan() -> void:
	time_left = 30.0
	falling.clear()
	spawn_t = 0.0
	basket_x = SCREEN.x / 2.0
	var floor_strip := ColorRect.new()
	floor_strip.color = Color("854d0e")
	floor_strip.position = Vector2(0, SCREEN.y - 16)
	floor_strip.size = Vector2(SCREEN.x, 16)
	area.add_child(floor_strip)
	basket = Panel.new()
	basket.size = Vector2(130, 46)
	basket.add_theme_stylebox_override("panel", _sb(Color("b45309"), 10, 0, 3, Color("78350f")))
	area.add_child(basket)
	var bl := _label(basket, "KERANJANG", 13, Color("fef3c7"), true)
	bl.position = Vector2(26, 12)
	var hint := _label(area, "Geser jari di layar buat gerakin keranjang", 16, Color("94a3b8"))
	hint.position = Vector2(300, 10)


func _tick_gorengan(delta: float) -> void:
	time_left -= delta
	if Input.is_action_pressed("ui_left"):
		basket_x -= 520.0 * delta
	if Input.is_action_pressed("ui_right"):
		basket_x += 520.0 * delta
	basket_x = clampf(basket_x, 70.0, SCREEN.x - 70.0)
	basket.position = Vector2(basket_x - 65.0, SCREEN.y - 64.0)
	spawn_t -= delta
	if spawn_t <= 0.0:
		spawn_t = randf_range(0.35, 0.7) * (0.6 + time_left / 75.0)
		_spawn_food()
	var brect := Rect2(basket.position, basket.size)
	for i in range(falling.size() - 1, -1, -1):
		var f: Array = falling[i]
		var n: Control = f[0]
		n.position.y += float(f[1]) * delta
		var r := Rect2(n.position, n.size)
		if r.intersects(brect):
			var good: bool = f[2]
			score = maxi(0, score + (1 if good else -2))
			_pop(n.position, "+1" if good else "-2", Color("86efac") if good else Color("fca5a5"))
			n.queue_free()
			falling.remove_at(i)
		elif n.position.y > SCREEN.y:
			n.queue_free()
			falling.remove_at(i)
	_update_bar()
	if time_left <= 0.0:
		_end_game()


func _spawn_food() -> void:
	var good := randf() > 0.25
	var names := ["Tahu", "Tempe", "Bakwan", "Pisang", "Cireng"]
	var n := PanelContainer.new()
	var col := Color("f59e0b") if good else Color("dc2626")
	n.add_theme_stylebox_override("panel", _sb(col, 14, 6, 2, col.darkened(0.35)))
	var l := _label(n, names[randi() % names.size()] if good else "CABE", 15, Color.WHITE if not good else Color("451a03"), true)
	l.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	n.custom_minimum_size = Vector2(78, 34)
	n.size = Vector2(78, 34)
	n.position = Vector2(randf_range(10.0, SCREEN.x - 90.0), -40.0)
	area.add_child(n)
	falling.append([n, randf_range(170.0, 260.0) + (30.0 - time_left) * 6.0, good])


func _pop(pos: Vector2, text: String, color: Color) -> void:
	var l := _label(area, text, 26, color, true)
	l.position = pos
	var tw := l.create_tween()
	tw.tween_property(l, "position:y", pos.y - 50.0, 0.5)
	tw.parallel().tween_property(l, "modulate:a", 0.0, 0.5)
	tw.tween_callback(l.queue_free)


# ---------- 2. Kartu Kembar ----------

func _start_kartu() -> void:
	time_left = 60.0
	pairs_found = 0
	moves = 0
	flipped.clear()
	cards.clear()
	lock_t = 0.0
	var icons := ["train", "motorbike", "bowl", "coffee", "home", "building-store"]
	var deck: Array = icons + icons
	deck.shuffle()
	var grid := GridContainer.new()
	grid.columns = 6
	grid.add_theme_constant_override("h_separation", 12)
	grid.add_theme_constant_override("v_separation", 12)
	grid.position = Vector2(42, 40)
	area.add_child(grid)
	for i in deck.size():
		var b := Button.new()
		b.custom_minimum_size = Vector2(134, 180)
		b.icon_alignment = HORIZONTAL_ALIGNMENT_CENTER
		b.add_theme_constant_override("icon_max_width", 64)
		b.add_theme_font_override("font", font_heavy)
		b.add_theme_font_size_override("font_size", 48)
		b.pressed.connect(_flip.bind(i))
		grid.add_child(b)
		cards.append([b, String(deck[i]), false])
		_card_face(i, false)


func _card_face(i: int, up: bool) -> void:
	var c: Array = cards[i]
	var b: Button = c[0]
	var matched: bool = c[2]
	var bg := Color("22c55e") if matched else (Color("f8fafc") if up else Color("6d28d9"))
	for st in ["normal", "hover", "pressed", "disabled"]:
		b.add_theme_stylebox_override(st, _sb(bg, 14, 8, 3, bg.darkened(0.3)))
	b.add_theme_stylebox_override("focus", StyleBoxEmpty.new())
	b.icon = _icon(c[1]) if up or matched else null
	b.text = "" if up or matched else "?"
	var ic := Color.WHITE if matched else Color("6d28d9")
	for k in ["icon_normal_color", "icon_hover_color", "icon_pressed_color", "icon_disabled_color"]:
		b.add_theme_color_override(k, ic)
	for k in ["font_color", "font_hover_color", "font_pressed_color"]:
		b.add_theme_color_override(k, Color("ede9fe"))


func _flip(i: int) -> void:
	if mode != "kartu" or lock_t > 0.0 or cards[i][2] or i in flipped:
		return
	flipped.append(i)
	_card_face(i, true)
	if flipped.size() == 2:
		moves += 1
		var a: int = flipped[0]
		var b: int = flipped[1]
		if cards[a][1] == cards[b][1]:
			cards[a][2] = true
			cards[b][2] = true
			_card_face(a, true)
			_card_face(b, true)
			flipped.clear()
			pairs_found += 1
			if pairs_found == 6:
				score = 60 + ceili(time_left) - moves
				score = maxi(score, 10)
				_update_bar()
				mode = "ending"
				call_deferred("_finish_kartu")
				return
		else:
			lock_t = 0.7
	_update_bar()


func _finish_kartu() -> void:
	mode = "kartu"
	_end_game()


func _tick_kartu(delta: float) -> void:
	time_left -= delta
	if lock_t > 0.0:
		lock_t -= delta
		if lock_t <= 0.0:
			for i in flipped:
				_card_face(i, false)
			flipped.clear()
	_update_bar()
	if time_left <= 0.0:
		score = pairs_found * 8
		_end_game()


# ---------- 3. Ojol Ngebut ----------

func _start_ojol() -> void:
	time_left = 35.0
	lives = 3
	lane = 1
	road_items.clear()
	stripes.clear()
	road_t = 0.0
	var road := ColorRect.new()
	road.color = Color("475569")
	road.position = Vector2(240, 0)
	road.size = Vector2(480, SCREEN.y)
	area.add_child(road)
	for side in [228.0, 720.0]:
		var curb := ColorRect.new()
		curb.color = Color("e2e8f0")
		curb.position = Vector2(side, 0)
		curb.size = Vector2(12, SCREEN.y)
		area.add_child(curb)
	for lx in [400.0, 560.0]:
		for k in 6:
			var s := ColorRect.new()
			s.color = Color("f8fafc")
			s.size = Vector2(6, 40)
			s.position = Vector2(lx - 3.0, k * 90.0)
			area.add_child(s)
			stripes.append(s)
	rider = Panel.new()
	rider.size = Vector2(56, 86)
	rider.add_theme_stylebox_override("panel", _sb(Color("16a34a"), 14, 0, 3, Color("14532d")))
	area.add_child(rider)
	var helm := Panel.new()
	helm.size = Vector2(34, 34)
	helm.position = Vector2(11, 8)
	helm.add_theme_stylebox_override("panel", _sb(Color("22c55e"), 17, 0, 2, Color("14532d")))
	rider.add_child(helm)
	set_lane(1)
	var hint := _label(area, "Ketuk kiri/kanan layar buat pindah lajur", 16, Color("cbd5e1"))
	hint.position = Vector2(10, 10)
	hint.custom_minimum_size.x = 220
	hint.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART


func set_lane(l: int) -> void:
	lane = clampi(l, 0, 2)
	if rider:
		rider.position = Vector2(_lane_x(lane) - 28.0, SCREEN.y - 110.0)


func _lane_x(l: int) -> float:
	return 320.0 + l * 160.0


func _tick_ojol(delta: float) -> void:
	time_left -= delta
	var speed := 300.0 + (35.0 - time_left) * 9.0
	for s in stripes:
		var c := s as ColorRect
		c.position.y = fmod(c.position.y + speed * delta, 540.0)
	road_t -= delta
	if road_t <= 0.0:
		road_t = randf_range(0.45, 0.85)
		_spawn_road_item()
	var rrect := Rect2(rider.position + Vector2(6, 6), rider.size - Vector2(12, 12))
	for i in range(road_items.size() - 1, -1, -1):
		var it: Array = road_items[i]
		var n: Control = it[0]
		n.position.y += speed * delta
		if Rect2(n.position, n.size).intersects(rrect):
			if it[2] == "coin":
				score += 1
				_pop(n.position, "+1", Color("fde68a"))
			else:
				lives -= 1
				hit_flash = 0.4
				_pop(n.position, "Aduh!", Color("fca5a5"))
			n.queue_free()
			road_items.remove_at(i)
		elif n.position.y > SCREEN.y:
			n.queue_free()
			road_items.remove_at(i)
	if hit_flash > 0.0:
		hit_flash -= delta
		rider.modulate = Color(1, 0.4, 0.4) if fmod(hit_flash, 0.1) > 0.05 else Color.WHITE
	else:
		rider.modulate = Color.WHITE
	_update_bar()
	if time_left <= 0.0 or lives <= 0:
		score += maxi(0, int(35.0 - time_left) / 5) if lives > 0 else 0
		_end_game()


func _spawn_road_item() -> void:
	var kinds := ["coin", "coin", "lubang", "mobil"]
	var kind: String = kinds[randi() % kinds.size()]
	var l := randi() % 3
	var n := PanelContainer.new()
	match kind:
		"coin":
			n.add_theme_stylebox_override("panel", _sb(Color("facc15"), 20, 4, 3, Color("a16207")))
			n.custom_minimum_size = Vector2(40, 40)
			var lc := _label(n, "Rp", 14, Color("713f12"), true)
			lc.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
		"lubang":
			n.add_theme_stylebox_override("panel", _sb(Color("1f2937"), 30, 4, 2, Color("0b0f17")))
			n.custom_minimum_size = Vector2(80, 44)
			var ll := _label(n, "LUBANG", 12, Color("9ca3af"), true)
			ll.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
		_:
			var col := [Color("dc2626"), Color("2563eb"), Color("f8fafc")][randi() % 3] as Color
			n.add_theme_stylebox_override("panel", _sb(col, 12, 4, 3, col.darkened(0.4)))
			n.custom_minimum_size = Vector2(70, 110)
			var lm := _label(n, "MOBIL", 12, col.darkened(0.6), true)
			lm.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	n.size = n.custom_minimum_size
	n.position = Vector2(_lane_x(l) - n.size.x / 2.0, -n.size.y)
	area.add_child(n)
	road_items.append([n, l, kind])


# ---------- Bantuan ----------

func _clear() -> void:
	for c in area.get_children():
		area.remove_child(c)
		c.queue_free()
	falling.clear()
	road_items.clear()
	stripes.clear()
	cards.clear()
	basket = null
	rider = null


func _label(parent: Node, text: String, px: int, color: Color, bold := false) -> Label:
	var l := Label.new()
	l.text = text
	l.add_theme_font_size_override("font_size", px)
	l.add_theme_color_override("font_color", color)
	if bold:
		l.add_theme_font_override("font", font_heavy)
	l.mouse_filter = Control.MOUSE_FILTER_IGNORE
	parent.add_child(l)
	return l


func _button(parent: Node, text: String, color: Color) -> Button:
	var b := Button.new()
	b.text = text
	b.custom_minimum_size = Vector2(120, 46)
	b.add_theme_font_override("font", font_bold)
	b.add_theme_font_size_override("font_size", 20)
	b.add_theme_stylebox_override("normal", _sb(color, 12, 10))
	b.add_theme_stylebox_override("hover", _sb(color.lightened(0.1), 12, 10))
	b.add_theme_stylebox_override("pressed", _sb(color.darkened(0.15), 12, 10))
	b.add_theme_stylebox_override("focus", StyleBoxEmpty.new())
	for k in ["font_color", "font_hover_color", "font_pressed_color", "font_focus_color"]:
		b.add_theme_color_override(k, Color.WHITE)
	parent.add_child(b)
	return b


func _icon(name_: String) -> Texture2D:
	if not _icons.has(name_):
		var p := ICON_DIR + name_ + ".svg"
		_icons[name_] = load(p) if ResourceLoader.exists(p) else null
	return _icons[name_]


func _icon_rect(parent: Node, name_: String, px: int, color: Color) -> TextureRect:
	var r := TextureRect.new()
	r.texture = _icon(name_)
	r.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	r.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
	r.custom_minimum_size = Vector2(px, px)
	r.modulate = color
	r.mouse_filter = Control.MOUSE_FILTER_IGNORE
	parent.add_child(r)
	return r


func _font(path: String) -> Font:
	if ResourceLoader.exists(path):
		var f: Variant = load(path)
		if f is Font:
			return f
	return ThemeDB.fallback_font


func _sb(color: Color, radius: int, margin: int, border := 0, border_color := Color.BLACK) -> StyleBoxFlat:
	var s := StyleBoxFlat.new()
	s.bg_color = color
	s.set_corner_radius_all(radius)
	s.set_content_margin_all(margin)
	s.anti_aliasing = true
	if border > 0:
		s.set_border_width_all(border)
		s.border_color = border_color
	return s
