extends Node3D
## Area 2: kamar kos. Tembok depan dibuat pendek biar kamera bisa lihat ke dalam.
## Masalah kamar (lampu mati, bocor, nyamuk, dll) digambar dari GameState.room_issues.

const B = preload("res://scripts/build.gd")
const LAMP_POS := Vector3(0.5, 2.35, -0.5)

var bg_color := Color("3a302a")
var place_name := "Kamar kos · sempit, tapi rumah sendiri"
var cam_size := 8.0
var light_factor := 1.0   # dibaca Main: kamar gelap kalau lampu mati

var lamp_light: OmniLight3D
var bulb_mat: StandardMaterial3D
var issues_node: Node3D
var drops: Array = []
var bugs: Array = []
var _flicker := 0.0
var _t := 0.0


func _ready() -> void:
	B.box(self, Vector3(9, 0.2, 7), Vector3(0, -0.1, 0), Color("c9a97e"))
	B.box(self, Vector3(3, 0.03, 2), Vector3(0.5, 0.015, 0.5), Color("b5523b"), false)

	# Tembok belakang & kiri tinggi, depan & kanan pendek
	B.box(self, Vector3(9, 3, 0.2), Vector3(0, 1.5, -3.6), Color("e9dcc6"))
	B.box(self, Vector3(0.2, 3, 7), Vector3(-4.6, 1.5, 0), Color("ddcfb6"))
	B.box(self, Vector3(9, 0.5, 0.2), Vector3(0, 0.25, 3.6), Color("e9dcc6"))
	B.box(self, Vector3(0.2, 0.5, 7), Vector3(4.6, 0.25, 0), Color("ddcfb6"))
	B.wall(self, Vector3(9, 4, 0.2), Vector3(0, 2, 3.6))
	B.wall(self, Vector3(0.2, 4, 7), Vector3(4.6, 2, 0))
	B.box(self, Vector3(1.6, 1.0, 0.05), Vector3(-1, 1.8, -3.48), Color("cfe3ea"), false)

	# Perabot
	B.box(self, Vector3(2.2, 0.5, 3.2), Vector3(-3.2, 0.25, -1.6), Color("6d83b5"), true, "kasur", Vector3(-1.6, 0, -1.2), "Tidur")
	B.box(self, Vector3(1.6, 0.2, 0.8), Vector3(-3.2, 0.6, -2.8), Color("f4efe6"), false)
	B.box(self, Vector3(1.6, 2.4, 0.8), Vector3(3.2, 1.2, -3.0), Color("7a4a35"))
	# Meja dengan HP: tempat main game
	B.box(self, Vector3(1.6, 0.8, 0.9), Vector3(0.6, 0.4, -3.0), Color("a0714c"), true, "game_hp", Vector3(0.6, 0, -2.0), "Main game HP")
	B.box(self, Vector3(0.22, 0.03, 0.42), Vector3(0.6, 0.82, -2.9), Color("1d2433"), false)
	B.box(self, Vector3(0.18, 0.031, 0.36), Vector3(0.6, 0.83, -2.9), Color("5aa9ff"), false)
	B.label(self, "Game", Vector3(0.6, 1.5, -2.9), 36, Color("dbeafe"))

	# Saklar dan colokan di tembok kiri
	B.box(self, Vector3(0.05, 0.3, 0.2), Vector3(-4.48, 1.3, 1.2), Color("f4f4f4"), false)
	B.box(self, Vector3(0.05, 0.22, 0.3), Vector3(-4.48, 0.4, 2.6), Color("f4f4f4"), false)

	# Lampu gantung
	B.cylinder(self, 0.02, 0.6, LAMP_POS + Vector3(0, 0.45, 0), Color("333333"))
	var bulb := MeshInstance3D.new()
	var sm := SphereMesh.new()
	sm.radius = 0.16
	sm.height = 0.32
	bulb_mat = StandardMaterial3D.new()
	bulb_mat.albedo_color = Color("fff3c4")
	bulb_mat.emission_enabled = true
	bulb_mat.emission = Color("ffd98a")
	sm.material = bulb_mat
	bulb.mesh = sm
	bulb.position = LAMP_POS
	add_child(bulb)
	lamp_light = OmniLight3D.new()
	lamp_light.position = LAMP_POS + Vector3(0, -0.2, 0)
	lamp_light.light_color = Color("ffd9a0")
	lamp_light.light_energy = 1.4
	lamp_light.omni_range = 7.0
	add_child(lamp_light)

	# Dekorasi yang sudah dibeli
	if GameState.decor.get("poster", false):
		B.box(self, Vector3(1.0, 1.3, 0.04), Vector3(2.0, 1.7, -3.47), Color("2b5fa8"), false)
		B.box(self, Vector3(0.8, 0.5, 0.045), Vector3(2.0, 1.95, -3.46), Color("f2c14e"), false)
		B.box(self, Vector3(0.8, 0.3, 0.045), Vector3(2.0, 1.35, -3.46), Color("d94f3d"), false)
	if GameState.decor.get("bantal", false):
		B.box(self, Vector3(1.0, 0.25, 0.6), Vector3(-2.7, 0.65, -2.7), Color("f9a8d4"), false)

	# Pintu keluar
	B.box(self, Vector3(1.4, 0.06, 1.0), Vector3(3, 0.03, 3), Color("7a4a35"), false)
	_spot("pintu_kamar", Vector3(3, 0, 2.4), "Keluar kamar")
	B.label(self, "Keluar", Vector3(3, 1.2, 3), 44)

	B.spawn(self, "SpawnPintu", Vector3(3, 0, 1.8))
	B.spawn(self, "SpawnKasur", Vector3(-1.4, 0, -1.2))

	issues_node = Node3D.new()
	add_child(issues_node)
	refresh_issues()


## Titik interaksi tak terlihat (badannya disembunyikan di bawah lantai).
func _spot(id: String, approach: Vector3, prompt: String, parent: Node = self) -> void:
	B.box(parent, Vector3(0.5, 0.1, 0.5), Vector3(approach.x, -0.6, approach.z), Color.BLACK, true, id, approach, prompt)


## Gambar ulang semua masalah kamar sesuai GameState.room_issues.
func refresh_issues() -> void:
	for c in issues_node.get_children():
		issues_node.remove_child(c)
		c.queue_free()
	drops.clear()
	bugs.clear()
	var issues: Array = GameState.room_issues
	var info: Dictionary = GameState.issues_info

	var lamp_dead := "lampu_mati" in issues
	lamp_light.visible = not lamp_dead
	bulb_mat.emission_enabled = not lamp_dead
	bulb_mat.albedo_color = Color("6b6b6b") if lamp_dead else Color("fff3c4")
	light_factor = 0.4 if lamp_dead else 1.0

	for id in issues:
		var prompt := String(info.get(id, {}).get("prompt", "Perbaiki"))
		match id:
			"lampu_mati":
				_spot("issue:lampu_mati", Vector3(0.5, 0, 0.3), prompt, issues_node)
				_warn_label("LAMPU MATI", LAMP_POS + Vector3(0, 0.5, 0))
			"saklar_rusak":
				_spot("issue:saklar_rusak", Vector3(-3.8, 0, 1.2), prompt, issues_node)
				_warn_label("SAKLAR RUSAK", Vector3(-4.2, 2.0, 1.2))
			"bocor":
				_spot("issue:bocor", Vector3(2.2, 0, 1.0), prompt, issues_node)
				var puddle := B.cylinder(issues_node, 0.7, 0.02, Vector3(2.2, 0.02, 0.1), Color("6fa8dc"))
				puddle.scale = Vector3(1.0, 1.0, 0.7)
				B.box(issues_node, Vector3(0.9, 0.04, 0.9), Vector3(2.2, 3.02, 0.1), Color("6b5a45"), false)
				for i in 2:
					drops.append(B.sphere(issues_node, 0.06, Vector3(2.2, 3.0, 0.1), Color("9fd0ff")))
				_warn_label("BOCOR", Vector3(2.2, 3.4, 0.1))
			"nyamuk":
				_spot("issue:nyamuk", Vector3(-1.6, 0, 0.4), prompt, issues_node)
				for i in 6:
					bugs.append(B.sphere(issues_node, 0.04, Vector3(-3.2, 1.2, -1.6), Color("1b1b1b")))
				_warn_label("NYAMUK", Vector3(-3.2, 2.2, -1.2))
			"colokan_rusak":
				_spot("issue:colokan_rusak", Vector3(-3.8, 0, 2.6), prompt, issues_node)
				B.box(issues_node, Vector3(0.06, 0.1, 0.1), Vector3(-4.45, 0.4, 2.6), Color("e11d48"), false)
				_warn_label("COLOKAN RUSAK", Vector3(-4.2, 1.1, 2.6))
			"panas":
				_spot("issue:panas", Vector3(1.6, 0, -1.4), prompt, issues_node)
				_warn_label("GERAH!", Vector3(-2.6, 1.8, -1.6), Color("fdba74"))
	if GameState.decor.get("kipas", false):
		_fan()


func _fan() -> void:
	var f := Node3D.new()
	f.position = Vector3(-1.4, 0, -2.9)
	issues_node.add_child(f)
	B.cylinder(f, 0.04, 1.1, Vector3(0, 0.55, 0), Color("dddddd"))
	B.cylinder(f, 0.25, 0.08, Vector3(0, 0.04, 0), Color("dddddd"))
	var head := B.cylinder(f, 0.32, 0.12, Vector3(0, 1.2, 0.05), Color("7dd3fc"))
	head.rotation.x = PI / 2.0


func _warn_label(text: String, pos: Vector3, color := Color("fca5a5")) -> void:
	var l := B.label(issues_node, "! " + text, pos, 34, color)
	l.no_depth_test = true


func _process(delta: float) -> void:
	_t += delta
	# Lampu kedip-kedip kalau saklar rusak
	if "saklar_rusak" in GameState.room_issues and not "lampu_mati" in GameState.room_issues:
		_flicker -= delta
		if _flicker <= 0.0:
			lamp_light.visible = randf() < 0.55
			bulb_mat.emission_enabled = lamp_light.visible
			_flicker = randf_range(0.05, 0.4)
	# Tetesan air jatuh dari atap
	for i in drops.size():
		var d: Node3D = drops[i]
		var y := 3.0 - fmod(_t * 2.2 + i * 0.7, 1.4) / 1.4 * 3.0
		d.position = Vector3(2.2, y, 0.1)
	# Nyamuk berputar di atas kasur
	for i in bugs.size():
		var b: Node3D = bugs[i]
		var a := _t * (2.0 + i * 0.4) + i
		b.position = Vector3(-3.2 + cos(a) * (0.6 + i * 0.1), 1.0 + sin(_t * 3.0 + i) * 0.3, -1.4 + sin(a) * 0.7)
