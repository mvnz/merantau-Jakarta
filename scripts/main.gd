extends Node3D
## Scene induk. Hidup terus selama game jalan: pegang kamera, pemain, UI,
## dan ganti-ganti area di dalam node World.

const PlayerScript = preload("res://scripts/player.gd")
const UIScript = preload("res://scripts/ui.gd")
const AREAS := {
	"gang": preload("res://scripts/areas/gang.gd"),
	"kamar": preload("res://scripts/areas/kamar_kos.gd"),
}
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
	GameState.day_ended.connect(_on_day_ended)

	go_to("gang", "SpawnStart")
	ui.toast("Hari pertama di Jakarta. Semangat!")

	if "--smoke" in OS.get_cmdline_user_args():
		_smoke_test()


func _process(delta: float) -> void:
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
	_update_light()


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
	world.add_child(area)
	var bg: Variant = area.get("bg_color")
	if bg is Color:
		area_bg = bg
	var cs: Variant = area.get("cam_size")
	cam.size = float(cs) if cs != null else 11.0
	var spawn := area.get_node_or_null(spawn_name) as Node3D
	var pos := spawn.global_position if spawn else Vector3.ZERO
	player.stop()
	player.global_position = pos + Vector3(0, 0.05, 0)
	cam.global_position = player.global_position + CAM_OFFSET
	nearby = null


func interact(id: String) -> void:
	match id:
		"pintu_kos":
			go_to("kamar", "SpawnPintu")
		"pintu_kamar":
			go_to("gang", "SpawnPintuKos")
		"npc_bu_tini":
			open_dialog("bu_tini_santai" if GameState.flags.get("kos_lunas", false) else "bu_tini_tagih")
		_:
			if dialogs.has(id):
				open_dialog(id)


func open_dialog(key: String) -> void:
	if not dialogs.has(key):
		push_warning("Dialog tidak ditemukan: " + key)
		return
	ui.show_dialog(dialogs[key])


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
		ui.toast(String(fx["toast"]))
	if fx.has("time"):
		GameState.advance_time(float(fx["time"]))
	if fx.get("end_day", false):
		GameState.end_day_now()


func _on_day_ended() -> void:
	player.stop()
	ui.show_rekap()


func _on_sleep() -> void:
	GameState.sleep()
	go_to("kamar", "SpawnKasur")
	ui.toast("%s pagi. Hari baru, rezeki baru." % GameState.day_name())


## Cahaya ikut jam: terang siang, oranye sore, gelap malam.
func _update_light() -> void:
	var h := GameState.minutes / 60.0
	var dark := clampf((h - 17.0) / 3.0, 0.0, 1.0)
	sun.light_energy = lerpf(1.0, 0.25, dark)
	sun.light_color = Color(1, 1, 1).lerp(Color("ffb070"), clampf((h - 16.0) / 2.0, 0.0, 1.0) * (1.0 - dark * 0.5))
	env.background_color = area_bg.lerp(Color("1f2236"), dark * 0.85)
	env.ambient_light_energy = lerpf(0.55, 0.3, dark)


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
	ui._on_choice(dialogs["warteg"]["choices"][1])
	interact("pangkalan_ojol")
	ui._on_choice(dialogs["pangkalan_ojol"]["choices"][1])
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
	interact("kasur")
	ui._on_choice(dialogs["kasur"]["choices"][0])
	await get_tree().process_frame
	assert(ui.rekap.visible)
	ui._on_sleep()
	await get_tree().process_frame
	print("SMOKE OK day=%d money=%d" % [GameState.day, GameState.money])
	get_tree().quit()
