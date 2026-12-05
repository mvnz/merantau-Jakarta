extends Node3D
## Scene induk. Hidup terus selama game jalan: pegang kamera, pemain, UI,
## dan ganti-ganti area di dalam node World.

const PlayerScript = preload("res://scripts/player.gd")
const UIScript = preload("res://scripts/ui.gd")
const AREAS := {
	"gang": preload("res://scripts/areas/gang.gd"),
	"kamar": preload("res://scripts/areas/kamar_kos.gd"),
	"jalan": preload("res://scripts/areas/jalan_raya.gd"),
}
const RideScript = preload("res://scripts/areas/jalan_raya.gd")
const PASSENGERS := [["Rina", "db2777"], ["Pak Budi", "475569"], ["Mbak Sari", "c2781e"], ["Dimas", "2b5fa8"], ["Bu Ani", "9c3d6b"], ["Kevin", "7c3aed"]]
const CAM_OFFSET := Vector3(12, 14, 12)
const INTERACT_RANGE := 1.8
const DIALOG_FILE := "res://data/dialogs.json"

# Arah layar → arah dunia untuk kamera isometrik
var cam_forward := Vector3(-1, 0, -1).normalized()
var cam_right := Vector3(1, 0, -1).normalized()

var world: Node3D
var player: PlayerScript
var cam: Camera3D
var sun: DirectionalLight3D
var env: Environment
var ui: UIScript
var marker: MeshInstance3D
var dialogs: Dictionary = {}
var area_bg := Color("9fc7e0")
var nearby: Node = null
var riding := false
var current_order: Dictionary = {}
var last_dialog: Dictionary = {}
var cutscene := false
var fade: ColorRect
const BED_POS := Vector3(-3.2, 0.8, -0.6)   # posisi badan saat rebahan di kasur kamar


func _ready() -> void:
	_load_dialogs()

	env = Environment.new()
	env.background_mode = Environment.BG_COLOR
	env.ambient_light_source = Environment.AMBIENT_SOURCE_COLOR
	env.ambient_light_color = Color(1, 1, 1)
	env.ambient_light_energy = 0.55
	var we := WorldEnvironment.new()
	we.environment = env
	add_child(we)

	sun = DirectionalLight3D.new()
	sun.rotation_degrees = Vector3(-55, -35, 0)
	sun.shadow_enabled = true
	add_child(sun)

	world = Node3D.new()
	world.name = "World"
	add_child(world)

	player = PlayerScript.new()
	player.name = "Player"
	add_child(player)

	# Cincin penanda benda yang bisa diajak interaksi
	marker = MeshInstance3D.new()
	var tm := TorusMesh.new()
	tm.inner_radius = 0.45
	tm.outer_radius = 0.6
	var mm := StandardMaterial3D.new()
	mm.albedo_color = Color("f28c38")
	mm.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	tm.material = mm
	marker.mesh = tm
	marker.visible = false
	add_child(marker)

	cam = Camera3D.new()
	cam.projection = Camera3D.PROJECTION_ORTHOGONAL
	cam.size = 11.0
	cam.far = 200.0
	add_child(cam)
	cam.position = CAM_OFFSET
	cam.look_at(Vector3.ZERO)
	cam.current = true

	ui = UIScript.new()
	add_child(ui)
	ui.choice_chosen.connect(_on_choice)
	ui.sleep_pressed.connect(_on_sleep)
	ui.action_pressed.connect(_on_action)
	ui.warteg_paid.connect(_on_warteg_paid)
	ui.shop_buy.connect(_on_shop_buy)
	ui.hp_game_finished.connect(_on_hp_game_finished)
	GameState.day_ended.connect(_on_day_ended)

	# Layar hitam buat transisi tidur/bangun
	var fl := CanvasLayer.new()
	fl.layer = 30
	add_child(fl)
	fade = ColorRect.new()
	fade.color = Color(0.03, 0.03, 0.06, 0.0)
	fade.mouse_filter = Control.MOUSE_FILTER_IGNORE
	fl.add_child(fade)
	fade.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)

	go_to("gang", "SpawnStart")
	ui.toast("Hari pertama di Jakarta. Semangat!")

	if "--smoke" in OS.get_cmdline_user_args():
		_smoke_test()
	elif "--shots" in OS.get_cmdline_user_args():
		_screenshots()


func _process(delta: float) -> void:
	if cutscene:
		GameState.paused = true
		return
	_update_light()
	if riding:
		GameState.paused = false
		return
	var blocking := ui.is_blocking()
	GameState.paused = blocking

	# Gerak: joystick, atau tombol panah di komputer
	var v: Vector2 = ui.joystick.value
	var keys := Input.get_vector("ui_left", "ui_right", "ui_up", "ui_down")
	if keys.length() > v.length():
		v = keys
	player.move_dir = Vector3.ZERO if blocking else (cam_right * v.x - cam_forward * v.y)

	var target := player.global_position + CAM_OFFSET
	cam.global_position = cam.global_position.lerp(target, minf(1.0, delta * 6.0))

	_update_nearby()
	_update_bubble()


func _update_bubble() -> void:
	var best: Node3D = null
	var best_d := 6.0
	for n in get_tree().get_nodes_in_group("interactable"):
		var n3 := n as Node3D
		if n3 == null or not n3.has_meta("npc_name"):
			continue
		var d := n3.global_position.distance_to(player.global_position)
		if d < best_d:
			best = n3
			best_d = d
	if best == null or cam.is_position_behind(best.global_position):
		ui.hide_bubble()
		return
	var pos := cam.unproject_position(best.global_position + Vector3(0, 2.5, 0))
	ui.show_bubble(pos, String(best.get_meta("npc_name")), _greet(String(best.get_meta("interact"))))


func _greet(id: String) -> String:
	match id:
		"npc_bu_tini":
			return "Makasih udah bayar kos, Mas." if GameState.flags.get("kos_lunas", false) else "Mas, kos bulan ini jangan lupa ya."
		"pangkalan_ojol":
			return "Lagi rame orderan nih. Mau narik?"
		"warteg":
			return "Mampir, Mas! Sayur asemnya masih anget."
		"toko":
			return "Cari apa, Mas? Lampu, saklar, lem bocor, ada semua."
	return "Halo!"


func _update_nearby() -> void:
	var best: Node3D = null
	var best_d := INTERACT_RANGE
	for n in get_tree().get_nodes_in_group("interactable"):
		var n3 := n as Node3D
		if n3 == null or not n3.is_inside_tree():
			continue
		var p: Vector3 = n3.get_meta("approach", n3.global_position)
		var d := Vector2(p.x - player.global_position.x, p.z - player.global_position.z).length()
		if d < best_d:
			best = n3
			best_d = d
	nearby = best
	if best and not ui.is_blocking():
		ui.set_action(String(best.get_meta("prompt", "Lihat")))
		var p: Vector3 = best.get_meta("approach", best.global_position)
		marker.global_position = Vector3(p.x, 0.05, p.z)
		marker.visible = true
	else:
		ui.set_action("")
		marker.visible = false


func _on_action() -> void:
	if nearby:
		player.stop()
		interact(String(nearby.get_meta("interact")))


func go_to(area_id: String, spawn_name: String) -> void:
	for c in world.get_children():
		world.remove_child(c)
		c.queue_free()
	var area: Node3D = AREAS[area_id].new()
	area.name = area_id
	if area_id == "jalan":
		area.set("order", current_order)
	world.add_child(area)
	_set_riding(area.get("is_ride") == true)
	if riding:
		area.connect("ride_finished", _on_ride_finished)
		return
	var bg: Variant = area.get("bg_color")
	if bg is Color:
		area_bg = bg
	var cs: Variant = area.get("cam_size")
	cam.size = float(cs) if cs != null else 11.0
	var place: Variant = area.get("place_name")
	if place is String:
		ui.caption(place)
	var spawn := area.get_node_or_null(spawn_name) as Node3D
	var pos := spawn.global_position if spawn else Vector3.ZERO
	player.stop()
	player.global_position = pos + Vector3(0, 0.05, 0)
	cam.global_position = player.global_position + CAM_OFFSET
	nearby = null


func _set_riding(on: bool) -> void:
	riding = on
	ui.visible = not on
	player.visible = not on
	player.process_mode = Node.PROCESS_MODE_DISABLED if on else Node.PROCESS_MODE_INHERIT
	marker.visible = false
	if not on:
		cam.current = true


func interact(id: String) -> void:
	match id:
		"pintu_kos":
			go_to("kamar", "SpawnPintu")
		"pintu_kamar":
			go_to("gang", "SpawnPintuKos")
		"warteg":
			_open_warteg()
		"toko":
			ui.open_shop()
		"game_hp":
			_open_hp_games()
		"npc_bu_tini":
			open_dialog("bu_tini_santai" if GameState.flags.get("kos_lunas", false) else "bu_tini_tagih")
		_:
			if id.begins_with("issue:"):
				_try_fix(id.trim_prefix("issue:"))
			elif dialogs.has(id):
				open_dialog(id)


func open_dialog(key: String) -> void:
	if not dialogs.has(key):
		push_warning("Dialog tidak ditemukan: " + key)
		return
	show_dialog_dict(dialogs[key])


func show_dialog_dict(d: Dictionary) -> void:
	last_dialog = d
	ui.show_dialog(d)


func _on_choice(choice: Dictionary) -> void:
	apply_effects(choice.get("effects", {}))
	if choice.has("next"):
		open_dialog(String(choice["next"]))


func apply_effects(fx: Dictionary) -> void:
	if fx.has("money"):
		GameState.add_money(int(fx["money"]), String(fx.get("money_label", "Lain-lain")))
	for k in GameState.STATS:
		if fx.has(k):
			GameState.change(k, float(fx[k]))
	if fx.has("flag"):
		GameState.flags[String(fx["flag"])] = true
		GameState.stats_changed.emit()
	if fx.has("toast"):
		ui.notify(String(fx["toast"]), "ok")
	if fx.has("meal"):
		GameState.day_stats["meals"] = int(GameState.day_stats["meals"]) + 1
		GameState.stats_changed.emit()
	if fx.has("xp"):
		GameState.add_xp(int(fx["xp"]))
	if fx.has("time"):
		GameState.advance_time(float(fx["time"]))
	if fx.get("nap", false):
		_nap_sequence()
	if fx.get("end_day", false):
		GameState.end_day_now()
	match String(fx.get("action", "")):
		"ojol_order":
			_offer_order()
		"start_ride":
			call_deferred("go_to", "jalan", "")


# ---------- Warteg ----------

func _open_warteg() -> void:
	if GameState.money < 3000:
		show_dialog_dict({"name": "Mbak Warteg", "color": "d9824b",
			"text": "Duitnya kurang, Mas? Ya udah, minum air putih dulu sini, gratis.",
			"choices": [{"text": "Makasih, Mbak", "effects": {"mental": 2, "relasi": 1}}]})
		return
	var budget := mini(GameState.money, randi_range(15, 30) * 1000)
	ui.open_warteg(budget, randi_range(20, 30))


func _on_warteg_paid(r: Dictionary) -> void:
	var fx := {"energy": int(r["energy"]), "mental": int(r["mental"]), "time": 25, "meal": 1, "xp": 10 if r["perfect"] else 3}
	if int(r["total"]) > 0:
		fx["money"] = -int(r["total"])
		fx["money_label"] = "Makan warteg"
	var note := String(r["note"])
	fx["toast"] = "Kenyang! " + (note if note != "" else "Makasih, Mbak.")
	apply_effects(fx)


# ---------- Toko, perbaikan kamar, dan game HP ----------

func _on_shop_buy(id: String) -> void:
	var it := GameState.shop_item(id)
	if GameState.buy(id):
		ui.notify("Beli %s · %s" % [it.get("name", id), GameState.format_rp(int(it.get("price", 0)))], "ok")
		if it.get("decor", false):
			GameState.change("mental", 3)
			var area := world.get_child(0)
			if area.name == "kamar":
				go_to("kamar", "SpawnKasur")
	else:
		ui.notify("Duitnya kurang buat %s." % it.get("name", id), "warn")
	ui.refresh_shop()


func _try_fix(issue: String) -> void:
	var info: Dictionary = GameState.issues_info.get(issue, {})
	var item_id := String(info.get("item", ""))
	var item := GameState.shop_item(item_id)
	if int(GameState.inventory.get(item_id, 0)) <= 0:
		show_dialog_dict({
			"name": "Kamu", "color": "2b5fa8",
			"text": "%s. Butuh %s, harganya %s di Toko Pak Haji (gedung biru di ujung kiri gang)." % [
				info.get("desc", "Ada yang rusak"), item.get("name", "barang"), GameState.format_rp(int(item.get("price", 0)))],
			"choices": [{"text": "Oke, nanti beli", "effects": {}}],
		})
		return
	GameState.inventory[item_id] = int(GameState.inventory[item_id]) - 1
	GameState.room_issues.erase(issue)
	if issue == "panas":
		GameState.decor["kipas"] = true
	var area := world.get_child(0)
	if area.has_method("refresh_issues"):
		area.call("refresh_issues")
	apply_effects({"mental": 4, "time": 15, "xp": 15, "toast": String(info.get("fixed", "Beres!"))})


func _open_hp_games() -> void:
	if "colokan_rusak" in GameState.room_issues:
		show_dialog_dict({"name": "HP kamu", "color": "1d2433",
			"text": "Baterai tinggal 2%, colokan di kamar rusak jadi gak bisa ngecas. Ganti stop kontak dulu.",
			"choices": [{"text": "Yah...", "effects": {"mental": -1}}]})
		return
	ui.open_hp_games()


func _on_hp_game_finished(game_id: String, score: int) -> void:
	var gain := clampi(score / 3, 2, 10)
	if game_id == "kartu":
		gain = clampi(score / 8, 2, 10)
	apply_effects({"mental": gain, "energy": -2, "time": 20, "xp": 5})
	ui.notify("Main game seru! Mental +%d" % gain, "ok")


# ---------- Ojol ----------

func _offer_order() -> void:
	var idx := randi() % RideScript.PLACES.size()
	var who: Array = PASSENGERS[randi() % PASSENGERS.size()]
	var start := RideScript.START
	var dist := (RideScript.place_pos(idx) - start).length()
	var fare := 9000 + int(dist * 40.0 / 1000.0) * 1000
	current_order = {"dest_index": idx, "passenger": who[0], "color": who[1], "fare": fare}
	var place: String = RideScript.PLACES[idx][0]
	show_dialog_dict({
		"name": "Orderan masuk",
		"color": "16a34a",
		"text": "Jemput %s di pangkalan, antar ke %s. Jarak %.1f km, tarif %s." % [who[0], place, dist * 6.0 / 1000.0, GameState.format_rp(fare)],
		"choices": [
			{"text": "Terima orderan", "effects": {"action": "start_ride"}},
			{"text": "Tolak", "effects": {}},
		],
	})


func _on_ride_finished(result: Dictionary) -> void:
	call_deferred("_finish_ride", result)


func _finish_ride(result: Dictionary) -> void:
	go_to("gang", "SpawnPangkalan")
	if result.get("cancelled", false):
		GameState.day_stats["cancels"] = int(GameState.day_stats["cancels"]) + 1
		ui.notify("Orderan dibatalkan", "warn")
		show_dialog_dict({
			"name": "Bang Jali", "color": "2f7d6b",
			"text": "Lho, kok dibatalin? Penumpang kecewa, rating kamu turun dikit.",
			"choices": [{"text": "Maaf, Bang", "effects": {"mental": -3}}],
		})
		return
	var stars := int(result["stars"])
	GameState.add_rating(stars)
	GameState.add_xp(stars * 10)
	ui.notify("Orderan ke %s selesai · bintang %d" % [result["dest"], stars], "ok")
	var pay := int(result["fare"]) + int(result["tip"])
	var text := "Sampai di %s dalam %d detik! %s kasih rating %d dari 5." % [result["dest"], int(result["seconds"]), result["passenger"], stars]
	if int(result["tip"]) > 0:
		text += " Dapat tip %s." % GameState.format_rp(int(result["tip"]))
	if int(result["hits"]) > 0:
		text += " (Nabrak %d kali.)" % int(result["hits"])
	var fx := {"money": pay, "money_label": "Orderan ojol", "energy": -6, "mental": 3 if stars >= 4 else -3, "karier": 1}
	var again := fx.duplicate()
	again["action"] = "ojol_order"
	show_dialog_dict({
		"name": "Orderan selesai", "color": "16a34a", "text": text,
		"choices": [
			{"text": "Ambil orderan lagi", "effects": again},
			{"text": "Istirahat dulu", "effects": fx},
		],
	})


func _on_day_ended() -> void:
	_sleep_sequence()


func _on_sleep() -> void:
	_wake_sequence()


# ---------- Animasi tidur & bangun ----------

func _fade_to(alpha: float, secs: float) -> void:
	fade.mouse_filter = Control.MOUSE_FILTER_STOP
	var tw := create_tween()
	tw.tween_property(fade, "color:a", alpha, secs)
	await tw.finished
	if alpha <= 0.01:
		fade.mouse_filter = Control.MOUSE_FILTER_IGNORE


func _pause_secs(secs: float) -> void:
	await get_tree().create_timer(secs).timeout


## Taruh pemain rebahan di kasur (badan diputar, ditutup selimut).
func _lie_in_bed() -> Node3D:
	player.stop()
	player.process_mode = Node.PROCESS_MODE_DISABLED
	player.global_position = BED_POS
	player.visual.rotation = Vector3(-PI / 2.0, 0.0, 0.0)
	var blanket := MeshInstance3D.new()
	var bm := BoxMesh.new()
	bm.size = Vector3(1.9, 0.3, 2.0)
	var mat := StandardMaterial3D.new()
	mat.albedo_color = Color("e8b04a")
	bm.material = mat
	blanket.mesh = bm
	blanket.position = Vector3(-3.2, 1.0, -0.85)
	world.get_child(0).add_child(blanket)
	marker.visible = false
	return blanket


func _get_up(blanket: Node3D) -> void:
	if is_instance_valid(blanket):
		blanket.queue_free()
	var spawn := world.get_child(0).get_node_or_null("SpawnKasur") as Node3D
	var tw := create_tween().set_parallel(true)
	tw.tween_property(player.visual, "rotation:x", 0.0, 0.6).set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)
	if spawn:
		tw.tween_property(player, "global_position", spawn.global_position + Vector3(0, 0.05, 0), 0.6)
	await tw.finished
	player.process_mode = Node.PROCESS_MODE_INHERIT


## Huruf "Z" yang melayang naik dari kepala, terus berulang.
func _spawn_zzz() -> Node3D:
	var holder := Node3D.new()
	holder.position = BED_POS + Vector3(0.0, 0.6, -1.7)
	world.get_child(0).add_child(holder)
	for i in 3:
		var z := Label3D.new()
		z.text = "Z"
		z.font_size = 72 - i * 14
		z.outline_size = 12
		z.modulate = Color("dbeafe")
		z.outline_modulate = Color("1e3a8a")
		z.billboard = BaseMaterial3D.BILLBOARD_ENABLED
		z.pixel_size = 0.01
		z.no_depth_test = true
		holder.add_child(z)
		var tw := z.create_tween().set_loops()
		tw.tween_interval(i * 0.6)
		tw.tween_callback(_reset_z.bind(z))
		tw.tween_property(z, "position", Vector3(0.5, 1.6, 0.0), 1.8).set_trans(Tween.TRANS_SINE)
		tw.parallel().tween_property(z, "modulate:a", 0.0, 1.8).set_ease(Tween.EASE_IN)
		tw.tween_interval(maxf(0.0, 1.2 - i * 0.6))
	return holder


func _reset_z(z: Label3D) -> void:
	z.position = Vector3.ZERO
	z.modulate.a = 1.0


func _sleep_sequence() -> void:
	if cutscene:
		return
	cutscene = true
	ui.visible = false
	var in_kamar := not riding and world.get_child_count() > 0 and world.get_child(0).name == "kamar"
	if not in_kamar:
		# Kemalaman di luar: layar gelap, langsung pulang ke kamar
		await _fade_to(1.0, 0.6)
		if riding:
			_set_riding(false)
		go_to("kamar", "SpawnKasur")
		ui.visible = false
	var blanket := _lie_in_bed()
	var zzz := _spawn_zzz()
	cam.global_position = BED_POS + CAM_OFFSET
	# Lampu kamar meredup, kamera mendekat
	var tw := create_tween().set_parallel(true)
	tw.tween_property(cam, "size", 4.8, 2.5).set_trans(Tween.TRANS_SINE)
	tw.tween_property(sun, "light_energy", 0.12, 2.0)
	tw.tween_property(sun, "light_color", Color("8ea2ff"), 2.0)
	tw.tween_property(env, "ambient_light_energy", 0.18, 2.0)
	tw.tween_property(env, "background_color", Color("0f1222"), 2.0)
	if fade.color.a > 0.5:
		_fade_to(0.0, 0.6)
	await _pause_secs(3.2)
	await _fade_to(1.0, 0.9)
	zzz.queue_free()
	blanket.queue_free()
	ui.visible = true
	ui.show_rekap()
	await _fade_to(0.0, 0.4)
	cutscene = false


func _wake_sequence() -> void:
	cutscene = true
	ui.visible = false
	await _fade_to(1.0, 0.4)
	GameState.sleep()
	var new_issue := GameState.roll_room_issue()
	go_to("kamar", "SpawnKasur")
	ui.visible = false
	var blanket := _lie_in_bed()
	cam.size = 5.0
	cam.global_position = BED_POS + CAM_OFFSET
	_update_light()
	sun.light_color = Color("ffe2b0")
	await _fade_to(0.0, 0.8)
	await _pause_secs(0.7)
	await _get_up(blanket)
	var tw := create_tween()
	tw.tween_property(cam, "size", 8.0, 0.8).set_trans(Tween.TRANS_SINE)
	await tw.finished
	cutscene = false
	ui.visible = true
	var morning := "%s pagi. Hari baru, rezeki baru." % GameState.day_name()
	if GameState.wake_notes.size() > 0:
		morning = "%s pagi. Tidur kurang nyenyak: %s." % [GameState.day_name(), ", ".join(GameState.wake_notes)]
	ui.toast(morning)
	if new_issue != "":
		var info: Dictionary = GameState.issues_info.get(new_issue, {})
		var item := GameState.shop_item(String(info.get("item", "")))
		ui.notify("Waduh! %s. Beli %s di Toko Pak Haji." % [info.get("name", "Ada yang rusak"), item.get("name", "barangnya")], "warn")


## "Rebahan sebentar": animasi singkat tanpa ganti hari.
func _nap_sequence() -> void:
	if cutscene or world.get_child(0).name != "kamar":
		return
	cutscene = true
	ui.visible = false
	var blanket := _lie_in_bed()
	var zzz := _spawn_zzz()
	var tw := create_tween()
	tw.tween_property(cam, "size", 5.5, 0.8).set_trans(Tween.TRANS_SINE)
	await _pause_secs(2.2)
	zzz.queue_free()
	await _get_up(blanket)
	var tw2 := create_tween()
	tw2.tween_property(cam, "size", 8.0, 0.6)
	await tw2.finished
	cutscene = false
	ui.visible = true


## Cahaya ikut jam: terang siang, oranye sore, gelap malam.
func _update_light() -> void:
	var h := GameState.minutes / 60.0
	var dark := clampf((h - 17.0) / 3.0, 0.0, 1.0)
	var f := 1.0
	if world.get_child_count() > 0:
		var lf: Variant = world.get_child(0).get("light_factor")
		if lf != null:
			f = float(lf)
	sun.light_energy = lerpf(1.0, 0.25, dark) * f
	sun.light_color = Color(1, 1, 1).lerp(Color("ffb070"), clampf((h - 16.0) / 2.0, 0.0, 1.0) * (1.0 - dark * 0.5))
	env.background_color = area_bg.lerp(Color("1f2236"), dark * 0.85)
	env.ambient_light_energy = lerpf(0.55, 0.3, dark) * f


func _load_dialogs() -> void:
	var text := FileAccess.get_file_as_string(DIALOG_FILE)
	var data: Variant = JSON.parse_string(text)
	if data is Dictionary:
		dialogs = data
	else:
		push_error("Gagal membaca " + DIALOG_FILE)


## Dipakai GitHub Actions buat ngetes semua alur utama tanpa layar.
## Jalankan: godot --headless -- --smoke
func _smoke_test() -> void:
	for i in 5:
		await get_tree().process_frame
	interact("npc_bu_tini")
	ui._on_choice(dialogs["bu_tini_tagih"]["choices"][0])
	interact("npc_bu_tini")
	ui._on_choice(dialogs["bu_tini_santai"]["choices"][1])
	ui._on_choice(dialogs["bu_tini_info"]["choices"][0])
	interact("warteg")
	assert(ui.warteg_layer.visible)
	ui._wt_add("nasi")
	ui._wt_add("telur_balado")
	ui._wt_add("sayur_asem")
	ui._wt_show_cat("minum")
	ui._wt_remove("sayur_asem")
	ui._wt_add("sayur_asem")
	ui._wt_pay()
	assert(not ui.warteg_layer.visible and int(GameState.day_stats["meals"]) == 1)
	# Mini-game ojol: terima order, sampai tujuan, terima bayaran
	interact("pangkalan_ojol")
	ui._on_choice(dialogs["pangkalan_ojol"]["choices"][0])
	ui._on_choice(last_dialog["choices"][0])
	for i in 3:
		await get_tree().process_frame
	assert(riding and world.get_child(0).name == "jalan")
	for i in 20:
		await get_tree().physics_frame
	world.get_child(0).call("debug_arrive")
	for i in 10:
		await get_tree().physics_frame
	await get_tree().process_frame
	assert(not riding and world.get_child(0).name == "gang")
	assert(ui.dialog.visible)
	ui._on_choice(last_dialog["choices"][1])
	ui.toggle_phone()
	for app in ui.apps:
		ui.open_app(String(app[0]))
		await get_tree().process_frame
	for item in ui.nav_items:
		ui.open_app(String(item[0]))
		await get_tree().process_frame
	ui.toggle_phone()
	# Berdiri di depan kos: tombol aksi harus "Masuk kos"
	player.global_position = Vector3(-9, 0.05, -1.6)
	for i in 10:
		await get_tree().physics_frame
	_update_nearby()
	assert(nearby != null and String(nearby.get_meta("interact")) == "pintu_kos")
	_on_action()
	await get_tree().process_frame
	# Di kamar, dekat pintu: tombol aksi harus "Keluar kamar"
	player.global_position = Vector3(3, 0.05, 2.2)
	for i in 5:
		await get_tree().physics_frame
	_update_nearby()
	assert(nearby != null and String(nearby.get_meta("interact")) == "pintu_kamar")
	_on_action()
	await get_tree().process_frame
	assert(world.get_child(0).name == "gang")
	interact("pintu_kos")
	await get_tree().process_frame
	# Toko & perbaikan kamar
	GameState.room_issues = ["lampu_mati", "colokan_rusak"]
	(world.get_child(0) as Node).call("refresh_issues")
	interact("game_hp")
	assert(ui.dialog.visible)
	ui._on_choice(last_dialog["choices"][0])
	interact("issue:lampu_mati")
	assert(ui.dialog.visible)
	ui._on_choice(last_dialog["choices"][0])
	GameState.money += 200000
	interact("pintu_kamar")
	await get_tree().process_frame
	interact("toko")
	assert(ui.shop_layer.visible)
	ui._on_shop_item("lampu_led")
	ui._on_shop_item("stop_kontak")
	ui._on_shop_item("poster")
	assert(int(GameState.inventory.get("lampu_led", 0)) == 1 and GameState.decor.get("poster", false))
	ui.close_shop()
	interact("pintu_kos")
	await get_tree().process_frame
	interact("issue:lampu_mati")
	interact("issue:colokan_rusak")
	assert(GameState.room_issues.is_empty())
	# Game HP: main ketiganya sampai selesai
	interact("game_hp")
	assert(is_instance_valid(ui.hp_game))
	for g in ["gorengan", "kartu", "ojol"]:
		ui.hp_game.call("start_game", g)
		await _wait(20)
		ui.hp_game.set("time_left", 0.0)
		await _wait(3)
		assert(String(ui.hp_game.get("mode")) == "result")
	ui.hp_game.call("_on_back")
	await _wait(2)
	assert(not is_instance_valid(ui.hp_game))
	interact("kasur")
	ui._on_choice(dialogs["kasur"]["choices"][1])
	await _wait_until(func() -> bool: return not cutscene, 600)
	assert(player.process_mode == Node.PROCESS_MODE_INHERIT)
	interact("kasur")
	ui._on_choice(dialogs["kasur"]["choices"][0])
	await _wait(5)
	assert(cutscene and is_equal_approx(player.visual.rotation.x, -PI / 2.0))
	await _wait_until(func() -> bool: return ui.rekap.visible and not cutscene, 900)
	assert(ui.rekap.visible)
	ui._on_sleep()
	await _wait_until(func() -> bool: return not cutscene, 600)
	assert(not cutscene and ui.visible and absf(player.visual.rotation.x) < 0.01)
	print("SMOKE OK day=%d money=%d" % [GameState.day, GameState.money])
	get_tree().quit()


## Ambil screenshot UI buat dicek (dijalankan GitHub Actions pakai layar virtual).
func _screenshots() -> void:
	var dir := OS.get_environment("SHOT_DIR")
	if dir == "":
		dir = OS.get_user_data_dir()
	GameState.minutes = 15 * 60 + 20
	ui.set_speed(0.0)
	player.global_position = Vector3(-5.5, 0.05, -0.6)
	await _wait(40)
	_shot(dir, "1_hud")
	interact("npc_bu_tini")
	await _wait(10)
	_shot(dir, "2_dialog")
	ui._on_choice(dialogs["bu_tini_tagih"]["choices"][0])
	ui.open_warteg(25000, 25)
	ui._wt_add("nasi")
	ui._wt_add("ayam")
	ui._wt_add("sayur_asem")
	ui._wt_show_cat("lauk")
	await _wait(10)
	_shot(dir, "3b_warteg")
	ui._wt_pay()
	ui.toggle_phone()
	await _wait(10)
	_shot(dir, "3_hp")
	ui.toggle_phone()
	interact("pangkalan_ojol")
	ui._on_choice(dialogs["pangkalan_ojol"]["choices"][0])
	ui._on_choice(last_dialog["choices"][0])
	await _wait(60)
	_shot(dir, "4_ojol")
	world.get_child(0).call("debug_arrive")
	await _wait(10)
	ui._on_choice(last_dialog["choices"][1])
	GameState.money += 300000
	GameState.room_issues = ["lampu_mati", "bocor", "nyamuk"]
	interact("toko")
	await _wait(10)
	_shot(dir, "7_toko")
	ui.close_shop()
	GameState.room_issues = ["bocor", "nyamuk", "saklar_rusak"]
	go_to("kamar", "SpawnKasur")
	player.global_position = Vector3(1.0, 0.05, 1.2)
	await _wait(30)
	_shot(dir, "8_kamar_masalah")
	GameState.room_issues = []
	ui.open_hp_games()
	await _wait(10)
	_shot(dir, "9_game_hub")
	for g in ["gorengan", "kartu", "ojol"]:
		ui.hp_game.call("start_game", g)
		await _wait(45)
		_shot(dir, "10_game_" + g)
	ui.hp_game.call("show_hub")
	ui.hp_game.call("_on_back")
	await _wait(5)
	go_to("gang", "SpawnStart")
	GameState.end_day_now()
	await _wait_until(func() -> bool: return cutscene and fade.color.a < 0.05 and cam.size < 6.5, 600)
	_shot(dir, "6_tidur")
	await _wait_until(func() -> bool: return ui.rekap.visible and not cutscene, 900)
	await _wait(10)
	_shot(dir, "5_rekap")
	get_tree().quit()


func _wait_until(cond: Callable, max_frames: int) -> void:
	for i in max_frames:
		if cond.call():
			return
		await get_tree().process_frame


func _wait(frames: int) -> void:
	for i in frames:
		await get_tree().process_frame


func _shot(dir: String, shot_name: String) -> void:
	var img := get_viewport().get_texture().get_image()
	img.save_png(dir.path_join(shot_name + ".png"))
	print("shot ", shot_name)
