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

var flags := {}
var day_log: Array = []   # [[label, jumlah], ...]
var day_start := {}


func _ready() -> void:
	_snapshot()


func _process(delta: float) -> void:
	if paused or day_over:
		return
	minutes += delta * MINUTES_PER_SECOND
	energy = maxf(0.0, energy - delta * 0.04)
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
	energy = minf(100.0, energy + 60.0)
	mental = minf(100.0, mental + 5.0)
	day_log.clear()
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
