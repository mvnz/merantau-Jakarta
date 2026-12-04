extends CanvasLayer
## Semua UI: HUD, HP dalam game, dialog NPC, rekap harian, dan toast.
## Dibangun dari kode supaya gampang diubah tanpa editor.

signal choice_chosen(choice: Dictionary)
signal sleep_pressed

const C_PANEL := Color(0.094, 0.078, 0.067, 0.85)
const C_CREAM := Color("fffdf6")
const C_INK := Color("2a2622")
const C_ORANGE := Color("f28c38")
const C_NIGHT := Color("1f2236")
const C_NIGHT_CARD := Color("2b2f48")

var apps := [
	["Ojol", Color("2f7d6b")], ["KRL", Color("2b5fa8")], ["Loker", Color("5b4bb0")],
	["Bank", Color("3e7a22")], ["Chat", Color("9c3d6b")], ["Peta", Color("8a5a2b")],
	["Status", Color("5f5a54")], ["Belanja", Color("c2781e")], ["Setelan", Color("3c3733")],
]

var root: Control
var energy_bar: ProgressBar
var mental_bar: ProgressBar
var time_label: Label
var day_label: Label
var money_label: Label
var mission_label: Label
var hp_button: Button

var phone: PanelContainer
var phone_clock: Label
var phone_title: Label
var phone_saldo: Label
var phone_info: Label

var dialog: PanelContainer
var portrait: ColorRect
var dialog_name: Label
var dialog_text: Label
var dialog_choices: VBoxContainer

var rekap: ColorRect
var rekap_title: Label
var rekap_money: VBoxContainer
var rekap_stats: VBoxContainer

var toast_panel: PanelContainer
var toast_label: Label
var _toast_tween: Tween


func _ready() -> void:
	layer = 10
	root = Control.new()
	root.mouse_filter = Control.MOUSE_FILTER_IGNORE
	root.theme = _make_theme()
	add_child(root)
	root.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	_build_hud()
	_build_phone()
	_build_dialog()
	_build_rekap()
	_build_toast()
	GameState.stats_changed.connect(refresh)
	GameState.time_changed.connect(_refresh_time)
	refresh()
	_refresh_time()


func is_blocking() -> bool:
	return phone.visible or dialog.visible or rekap.visible


# ---------- HUD ----------

func _build_hud() -> void:
	var top_left := PanelContainer.new()
	root.add_child(top_left)
	_anchor(top_left, 0.0, 0.0, 16, 16)
	var v := VBoxContainer.new()
	top_left.add_child(v)
	energy_bar = _stat_row(v, "Energi", Color("f5a43b"))
	mental_bar = _stat_row(v, "Mental", Color("4fc9ae"))

	var top_right := PanelContainer.new()
	root.add_child(top_right)
	_anchor(top_right, 1.0, 0.0, -16, 16)
	var v2 := VBoxContainer.new()
	top_right.add_child(v2)
	time_label = _label(v2, "07:00", 32)
	day_label = _label(v2, "Senin · Hari 1", 16, Color("d9d2c8"))
	money_label = _label(v2, "Rp 0", 22, Color("a6da7a"))
	for l in [time_label, day_label, money_label]:
		(l as Label).horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT

	var bottom_left := PanelContainer.new()
	bottom_left.add_theme_stylebox_override("panel", _sb(Color("fff1d6"), 10, 12))
	root.add_child(bottom_left)
	_anchor(bottom_left, 0.0, 1.0, 16, -16)
	mission_label = _label(bottom_left, "", 18, Color("5a3a08"))

	hp_button = Button.new()
	hp_button.text = "HP"
	hp_button.custom_minimum_size = Vector2(96, 96)
	hp_button.add_theme_font_size_override("font_size", 28)
	for st in ["normal", "hover", "pressed"]:
		hp_button.add_theme_stylebox_override(st, _sb(C_ORANGE if st != "pressed" else Color("d9762a"), 48, 8, 3, C_CREAM))
	root.add_child(hp_button)
	_anchor(hp_button, 1.0, 1.0, -16, -16)
	hp_button.pressed.connect(toggle_phone)


func _stat_row(parent: Node, stat_name: String, color: Color) -> ProgressBar:
	var h := HBoxContainer.new()
	parent.add_child(h)
	var l := _label(h, stat_name, 18)
	l.custom_minimum_size.x = 80
	var bar := ProgressBar.new()
	bar.custom_minimum_size = Vector2(160, 16)
	bar.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	bar.show_percentage = false
	bar.max_value = 100
	bar.add_theme_stylebox_override("background", _sb(Color("4a433d"), 8, 0))
	bar.add_theme_stylebox_override("fill", _sb(color, 8, 0))
	h.add_child(bar)
	return bar


func refresh() -> void:
	energy_bar.value = GameState.energy
	mental_bar.value = GameState.mental
	money_label.text = GameState.format_rp(GameState.money)
	if not GameState.flags.get("kos_lunas", false):
		mission_label.text = "Misi: bayar kos ke Bu Tini (Rp 800.000)"
	elif GameState.money < 100000:
		mission_label.text = "Misi: cari duit di Pangkalan Ojol"
	else:
		mission_label.text = "Misi: jaga energi dan mental sampai malam"


func _refresh_time() -> void:
	time_label.text = GameState.time_text()
	day_label.text = "%s · Hari %d" % [GameState.day_name(), GameState.day]
	if phone.visible:
		phone_clock.text = GameState.time_text()


# ---------- HP ----------

func _build_phone() -> void:
	phone = PanelContainer.new()
	phone.add_theme_stylebox_override("panel", _sb(Color("1e1b19"), 28, 18, 4, Color("4a433d")))
	root.add_child(phone)
	_anchor(phone, 0.5, 0.5, 0, 0)
	phone.visible = false
	var v := VBoxContainer.new()
	v.add_theme_constant_override("separation", 8)
	phone.add_child(v)
	phone_clock = _label(v, "07:00", 16, Color("d9d2c8"))
	phone_title = _label(v, "Senin", 32)
	phone_saldo = _label(v, "", 16, Color("bdb5aa"))
	var grid := GridContainer.new()
	grid.columns = 3
	grid.add_theme_constant_override("h_separation", 10)
	grid.add_theme_constant_override("v_separation", 10)
	v.add_child(grid)
	for app in apps:
		var b := Button.new()
		b.text = app[0]
		b.custom_minimum_size = Vector2(104, 64)
		b.add_theme_font_size_override("font_size", 18)
		var c: Color = app[1]
		b.add_theme_stylebox_override("normal", _sb(c, 14, 6))
		b.add_theme_stylebox_override("hover", _sb(c.lightened(0.15), 14, 6))
		b.add_theme_stylebox_override("pressed", _sb(c.darkened(0.2), 14, 6))
		for fc in ["font_color", "font_hover_color", "font_pressed_color", "font_focus_color"]:
			b.add_theme_color_override(fc, Color.WHITE)
		b.pressed.connect(_on_app.bind(String(app[0])))
		grid.add_child(b)
	phone_info = _label(v, "Ketuk aplikasi.", 16, Color("e9e4d8"))
	phone_info.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	phone_info.custom_minimum_size = Vector2(330, 48)
	var close := Button.new()
	close.text = "Tutup HP"
	close.pressed.connect(toggle_phone)
	v.add_child(close)


func toggle_phone() -> void:
	if dialog.visible or rekap.visible:
		return
	phone.visible = not phone.visible
	if phone.visible:
		phone_clock.text = GameState.time_text() + " · Baterai 23%"
		phone_title.text = GameState.day_name()
		phone_saldo.text = "Saldo " + GameState.format_rp(GameState.money)
		phone_info.text = "Ketuk aplikasi."


func _on_app(app_name: String) -> void:
	match app_name:
		"Bank":
			phone_info.text = "Saldo kamu: %s" % GameState.format_rp(GameState.money)
		"Status":
			phone_info.text = "Energi %d · Mental %d · Relasi %d · Karier %d" % [
				int(GameState.energy), int(GameState.mental), int(GameState.relasi), int(GameState.karier)]
		"Ojol":
			phone_info.text = "Mau narik? Datangi Bang Jali di Pangkalan Ojol seberang jalan."
		"KRL":
			phone_info.text = "Stasiun belum dibuka di versi ini. Nanti dari sini kamu bisa ke Sudirman dan Blok M."
		"Chat":
			phone_info.text = "Ibu: Nak, udah makan? Jangan lupa istirahat ya."
		_:
			phone_info.text = "%s segera hadir." % app_name


# ---------- Dialog ----------

func _build_dialog() -> void:
	dialog = PanelContainer.new()
	dialog.add_theme_stylebox_override("panel", _sb(C_CREAM, 14, 16, 3, C_INK))
	root.add_child(dialog)
	dialog.anchor_left = 0.0
	dialog.anchor_right = 1.0
	dialog.anchor_top = 1.0
	dialog.anchor_bottom = 1.0
	dialog.offset_left = 16
	dialog.offset_right = -16
	dialog.offset_top = -16
	dialog.offset_bottom = -16
	dialog.grow_vertical = Control.GROW_DIRECTION_BEGIN
	dialog.visible = false
	var h := HBoxContainer.new()
	h.add_theme_constant_override("separation", 16)
	dialog.add_child(h)
	var pv := VBoxContainer.new()
	h.add_child(pv)
	portrait = ColorRect.new()
	portrait.custom_minimum_size = Vector2(96, 96)
	pv.add_child(portrait)
	dialog_name = _label(pv, "", 18, C_INK)
	dialog_name.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	var v := VBoxContainer.new()
	v.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	v.add_theme_constant_override("separation", 10)
	h.add_child(v)
	dialog_text = _label(v, "", 22, C_INK)
	dialog_text.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	dialog_text.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	dialog_choices = VBoxContainer.new()
	dialog_choices.add_theme_constant_override("separation", 8)
	v.add_child(dialog_choices)


func show_dialog(d: Dictionary) -> void:
	phone.visible = false
	dialog_name.text = String(d.get("name", ""))
	portrait.color = Color(String(d.get("color", "9c3d6b")))
	dialog_text.text = String(d.get("text", ""))
	for c in dialog_choices.get_children():
		dialog_choices.remove_child(c)
		c.queue_free()
	for choice in d.get("choices", []):
		var b := Button.new()
		b.alignment = HORIZONTAL_ALIGNMENT_LEFT
		b.add_theme_font_size_override("font_size", 20)
		var fx: Dictionary = choice.get("effects", {})
		var text := String(choice.get("text", ""))
		var summary := effect_summary(fx)
		if summary != "":
			text += "   (" + summary + ")"
		var cost := int(fx.get("money", 0))
		if cost < 0 and GameState.money + cost < 0:
			b.disabled = true
			text += "  — duit kurang"
		b.text = text
		b.pressed.connect(_on_choice.bind(choice))
		dialog_choices.add_child(b)
	dialog.visible = true


func _on_choice(choice: Dictionary) -> void:
	dialog.visible = false
	choice_chosen.emit(choice)


func effect_summary(fx: Dictionary) -> String:
	var parts := PackedStringArray()
	if fx.has("money"):
		var m := int(fx["money"])
		parts.append("Duit %s%s" % ["+" if m > 0 else "−", GameState.format_rp(absi(m)).trim_prefix("Rp ")])
	for k in GameState.STATS:
		if fx.has(k):
			var val := int(fx[k])
			parts.append("%s %s%d" % [GameState.STAT_NAMES[k], "+" if val > 0 else "−", absi(val)])
	if fx.has("time"):
		var t := int(fx["time"])
		parts.append("%d jam" % (t / 60) if t >= 60 else "%d mnt" % t)
	return ", ".join(parts)


# ---------- Rekap harian ----------

func _build_rekap() -> void:
	rekap = ColorRect.new()
	rekap.color = C_NIGHT
	root.add_child(rekap)
	rekap.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	rekap.visible = false
	var center := CenterContainer.new()
	rekap.add_child(center)
	center.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	var v := VBoxContainer.new()
	v.add_theme_constant_override("separation", 16)
	center.add_child(v)
	rekap_title = _label(v, "", 40)
	var h := HBoxContainer.new()
	h.add_theme_constant_override("separation", 20)
	v.add_child(h)
	rekap_money = _rekap_card(h)
	rekap_stats = _rekap_card(h)
	var b := Button.new()
	b.text = "Tidur, lanjut besok"
	b.custom_minimum_size = Vector2(0, 56)
	b.add_theme_stylebox_override("normal", _sb(C_ORANGE, 10, 10))
	b.add_theme_stylebox_override("hover", _sb(C_ORANGE.lightened(0.1), 10, 10))
	b.add_theme_stylebox_override("pressed", _sb(C_ORANGE.darkened(0.15), 10, 10))
	b.pressed.connect(_on_sleep)
	v.add_child(b)


func _rekap_card(parent: Node) -> VBoxContainer:
	var p := PanelContainer.new()
	p.add_theme_stylebox_override("panel", _sb(C_NIGHT_CARD, 12, 16))
	p.custom_minimum_size = Vector2(420, 0)
	parent.add_child(p)
	var v := VBoxContainer.new()
	v.add_theme_constant_override("separation", 6)
	p.add_child(v)
	return v


func show_rekap() -> void:
	phone.visible = false
	dialog.visible = false
	rekap_title.text = "Hari %d selesai" % GameState.day
	for box in [rekap_money, rekap_stats]:
		for c in (box as VBoxContainer).get_children():
			box.remove_child(c)
			c.queue_free()
	_label(rekap_money, "Keuangan hari ini", 20)
	if GameState.day_log.is_empty():
		_label(rekap_money, "Gak ada pemasukan atau pengeluaran.", 18, Color("b9b4c9"))
	for entry in GameState.day_log:
		var amt := int(entry[1])
		_row(rekap_money, String(entry[0]), ("+ " if amt > 0 else "− ") + GameState.format_rp(absi(amt)),
			Color("a6da7a") if amt > 0 else Color("f29a8c"))
	_row(rekap_money, "Saldo akhir", GameState.format_rp(GameState.money), Color.WHITE)
	_label(rekap_stats, "Perubahan stat", 20)
	for k in GameState.STATS:
		var now := float(GameState.get(k))
		var delta := int(round(now - float(GameState.day_start.get(k, now))))
		var col := Color("a6da7a") if delta > 0 else (Color("f29a8c") if delta < 0 else Color("b9b4c9"))
		_row(rekap_stats, "%s  %d" % [GameState.STAT_NAMES[k], int(now)], "%+d" % delta, col)
	rekap.visible = true


func _on_sleep() -> void:
	rekap.visible = false
	sleep_pressed.emit()


func _row(parent: Node, left: String, right: String, color: Color) -> void:
	var h := HBoxContainer.new()
	parent.add_child(h)
	var l := _label(h, left, 18)
	l.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_label(h, right, 18, color)


# ---------- Toast ----------

func _build_toast() -> void:
	toast_panel = PanelContainer.new()
	root.add_child(toast_panel)
	_anchor(toast_panel, 0.5, 0.0, 0, 24)
	toast_label = _label(toast_panel, "", 20)
	toast_panel.visible = false


func toast(text: String) -> void:
	toast_label.text = text
	toast_panel.visible = true
	toast_panel.modulate.a = 1.0
	if _toast_tween:
		_toast_tween.kill()
	_toast_tween = create_tween()
	_toast_tween.tween_interval(2.2)
	_toast_tween.tween_property(toast_panel, "modulate:a", 0.0, 0.5)
	_toast_tween.tween_callback(_hide_toast)


func _hide_toast() -> void:
	toast_panel.visible = false


# ---------- Bantuan ----------

func _label(parent: Node, text: String, size := 20, color := Color.WHITE) -> Label:
	var l := Label.new()
	l.text = text
	l.add_theme_font_size_override("font_size", size)
	l.add_theme_color_override("font_color", color)
	parent.add_child(l)
	return l


func _anchor(c: Control, ax: float, ay: float, ox: float, oy: float) -> void:
	c.anchor_left = ax
	c.anchor_right = ax
	c.anchor_top = ay
	c.anchor_bottom = ay
	c.offset_left = ox
	c.offset_right = ox
	c.offset_top = oy
	c.offset_bottom = oy
	c.grow_horizontal = _grow(ax)
	c.grow_vertical = _grow(ay)


func _grow(a: float) -> Control.GrowDirection:
	if a >= 1.0:
		return Control.GROW_DIRECTION_BEGIN
	if a > 0.0:
		return Control.GROW_DIRECTION_BOTH
	return Control.GROW_DIRECTION_END


func _sb(color: Color, radius := 12, margin := 12, border := 0, border_color := Color.BLACK) -> StyleBoxFlat:
	var s := StyleBoxFlat.new()
	s.bg_color = color
	s.set_corner_radius_all(radius)
	s.set_content_margin_all(margin)
	if border > 0:
		s.set_border_width_all(border)
		s.border_color = border_color
	return s


func _make_theme() -> Theme:
	var t := Theme.new()
	t.default_font_size = 20
	t.set_stylebox("panel", "PanelContainer", _sb(C_PANEL))
	t.set_stylebox("normal", "Button", _sb(C_CREAM, 10, 10, 2, C_INK))
	t.set_stylebox("hover", "Button", _sb(Color("fff1d6"), 10, 10, 2, C_INK))
	t.set_stylebox("pressed", "Button", _sb(Color("f5d9a8"), 10, 10, 2, C_INK))
	t.set_stylebox("disabled", "Button", _sb(Color("d8d2c8"), 10, 10, 2, Color("8a8178")))
	t.set_stylebox("focus", "Button", StyleBoxEmpty.new())
	for fc in ["font_color", "font_hover_color", "font_pressed_color", "font_focus_color"]:
		t.set_color(fc, "Button", C_INK)
	t.set_color("font_disabled_color", "Button", Color("6b625a"))
	return t
