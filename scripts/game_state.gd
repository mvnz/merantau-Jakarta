extends Node
## Data global game: stat, waktu, duit, dan flag cerita.
## Semua scene membaca dari sini, jadi data aman waktu pindah area.

signal stats_changed
signal time_changed
signal day_ended

const DAY_START := 7 * 60        # 07:00
const DAY_END := 23 * 60         # 23:00, hari otomatis selesai
const MINUTES_PER_SECOND := 1.0  # 1 detik nyata = 1 menit di game
const STATS := ["energy", "mental", "relasi", "karier"]
const STAT_NAMES := {"energy": "Energi", "mental": "Mental", "relasi": "Relasi", "karier": "Karier"}
const DAY_NAMES := ["Senin", "Selasa", "Rabu", "Kamis", "Jumat", "Sabtu", "Minggu"]

var money: int = 1000000
var energy: float = 90.0
var mental: float = 70.0
var relasi: float = 10.0
var karier: float = 0.0

var day: int = 1
var minutes: float = DAY_START
var paused := false     # diatur Main saat HP, dialog, atau rekap terbuka
var day_over := false

var time_scale := 1.0    # 0 = jeda, 1 = normal, 2/4 = cepat
var flags := {}
var day_log: Array = []   # [[label, jumlah], ...]
var day_start := {}

# Statistik ojol & level
var xp: int = 0
var rating_sum: int = 0
var rating_count: int = 0
var day_stats := {"orders": 0, "cancels": 0, "perfect": 0, "stars": 0, "xp": 0, "meals": 0}

# Kamar: masalah, barang di tas, dan barang dekorasi
var issues_info: Dictionary = {}
var shop_items: Array = []
var room_issues: Array = []
var inventory := {}
var decor := {}
var highscores := {}
var wake_notes: PackedStringArray = []

const LEVEL_TITLES := ["Pendatang Baru", "Anak Kos", "Pejuang Recehan", "Driver Andalan", "Warga Jakarta", "Juragan Rantau", "Legenda Ibukota"]


func _ready() -> void:
	var data: Variant = JSON.parse_string(FileAccess.get_file_as_string("res://data/kamar.json"))
	if data is Dictionary:
		issues_info = data.get("issues", {})
		shop_items = data.get("shop", [])
	_snapshot()


func _process(delta: float) -> void:
	if paused or day_over or time_scale <= 0.0:
		return
	minutes += delta * MINUTES_PER_SECOND * time_scale
	energy = maxf(0.0, energy - delta * 0.04 * time_scale)
	time_changed.emit()
	if minutes >= DAY_END:
		end_day_now()


func add_money(amount: int, label: String) -> void:
	money += amount
	day_log.append([label, amount])
	stats_changed.emit()


func change(stat: String, amount: float) -> void:
	if not stat in STATS:
		return
	set(stat, clampf(float(get(stat)) + amount, 0.0, 100.0))
	stats_changed.emit()


func advance_time(mins: float) -> void:
	minutes += mins
	time_changed.emit()
	if minutes >= DAY_END:
		end_day_now()


func end_day_now() -> void:
	if day_over:
		return
	day_over = true
	day_ended.emit()


func sleep() -> void:
	day += 1
	minutes = DAY_START
	# Kualitas tidur dipengaruhi kondisi kamar
	wake_notes = PackedStringArray()
	var e_gain := 60.0
	var m_gain := 5.0
	if "nyamuk" in room_issues:
		e_gain -= 20.0
		wake_notes.append("digigit nyamuk semalaman")
	if "panas" in room_issues:
		e_gain -= 15.0
		wake_notes.append("kegerahan")
	if "bocor" in room_issues:
		m_gain -= 4.0
		wake_notes.append("kebangun gara-gara tetesan air")
	if "lampu_mati" in room_issues or "saklar_rusak" in room_issues:
		m_gain -= 3.0
	if decor.get("bantal", false):
		e_gain += 10.0
	if decor.get("poster", false):
		m_gain += 3.0
	energy = clampf(energy + e_gain, 0.0, 100.0)
	mental = clampf(mental + m_gain, 0.0, 100.0)
	day_log.clear()
	for k in day_stats:
		day_stats[k] = 0
	day_over = false
	_snapshot()
	stats_changed.emit()
	time_changed.emit()


func time_text() -> String:
	var m := int(minutes)
	return "%02d:%02d" % [(m / 60) % 24, m % 60]


func day_name() -> String:
	return DAY_NAMES[(day - 1) % 7]


func format_rp(n: int) -> String:
	var s := str(absi(n))
	var out := ""
	while s.length() > 3:
		out = "." + s.substr(s.length() - 3) + out
		s = s.substr(0, s.length() - 3)
	out = s + out
	return ("-Rp " if n < 0 else "Rp ") + out


func _snapshot() -> void:
	day_start = {"money": money}
	for s in STATS:
		day_start[s] = float(get(s))


func add_xp(amount: int) -> void:
	xp += amount
	day_stats["xp"] = int(day_stats["xp"]) + amount
	stats_changed.emit()


func add_rating(stars: int) -> void:
	rating_sum += stars
	rating_count += 1
	day_stats["orders"] = int(day_stats["orders"]) + 1
	day_stats["stars"] = int(day_stats["stars"]) + stars
	if stars == 5:
		day_stats["perfect"] = int(day_stats["perfect"]) + 1
	stats_changed.emit()


func level() -> int:
	return mini(1 + xp / 100, LEVEL_TITLES.size())


func level_title() -> String:
	return LEVEL_TITLES[level() - 1]


func level_progress() -> float:
	if level() >= LEVEL_TITLES.size():
		return 1.0
	return float(xp % 100) / 100.0


func avg_rating() -> float:
	return 0.0 if rating_count == 0 else float(rating_sum) / float(rating_count)


func day_progress() -> float:
	return clampf((minutes - DAY_START) / float(DAY_END - DAY_START), 0.0, 1.0)


func mood() -> Array:
	## [teks, warna] buat papan status di HUD
	if energy < 25.0:
		return ["CAPEK", Color("e0882f")]
	if mental < 30.0:
		return ["STRES", Color("c2412d")]
	if energy > 60.0 and mental > 55.0:
		return ["SEMANGAT", Color("3f9a4a")]
	return ["BIASA", Color("5b7fa8")]


## Pagi hari: kadang muncul masalah baru di kamar. Hari ke-2 pasti lampu mati.
func roll_room_issue() -> String:
	var pool: Array = []
	for id in issues_info:
		if not id in room_issues:
			pool.append(id)
	if pool.is_empty():
		return ""
	var pick := ""
	if day == 2 and "lampu_mati" in pool:
		pick = "lampu_mati"
	elif randf() < 0.5:
		pick = String(pool[randi() % pool.size()])
	if pick != "":
		room_issues.append(pick)
		stats_changed.emit()
	return pick


func shop_item(id: String) -> Dictionary:
	for it in shop_items:
		if String(it["id"]) == id:
			return it
	return {}


func buy(id: String) -> bool:
	var it := shop_item(id)
	if it.is_empty() or money < int(it["price"]):
		return false
	add_money(-int(it["price"]), "Belanja toko")
	if it.get("decor", false):
		decor[id] = true
	else:
		inventory[id] = int(inventory.get(id, 0)) + 1
	stats_changed.emit()
	return true
