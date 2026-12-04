extends CanvasLayer
## Semua UI: HUD, joystick, tombol aksi, HP dalam game, dialog NPC, rekap harian, toast.
## Dibangun dari kode supaya gampang diubah tanpa editor.

signal choice_chosen(choice: Dictionary)
signal sleep_pressed
signal action_pressed

const JoystickScript = preload("res://scripts/joystick.gd")
const ICON_DIR := "res://assets/icons/"

const C_PANEL := Color(0.094, 0.078, 0.067, 0.85)
const C_CREAM := Color("fffdf6")
const C_INK := Color("2a2622")
const C_ORANGE := Color("f28c38")
const C_NIGHT := Color("1f2236")
const C_NIGHT_CARD := Color("2b2f48")

# Warna HP (gaya aplikasi modern, terang)
const P_BG := Color("f3f5fb")
const P_CARD := Color("ffffff")
const P_TEXT := Color("1d2433")
const P_SUB := Color("7a8294")
const P_BLUE := Color("2f6bf2")
const P_LINE := Color("e6e9f2")

var apps := [
	["Ojol", "motorbike", Color("16a34a")],
	["KRL", "train", Color("2f6bf2")],
	["Loker", "briefcase", Color("7c3aed")],
	["Bank", "wallet", Color("0891b2")],
	["Status", "chart-bar", Color("ea580c")],
	["Peta", "map", Color("ca8a04")],
	["Belanja", "shopping-cart", Color("db2777")],
	["Setelan", "settings", Color("475569")],
]
var nav_items := [["Beranda", "home"], ["Chat", "message-circle"], ["Peta", "map"], ["Profil", "user"]]

var root: Control
var bold_font: Font
var energy_bar: ProgressBar
var mental_bar: ProgressBar
var time_label: Label
var day_label: Label
var money_label: Label
var mission_label: Label
var hp_button: Button
var action_button: Button
var joystick: Control

var phone_layer: Control
var phone: PanelContainer
var phone_clock: Label
var phone_scroll: ScrollContainer
var phone_page: VBoxContainer
var nav_buttons := {}
var current_page := "Beranda"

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
var _icons := {}


func _ready() -> void:
	layer = 10
	var sf := SystemFont.new()
	sf.font_names = PackedStringArray(["Roboto", "sans-serif", "Noto Sans"])
	sf.font_weight = 700
	bold_font = sf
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
	return phone_layer.visible or dialog.visible or rekap.visible


func _process(_delta: float) -> void:
	var free_play := not is_blocking()
	joystick.visible = free_play
	hp_button.visible = free_play


# ---------- HUD ----------

func _build_hud() -> void:
	var top_left := PanelContainer.new()
	root.add_child(top_left)
	_anchor(top_left, 0.0, 0.0, 20, 20)
	var v := VBoxContainer.new()
	top_left.add_child(v)
	energy_bar = _stat_row(v, "bolt", "Energi", Color("f5a43b"))
	mental_bar = _stat_row(v, "mood-smile", "Mental", Color("4fc9ae"))

	var top_right := PanelContainer.new()
	root.add_child(top_right)
	_anchor(top_right, 1.0, 0.0, -20, 20)
	var v2 := VBoxContainer.new()
	top_right.add_child(v2)
	time_label = _label(v2, "07:00", 34, Color.WHITE, true)
	day_label = _label(v2, "Senin · Hari 1", 17, Color("d9d2c8"))
	money_label = _label(v2, "Rp 0", 22, Color("a6da7a"), true)
	for l in [time_label, day_label, money_label]:
		(l as Label).horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT

	var mission := PanelContainer.new()
	mission.add_theme_stylebox_override("panel", _sb(Color("fff1d6"), 20, 12))
	root.add_child(mission)
	_anchor(mission, 0.5, 0.0, 0, 20)
	mission_label = _label(mission, "", 18, Color("5a3a08"))

	joystick = JoystickScript.new()
	root.add_child(joystick)
	_anchor(joystick, 0.0, 1.0, 24, -24)

	action_button = Button.new()
	action_button.custom_minimum_size = Vector2(240, 88)
	action_button.icon = _icon("hand-finger")
	action_button.add_theme_constant_override("icon_max_width", 34)
	action_button.add_theme_font_size_override("font_size", 24)
	action_button.add_theme_font_override("font", bold_font)
	for st in ["normal", "hover", "pressed"]:
		action_button.add_theme_stylebox_override(st, _sb(C_ORANGE if st != "pressed" else Color("d9762a"), 44, 16, 3, C_CREAM))
	_colorize(action_button, Color("2a1606"))
	root.add_child(action_button)
	_anchor(action_button, 1.0, 1.0, -28, -28)
	action_button.visible = false
	action_button.pressed.connect(_on_action)

	hp_button = Button.new()
	hp_button.custom_minimum_size = Vector2(88, 88)
	hp_button.icon = _icon("device-mobile")
	hp_button.icon_alignment = HORIZONTAL_ALIGNMENT_CENTER
	hp_button.add_theme_constant_override("icon_max_width", 40)
	for st in ["normal", "hover", "pressed"]:
		hp_button.add_theme_stylebox_override(st, _sb(P_BLUE if st != "pressed" else P_BLUE.darkened(0.2), 44, 8, 3, C_CREAM))
	_colorize(hp_button, Color.WHITE)
	root.add_child(hp_button)
	_anchor(hp_button, 1.0, 1.0, -28, -136)
	hp_button.pressed.connect(toggle_phone)


func _on_action() -> void:
	action_pressed.emit()


func _stat_row(parent: Node, icon_name: String, stat_name: String, color: Color) -> ProgressBar:
	var h := HBoxContainer.new()
	h.add_theme_constant_override("separation", 8)
	parent.add_child(h)
	var ic := _icon_rect(h, icon_name, 22, color)
	ic.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	var l := _label(h, stat_name, 18)
	l.custom_minimum_size.x = 72
	var bar := ProgressBar.new()
	bar.custom_minimum_size = Vector2(180, 16)
	bar.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	bar.show_percentage = false
	bar.max_value = 100
	bar.add_theme_stylebox_override("background", _sb(Color("4a433d"), 8, 0))
	bar.add_theme_stylebox_override("fill", _sb(color, 8, 0))
	h.add_child(bar)
	return bar


## Dipanggil Main: tampilkan tombol aksi kalau pemain dekat sesuatu.
func set_action(prompt: String) -> void:
	action_button.visible = prompt != "" and not is_blocking()
	if action_button.text != prompt:
		action_button.text = prompt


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
	if phone_layer.visible:
		phone_clock.text = GameState.time_text()


# ---------- HP ----------

func _build_phone() -> void:
	phone_layer = Control.new()
	root.add_child(phone_layer)
	phone_layer.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	phone_layer.visible = false

	var dim := ColorRect.new()
	dim.color = Color(0, 0, 0, 0.55)
	phone_layer.add_child(dim)
	dim.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	dim.gui_input.connect(_on_dim_input)

	phone = PanelContainer.new()
	phone.add_theme_stylebox_override("panel", _sb(P_BG, 44, 18, 9, Color("15171c")))
	phone.custom_minimum_size = Vector2(410, 690)
	phone_layer.add_child(phone)
	_anchor(phone, 0.5, 0.5, 0, 0)

	var v := VBoxContainer.new()
	v.add_theme_constant_override("separation", 10)
	phone.add_child(v)

	var status := HBoxContainer.new()
	v.add_child(status)
	phone_clock = _label(status, "07:00", 15, P_TEXT, true)
	phone_clock.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	_spacer(status)
	var sig := _label(status, "4G  ·  23%", 14, P_SUB)
	sig.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	var close := _icon_button(status, "x", 32, P_SUB, Color(0, 0, 0, 0))
	close.pressed.connect(toggle_phone)

	phone_scroll = ScrollContainer.new()
	phone_scroll.size_flags_vertical = Control.SIZE_EXPAND_FILL
	phone_scroll.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	v.add_child(phone_scroll)
	phone_page = VBoxContainer.new()
	phone_page.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	phone_page.add_theme_constant_override("separation", 14)
	phone_scroll.add_child(phone_page)

	var nav := PanelContainer.new()
	nav.add_theme_stylebox_override("panel", _sb(P_CARD, 26, 8))
	v.add_child(nav)
	var nh := HBoxContainer.new()
	nav.add_child(nh)
	for item in nav_items:
		var b := Button.new()
		b.text = item[0]
		b.icon = _icon(item[1])
		b.vertical_icon_alignment = VERTICAL_ALIGNMENT_TOP
		b.icon_alignment = HORIZONTAL_ALIGNMENT_CENTER
		b.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		b.add_theme_constant_override("icon_max_width", 26)
		b.add_theme_font_size_override("font_size", 13)
		for st in ["normal", "hover", "pressed", "focus"]:
			b.add_theme_stylebox_override(st, StyleBoxEmpty.new())
		b.pressed.connect(open_app.bind(String(item[0])))
		nh.add_child(b)
		nav_buttons[item[0]] = b


func _on_dim_input(event: InputEvent) -> void:
	var t := event as InputEventScreenTouch
	var m := event as InputEventMouseButton
	if (t and t.pressed) or (m and m.pressed):
		phone_layer.visible = false


func toggle_phone() -> void:
	if dialog.visible or rekap.visible:
		return
	phone_layer.visible = not phone_layer.visible
	if phone_layer.visible:
		phone_clock.text = GameState.time_text()
		open_app("Beranda")


func open_app(page: String) -> void:
	current_page = page
	for c in phone_page.get_children():
		(c as Control).visible = false
		c.queue_free()
	phone_scroll.scroll_vertical = 0
	for key in nav_buttons:
		_colorize(nav_buttons[key], P_BLUE if key == page else P_SUB)
	match page:
		"Beranda": _page_home()
		"Bank": _page_bank()
		"Status", "Profil": _page_status(page)
		"Ojol": _page_ojol()
		"KRL": _page_krl()
		"Loker": _page_loker()
		"Peta": _page_peta()
		"Chat": _page_chat()
		_: _page_soon(page)


func _page_home() -> void:
	var p := phone_page
	var head := HBoxContainer.new()
	p.add_child(head)
	var hv := VBoxContainer.new()
	hv.add_theme_constant_override("separation", 0)
	head.add_child(hv)
	_label(hv, "Halo,", 15, P_SUB)
	_label(hv, "Anak Rantau", 24, P_TEXT, true)
	_spacer(head)
	_avatar(head, "AR", P_BLUE, 52)

	var search := PanelContainer.new()
	search.add_theme_stylebox_override("panel", _sb(P_CARD, 22, 12, 1, P_LINE))
	p.add_child(search)
	var sh := HBoxContainer.new()
	sh.add_theme_constant_override("separation", 10)
	search.add_child(sh)
	_icon_rect(sh, "search", 22, P_SUB)
	_label(sh, "Cari aplikasi atau kontak", 15, P_SUB)

	_saldo_card(p)

	_section(p, "Aplikasi", "Lihat semua")
	var grid := GridContainer.new()
	grid.columns = 4
	grid.add_theme_constant_override("h_separation", 6)
	grid.add_theme_constant_override("v_separation", 12)
	p.add_child(grid)
	for app in apps:
		_app_tile(grid, app[0], app[1], app[2])

	_section(p, "Notifikasi", "")
	_notif(p, "message-circle", Color("db2777"), "Ibu", "Nak, udah makan? Jangan lupa istirahat ya.")
	_notif(p, "train", P_BLUE, "Info KRL", "Gangguan sinyal di Manggarai, perjalanan terlambat 20 menit.")
	_notif(p, "wallet", Color("dc2626"), "DanaKilat", "Butuh dana cepat? Cair 5 menit tanpa syarat! (hati-hati pinjol)")


func _page_bank() -> void:
	_page_header("DompetKu")
	_saldo_card(phone_page)
	_section(phone_page, "Transaksi hari ini", "")
	var card := _card(phone_page)
	var v := VBoxContainer.new()
	v.add_theme_constant_override("separation", 10)
	card.add_child(v)
	if GameState.day_log.is_empty():
		_label(v, "Belum ada transaksi hari ini.", 15, P_SUB)
	for entry in GameState.day_log:
		var amt := int(entry[1])
		var h := HBoxContainer.new()
		v.add_child(h)
		_label(h, String(entry[0]), 16, P_TEXT)
		_spacer(h)
		_label(h, ("+ " if amt > 0 else "− ") + GameState.format_rp(absi(amt)), 16,
			Color("16a34a") if amt > 0 else Color("dc2626"), true)


func _page_status(title: String) -> void:
	_page_header(title)
	var card := _card(phone_page)
	var h := HBoxContainer.new()
	h.add_theme_constant_override("separation", 14)
	card.add_child(h)
	_avatar(h, "AR", P_BLUE, 64)
	var v := VBoxContainer.new()
	h.add_child(v)
	_label(v, "Anak Rantau", 20, P_TEXT, true)
	_label(v, "%s · Hari ke-%d di Jakarta" % [GameState.day_name(), GameState.day], 14, P_SUB)
	_label(v, "Saldo " + GameState.format_rp(GameState.money), 14, P_BLUE)
	_section(phone_page, "Kondisi kamu", "")
	var colors := {"energy": Color("f59e0b"), "mental": Color("14b8a6"), "relasi": Color("a855f7"), "karier": P_BLUE}
	for k in GameState.STATS:
		var c := _card(phone_page)
		var cv := VBoxContainer.new()
		c.add_child(cv)
		var row := HBoxContainer.new()
		cv.add_child(row)
		_label(row, GameState.STAT_NAMES[k], 16, P_TEXT, true)
		_spacer(row)
		_label(row, "%d / 100" % int(GameState.get(k)), 15, P_SUB)
		var bar := ProgressBar.new()
		bar.custom_minimum_size = Vector2(0, 10)
		bar.show_percentage = false
		bar.value = float(GameState.get(k))
		bar.add_theme_stylebox_override("background", _sb(P_LINE, 5, 0))
		bar.add_theme_stylebox_override("fill", _sb(colors[k], 5, 0))
		cv.add_child(bar)


func _page_ojol() -> void:
	_page_header("Ojol Driver")
	var earned := 0
	for entry in GameState.day_log:
		if String(entry[0]) == "Narik ojol":
			earned += int(entry[1])
	var card := PanelContainer.new()
	card.add_theme_stylebox_override("panel", _sb(Color("16a34a"), 22, 18))
	phone_page.add_child(card)
	var v := VBoxContainer.new()
	card.add_child(v)
	_label(v, "Pendapatan hari ini", 14, Color(1, 1, 1, 0.85))
	_label(v, GameState.format_rp(earned), 30, Color.WHITE, true)
	_label(v, "Karier %d · Rating 4,8" % int(GameState.karier), 14, Color(1, 1, 1, 0.85))
	_section(phone_page, "Cara narik", "")
	_notif(phone_page, "map-pin", Color("16a34a"), "Pangkalan Ojol", "Datangi Bang Jali di seberang jalan depan kos buat mulai narik.")
	_notif(phone_page, "bolt", Color("f59e0b"), "Tips", "Narik 4 jam bikin energi turun banyak. Makan dulu di warteg.")


func _page_krl() -> void:
	_page_header("KRL Access")
	_notif(phone_page, "lock", P_SUB, "Stasiun Tebet", "Belum dibuka di versi ini. Nanti dari sini kamu bisa ke Sudirman dan Blok M.")
	_section(phone_page, "Rute favorit", "")
	for r in [["Tebet → Sudirman", "± 15 menit · Rp 3.000"], ["Tebet → Manggarai", "± 5 menit · Rp 3.000"], ["Tebet → Bogor", "± 60 menit · Rp 5.000"]]:
		_notif(phone_page, "train", P_BLUE, r[0], r[1])


func _page_loker() -> void:
	_page_header("Lowongan Kerja")
	var jobs := [
		["Kurir Paket", "Cakung · Rp 3.900.000/bln", "Karier 5", GameState.karier >= 5],
		["Barista", "Blok M · Rp 4.200.000/bln", "Relasi 25", GameState.relasi >= 25],
		["Admin Gudang", "Pulogadung · Rp 4.800.000/bln", "Karier 15", GameState.karier >= 15],
	]
	for j in jobs:
		var card := _card(phone_page)
		var v := VBoxContainer.new()
		card.add_child(v)
		var row := HBoxContainer.new()
		v.add_child(row)
		_label(row, j[0], 17, P_TEXT, true)
		_spacer(row)
		var ok: bool = j[3]
		_chip(row, "Bisa dilamar" if ok else "Butuh " + String(j[2]), Color("16a34a") if ok else Color("dc2626"))
		_label(v, j[1], 14, P_SUB)
	_label(phone_page, "Melamar kerja hadir di versi berikutnya.", 13, P_SUB)


func _page_peta() -> void:
	_page_header("Peta Jakarta")
	var places := [["Gang Kos Bu Tini", true], ["Kamar Kos", true], ["Stasiun Tebet", false],
		["Sudirman – SCBD", false], ["Blok M", false], ["Pasar Tanah Abang", false]]
	for a in places:
		var card := _card(phone_page)
		var h := HBoxContainer.new()
		h.add_theme_constant_override("separation", 12)
		card.add_child(h)
		var open: bool = a[1]
		_icon_circle(h, "map-pin" if open else "lock", Color("16a34a") if open else P_SUB, 40)
		var l := _label(h, a[0], 16, P_TEXT, true)
		l.size_flags_vertical = Control.SIZE_SHRINK_CENTER
		_spacer(h)
		_chip(h, "Terbuka" if open else "Terkunci", Color("16a34a") if open else P_SUB)


func _page_chat() -> void:
	_page_header("Chat")
	var kos_msg := "Makasih ya udah bayar kos." if GameState.flags.get("kos_lunas", false) else "Mas, kos bulan ini jangan lupa ya."
	var chats := [["Ibu", "Nak, udah makan? Jangan lupa istirahat ya.", Color("db2777")],
		["Bu Tini (Ibu Kos)", kos_msg, Color("9c3d6b")],
		["Bang Jali", "Orderan lagi rame, gas narik!", Color("16a34a")],
		["Grup Anak Rantau", "Ada yang mau nebeng ke Blok M besok?", P_BLUE]]
	for c in chats:
		_notif(phone_page, "user", c[2], c[0], c[1])


func _page_soon(title: String) -> void:
	_page_header(title)
	_notif(phone_page, "settings", P_SUB, title, "Fitur ini segera hadir.")


# ----- Komponen HP -----

func _page_header(title: String) -> void:
	var h := HBoxContainer.new()
	h.add_theme_constant_override("separation", 10)
	phone_page.add_child(h)
	var back := _icon_button(h, "chevron-left", 40, P_TEXT, P_CARD)
	back.pressed.connect(open_app.bind("Beranda"))
	var l := _label(h, title, 22, P_TEXT, true)
	l.size_flags_vertical = Control.SIZE_SHRINK_CENTER


func _saldo_card(parent: Node) -> void:
	var card := PanelContainer.new()
	card.add_theme_stylebox_override("panel", _sb(P_BLUE, 24, 18))
	parent.add_child(card)
	var v := VBoxContainer.new()
	v.add_theme_constant_override("separation", 6)
	card.add_child(v)
	var top := HBoxContainer.new()
	v.add_child(top)
	_label(top, "Saldo DompetKu", 14, Color(1, 1, 1, 0.85))
	_spacer(top)
	_icon_rect(top, "wallet", 22, Color.WHITE)
	_label(v, GameState.format_rp(GameState.money), 30, Color.WHITE, true)
	var row := HBoxContainer.new()
	row.add_theme_constant_override("separation", 8)
	v.add_child(row)
	var buttons := [["Isi saldo", "plus"], ["Riwayat", "history"]]
	for item in buttons:
		var b := Button.new()
		b.text = item[0]
		b.icon = _icon(item[1])
		b.add_theme_constant_override("icon_max_width", 18)
		b.add_theme_font_size_override("font_size", 14)
		for st in ["normal", "hover", "pressed"]:
			b.add_theme_stylebox_override(st, _sb(Color(1, 1, 1, 0.22 if st != "pressed" else 0.35), 16, 8))
		_colorize(b, Color.WHITE)
		if item[0] == "Riwayat":
			b.pressed.connect(open_app.bind("Bank"))
		else:
			b.pressed.connect(toast.bind("Isi saldo segera hadir."))
		row.add_child(b)


func _section(parent: Node, title: String, link: String) -> void:
	var h := HBoxContainer.new()
	parent.add_child(h)
	_label(h, title, 18, P_TEXT, true)
	_spacer(h)
	if link != "":
		_label(h, link, 14, P_BLUE)


func _app_tile(parent: Node, app_name: String, icon_name: String, color: Color) -> void:
	var v := VBoxContainer.new()
	v.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	v.add_theme_constant_override("separation", 4)
	parent.add_child(v)
	var b := Button.new()
	b.icon = _icon(icon_name)
	b.custom_minimum_size = Vector2(62, 62)
	b.size_flags_horizontal = Control.SIZE_SHRINK_CENTER
	b.icon_alignment = HORIZONTAL_ALIGNMENT_CENTER
	b.add_theme_constant_override("icon_max_width", 30)
	var tint := color.lerp(Color.WHITE, 0.86)
	b.add_theme_stylebox_override("normal", _sb(tint, 20, 8))
	b.add_theme_stylebox_override("hover", _sb(tint.darkened(0.04), 20, 8))
	b.add_theme_stylebox_override("pressed", _sb(tint.darkened(0.1), 20, 8))
	_colorize(b, color)
	b.pressed.connect(open_app.bind(app_name))
	v.add_child(b)
	var l := _label(v, app_name, 13, P_TEXT)
	l.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER


func _notif(parent: Node, icon_name: String, color: Color, title: String, text: String) -> void:
	var card := _card(parent)
	var h := HBoxContainer.new()
	h.add_theme_constant_override("separation", 12)
	card.add_child(h)
	var ic := _icon_circle(h, icon_name, color, 44)
	ic.size_flags_vertical = Control.SIZE_SHRINK_BEGIN
	var v := VBoxContainer.new()
	v.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	v.add_theme_constant_override("separation", 2)
	h.add_child(v)
	_label(v, title, 16, P_TEXT, true)
	var t := _label(v, text, 14, P_SUB)
	t.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART


func _card(parent: Node) -> PanelContainer:
	var card := PanelContainer.new()
	card.add_theme_stylebox_override("panel", _sb(P_CARD, 18, 14))
	parent.add_child(card)
	return card


func _chip(parent: Node, text: String, color: Color) -> void:
	var c := PanelContainer.new()
	c.add_theme_stylebox_override("panel", _sb(color.lerp(Color.WHITE, 0.85), 10, 6))
	c.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	parent.add_child(c)
	_label(c, text, 12, color.darkened(0.15), true)


func _avatar(parent: Node, initials: String, color: Color, size_px: int) -> void:
	var a := PanelContainer.new()
	a.add_theme_stylebox_override("panel", _sb(color, size_px / 2, 0))
	a.custom_minimum_size = Vector2(size_px, size_px)
	a.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	parent.add_child(a)
	var l := _label(a, initials, int(size_px * 0.36), Color.WHITE, true)
	l.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	l.vertical_alignment = VERTICAL_ALIGNMENT_CENTER


func _icon_circle(parent: Node, icon_name: String, color: Color, size_px: int) -> Control:
	var c := PanelContainer.new()
	c.add_theme_stylebox_override("panel", _sb(color.lerp(Color.WHITE, 0.86), size_px / 2, int(size_px * 0.25)))
	c.custom_minimum_size = Vector2(size_px, size_px)
	parent.add_child(c)
	_icon_rect(c, icon_name, int(size_px * 0.5), color)
	return c


func _icon_button(parent: Node, icon_name: String, size_px: int, color: Color, bg: Color) -> Button:
	var b := Button.new()
	b.icon = _icon(icon_name)
	b.custom_minimum_size = Vector2(size_px, size_px)
	b.icon_alignment = HORIZONTAL_ALIGNMENT_CENTER
	b.add_theme_constant_override("icon_max_width", int(size_px * 0.6))
	for st in ["normal", "hover", "pressed"]:
		b.add_theme_stylebox_override(st, _sb(bg if st != "pressed" else bg.darkened(0.08), size_px / 2, 0))
	_colorize(b, color)
	parent.add_child(b)
	return b


func _icon_rect(parent: Node, icon_name: String, size_px: int, color: Color) -> TextureRect:
	var r := TextureRect.new()
	r.texture = _icon(icon_name)
	r.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	r.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
	r.custom_minimum_size = Vector2(size_px, size_px)
	r.modulate = color
	r.mouse_filter = Control.MOUSE_FILTER_IGNORE
	parent.add_child(r)
	return r


func _icon(icon_name: String) -> Texture2D:
	if not _icons.has(icon_name):
		var path := ICON_DIR + icon_name + ".svg"
		_icons[icon_name] = load(path) if ResourceLoader.exists(path) else null
	return _icons[icon_name]


## Warnai teks dan ikon tombol di semua state.
func _colorize(b: Button, color: Color) -> void:
	for fc in ["font_color", "font_hover_color", "font_pressed_color", "font_focus_color"]:
		b.add_theme_color_override(fc, color)
	for ic in ["icon_normal_color", "icon_hover_color", "icon_pressed_color", "icon_focus_color"]:
		b.add_theme_color_override(ic, color)


func _spacer(parent: Node) -> void:
	var s := Control.new()
	s.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	s.mouse_filter = Control.MOUSE_FILTER_IGNORE
	parent.add_child(s)


# ---------- Dialog ----------

func _build_dialog() -> void:
	dialog = PanelContainer.new()
	dialog.add_theme_stylebox_override("panel", _sb(C_CREAM, 18, 18, 3, C_INK))
	root.add_child(dialog)
	dialog.anchor_left = 0.0
	dialog.anchor_right = 1.0
	dialog.anchor_top = 1.0
	dialog.anchor_bottom = 1.0
	dialog.offset_left = 20
	dialog.offset_right = -20
	dialog.offset_top = -20
	dialog.offset_bottom = -20
	dialog.grow_vertical = Control.GROW_DIRECTION_BEGIN
	dialog.visible = false
	var h := HBoxContainer.new()
	h.add_theme_constant_override("separation", 18)
	dialog.add_child(h)
	var pv := VBoxContainer.new()
	h.add_child(pv)
	portrait = ColorRect.new()
	portrait.custom_minimum_size = Vector2(104, 104)
	pv.add_child(portrait)
	dialog_name = _label(pv, "", 18, C_INK, true)
	dialog_name.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	var v := VBoxContainer.new()
	v.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	v.add_theme_constant_override("separation", 10)
	h.add_child(v)
	dialog_text = _label(v, "", 24, C_INK)
	dialog_text.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	dialog_text.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	dialog_choices = VBoxContainer.new()
	dialog_choices.add_theme_constant_override("separation", 8)
	v.add_child(dialog_choices)


func show_dialog(d: Dictionary) -> void:
	phone_layer.visible = false
	action_button.visible = false
	dialog_name.text = String(d.get("name", ""))
	portrait.color = Color(String(d.get("color", "9c3d6b")))
	dialog_text.text = String(d.get("text", ""))
	for c in dialog_choices.get_children():
		(c as Control).visible = false
		c.queue_free()
	for choice in d.get("choices", []):
		var b := Button.new()
		b.alignment = HORIZONTAL_ALIGNMENT_LEFT
		b.custom_minimum_size.y = 56
		b.add_theme_font_size_override("font_size", 21)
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
	rekap_title = _label(v, "", 42, Color.WHITE, true)
	var h := HBoxContainer.new()
	h.add_theme_constant_override("separation", 20)
	v.add_child(h)
	rekap_money = _rekap_card(h)
	rekap_stats = _rekap_card(h)
	var b := Button.new()
	b.text = "Tidur, lanjut besok"
	b.custom_minimum_size = Vector2(0, 60)
	b.add_theme_font_override("font", bold_font)
	b.add_theme_stylebox_override("normal", _sb(C_ORANGE, 12, 10))
	b.add_theme_stylebox_override("hover", _sb(C_ORANGE.lightened(0.1), 12, 10))
	b.add_theme_stylebox_override("pressed", _sb(C_ORANGE.darkened(0.15), 12, 10))
	b.pressed.connect(_on_sleep)
	v.add_child(b)


func _rekap_card(parent: Node) -> VBoxContainer:
	var p := PanelContainer.new()
	p.add_theme_stylebox_override("panel", _sb(C_NIGHT_CARD, 14, 18))
	p.custom_minimum_size = Vector2(440, 0)
	parent.add_child(p)
	var v := VBoxContainer.new()
	v.add_theme_constant_override("separation", 6)
	p.add_child(v)
	return v


func show_rekap() -> void:
	phone_layer.visible = false
	dialog.visible = false
	action_button.visible = false
	rekap_title.text = "Hari %d selesai" % GameState.day
	for box in [rekap_money, rekap_stats]:
		for c in (box as VBoxContainer).get_children():
			box.remove_child(c)
			c.queue_free()
	_label(rekap_money, "Keuangan hari ini", 20, Color.WHITE, true)
	if GameState.day_log.is_empty():
		_label(rekap_money, "Gak ada pemasukan atau pengeluaran.", 18, Color("b9b4c9"))
	for entry in GameState.day_log:
		var amt := int(entry[1])
		_row(rekap_money, String(entry[0]), ("+ " if amt > 0 else "− ") + GameState.format_rp(absi(amt)),
			Color("a6da7a") if amt > 0 else Color("f29a8c"))
	_row(rekap_money, "Saldo akhir", GameState.format_rp(GameState.money), Color.WHITE)
	_label(rekap_stats, "Perubahan stat", 20, Color.WHITE, true)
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
	_anchor(toast_panel, 0.5, 0.0, 0, 84)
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

func _label(parent: Node, text: String, font_px := 20, color := Color.WHITE, bold := false) -> Label:
	var l := Label.new()
	l.text = text
	l.add_theme_font_size_override("font_size", font_px)
	l.add_theme_color_override("font_color", color)
	if bold:
		l.add_theme_font_override("font", bold_font)
	l.mouse_filter = Control.MOUSE_FILTER_IGNORE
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
	s.anti_aliasing = true
	if border > 0:
		s.set_border_width_all(border)
		s.border_color = border_color
	return s


func _make_theme() -> Theme:
	var t := Theme.new()
	t.default_font_size = 20
	t.set_stylebox("panel", "PanelContainer", _sb(C_PANEL, 14, 14))
	t.set_stylebox("normal", "Button", _sb(C_CREAM, 12, 12, 2, C_INK))
	t.set_stylebox("hover", "Button", _sb(Color("fff1d6"), 12, 12, 2, C_INK))
	t.set_stylebox("pressed", "Button", _sb(Color("f5d9a8"), 12, 12, 2, C_INK))
	t.set_stylebox("disabled", "Button", _sb(Color("d8d2c8"), 12, 12, 2, Color("8a8178")))
	t.set_stylebox("focus", "Button", StyleBoxEmpty.new())
	for fc in ["font_color", "font_hover_color", "font_pressed_color", "font_focus_color"]:
		t.set_color(fc, "Button", C_INK)
	t.set_color("font_disabled_color", "Button", Color("6b625a"))
	t.set_stylebox("panel", "ScrollContainer", StyleBoxEmpty.new())
	return t
