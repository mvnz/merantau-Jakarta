extends CanvasLayer
## Semua UI: HUD gaya "kertas & papan", joystick, dock tombol, HP, dialog,
## balon obrolan NPC, notifikasi, dan struk rekap harian.
## Dibangun dari kode supaya gampang diubah tanpa editor.

signal choice_chosen(choice: Dictionary)
signal sleep_pressed
signal action_pressed
signal warteg_paid(result: Dictionary)
signal shop_buy(id: String)
signal hp_game_finished(game_id: String, score: int)

const JoystickScript = preload("res://scripts/joystick.gd")
const HpGamesScript = preload("res://scripts/hp_games.gd")
const ICON_DIR := "res://assets/icons/"

# Palet HUD (kertas krem + papan navy)
const PAPER := Color("fdf6e3")
const PAPER_DARK := Color("f3e7c9")
const PAPER_EDGE := Color("dccba3")
const INK := Color("2b2620")
const INK_SUB := Color("8a7d68")
const NAVY := Color("262b3b")
const NAVY_EDGE := Color("151926")
const YELLOW := Color("f5c542")
const GOLD := Color("e9a91a")
const GREEN := Color("3f9a4a")
const RED := Color("c2412d")
const BLUE := Color("3b82f6")
const C_CREAM := Color("fffdf6")
const C_INK := Color("2a2622")

# Warna HP (gaya aplikasi modern, terang)
const P_BG := Color("f3f5fb")
const P_CARD := Color("ffffff")
const P_TEXT := Color("1d2433")
const P_SUB := Color("7a8294")
const P_BLUE := Color("2f6bf2")
const P_LINE := Color("e6e9f2")

const TIPS := [
	"Makan dulu sebelum narik ojol, energi turun cepat kalau perut kosong.",
	"Rating 5 dapat tip. Jangan ngebut di tikungan, penumpang gampang kaget.",
	"Mental turun? Rebahan sebentar di kasur atau ngobrol sama Bu Tini.",
	"Kos jatuh tempo tiap bulan. Sisihkan duit dari tiap orderan.",
	"Jam 23:00 hari otomatis selesai. Pulang ke kos sebelum kemalaman.",
]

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
var font_mid: Font
var bold_font: Font
var heavy_font: Font

# HUD
var day_title: Label
var mood_chip: PanelContainer
var mood_label: Label
var time_label: Label
var day_bar: ProgressBar
var status_caption: Label
var speed_buttons := {}
var task_count: Label
var task_box: VBoxContainer
var money_label: Label
var star_box: HBoxContainer
var rep_label: Label
var level_num: Label
var level_title: Label
var level_bar: ProgressBar
var level_note: Label
var mission_label: Label
var notif_box: VBoxContainer
var caption_label: Label
var _caption_tween: Tween
var joystick: Control
var action_button: Button
var action_label: Label
var action_badge: PanelContainer
var hp_button: Button
var dock: HBoxContainer

# Balon obrolan
var bubble: PanelContainer
var bubble_name: Label
var bubble_text: Label
var bubble_tail: Polygon2D

# HP
var phone_layer: Control
var phone: PanelContainer
var phone_clock: Label
var phone_scroll: ScrollContainer
var phone_page: VBoxContainer
var nav_buttons := {}
var current_page := "Beranda"

# Dialog
var dialog: PanelContainer
var portrait: PanelContainer
var portrait_letter: Label
var dialog_name: Label
var dialog_text: Label
var dialog_choices: VBoxContainer

# Rekap
var rekap: ColorRect
var receipt_box: VBoxContainer
var summary_box: VBoxContainer

# Warteg
var warteg_layer: Control
var wt_menu: Dictionary = {}
var wt_tabs := {}
var wt_grid: GridContainer
var wt_plate_box: VBoxContainer
var wt_total_label: Label
var wt_left_label: Label
var wt_gain_label: Label
var wt_checks: VBoxContainer
var wt_comment: Label
var wt_pay_button: Button
var wt_budget_label: Label
var wt_goal_label: Label
var wt_budget := 20000
var wt_goal := 25
var wt_cat := "nasi"
var wt_plate := {}
var wt_soldout: Array = []

# Toko & game HP
var shop_layer: Control
var shop_grid: GridContainer
var shop_side: VBoxContainer
var shop_money: Label
var hp_game: Control

var _icons := {}


func _ready() -> void:
	layer = 10
	font_mid = _font("res://assets/fonts/Barlow-500.woff2")
	bold_font = _font("res://assets/fonts/Barlow-700.woff2")
	heavy_font = _font("res://assets/fonts/Barlow-800.woff2")
	root = Control.new()
	root.mouse_filter = Control.MOUSE_FILTER_IGNORE
	root.theme = _make_theme()
	add_child(root)
	root.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	_build_hud()
	_build_bubble()
	_build_phone()
	_build_dialog()
	_build_warteg()
	_build_shop()
	_build_rekap()
	GameState.stats_changed.connect(refresh)
	GameState.time_changed.connect(_refresh_time)
	refresh()
	_refresh_time()


func _font(path: String) -> Font:
	if ResourceLoader.exists(path):
		var f: Variant = load(path)
		if f is Font:
			return f
	return ThemeDB.fallback_font


func is_blocking() -> bool:
	return phone_layer.visible or dialog.visible or rekap.visible or warteg_layer.visible \
		or shop_layer.visible or is_instance_valid(hp_game)


func _process(_delta: float) -> void:
	var free_play := not is_blocking()
	joystick.visible = free_play
	dock.visible = free_play
	if not free_play:
		hide_bubble()


# ---------- HUD ----------

func _build_hud() -> void:
	# Kartu hari & jam (kiri atas)
	var left := VBoxContainer.new()
	left.add_theme_constant_override("separation", 10)
	root.add_child(left)
	_anchor(left, 0.0, 0.0, 16, 14)

	var day_card := PanelContainer.new()
	day_card.add_theme_stylebox_override("panel", _paper_sb())
	day_card.custom_minimum_size.x = 330
	left.add_child(day_card)
	var dv := VBoxContainer.new()
	dv.add_theme_constant_override("separation", 4)
	day_card.add_child(dv)
	var r1 := HBoxContainer.new()
	r1.add_theme_constant_override("separation", 8)
	dv.add_child(r1)
	_icon_rect(r1, "calendar", 22, INK)
	day_title = _label(r1, "HARI 1 · SENIN", 20, INK, true, true)
	_spacer(r1)
	mood_chip = PanelContainer.new()
	r1.add_child(mood_chip)
	mood_label = _label(mood_chip, "SEMANGAT", 14, Color.WHITE, true, true)
	var r2 := HBoxContainer.new()
	r2.add_theme_constant_override("separation", 8)
	dv.add_child(r2)
	var ck := _icon_rect(r2, "clock", 26, INK)
	ck.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	time_label = _label(r2, "07:00", 38, INK, true, true)
	var bv := VBoxContainer.new()
	bv.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	bv.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	bv.add_theme_constant_override("separation", 2)
	r2.add_child(bv)
	day_bar = _bar(bv, Color("e4d8bc"), GOLD, 10)
	var cap := HBoxContainer.new()
	bv.add_child(cap)
	_label(cap, "07:00", 12, INK_SUB)
	_spacer(cap)
	status_caption = _label(cap, "", 12, Color("c06a1c"), true, true)
	_spacer(cap)
	_label(cap, "23:00", 12, INK_SUB)

	# Kontrol kecepatan waktu
	var speed_row := HBoxContainer.new()
	speed_row.add_theme_constant_override("separation", 8)
	left.add_child(speed_row)
	var sp := PanelContainer.new()
	sp.add_theme_stylebox_override("panel", _navy_sb(10, 5))
	speed_row.add_child(sp)
	var sh := HBoxContainer.new()
	sh.add_theme_constant_override("separation", 4)
	sp.add_child(sh)
	for opt in [[0.0, "player-pause", ""], [1.0, "play-filled", ""], [2.0, "", "2x"], [4.0, "", "4x"]]:
		var b := Button.new()
		b.custom_minimum_size = Vector2(56, 40)
		b.icon = _icon(opt[1]) if opt[1] != "" else null
		b.text = opt[2]
		b.icon_alignment = HORIZONTAL_ALIGNMENT_CENTER
		b.add_theme_constant_override("icon_max_width", 22)
		b.add_theme_font_override("font", heavy_font)
		b.add_theme_font_size_override("font_size", 18)
		b.pressed.connect(set_speed.bind(float(opt[0])))
		sh.add_child(b)
		speed_buttons[opt[0]] = b
	var gear := _square_button(speed_row, "settings")
	gear.pressed.connect(notify.bind("Setelan segera hadir.", "info"))
	set_speed(1.0)

	# Daftar tugas
	var th := HBoxContainer.new()
	th.add_theme_constant_override("separation", 8)
	left.add_child(th)
	_icon_rect(th, "list-check", 20, Color.WHITE)
	var tl := _label(th, "TUGAS", 17, Color.WHITE, true, true)
	_outline(tl)
	task_count = _label(th, "3", 17, YELLOW, true, true)
	_outline(task_count)
	task_box = VBoxContainer.new()
	task_box.add_theme_constant_override("separation", 6)
	left.add_child(task_box)

	# Kartu duit & level (kanan atas)
	var money_card := PanelContainer.new()
	money_card.add_theme_stylebox_override("panel", _paper_sb())
	money_card.custom_minimum_size.x = 330
	root.add_child(money_card)
	_anchor(money_card, 1.0, 0.0, -16, 14)
	var mv := VBoxContainer.new()
	mv.add_theme_constant_override("separation", 6)
	money_card.add_child(mv)
	var m1 := HBoxContainer.new()
	mv.add_child(m1)
	var cash := PanelContainer.new()
	cash.add_theme_stylebox_override("panel", _sb(GREEN, 6, 4))
	cash.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	m1.add_child(cash)
	_icon_rect(cash, "cash", 22, Color.WHITE)
	_spacer(m1)
	money_label = _label(m1, "Rp 0", 34, INK, true, true)
	var m2 := HBoxContainer.new()
	mv.add_child(m2)
	star_box = HBoxContainer.new()
	star_box.add_theme_constant_override("separation", 2)
	m2.add_child(star_box)
	_spacer(m2)
	rep_label = _label(m2, "", 15, INK_SUB, true)
	var m3 := HBoxContainer.new()
	m3.add_theme_constant_override("separation", 10)
	mv.add_child(m3)
	var badge := PanelContainer.new()
	badge.add_theme_stylebox_override("panel", _sb(Color("fff3d1"), 22, 0, 4, GOLD))
	badge.custom_minimum_size = Vector2(44, 44)
	m3.add_child(badge)
	level_num = _label(badge, "1", 20, INK, true, true)
	level_num.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	level_num.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	var lv := VBoxContainer.new()
	lv.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	lv.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	lv.add_theme_constant_override("separation", 3)
	m3.add_child(lv)
	level_title = _label(lv, "", 16, INK, true, true)
	level_bar = _bar(lv, Color("dbe3ef"), BLUE, 8)
	level_note = _label(lv, "", 11, INK_SUB, true)
	level_note.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT

	# Tengah atas: misi + notifikasi
	var center := VBoxContainer.new()
	center.add_theme_constant_override("separation", 8)
	root.add_child(center)
	_anchor(center, 0.5, 0.0, 0, 14)
	var mission := PanelContainer.new()
	mission.add_theme_stylebox_override("panel", _navy_sb(10, 10))
	mission.size_flags_horizontal = Control.SIZE_SHRINK_CENTER
	center.add_child(mission)
	mission_label = _label(mission, "", 17, Color.WHITE, true)
	notif_box = VBoxContainer.new()
	notif_box.add_theme_constant_override("separation", 6)
	center.add_child(notif_box)

	# Teks keterangan bawah tengah
	caption_label = _label(root, "", 21, Color.WHITE, true)
	_outline(caption_label)
	caption_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_anchor(caption_label, 0.5, 1.0, 0, -22)

	joystick = JoystickScript.new()
	root.add_child(joystick)
	_anchor(joystick, 0.0, 1.0, 24, -24)

	# Dock tombol bulat (kanan bawah)
	dock = HBoxContainer.new()
	dock.add_theme_constant_override("separation", 14)
	root.add_child(dock)
	_anchor(dock, 1.0, 1.0, -20, -16)
	var act := _dock_item("hand-finger", "Aksi", "!")
	action_button = act[0]
	action_label = act[1]
	action_badge = act[2]
	action_button.pressed.connect(_on_action)
	var hp := _dock_item("device-mobile", "HP", "3")
	hp_button = hp[0]
	hp_button.pressed.connect(toggle_phone)
	var st := _dock_item("chart-bar", "Status", "")
	(st[0] as Button).pressed.connect(_open_phone_page.bind("Status"))
	var mp := _dock_item("map", "Peta", "")
	(mp[0] as Button).pressed.connect(_open_phone_page.bind("Peta"))
	set_action("")


func _dock_item(icon_name: String, text: String, badge_text: String) -> Array:
	var v := VBoxContainer.new()
	v.add_theme_constant_override("separation", 2)
	dock.add_child(v)
	var holder := Control.new()
	holder.custom_minimum_size = Vector2(80, 80)
	holder.size_flags_horizontal = Control.SIZE_SHRINK_CENTER
	v.add_child(holder)
	var b := Button.new()
	b.icon = _icon(icon_name)
	b.icon_alignment = HORIZONTAL_ALIGNMENT_CENTER
	b.add_theme_constant_override("icon_max_width", 34)
	b.size = Vector2(76, 76)
	b.position = Vector2(2, 2)
	_colorize(b, Color.WHITE)
	_dock_style(b, false)
	holder.add_child(b)
	var badge := PanelContainer.new()
	badge.add_theme_stylebox_override("panel", _sb(YELLOW, 13, 0, 2, NAVY_EDGE))
	badge.custom_minimum_size = Vector2(26, 26)
	badge.position = Vector2(54, -2)
	badge.mouse_filter = Control.MOUSE_FILTER_IGNORE
	holder.add_child(badge)
	var bl := _label(badge, badge_text, 14, INK, true, true)
	bl.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	bl.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	badge.visible = badge_text != ""
	var l := _label(v, text, 16, Color.WHITE, true, true)
	_outline(l)
	l.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	l.custom_minimum_size.x = 96
	return [b, l, badge]


func _dock_style(b: Button, highlight: bool) -> void:
	var ring := YELLOW if highlight else NAVY_EDGE
	b.add_theme_stylebox_override("normal", _sb(NAVY, 38, 0, 4 if highlight else 3, ring, true))
	b.add_theme_stylebox_override("hover", _sb(NAVY.lightened(0.08), 38, 0, 4 if highlight else 3, ring, true))
	b.add_theme_stylebox_override("pressed", _sb(NAVY.darkened(0.2), 38, 0, 4 if highlight else 3, ring, true))
	b.add_theme_stylebox_override("focus", StyleBoxEmpty.new())


func _on_action() -> void:
	if action_badge.visible:
		action_pressed.emit()


func _open_phone_page(page: String) -> void:
	if not phone_layer.visible:
		toggle_phone()
	open_app(page)


func set_speed(spd: float) -> void:
	GameState.time_scale = spd
	for key in speed_buttons:
		var b: Button = speed_buttons[key]
		var on := is_equal_approx(float(key), spd)
		var bg := YELLOW if on else Color(0, 0, 0, 0)
		for stn in ["normal", "hover", "pressed"]:
			b.add_theme_stylebox_override(stn, _sb(bg if stn != "hover" or on else Color(1, 1, 1, 0.08), 8, 4))
		b.add_theme_stylebox_override("focus", StyleBoxEmpty.new())
		_colorize(b, INK if on else Color("d9dceb"))


## Dipanggil Main: aktifkan tombol aksi kalau pemain dekat sesuatu.
func set_action(prompt: String) -> void:
	var on := prompt != ""
	if action_label.text != (prompt if on else "Aksi"):
		action_label.text = prompt if on else "Aksi"
	if action_badge.visible != on:
		action_badge.visible = on
		_dock_style(action_button, on)
		action_button.modulate.a = 1.0 if on else 0.5


func refresh() -> void:
	money_label.text = GameState.format_rp(GameState.money)
	var m: Array = GameState.mood()
	mood_label.text = m[0]
	mood_chip.add_theme_stylebox_override("panel", _sb(m[1], 6, 6, 2, (m[1] as Color).darkened(0.3)))
	status_caption.text = "ENERGI %d · MENTAL %d" % [int(GameState.energy), int(GameState.mental)]
	# Bintang & reputasi
	for c in star_box.get_children():
		star_box.remove_child(c)
		c.queue_free()
	var avg := GameState.avg_rating()
	for i in 5:
		_icon_rect(star_box, "star-filled", 22, GOLD if avg >= i + 0.75 else Color("d6cdb8"))
	rep_label.text = _reputation(avg)
	level_num.text = str(GameState.level())
	level_title.text = GameState.level_title()
	level_bar.value = GameState.level_progress() * 100.0
	level_note.text = "MAKS" if GameState.level() >= GameState.LEVEL_TITLES.size() else "%d / 100 XP" % (GameState.xp % 100)
	# Misi
	if not GameState.flags.get("kos_lunas", false):
		mission_label.text = "Bayar kos Rp 800.000 · ke Bu Tini"
	elif GameState.money < 100000:
		mission_label.text = "Duit menipis · cari orderan di Pangkalan Ojol"
	else:
		mission_label.text = "Jaga energi dan mental sampai malam"
	_refresh_tasks()
	if shop_layer and shop_layer.visible:
		refresh_shop()


func _reputation(avg: float) -> String:
	if GameState.rating_count == 0:
		return "Belum ada rating"
	if avg >= 4.5:
		return "Legendaris"
	if avg >= 4.0:
		return "Terpercaya"
	if avg >= 3.0:
		return "Lumayan"
	return "Perlu belajar"


func _refresh_tasks() -> void:
	for c in task_box.get_children():
		task_box.remove_child(c)
		c.queue_free()
	var lunas: bool = GameState.flags.get("kos_lunas", false)
	var meals := int(GameState.day_stats["meals"])
	var orders := int(GameState.day_stats["orders"])
	var tasks := [
		["home", Color("b5523b"), "Bayar kos", "Lunas" if lunas else "Belum dibayar", GREEN if lunas else RED, "Bulan ini"],
		["tools-kitchen-2", Color("c2781e"), "Makan", "%d / 2 kali" % meals, GREEN if meals >= 2 else BLUE, "Hari ini"],
		["motorbike", Color("16a34a"), "Narik ojol", "%d / 3 orderan" % orders, GREEN if orders >= 3 else BLUE, "Target harian"],
	]
	if not GameState.room_issues.is_empty():
		var first: Dictionary = GameState.issues_info.get(GameState.room_issues[0], {})
		var extra := "" if GameState.room_issues.size() == 1 else " +%d" % (GameState.room_issues.size() - 1)
		tasks.insert(0, ["tools", Color("1d4ed8"), "Perbaiki kamar", String(first.get("name", "Rusak")) + extra, RED, "Toko Pak Haji"])
	var open := 0
	for t in tasks:
		if t[4] != GREEN:
			open += 1
		_task_card(t[0], t[1], t[2], t[3], t[4], t[5])
	task_count.text = str(open)


func _task_card(icon_name: String, icon_color: Color, title: String, status: String, status_color: Color, due: String) -> void:
	var card := PanelContainer.new()
	card.add_theme_stylebox_override("panel", _paper_sb(10, 8))
	card.custom_minimum_size.x = 330
	task_box.add_child(card)
	var h := HBoxContainer.new()
	h.add_theme_constant_override("separation", 10)
	card.add_child(h)
	var ib := PanelContainer.new()
	ib.add_theme_stylebox_override("panel", _sb(icon_color.lerp(Color.WHITE, 0.8), 8, 6))
	h.add_child(ib)
	_icon_rect(ib, icon_name, 26, icon_color)
	var v := VBoxContainer.new()
	v.add_theme_constant_override("separation", 2)
	h.add_child(v)
	_label(v, title, 17, INK, true, true)
	var chip := PanelContainer.new()
	chip.add_theme_stylebox_override("panel", _sb(status_color, 6, 3))
	chip.size_flags_horizontal = Control.SIZE_SHRINK_BEGIN
	v.add_child(chip)
	_label(chip, status, 12, Color.WHITE, true)
	_spacer(h)
	var dl := _label(h, due, 13, INK_SUB, true)
	dl.size_flags_vertical = Control.SIZE_SHRINK_CENTER


func _refresh_time() -> void:
	time_label.text = GameState.time_text()
	day_title.text = "HARI %d · %s" % [GameState.day, GameState.day_name().to_upper()]
	day_bar.value = GameState.day_progress() * 100.0
	if phone_layer.visible:
		phone_clock.text = GameState.time_text()


# ---------- Notifikasi & keterangan ----------

func toast(text: String) -> void:
	notify(text, "info")


## kind: "info" (biru), "ok" (hijau), "warn" (oranye)
func notify(text: String, kind := "info") -> void:
	var colors := {"info": BLUE, "ok": Color("4ade80"), "warn": Color("f59e0b")}
	var icons := {"info": "info-circle", "ok": "circle-check", "warn": "alert-triangle"}
	var pill := PanelContainer.new()
	pill.add_theme_stylebox_override("panel", _navy_sb(10, 10))
	pill.size_flags_horizontal = Control.SIZE_SHRINK_CENTER
	notif_box.add_child(pill)
	notif_box.move_child(pill, 0)
	var h := HBoxContainer.new()
	h.add_theme_constant_override("separation", 10)
	pill.add_child(h)
	_icon_rect(h, icons.get(kind, "info-circle"), 22, colors.get(kind, BLUE))
	_label(h, text, 17, Color.WHITE, true)
	while notif_box.get_child_count() > 3:
		var old := notif_box.get_child(notif_box.get_child_count() - 1)
		notif_box.remove_child(old)
		old.queue_free()
	var tw := pill.create_tween()
	tw.tween_interval(3.0)
	tw.tween_property(pill, "modulate:a", 0.0, 0.5)
	tw.tween_callback(pill.queue_free)


func caption(text: String) -> void:
	caption_label.text = text
	caption_label.modulate.a = 1.0
	if _caption_tween:
		_caption_tween.kill()
	_caption_tween = create_tween()
	_caption_tween.tween_interval(3.5)
	_caption_tween.tween_property(caption_label, "modulate:a", 0.0, 0.6)


# ---------- Balon obrolan NPC ----------

func _build_bubble() -> void:
	bubble = PanelContainer.new()
	bubble.add_theme_stylebox_override("panel", _sb(Color("fffdf7"), 10, 10, 2, Color("d9cfbb"), true))
	bubble.mouse_filter = Control.MOUSE_FILTER_IGNORE
	root.add_child(bubble)
	var v := VBoxContainer.new()
	v.add_theme_constant_override("separation", 0)
	bubble.add_child(v)
	bubble_name = _label(v, "", 13, INK_SUB)
	bubble_text = _label(v, "", 18, INK, true)
	bubble_text.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	bubble_text.custom_minimum_size.x = 250
	bubble_tail = Polygon2D.new()
	bubble_tail.color = Color("fffdf7")
	bubble_tail.polygon = PackedVector2Array([Vector2(-9, -2), Vector2(9, -2), Vector2(0, 11)])
	bubble.add_child(bubble_tail)
	bubble.visible = false


func show_bubble(screen_pos: Vector2, who: String, text: String) -> void:
	if is_blocking():
		hide_bubble()
		return
	bubble_name.text = who
	bubble_text.text = text
	var sz := bubble.get_combined_minimum_size()
	bubble.size = sz
	bubble.position = (screen_pos - Vector2(sz.x / 2.0, sz.y + 12.0)).round()
	bubble_tail.position = Vector2(sz.x / 2.0, sz.y)
	bubble.visible = true


func hide_bubble() -> void:
	bubble.visible = false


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
	phone_scroll.vertical_scroll_mode = ScrollContainer.SCROLL_MODE_SHOW_NEVER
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
		"Belanja": _page_belanja()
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


func _page_belanja() -> void:
	_page_header("Belanja")
	_notif(phone_page, "building-store", Color("1d4ed8"), "Toko Pak Haji", "Lampu, saklar, lem bocor, obat nyamuk, kipas. Gedung biru di ujung kiri gang.")
	_section(phone_page, "Isi tas", "")
	var any := false
	for id in GameState.inventory:
		if int(GameState.inventory[id]) > 0:
			any = true
			var it := GameState.shop_item(String(id))
			_notif(phone_page, String(it.get("icon", "basket")), Color("1d4ed8"), String(it.get("name", id)), "Jumlah: %d" % int(GameState.inventory[id]))
	if not any:
		_label(phone_page, "Tas masih kosong.", 15, P_SUB)
	if not GameState.room_issues.is_empty():
		_section(phone_page, "Masalah di kamar", "")
		for id in GameState.room_issues:
			var info: Dictionary = GameState.issues_info.get(id, {})
			_notif(phone_page, String(info.get("icon", "tools")), Color("dc2626"), String(info.get("name", id)), String(info.get("desc", "")))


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
	dialog.add_theme_stylebox_override("panel", _paper_sb(16, 18))
	root.add_child(dialog)
	dialog.anchor_left = 0.0
	dialog.anchor_right = 1.0
	dialog.anchor_top = 1.0
	dialog.anchor_bottom = 1.0
	dialog.offset_left = 24
	dialog.offset_right = -24
	dialog.offset_top = -20
	dialog.offset_bottom = -20
	dialog.grow_vertical = Control.GROW_DIRECTION_BEGIN
	dialog.visible = false
	var h := HBoxContainer.new()
	h.add_theme_constant_override("separation", 18)
	dialog.add_child(h)
	var pv := VBoxContainer.new()
	pv.add_theme_constant_override("separation", 6)
	h.add_child(pv)
	portrait = PanelContainer.new()
	portrait.custom_minimum_size = Vector2(100, 100)
	pv.add_child(portrait)
	portrait_letter = _label(portrait, "", 48, Color.WHITE, true, true)
	portrait_letter.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	portrait_letter.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	dialog_name = _label(pv, "", 17, INK, true, true)
	dialog_name.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	var v := VBoxContainer.new()
	v.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	v.add_theme_constant_override("separation", 10)
	h.add_child(v)
	dialog_text = _label(v, "", 24, INK, true)
	dialog_text.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	dialog_text.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	dialog_choices = VBoxContainer.new()
	dialog_choices.add_theme_constant_override("separation", 8)
	v.add_child(dialog_choices)


func show_dialog(d: Dictionary) -> void:
	phone_layer.visible = false
	hide_bubble()
	var who := String(d.get("name", ""))
	dialog_name.text = who
	var col := Color(String(d.get("color", "9c3d6b")))
	portrait.add_theme_stylebox_override("panel", _sb(col, 14, 0, 3, col.darkened(0.35)))
	portrait_letter.text = who.substr(0, 1).to_upper()
	dialog_text.text = String(d.get("text", ""))
	for c in dialog_choices.get_children():
		(c as Control).visible = false
		c.queue_free()
	for choice in d.get("choices", []):
		var b := Button.new()
		b.alignment = HORIZONTAL_ALIGNMENT_LEFT
		b.custom_minimum_size.y = 54
		b.add_theme_font_override("font", bold_font)
		b.add_theme_font_size_override("font_size", 21)
		var fx: Dictionary = choice.get("effects", {})
		var text := String(choice.get("text", ""))
		var summary := effect_summary(fx)
		if summary != "":
			text += "    · " + summary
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


# ---------- Rekap harian (struk + papan hasil) ----------

func _build_rekap() -> void:
	rekap = ColorRect.new()
	rekap.color = Color(0.08, 0.09, 0.13, 0.82)
	root.add_child(rekap)
	rekap.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	rekap.visible = false
	var center := CenterContainer.new()
	rekap.add_child(center)
	center.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	var board := PanelContainer.new()
	var bsb := _sb(Color("efe3c4"), 6, 22, 0, Color.BLACK, true)
	bsb.shadow_size = 14
	board.add_theme_stylebox_override("panel", bsb)
	center.add_child(board)
	var h := HBoxContainer.new()
	h.add_theme_constant_override("separation", 28)
	board.add_child(h)
	receipt_box = VBoxContainer.new()
	receipt_box.add_theme_constant_override("separation", 0)
	receipt_box.custom_minimum_size.x = 420
	h.add_child(receipt_box)
	summary_box = VBoxContainer.new()
	summary_box.add_theme_constant_override("separation", 10)
	summary_box.custom_minimum_size.x = 540
	h.add_child(summary_box)


func show_rekap() -> void:
	phone_layer.visible = false
	dialog.visible = false
	hide_bubble()
	for box in [receipt_box, summary_box]:
		for c in (box as Node).get_children():
			box.remove_child(c)
			c.queue_free()
	_build_receipt()
	_build_summary()
	rekap.visible = true


func _build_receipt() -> void:
	var paper_col := Color("fffdf8")
	var paper := PanelContainer.new()
	var psb := _sb(paper_col, 0, 22)
	psb.corner_radius_top_left = 4
	psb.corner_radius_top_right = 4
	paper.add_theme_stylebox_override("panel", psb)
	receipt_box.add_child(paper)
	var v := VBoxContainer.new()
	v.add_theme_constant_override("separation", 5)
	paper.add_child(v)
	var t := _label(v, "MERANTAU JAKARTA", 26, INK, true, true)
	t.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	var st := _label(v, "Struk harian · hidup anak rantau", 14, INK_SUB)
	st.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_dashes(v)
	var hr := HBoxContainer.new()
	v.add_child(hr)
	_label(hr, "LAPORAN HARI %d" % GameState.day, 16, INK, true, true)
	_spacer(hr)
	_label(hr, GameState.day_name(), 16, INK)
	_dashes(v)
	# Gabungkan transaksi dengan label sama
	var totals := {}
	var order: Array = []
	for e in GameState.day_log:
		var key := String(e[0])
		if not totals.has(key):
			totals[key] = 0
			order.append(key)
		totals[key] = int(totals[key]) + int(e[1])
	if order.is_empty():
		var none := _label(v, "Tidak ada transaksi hari ini.", 16, INK_SUB)
		none.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	var net := 0
	for key in order:
		var amt := int(totals[key])
		net += amt
		_leader_row(v, key, ("" if amt >= 0 else "-") + GameState.format_rp(absi(amt)), GREEN if amt >= 0 else RED, 16)
	_dashes(v)
	var tr := HBoxContainer.new()
	v.add_child(tr)
	var verdict := "UNTUNG BERSIH" if net > 0 else ("RUGI BERSIH" if net < 0 else "IMPAS")
	var vcol := GREEN if net > 0 else (RED if net < 0 else INK_SUB)
	var tl := _label(tr, verdict, 20, INK, true, true)
	tl.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	_spacer(tr)
	_label(tr, ("-" if net < 0 else "") + GameState.format_rp(absi(net)), 28, vcol, true, true)
	# Stempel
	var sc := CenterContainer.new()
	sc.custom_minimum_size.y = 70
	v.add_child(sc)
	var holder := Control.new()
	holder.custom_minimum_size = Vector2(220, 70)
	sc.add_child(holder)
	var stamp := PanelContainer.new()
	stamp.add_theme_stylebox_override("panel", _sb(Color(0, 0, 0, 0), 8, 8, 4, vcol))
	holder.add_child(stamp)
	_label(stamp, "UNTUNG" if net > 0 else ("RUGI" if net < 0 else "IMPAS"), 34, vcol, true, true)
	var ssz := stamp.get_combined_minimum_size()
	stamp.size = ssz
	stamp.position = (holder.custom_minimum_size - ssz) / 2.0
	stamp.pivot_offset = ssz / 2.0
	stamp.rotation = -0.14
	# Barcode
	var bc := CenterContainer.new()
	v.add_child(bc)
	var bars := ColorRect.new()
	bars.color = Color(0, 0, 0, 0)
	bars.custom_minimum_size = Vector2(250, 44)
	bars.draw.connect(_draw_barcode.bind(bars))
	bc.add_child(bars)
	var foot := _label(v, "No. %04d · Terima kasih sudah berjuang hari ini!" % GameState.day, 12, INK_SUB)
	foot.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	# Pinggiran bergerigi
	var zig := Control.new()
	zig.custom_minimum_size.y = 12
	zig.draw.connect(_draw_zigzag.bind(zig, paper_col))
	receipt_box.add_child(zig)


func _draw_barcode(c: Control) -> void:
	var rng := RandomNumberGenerator.new()
	rng.seed = GameState.day * 7919
	var x := 0.0
	while x < c.size.x:
		var w := float(rng.randi_range(1, 4))
		if rng.randf() > 0.35:
			c.draw_rect(Rect2(x, 0, w, c.size.y), INK)
		x += w + 1.0


func _draw_zigzag(c: Control, col: Color) -> void:
	var pts := PackedVector2Array([Vector2(0, 0)])
	var step := 12.0
	var x := 0.0
	while x < c.size.x:
		pts.append(Vector2(minf(x + step / 2.0, c.size.x), c.size.y))
		pts.append(Vector2(minf(x + step, c.size.x), 0))
		x += step
	c.draw_colored_polygon(pts, col)


func _build_summary() -> void:
	var v := summary_box
	_label(v, "HARI SELESAI", 40, INK, true, true)
	_label(v, "Hari %d · %s · begini hasil hari ini" % [GameState.day, GameState.day_name()], 16, INK_SUB)
	var ds := GameState.day_stats
	var tiles := HBoxContainer.new()
	tiles.add_theme_constant_override("separation", 10)
	v.add_child(tiles)
	_tile(tiles, "circle-check", "Orderan", str(ds["orders"]), GREEN)
	_tile(tiles, "x", "Batal", str(ds["cancels"]), INK)
	_tile(tiles, "star-filled", "Bintang 5", str(ds["perfect"]), GOLD)
	# Rata-rata bintang hari ini
	var r1 := _summary_row(v)
	_label(r1, "Rata-rata bintang", 17, INK, true)
	_spacer(r1)
	var avg := 0.0 if int(ds["orders"]) == 0 else float(ds["stars"]) / float(ds["orders"])
	for i in 5:
		_icon_rect(r1, "star-filled", 24, GOLD if avg >= i + 0.75 else Color("d6cdb8"))
	_label(r1, ("%.1f" % avg).replace(".", ","), 20, INK, true, true)
	# Reputasi
	var r2 := _summary_row(v)
	var rv := VBoxContainer.new()
	rv.add_theme_constant_override("separation", 0)
	r2.add_child(rv)
	_label(rv, "Reputasi", 14, INK_SUB)
	_label(rv, _reputation(GameState.avg_rating()), 19, INK, true, true)
	_spacer(r2)
	var trend := _label(r2, "Naik" if int(ds["orders"]) > 0 and avg >= 4.0 else "Tetap", 16, INK_SUB, true)
	trend.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	# Level
	var r3 := _summary_row(v)
	var badge := PanelContainer.new()
	badge.add_theme_stylebox_override("panel", _sb(Color("fff3d1"), 22, 0, 4, GOLD))
	badge.custom_minimum_size = Vector2(44, 44)
	r3.add_child(badge)
	var bn := _label(badge, str(GameState.level()), 20, INK, true, true)
	bn.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	bn.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	var lv := VBoxContainer.new()
	lv.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	lv.add_theme_constant_override("separation", 3)
	r3.add_child(lv)
	var lt := HBoxContainer.new()
	lv.add_child(lt)
	_label(lt, GameState.level_title(), 17, INK, true, true)
	_spacer(lt)
	_label(lt, "+%d XP" % int(ds["xp"]), 17, BLUE, true, true)
	var bar := _bar(lv, Color("dbe3ef"), BLUE, 9)
	bar.value = GameState.level_progress() * 100.0
	# Tips
	var r4 := _summary_row(v)
	var ic := _icon_rect(r4, "info-circle", 28, BLUE)
	ic.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	var tv := VBoxContainer.new()
	tv.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	tv.add_theme_constant_override("separation", 0)
	r4.add_child(tv)
	_label(tv, "Tips buat besok", 16, INK, true, true)
	var tip := _label(tv, TIPS[GameState.day % TIPS.size()], 14, INK_SUB)
	tip.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	# Saldo + tombol lanjut
	var bottom := HBoxContainer.new()
	v.add_child(bottom)
	var sv := VBoxContainer.new()
	sv.add_theme_constant_override("separation", 0)
	bottom.add_child(sv)
	_label(sv, "Saldo sekarang", 14, INK_SUB)
	_label(sv, GameState.format_rp(GameState.money), 30, INK, true, true)
	_spacer(bottom)
	var next := Button.new()
	next.text = "Hari Berikutnya"
	next.custom_minimum_size = Vector2(230, 58)
	next.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	next.add_theme_font_override("font", heavy_font)
	next.add_theme_font_size_override("font_size", 22)
	next.add_theme_stylebox_override("normal", _sb(YELLOW, 10, 10, 2, Color("c79a1e"), true))
	next.add_theme_stylebox_override("hover", _sb(YELLOW.lightened(0.1), 10, 10, 2, Color("c79a1e"), true))
	next.add_theme_stylebox_override("pressed", _sb(YELLOW.darkened(0.12), 10, 10, 2, Color("c79a1e")))
	next.pressed.connect(_on_sleep)
	bottom.add_child(next)


func _tile(parent: Node, icon_name: String, title: String, value: String, color: Color) -> void:
	var p := PanelContainer.new()
	p.add_theme_stylebox_override("panel", _sb(PAPER_DARK, 8, 12))
	p.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	parent.add_child(p)
	var v := VBoxContainer.new()
	v.add_theme_constant_override("separation", 0)
	p.add_child(v)
	var h := HBoxContainer.new()
	h.add_theme_constant_override("separation", 6)
	v.add_child(h)
	_icon_rect(h, icon_name, 18, color if color != INK else INK_SUB)
	_label(h, title, 14, INK_SUB, true)
	_label(v, value, 34, color, true, true)


func _summary_row(parent: Node) -> HBoxContainer:
	var p := PanelContainer.new()
	p.add_theme_stylebox_override("panel", _sb(PAPER_DARK, 8, 12))
	parent.add_child(p)
	var h := HBoxContainer.new()
	h.add_theme_constant_override("separation", 10)
	p.add_child(h)
	return h


func _leader_row(parent: Node, left: String, right: String, color: Color, px: int) -> void:
	var h := HBoxContainer.new()
	h.add_theme_constant_override("separation", 6)
	parent.add_child(h)
	_label(h, left, px, INK)
	var dots := _label(h, ".".repeat(200), px, Color("c9bea8"))
	dots.clip_text = true
	dots.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	dots.custom_minimum_size.x = 30
	_label(h, right, px, color, true)


func _dashes(parent: Node) -> void:
	var l := _label(parent, "- ".repeat(120), 14, Color("c9bea8"))
	l.clip_text = true
	l.custom_minimum_size.x = 50


func _on_sleep() -> void:
	rekap.visible = false
	sleep_pressed.emit()


# ---------- Mini-game warteg ----------

func _build_warteg() -> void:
	var data: Variant = JSON.parse_string(FileAccess.get_file_as_string("res://data/warteg_menu.json"))
	if data is Dictionary:
		wt_menu = data
	warteg_layer = Control.new()
	root.add_child(warteg_layer)
	warteg_layer.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	warteg_layer.visible = false
	var dim := ColorRect.new()
	dim.color = Color(0.08, 0.09, 0.13, 0.7)
	warteg_layer.add_child(dim)
	dim.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	var center := CenterContainer.new()
	warteg_layer.add_child(center)
	center.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	var board := PanelContainer.new()
	var bsb := _paper_sb(14, 20)
	bsb.shadow_size = 14
	board.add_theme_stylebox_override("panel", bsb)
	center.add_child(board)
	var v := VBoxContainer.new()
	v.add_theme_constant_override("separation", 14)
	board.add_child(v)

	# Kepala: nama warung + budget + target
	var head := HBoxContainer.new()
	head.add_theme_constant_override("separation", 14)
	v.add_child(head)
	var logo := PanelContainer.new()
	logo.add_theme_stylebox_override("panel", _sb(RED, 12, 10, 3, RED.darkened(0.3)))
	logo.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	head.add_child(logo)
	_icon_rect(logo, "chef-hat", 34, Color.WHITE)
	var hv := VBoxContainer.new()
	hv.add_theme_constant_override("separation", 0)
	head.add_child(hv)
	_label(hv, "WARTEG BAHARI", 30, INK, true, true)
	_label(hv, "Pilih nasi, lauk, dan sayur. Jangan sampai lewat budget!", 16, INK_SUB)
	_spacer(head)
	var goal_card := PanelContainer.new()
	goal_card.add_theme_stylebox_override("panel", _sb(PAPER_DARK, 10, 10, 2, PAPER_EDGE))
	goal_card.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	head.add_child(goal_card)
	var gv := VBoxContainer.new()
	gv.add_theme_constant_override("separation", 0)
	goal_card.add_child(gv)
	_label(gv, "TARGET ENERGI", 13, INK_SUB, true, true)
	wt_goal_label = _label(gv, "+25", 26, Color("c06a1c"), true, true)
	var budget_card := PanelContainer.new()
	budget_card.add_theme_stylebox_override("panel", _navy_sb(10, 10))
	budget_card.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	head.add_child(budget_card)
	var bv := VBoxContainer.new()
	bv.add_theme_constant_override("separation", 0)
	budget_card.add_child(bv)
	_label(bv, "BUDGET MAKAN", 13, Color("aab0c4"), true, true)
	wt_budget_label = _label(bv, "Rp 0", 26, YELLOW, true, true)

	var body := HBoxContainer.new()
	body.add_theme_constant_override("separation", 18)
	v.add_child(body)

	# Etalase
	var left := VBoxContainer.new()
	left.add_theme_constant_override("separation", 10)
	body.add_child(left)
	var tabs := HBoxContainer.new()
	tabs.add_theme_constant_override("separation", 8)
	left.add_child(tabs)
	for cat in wt_menu.get("categories", []):
		var tb := Button.new()
		tb.text = String(cat["name"])
		tb.custom_minimum_size = Vector2(120, 44)
		tb.add_theme_font_override("font", heavy_font)
		tb.add_theme_font_size_override("font_size", 18)
		tb.pressed.connect(_wt_show_cat.bind(String(cat["id"])))
		tabs.add_child(tb)
		wt_tabs[cat["id"]] = tb
	var glass := PanelContainer.new()
	glass.add_theme_stylebox_override("panel", _sb(Color("e9f2f2"), 12, 12, 3, Color("9fb8b8")))
	glass.custom_minimum_size = Vector2(668, 300)
	left.add_child(glass)
	wt_grid = GridContainer.new()
	wt_grid.columns = 4
	wt_grid.add_theme_constant_override("h_separation", 10)
	wt_grid.add_theme_constant_override("v_separation", 10)
	glass.add_child(wt_grid)
	var hint := _label(left, "Ketuk makanan buat ambil. Ketuk − di piring buat balikin.", 14, INK_SUB)
	hint.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER

	# Piring / struk
	var plate := PanelContainer.new()
	plate.add_theme_stylebox_override("panel", _sb(Color("fffdf8"), 10, 16, 2, PAPER_EDGE))
	plate.custom_minimum_size = Vector2(380, 0)
	body.add_child(plate)
	var pv := VBoxContainer.new()
	pv.add_theme_constant_override("separation", 6)
	plate.add_child(pv)
	var ph := HBoxContainer.new()
	pv.add_child(ph)
	_icon_rect(ph, "receipt", 22, INK)
	_label(ph, " PIRING KAMU", 18, INK, true, true)
	wt_plate_box = VBoxContainer.new()
	wt_plate_box.add_theme_constant_override("separation", 4)
	wt_plate_box.custom_minimum_size.y = 110
	wt_plate_box.size_flags_vertical = Control.SIZE_EXPAND_FILL
	pv.add_child(wt_plate_box)
	_dashes(pv)
	wt_total_label = _wt_sum_row(pv, "Total", 20, true)
	wt_left_label = _wt_sum_row(pv, "Sisa budget", 16, false)
	wt_gain_label = _wt_sum_row(pv, "Didapat", 16, false)
	_dashes(pv)
	wt_checks = VBoxContainer.new()
	wt_checks.add_theme_constant_override("separation", 2)
	pv.add_child(wt_checks)
	wt_comment = _label(pv, "", 15, Color("8a4b1c"), true)
	wt_comment.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	wt_comment.custom_minimum_size = Vector2(340, 40)
	var br := HBoxContainer.new()
	br.add_theme_constant_override("separation", 10)
	pv.add_child(br)
	var cancel := Button.new()
	cancel.text = "Gak jadi"
	cancel.custom_minimum_size = Vector2(120, 52)
	cancel.add_theme_font_override("font", bold_font)
	cancel.pressed.connect(_wt_cancel)
	br.add_child(cancel)
	wt_pay_button = Button.new()
	wt_pay_button.text = "Bayar"
	wt_pay_button.custom_minimum_size = Vector2(0, 52)
	wt_pay_button.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	wt_pay_button.add_theme_font_override("font", heavy_font)
	wt_pay_button.add_theme_font_size_override("font_size", 22)
	wt_pay_button.add_theme_stylebox_override("normal", _sb(YELLOW, 10, 10, 2, Color("c79a1e"), true))
	wt_pay_button.add_theme_stylebox_override("hover", _sb(YELLOW.lightened(0.1), 10, 10, 2, Color("c79a1e"), true))
	wt_pay_button.add_theme_stylebox_override("pressed", _sb(YELLOW.darkened(0.12), 10, 10, 2, Color("c79a1e")))
	wt_pay_button.pressed.connect(_wt_pay)
	br.add_child(wt_pay_button)


func _wt_sum_row(parent: Node, title: String, px: int, heavy: bool) -> Label:
	var h := HBoxContainer.new()
	parent.add_child(h)
	_label(h, title, px, INK, heavy, heavy)
	_spacer(h)
	return _label(h, "", px, INK, true, heavy)


## Buka warteg dengan budget dan target energi tertentu.
func open_warteg(budget: int, goal: int) -> void:
	phone_layer.visible = false
	hide_bubble()
	wt_budget = budget
	wt_goal = goal
	wt_plate = {}
	wt_soldout = []
	var items: Array = wt_menu.get("items", [])
	for i in 2:
		var it: Dictionary = items[randi() % items.size()]
		if String(it["cat"]) != "nasi" and int(it["price"]) > 0:
			wt_soldout.append(String(it["id"]))
	wt_budget_label.text = GameState.format_rp(budget)
	wt_goal_label.text = "+%d" % goal
	warteg_layer.visible = true
	_wt_show_cat("nasi")
	_wt_refresh()


func _wt_item(id: String) -> Dictionary:
	for it in wt_menu.get("items", []):
		if String(it["id"]) == id:
			return it
	return {}


func _wt_show_cat(cat: String) -> void:
	wt_cat = cat
	for key in wt_tabs:
		var tb: Button = wt_tabs[key]
		var on: bool = key == cat
		tb.add_theme_stylebox_override("normal", _sb(NAVY if on else Color("fffaf0"), 10, 8, 2, NAVY_EDGE if on else PAPER_EDGE))
		tb.add_theme_stylebox_override("hover", _sb(NAVY if on else Color("fff1d6"), 10, 8, 2, NAVY_EDGE if on else GOLD))
		_colorize(tb, Color.WHITE if on else INK)
	_wt_build_grid()


func _wt_build_grid() -> void:
	for c in wt_grid.get_children():
		(c as Control).visible = false
		c.queue_free()
	var cat_color := INK
	for cat in wt_menu.get("categories", []):
		if String(cat["id"]) == wt_cat:
			cat_color = Color(String(cat["color"]))
	for it in wt_menu.get("items", []):
		if String(it["cat"]) != wt_cat:
			continue
		var id := String(it["id"])
		var sold := id in wt_soldout
		var qty := int(wt_plate.get(id, 0))
		var b := Button.new()
		b.custom_minimum_size = Vector2(156, 136)
		b.disabled = sold
		var bg := Color("ffffff") if not sold else Color("e5e0d6")
		b.add_theme_stylebox_override("normal", _sb(bg, 12, 8, 3 if qty > 0 else 2, GOLD if qty > 0 else Color("cfd9d9")))
		b.add_theme_stylebox_override("hover", _sb(Color("fffaf0"), 12, 8, 3, GOLD))
		b.add_theme_stylebox_override("pressed", _sb(Color("fff1d6"), 12, 8, 3, GOLD))
		b.add_theme_stylebox_override("disabled", _sb(bg, 12, 8, 2, Color("cfc8ba")))
		b.pressed.connect(_wt_add.bind(id))
		wt_grid.add_child(b)
		var v := VBoxContainer.new()
		v.mouse_filter = Control.MOUSE_FILTER_IGNORE
		v.alignment = BoxContainer.ALIGNMENT_CENTER
		v.add_theme_constant_override("separation", 2)
		b.add_child(v)
		v.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
		var ic := CenterContainer.new()
		ic.mouse_filter = Control.MOUSE_FILTER_IGNORE
		v.add_child(ic)
		var circle := PanelContainer.new()
		circle.mouse_filter = Control.MOUSE_FILTER_IGNORE
		circle.add_theme_stylebox_override("panel", _sb(cat_color.lerp(Color.WHITE, 0.82), 24, 8))
		ic.add_child(circle)
		_icon_rect(circle, String(it["icon"]), 30, cat_color if not sold else Color("a8a091"))
		var n := _label(v, String(it["name"]), 16, INK if not sold else INK_SUB, true, true)
		n.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
		var price := int(it["price"])
		var pl := _label(v, "HABIS" if sold else ("Gratis" if price == 0 else GameState.format_rp(price)), 15, RED if sold else Color("1f6f3a"), true)
		pl.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
		var st := PackedStringArray()
		if int(it["energy"]) > 0:
			st.append("Energi +%d" % int(it["energy"]))
		if int(it["mental"]) > 0:
			st.append("Mental +%d" % int(it["mental"]))
		var sl := _label(v, " · ".join(st) if st.size() > 0 else "-", 12, INK_SUB)
		sl.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
		if qty > 0:
			var badge := PanelContainer.new()
			badge.mouse_filter = Control.MOUSE_FILTER_IGNORE
			badge.add_theme_stylebox_override("panel", _sb(YELLOW, 13, 0, 2, Color("c79a1e")))
			badge.custom_minimum_size = Vector2(28, 28)
			badge.position = Vector2(122, 6)
			b.add_child(badge)
			var bl := _label(badge, "%d" % qty, 15, INK, true, true)
			bl.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
			bl.vertical_alignment = VERTICAL_ALIGNMENT_CENTER


func _wt_add(id: String) -> void:
	var it := _wt_item(id)
	if it.is_empty() or id in wt_soldout:
		return
	var qty := int(wt_plate.get(id, 0))
	if qty >= int(it.get("max", 1)):
		wt_comment.text = "Mbak Warteg: \"%s-nya maksimal %d ya, Mas.\"" % [it["name"], int(it.get("max", 1))]
		return
	wt_plate[id] = qty + 1
	_wt_build_grid()
	_wt_refresh()


func _wt_remove(id: String) -> void:
	var qty := int(wt_plate.get(id, 0)) - 1
	if qty <= 0:
		wt_plate.erase(id)
	else:
		wt_plate[id] = qty
	_wt_build_grid()
	_wt_refresh()


## Hitung isi piring: [total, energi, mental, ada_nasi, ada_lauk, ada_sayur]
func _wt_totals() -> Array:
	var total := 0
	var energy := 0
	var mental := 0
	var cats := {}
	for id in wt_plate:
		var it := _wt_item(String(id))
		var q := int(wt_plate[id])
		total += int(it["price"]) * q
		energy += int(it["energy"]) * q
		mental += int(it["mental"]) * q
		cats[String(it["cat"])] = true
	return [total, energy, mental, cats.has("nasi"), cats.has("lauk"), cats.has("sayur")]


func _wt_refresh() -> void:
	for c in wt_plate_box.get_children():
		(c as Control).visible = false
		c.queue_free()
	if wt_plate.is_empty():
		_label(wt_plate_box, "Piring masih kosong.", 15, INK_SUB)
	for id in wt_plate:
		var it := _wt_item(String(id))
		var q := int(wt_plate[id])
		var h := HBoxContainer.new()
		h.add_theme_constant_override("separation", 6)
		wt_plate_box.add_child(h)
		var minus := _icon_button(h, "minus", 30, RED, Color("fbe3df"))
		minus.pressed.connect(_wt_remove.bind(String(id)))
		var nl := _label(h, "%s ×%d" % [it["name"], q] if q > 1 else String(it["name"]), 16, INK)
		nl.size_flags_vertical = Control.SIZE_SHRINK_CENTER
		_spacer(h)
		var pl := _label(h, GameState.format_rp(int(it["price"]) * q), 16, INK, true)
		pl.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	var t := _wt_totals()
	var total: int = t[0]
	var left := wt_budget - total
	wt_total_label.text = GameState.format_rp(total)
	wt_total_label.add_theme_color_override("font_color", RED if left < 0 else INK)
	wt_left_label.text = ("-" if left < 0 else "") + GameState.format_rp(absi(left))
	wt_left_label.add_theme_color_override("font_color", RED if left < 0 else GREEN)
	wt_gain_label.text = "Energi +%d · Mental +%d" % [t[1], t[2]]
	# Ceklis target
	for c in wt_checks.get_children():
		wt_checks.remove_child(c)
		c.queue_free()
	_wt_check("Ada nasi", t[3])
	_wt_check("Ada lauk", t[4])
	_wt_check("Energi minimal +%d" % wt_goal, int(t[1]) >= wt_goal)
	_wt_check("Tidak lewat budget", left >= 0 and total > 0)
	# Komentar Mbak Warteg
	var msg := "Mau makan apa, Mas? Silakan pilih."
	if not wt_plate.is_empty():
		if left < 0:
			msg = "Waduh, lewat %s dari budget, Mas." % GameState.format_rp(-left)
		elif not t[3]:
			msg = "Nggak pakai nasi, Mas? Nanti cepet laper lho."
		elif wt_plate.has("rendang"):
			msg = "Rendangnya baru mateng tadi pagi, enak banget!"
		elif t[3] and t[4] and t[5] and int(t[1]) >= wt_goal:
			msg = "Pas! Nasi, lauk, sayur lengkap. Sehat dompet, sehat badan."
		elif not t[4]:
			msg = "Lauknya apa, Mas? Telur balado masih anget."
		else:
			msg = "Mau tambah es teh atau kerupuk, Mas?"
	wt_comment.text = "Mbak Warteg: \"%s\"" % msg
	var can_pay := total > 0 or wt_plate.size() > 0
	wt_pay_button.disabled = not can_pay or left < 0 or total > GameState.money


func _wt_check(text: String, ok: bool) -> void:
	var h := HBoxContainer.new()
	h.add_theme_constant_override("separation", 6)
	wt_checks.add_child(h)
	_icon_rect(h, "square-check" if ok else "square", 18, GREEN if ok else Color("b8ad98"))
	_label(h, text, 14, INK if ok else INK_SUB, ok)


func _wt_pay() -> void:
	var t := _wt_totals()
	var total: int = t[0]
	if wt_budget - total < 0 or total > GameState.money:
		return
	var bonus := 0
	var notes := PackedStringArray()
	if t[3] and t[4] and t[5]:
		bonus += 3
		notes.append("menu lengkap")
	if int(t[1]) >= wt_goal and wt_budget - total >= 0:
		bonus += 3
		notes.append("kenyang sesuai target")
	if wt_budget - total >= 5000:
		notes.append("hemat %s" % GameState.format_rp(wt_budget - total))
	warteg_layer.visible = false
	warteg_paid.emit({
		"total": total,
		"energy": int(t[1]),
		"mental": int(t[2]) + bonus,
		"perfect": t[3] and t[4] and int(t[1]) >= wt_goal,
		"note": ", ".join(notes),
	})


func _wt_cancel() -> void:
	warteg_layer.visible = false


# ---------- Toko perlengkapan kamar ----------

func _build_shop() -> void:
	shop_layer = Control.new()
	root.add_child(shop_layer)
	shop_layer.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	shop_layer.visible = false
	var dim := ColorRect.new()
	dim.color = Color(0.08, 0.09, 0.13, 0.7)
	shop_layer.add_child(dim)
	dim.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	var center := CenterContainer.new()
	shop_layer.add_child(center)
	center.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	var board := PanelContainer.new()
	var bsb := _paper_sb(14, 20)
	bsb.shadow_size = 14
	board.add_theme_stylebox_override("panel", bsb)
	center.add_child(board)
	var v := VBoxContainer.new()
	v.add_theme_constant_override("separation", 14)
	board.add_child(v)
	var head := HBoxContainer.new()
	head.add_theme_constant_override("separation", 14)
	v.add_child(head)
	var logo := PanelContainer.new()
	logo.add_theme_stylebox_override("panel", _sb(Color("1d4ed8"), 12, 10, 3, Color("1e3a8a")))
	logo.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	head.add_child(logo)
	_icon_rect(logo, "building-store", 34, Color.WHITE)
	var hv := VBoxContainer.new()
	hv.add_theme_constant_override("separation", 0)
	head.add_child(hv)
	_label(hv, "TOKO PAK HAJI", 30, INK, true, true)
	_label(hv, "Perlengkapan kamar, listrik, dan bangunan. Ketuk barang buat beli.", 16, INK_SUB)
	_spacer(head)
	var money_card := PanelContainer.new()
	money_card.add_theme_stylebox_override("panel", _navy_sb(10, 10))
	money_card.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	head.add_child(money_card)
	var mv := VBoxContainer.new()
	mv.add_theme_constant_override("separation", 0)
	money_card.add_child(mv)
	_label(mv, "SALDO KAMU", 13, Color("aab0c4"), true, true)
	shop_money = _label(mv, "Rp 0", 26, YELLOW, true, true)

	var body := HBoxContainer.new()
	body.add_theme_constant_override("separation", 18)
	v.add_child(body)
	shop_grid = GridContainer.new()
	shop_grid.columns = 4
	shop_grid.add_theme_constant_override("h_separation", 10)
	shop_grid.add_theme_constant_override("v_separation", 10)
	body.add_child(shop_grid)
	var side := PanelContainer.new()
	side.add_theme_stylebox_override("panel", _sb(Color("fffdf8"), 10, 16, 2, PAPER_EDGE))
	side.custom_minimum_size = Vector2(360, 0)
	body.add_child(side)
	shop_side = VBoxContainer.new()
	shop_side.add_theme_constant_override("separation", 6)
	side.add_child(shop_side)
	var done := Button.new()
	done.text = "Selesai belanja"
	done.custom_minimum_size = Vector2(240, 52)
	done.size_flags_horizontal = Control.SIZE_SHRINK_END
	done.add_theme_font_override("font", heavy_font)
	done.add_theme_font_size_override("font_size", 20)
	done.add_theme_stylebox_override("normal", _sb(YELLOW, 10, 10, 2, Color("c79a1e"), true))
	done.add_theme_stylebox_override("hover", _sb(YELLOW.lightened(0.1), 10, 10, 2, Color("c79a1e"), true))
	done.add_theme_stylebox_override("pressed", _sb(YELLOW.darkened(0.12), 10, 10, 2, Color("c79a1e")))
	done.pressed.connect(close_shop)
	v.add_child(done)


func open_shop() -> void:
	phone_layer.visible = false
	hide_bubble()
	shop_layer.visible = true
	refresh_shop()


func close_shop() -> void:
	shop_layer.visible = false


func refresh_shop() -> void:
	if not shop_layer.visible:
		return
	shop_money.text = GameState.format_rp(GameState.money)
	var needed := {}
	for id in GameState.room_issues:
		needed[String(GameState.issues_info.get(id, {}).get("item", ""))] = true
	for c in shop_grid.get_children():
		(c as Control).visible = false
		c.queue_free()
	for it in GameState.shop_items:
		var id := String(it["id"])
		var price := int(it["price"])
		var is_decor: bool = it.get("decor", false)
		var owned_decor: bool = is_decor and GameState.decor.get(id, false)
		var have := int(GameState.inventory.get(id, 0))
		var need: bool = needed.has(id) and have == 0
		var b := Button.new()
		b.custom_minimum_size = Vector2(170, 168)
		b.disabled = owned_decor or GameState.money < price
		var border := RED if need else (GOLD if have > 0 else Color("e2d6bd"))
		b.add_theme_stylebox_override("normal", _sb(Color("ffffff"), 12, 8, 3 if need or have > 0 else 2, border))
		b.add_theme_stylebox_override("hover", _sb(Color("fffaf0"), 12, 8, 3, GOLD))
		b.add_theme_stylebox_override("pressed", _sb(Color("fff1d6"), 12, 8, 3, GOLD))
		b.add_theme_stylebox_override("disabled", _sb(Color("f1ece2"), 12, 8, 2, Color("d8cfbd")))
		b.pressed.connect(_on_shop_item.bind(id))
		shop_grid.add_child(b)
		var cv := VBoxContainer.new()
		cv.mouse_filter = Control.MOUSE_FILTER_IGNORE
		cv.alignment = BoxContainer.ALIGNMENT_CENTER
		cv.add_theme_constant_override("separation", 2)
		b.add_child(cv)
		cv.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
		var ic := CenterContainer.new()
		ic.mouse_filter = Control.MOUSE_FILTER_IGNORE
		cv.add_child(ic)
		var circle := PanelContainer.new()
		circle.mouse_filter = Control.MOUSE_FILTER_IGNORE
		circle.add_theme_stylebox_override("panel", _sb(Color("dbeafe"), 24, 8))
		ic.add_child(circle)
		_icon_rect(circle, String(it["icon"]), 30, Color("1d4ed8"))
		var n := _label(cv, String(it["name"]), 16, INK, true, true)
		n.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
		var pl := _label(cv, "Sudah dipasang" if owned_decor else GameState.format_rp(price), 15, INK_SUB if owned_decor else Color("1f6f3a"), true)
		pl.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
		var dl := _label(cv, String(it["desc"]), 12, RED if need else INK_SUB, need)
		dl.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
		dl.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
		dl.custom_minimum_size.x = 150
		if have > 0:
			var badge := PanelContainer.new()
			badge.mouse_filter = Control.MOUSE_FILTER_IGNORE
			badge.add_theme_stylebox_override("panel", _sb(YELLOW, 13, 0, 2, Color("c79a1e")))
			badge.custom_minimum_size = Vector2(28, 28)
			badge.position = Vector2(136, 6)
			b.add_child(badge)
			var bl := _label(badge, "%d" % have, 15, INK, true, true)
			bl.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
			bl.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
		elif need:
			var tag := PanelContainer.new()
			tag.mouse_filter = Control.MOUSE_FILTER_IGNORE
			tag.add_theme_stylebox_override("panel", _sb(RED, 6, 4))
			tag.position = Vector2(8, 8)
			b.add_child(tag)
			_label(tag, "DIBUTUHKAN", 11, Color.WHITE, true, true)
	# Panel kanan: masalah kamar + isi tas
	for c in shop_side.get_children():
		shop_side.remove_child(c)
		c.queue_free()
	var t1 := HBoxContainer.new()
	shop_side.add_child(t1)
	_icon_rect(t1, "tools", 22, INK)
	_label(t1, " MASALAH DI KAMAR", 18, INK, true, true)
	if GameState.room_issues.is_empty():
		_label(shop_side, "Kamar aman, gak ada yang rusak.", 15, GREEN, true)
	for id in GameState.room_issues:
		var info: Dictionary = GameState.issues_info.get(id, {})
		var item := GameState.shop_item(String(info.get("item", "")))
		var ok := int(GameState.inventory.get(String(info.get("item", "")), 0)) > 0
		var row := HBoxContainer.new()
		row.add_theme_constant_override("separation", 8)
		shop_side.add_child(row)
		_icon_rect(row, String(info.get("icon", "tools")), 22, RED)
		var rv := VBoxContainer.new()
		rv.add_theme_constant_override("separation", 0)
		rv.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		row.add_child(rv)
		_label(rv, String(info.get("name", id)), 16, INK, true, true)
		_label(rv, "Butuh: %s" % item.get("name", "?"), 13, INK_SUB)
		var chip := PanelContainer.new()
		chip.add_theme_stylebox_override("panel", _sb(GREEN if ok else Color("e5dccb"), 6, 4))
		chip.size_flags_vertical = Control.SIZE_SHRINK_CENTER
		row.add_child(chip)
		_label(chip, "Siap pasang" if ok else "Belum punya", 12, Color.WHITE if ok else INK_SUB, true)
	_dashes(shop_side)
	var t2 := HBoxContainer.new()
	shop_side.add_child(t2)
	_icon_rect(t2, "backpack", 22, INK)
	_label(t2, " TAS KAMU", 18, INK, true, true)
	var any := false
	for id in GameState.inventory:
		var q := int(GameState.inventory[id])
		if q <= 0:
			continue
		any = true
		var r := HBoxContainer.new()
		shop_side.add_child(r)
		_label(r, String(GameState.shop_item(String(id)).get("name", id)), 15, INK)
		_spacer(r)
		_label(r, "×%d" % q, 15, INK, true)
	if not any:
		_label(shop_side, "Masih kosong.", 15, INK_SUB)
	var tip := _label(shop_side, "Barang dipasang di kamar: dekati titik masalahnya, lalu tekan Aksi.", 13, INK_SUB)
	tip.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	tip.custom_minimum_size.x = 320


func _on_shop_item(id: String) -> void:
	shop_buy.emit(id)


# ---------- Game HP ----------

func open_hp_games() -> void:
	if is_instance_valid(hp_game):
		return
	phone_layer.visible = false
	hide_bubble()
	hp_game = HpGamesScript.new()
	root.add_child(hp_game)
	hp_game.finished.connect(func(id: String, sc: int) -> void: hp_game_finished.emit(id, sc))


# ---------- Bantuan ----------

func _label(parent: Node, text: String, font_px := 20, color := Color.WHITE, bold := false, heavy := false) -> Label:
	var l := Label.new()
	l.text = text
	l.add_theme_font_size_override("font_size", font_px)
	l.add_theme_color_override("font_color", color)
	if heavy:
		l.add_theme_font_override("font", heavy_font)
	elif bold:
		l.add_theme_font_override("font", bold_font)
	l.mouse_filter = Control.MOUSE_FILTER_IGNORE
	parent.add_child(l)
	return l


func _outline(l: Label) -> void:
	l.add_theme_color_override("font_outline_color", Color(0.08, 0.08, 0.12))
	l.add_theme_constant_override("outline_size", 8)


func _bar(parent: Node, bg: Color, fill: Color, h: int) -> ProgressBar:
	var bar := ProgressBar.new()
	bar.custom_minimum_size = Vector2(0, h)
	bar.show_percentage = false
	bar.max_value = 100
	bar.add_theme_stylebox_override("background", _sb(bg, h / 2, 0))
	bar.add_theme_stylebox_override("fill", _sb(fill, h / 2, 0))
	parent.add_child(bar)
	return bar


func _square_button(parent: Node, icon_name: String) -> Button:
	var b := Button.new()
	b.icon = _icon(icon_name)
	b.custom_minimum_size = Vector2(50, 50)
	b.icon_alignment = HORIZONTAL_ALIGNMENT_CENTER
	b.add_theme_constant_override("icon_max_width", 26)
	for stn in ["normal", "hover", "pressed"]:
		b.add_theme_stylebox_override(stn, _navy_sb(10, 4) if stn != "pressed" else _sb(NAVY.darkened(0.2), 10, 4))
	b.add_theme_stylebox_override("focus", StyleBoxEmpty.new())
	_colorize(b, Color("d9dceb"))
	parent.add_child(b)
	return b


func _paper_sb(radius := 12, margin := 12) -> StyleBoxFlat:
	return _sb(PAPER, radius, margin, 2, PAPER_EDGE, true)


func _navy_sb(radius := 10, margin := 10) -> StyleBoxFlat:
	return _sb(NAVY, radius, margin, 2, Color("3a4157"), true)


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


func _sb(color: Color, radius := 12, margin := 12, border := 0, border_color := Color.BLACK, shadow := false) -> StyleBoxFlat:
	var s := StyleBoxFlat.new()
	s.bg_color = color
	s.set_corner_radius_all(radius)
	s.set_content_margin_all(margin)
	s.anti_aliasing = true
	if border > 0:
		s.set_border_width_all(border)
		s.border_color = border_color
	if shadow:
		s.shadow_color = Color(0, 0, 0, 0.28)
		s.shadow_size = 6
		s.shadow_offset = Vector2(0, 3)
	return s


func _make_theme() -> Theme:
	var t := Theme.new()
	t.default_font = font_mid
	t.default_font_size = 20
	t.set_stylebox("panel", "PanelContainer", _paper_sb())
	t.set_stylebox("normal", "Button", _sb(Color("fffaf0"), 10, 12, 2, PAPER_EDGE))
	t.set_stylebox("hover", "Button", _sb(Color("fff1d6"), 10, 12, 2, GOLD))
	t.set_stylebox("pressed", "Button", _sb(Color("f5dfa8"), 10, 12, 2, GOLD))
	t.set_stylebox("disabled", "Button", _sb(Color("e5dccb"), 10, 12, 2, Color("cbbfa8")))
	t.set_stylebox("focus", "Button", StyleBoxEmpty.new())
	for fc in ["font_color", "font_hover_color", "font_pressed_color", "font_focus_color"]:
		t.set_color(fc, "Button", INK)
	t.set_color("font_disabled_color", "Button", Color("8a8178"))
	t.set_stylebox("panel", "ScrollContainer", StyleBoxEmpty.new())
	return t
