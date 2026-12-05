extends Node3D
## Area 3: jalan raya buat mini-game ojol.
## Pemain bawa motor dengan kamera di belakang (gaya game balap),
## bonceng penumpang dari pangkalan ke titik tujuan.

signal ride_finished(result: Dictionary)

const B = preload("res://scripts/build.gd")
const TouchButton = preload("res://scripts/touch_button.gd")

const BLOCK := 36.0
const ROAD := 12.0
const PITCH := BLOCK + ROAD
const GRID := 5
const MAX_SPEED := 17.0   # m/s
const ACCEL := 8.0
const BRAKE := 22.0
const DRAG := 3.0
const TURN := 1.9
const START := Vector3(PITCH * 2.0, 0.0, PITCH * 3.0)
const SIDES := {"n": Vector2(0, -1), "s": Vector2(0, 1), "e": Vector2(1, 0), "w": Vector2(-1, 0)}
const PLACES := [
	["Stasiun Tebet", 0, 0, "s"], ["Kantor Pos", 4, 1, "w"], ["Mal Kasablanka", 3, 4, "n"],
	["RS Tebet", 1, 2, "e"], ["Pasar Santa", 4, 4, "w"], ["Kampus Salemba", 0, 3, "e"],
	["Kopi Senja", 2, 1, "n"], ["Apartemen Kalibata", 1, 4, "s"],
]
const BUILDING_COLORS := ["d9c7a3", "b7cfd9", "e3d5b8", "cdb4d6", "e8a27c", "a9c5a0", "c9c3bb", "f2d49b", "9fb3c8"]

var is_ride := true
var bg_color := Color("9fc7e0")
var place_name := "Jalan raya · antar penumpang ke tujuan"
var order: Dictionary = {}

var bike: CharacterBody3D
var bike_visual: Node3D
var speed := 0.0
var heading := 0.0
var lean := 0.0
var cam: Camera3D
var arrow3d: Node3D
var dest_pos := Vector3.ZERO
var start_dist := 1.0
var elapsed := 0.0
var hits := 0
var hit_cooldown := 0.0
var finished := false
var cars: Array = []

var hud: CanvasLayer
var info_label: Label
var dist_label: Label
var timer_label: Label
var speed_label: Label
var hint_label: Label
var compass: TextureRect
var btn_left: TouchButton
var btn_right: TouchButton
var btn_gas: TouchButton
var btn_brake: TouchButton


static func place_pos(i: int) -> Vector3:
	var p: Array = PLACES[i]
	var c := Vector3((float(p[1]) + 0.5) * PITCH, 0.0, (float(p[2]) + 0.5) * PITCH)
	var s: Vector2 = SIDES[p[3]]
	return c + Vector3(s.x, 0.0, s.y) * (BLOCK / 2.0 + 2.5)


func _ready() -> void:
	_build_city()
	_build_traffic()
	_build_bike()
	_build_destination()
	_build_hud()
	cam = Camera3D.new()
	cam.fov = 65.0
	cam.far = 400.0
	add_child(cam)
	cam.current = true
	_update_camera(1.0)


# ---------- Kota ----------

func _build_city() -> void:
	var size := GRID * PITCH
	var mid := size / 2.0
	B.box(self, Vector3(size + 40, 0.2, size + 40), Vector3(mid, -0.1, mid), Color("5b5a57"))

	# Marka jalan putus-putus (MultiMesh biar ringan di HP)
	var dashes: Array[Transform3D] = []
	for k in GRID + 1:
		var line := k * PITCH
		var t := 3.0
		while t < size:
			dashes.append(Transform3D(Basis.IDENTITY, Vector3(line, 0.02, t)))
			dashes.append(Transform3D(Basis(Vector3.UP, PI / 2.0), Vector3(t, 0.02, line)))
			t += 6.0
	var mm := MultiMesh.new()
	mm.transform_format = MultiMesh.TRANSFORM_3D
	var dash := BoxMesh.new()
	dash.size = Vector3(0.25, 0.02, 2.5)
	dash.material = B.mat(Color("e9e4d8"))
	mm.mesh = dash
	mm.instance_count = dashes.size()
	for i in dashes.size():
		mm.set_instance_transform(i, dashes[i])
	var mmi := MultiMeshInstance3D.new()
	mmi.multimesh = mm
	add_child(mmi)

	var rng := RandomNumberGenerator.new()
	rng.seed = 2026
	for i in GRID:
		for j in GRID:
			var c := Vector3((i + 0.5) * PITCH, 0.0, (j + 0.5) * PITCH)
			var park := (i * 3 + j) % 5 == 2
			B.box(self, Vector3(BLOCK, 0.15, BLOCK), c + Vector3(0, 0.075, 0), Color("8db06a") if park else Color("b9b3a6"), false)
			if park:
				for t in 6:
					B.tree(self, c + Vector3(rng.randf_range(-13, 13), 0, rng.randf_range(-13, 13)))
				continue
			for ox in [-8.5, 8.5]:
				for oz in [-8.5, 8.5]:
					var h := rng.randf_range(6.0, 26.0)
					var col := Color(BUILDING_COLORS[rng.randi() % BUILDING_COLORS.size()])
					B.box(self, Vector3(14, h, 14), c + Vector3(ox, h / 2.0, oz), col)
					B.box(self, Vector3(14.4, 0.4, 14.4), c + Vector3(ox, h + 0.2, oz), col.darkened(0.25), false)
	# Batas kota
	B.wall(self, Vector3(size + 40, 6, 1), Vector3(mid, 3, -6))
	B.wall(self, Vector3(size + 40, 6, 1), Vector3(mid, 3, size + 6))
	B.wall(self, Vector3(1, 6, size + 40), Vector3(-6, 3, mid))
	B.wall(self, Vector3(1, 6, size + 40), Vector3(size + 6, 3, mid))


func _build_traffic() -> void:
	var colors := [Color("d94f3d"), Color("2b5fa8"), Color("f2f2f2"), Color("333333"), Color("e0b23a"), Color("6aa84f")]
	var lanes := [
		[Vector3(1, 0, 0), PITCH * 1.0 + 3.0], [Vector3(-1, 0, 0), PITCH * 1.0 - 3.0],
		[Vector3(1, 0, 0), PITCH * 4.0 + 3.0], [Vector3(0, 0, 1), PITCH * 1.0 - 3.0],
		[Vector3(0, 0, -1), PITCH * 3.0 + 3.0], [Vector3(0, 0, 1), PITCH * 4.0 - 3.0],
	]
	for n in lanes.size():
		var dir: Vector3 = lanes[n][0]
		var lane: float = lanes[n][1]
		var body := AnimatableBody3D.new()
		var cs := CollisionShape3D.new()
		var shape := BoxShape3D.new()
		shape.size = Vector3(1.9, 1.6, 4.0)
		cs.shape = shape
		cs.position.y = 0.8
		body.add_child(cs)
		B.box(body, Vector3(1.9, 0.9, 4.0), Vector3(0, 0.6, 0), colors[n], false)
		B.box(body, Vector3(1.7, 0.7, 2.2), Vector3(0, 1.35, 0.2), Color("2a3340"), false)
		var start := 30.0 + n * 37.0
		body.position = Vector3(start, 0, lane) if dir.x != 0.0 else Vector3(lane, 0, start)
		body.rotation.y = atan2(dir.x, dir.z)
		add_child(body)
		cars.append([body, dir, 7.0 + n * 0.8])


# ---------- Motor ----------

func _build_bike() -> void:
	bike = CharacterBody3D.new()
	bike.collision_layer = 2
	bike.collision_mask = 1
	var cs := CollisionShape3D.new()
	var shape := BoxShape3D.new()
	shape.size = Vector3(0.8, 1.2, 1.9)
	cs.shape = shape
	cs.position.y = 0.8
	bike.add_child(cs)
	bike_visual = Node3D.new()
	bike.add_child(bike_visual)
	var v := bike_visual
	B.box(v, Vector3(0.5, 0.5, 1.6), Vector3(0, 0.7, 0), Color("16a34a"), false)
	B.box(v, Vector3(0.46, 0.15, 0.9), Vector3(0, 1.02, 0.25), Color("222222"), false)
	B.box(v, Vector3(0.8, 0.08, 0.08), Vector3(0, 1.2, -0.62), Color("333333"), false)
	B.box(v, Vector3(0.3, 0.2, 0.1), Vector3(0, 0.95, -0.82), Color("fff3b0"), false)
	for z in [-0.75, 0.75]:
		var w := B.cylinder(v, 0.35, 0.18, Vector3(0, 0.35, z), Color("1b1b1b"))
		w.rotation.z = PI / 2.0
	# Driver (jaket hijau) dan penumpang
	_rider(v, Vector3(0, 1.5, 0.05), Color("16a34a"), Color("16a34a"))
	_rider(v, Vector3(0, 1.45, 0.6), Color(String(order.get("color", "c2781e"))), Color("f2f2f2"))
	bike.position = START + Vector3(3, 0.1, 0)
	add_child(bike)

	arrow3d = Node3D.new()
	var cone := MeshInstance3D.new()
	var cm := CylinderMesh.new()
	cm.top_radius = 0.0
	cm.bottom_radius = 0.45
	cm.height = 1.0
	var am := StandardMaterial3D.new()
	am.albedo_color = Color("f28c38")
	am.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	cm.material = am
	cone.mesh = cm
	cone.rotation.x = -PI / 2.0
	arrow3d.add_child(cone)
	add_child(arrow3d)


func _rider(parent: Node3D, pos: Vector3, jacket: Color, helmet: Color) -> void:
	var body := MeshInstance3D.new()
	var cap := CapsuleMesh.new()
	cap.radius = 0.24
	cap.height = 0.9
	cap.material = B.mat(jacket)
	body.mesh = cap
	body.position = pos
	parent.add_child(body)
	B.sphere(parent, 0.2, pos + Vector3(0, 0.55, 0), helmet)


# ---------- Tujuan ----------

func _build_destination() -> void:
	var idx := int(order.get("dest_index", 0))
	dest_pos = place_pos(idx)
	start_dist = maxf(1.0, (dest_pos - bike.position).length())
	var beacon := MeshInstance3D.new()
	var cm := CylinderMesh.new()
	cm.top_radius = 2.2
	cm.bottom_radius = 2.2
	cm.height = 40.0
	var bm := StandardMaterial3D.new()
	bm.albedo_color = Color(0.2, 0.9, 0.45, 0.3)
	bm.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	bm.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	bm.cull_mode = BaseMaterial3D.CULL_DISABLED
	cm.material = bm
	beacon.mesh = cm
	beacon.position = dest_pos + Vector3(0, 20, 0)
	add_child(beacon)
	var ring := MeshInstance3D.new()
	var tm := TorusMesh.new()
	tm.inner_radius = 2.4
	tm.outer_radius = 3.0
	var rm := StandardMaterial3D.new()
	rm.albedo_color = Color("22c55e")
	rm.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	tm.material = rm
	ring.mesh = tm
	ring.position = dest_pos + Vector3(0, 0.05, 0)
	add_child(ring)
	var l := B.label(self, String(PLACES[idx][0]), dest_pos + Vector3(0, 6, 0), 64, Color("dcfce7"))
	l.no_depth_test = true
	l.fixed_size = true
	l.pixel_size = 0.0025


# ---------- HUD ----------

func _build_hud() -> void:
	hud = CanvasLayer.new()
	hud.layer = 5
	add_child(hud)
	var root := Control.new()
	root.mouse_filter = Control.MOUSE_FILTER_IGNORE
	hud.add_child(root)
	root.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	var th := Theme.new()
	var f: Variant = load("res://assets/fonts/Barlow-700.woff2")
	if f is Font:
		th.default_font = f
	root.theme = th

	var top := PanelContainer.new()
	top.add_theme_stylebox_override("panel", _sb(Color("262b3b"), 12, 14))
	root.add_child(top)
	_anchor(top, 0.5, 0.0, 0, 18)
	var tv := VBoxContainer.new()
	tv.add_theme_constant_override("separation", 4)
	top.add_child(tv)
	info_label = _label(tv, "Antar %s ke %s" % [order.get("passenger", "penumpang"), PLACES[int(order.get("dest_index", 0))][0]], 20, Color.WHITE)
	info_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	var row := HBoxContainer.new()
	row.alignment = BoxContainer.ALIGNMENT_CENTER
	row.add_theme_constant_override("separation", 14)
	tv.add_child(row)
	compass = TextureRect.new()
	compass.texture = load("res://assets/icons/arrow-filled.svg")
	compass.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	compass.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
	compass.custom_minimum_size = Vector2(52, 52)
	compass.pivot_offset = Vector2(26, 26)
	compass.modulate = Color("f28c38")
	row.add_child(compass)
	dist_label = _label(row, "0 m", 30, Color.WHITE)
	dist_label.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	timer_label = _label(row, "00:00", 20, Color("d9d2c8"))
	timer_label.size_flags_vertical = Control.SIZE_SHRINK_CENTER

	var sp := PanelContainer.new()
	sp.add_theme_stylebox_override("panel", _sb(Color("262b3b"), 12, 14))
	root.add_child(sp)
	_anchor(sp, 0.0, 0.0, 20, 18)
	speed_label = _label(sp, "0 km/j", 30, Color.WHITE)

	var cancel := Button.new()
	cancel.text = "Batalkan"
	cancel.add_theme_font_size_override("font_size", 18)
	for st in ["normal", "hover", "pressed"]:
		cancel.add_theme_stylebox_override(st, _sb(Color(0.6, 0.15, 0.12, 0.9) if st != "pressed" else Color(0.45, 0.1, 0.08), 16, 12))
	cancel.add_theme_color_override("font_color", Color.WHITE)
	cancel.add_theme_color_override("font_hover_color", Color.WHITE)
	root.add_child(cancel)
	_anchor(cancel, 1.0, 0.0, -20, 18)
	cancel.pressed.connect(_cancel)

	hint_label = _label(root, "", 22, Color("fff1d6"))
	hint_label.add_theme_color_override("font_outline_color", Color(0, 0, 0))
	hint_label.add_theme_constant_override("outline_size", 8)
	_anchor(hint_label, 0.5, 1.0, 0, -40)

	var arrow := load("res://assets/icons/arrow-filled.svg") as Texture2D
	btn_left = _touch(root, Vector2(140, 140), 0.0, 1.0, Vector2(28, -28), arrow, -PI / 2.0, "")
	btn_right = _touch(root, Vector2(140, 140), 0.0, 1.0, Vector2(188, -28), arrow, PI / 2.0, "")
	btn_brake = _touch(root, Vector2(130, 130), 1.0, 1.0, Vector2(-208, -28), null, 0.0, "REM")
	btn_brake.color = Color(0.6, 0.15, 0.12, 0.6)
	btn_gas = _touch(root, Vector2(160, 160), 1.0, 1.0, Vector2(-28, -28), null, 0.0, "GAS")
	btn_gas.color = Color(0.1, 0.5, 0.25, 0.65)


func _touch(parent: Control, sz: Vector2, ax: float, ay: float, off: Vector2, icon: Texture2D, rot: float, text: String) -> TouchButton:
	var b := TouchButton.new()
	b.icon = icon
	b.icon_rotation = rot
	b.label_text = text
	b.custom_minimum_size = sz
	parent.add_child(b)
	_anchor(b, ax, ay, off.x, off.y)
	return b


# ---------- Loop ----------

func _physics_process(delta: float) -> void:
	for c in cars:
		var body: AnimatableBody3D = c[0]
		var dir: Vector3 = c[1]
		var p := body.position + dir * float(c[2]) * delta
		var size := GRID * PITCH
		if p.x > size + 4: p.x = -4.0
		if p.x < -4: p.x = size + 4.0
		if p.z > size + 4: p.z = -4.0
		if p.z < -4: p.z = size + 4.0
		body.position = p

	if finished:
		return
	elapsed += delta
	hit_cooldown = maxf(0.0, hit_cooldown - delta)

	var steer := 0.0
	if btn_left.pressed or Input.is_action_pressed("ui_left"):
		steer += 1.0
	if btn_right.pressed or Input.is_action_pressed("ui_right"):
		steer -= 1.0
	var gas := btn_gas.pressed or Input.is_action_pressed("ui_up")
	var brake := btn_brake.pressed or Input.is_action_pressed("ui_down")
	if gas:
		speed += ACCEL * delta
	elif brake:
		speed = speed - BRAKE * delta if speed > 0.0 else maxf(speed - 4.0 * delta, -3.0)
	else:
		speed = move_toward(speed, 0.0, DRAG * delta)
	speed = clampf(speed, -3.0, MAX_SPEED)

	var turn_factor := clampf(absf(speed) / 5.0, 0.0, 1.0)
	heading += steer * TURN * turn_factor * delta * (1.0 if speed >= 0.0 else -1.0)
	var fwd := Vector3(-sin(heading), 0.0, -cos(heading))
	bike.velocity = Vector3(fwd.x * speed, bike.velocity.y, fwd.z * speed)
	bike.velocity.y = -0.1 if bike.is_on_floor() else bike.velocity.y - 25.0 * delta
	bike.move_and_slide()
	bike.rotation.y = heading
	lean = lerpf(lean, steer * 0.35 * turn_factor, minf(1.0, delta * 6.0))
	bike_visual.rotation.z = lean

	for i in bike.get_slide_collision_count():
		var col := bike.get_slide_collision(i)
		if absf(col.get_normal().y) < 0.5 and absf(speed) > 5.0 and hit_cooldown <= 0.0:
			hits += 1
			speed *= 0.25
			hit_cooldown = 1.0
			_hint("Awas! Penumpang kaget.", Color("fca5a5"))

	_update_camera(delta)
	_update_guidance()


func _update_camera(delta: float) -> void:
	var fwd := Vector3(-sin(heading), 0.0, -cos(heading))
	var want := bike.global_position - fwd * 6.5 + Vector3.UP * 3.2
	cam.global_position = cam.global_position.lerp(want, minf(1.0, delta * 5.0))
	cam.look_at(bike.global_position + fwd * 5.0 + Vector3.UP * 1.2)
	cam.fov = 62.0 + absf(speed) * 0.8


func _update_guidance() -> void:
	var to := dest_pos - bike.global_position
	to.y = 0.0
	var d := to.length()
	dist_label.text = "%d m" % int(d)
	timer_label.text = "%02d:%02d" % [int(elapsed) / 60, int(elapsed) % 60]
	speed_label.text = "%d km/j" % int(absf(speed) * 3.6)
	var want := atan2(-to.x, -to.z)
	var rel := wrapf(want - heading, -PI, PI)
	compass.rotation = -rel
	arrow3d.global_position = bike.global_position + Vector3(0, 2.9, 0)
	if d > 0.5:
		arrow3d.look_at(arrow3d.global_position + to.normalized(), Vector3.UP)

	if d < 6.0:
		if absf(speed) < 4.0:
			_finish()
		elif hit_cooldown <= 0.0:
			_hint("Pelan-pelan, berhenti di lingkaran hijau", Color("fff1d6"))
	elif elapsed < 6.0:
		_hint("Ikuti panah oranye ke tiang hijau", Color("fff1d6"))
	elif hit_cooldown <= 0.0:
		hint_label.text = ""


func _hint(text: String, color: Color) -> void:
	hint_label.text = text
	hint_label.add_theme_color_override("font_color", color)


func _finish() -> void:
	if finished:
		return
	finished = true
	speed = 0.0
	var expected := start_dist / 9.0 + 8.0
	var stars := 5
	if elapsed > expected:
		stars -= 1
	if elapsed > expected * 1.6:
		stars -= 1
	stars -= mini(hits, 3)
	stars = clampi(stars, 1, 5)
	ride_finished.emit({
		"cancelled": false,
		"stars": stars,
		"hits": hits,
		"seconds": int(elapsed),
		"fare": int(order.get("fare", 15000)),
		"tip": 5000 if stars == 5 else 0,
		"passenger": String(order.get("passenger", "Penumpang")),
		"dest": String(PLACES[int(order.get("dest_index", 0))][0]),
	})


func _cancel() -> void:
	if finished:
		return
	finished = true
	ride_finished.emit({"cancelled": true})


## Dipakai tes otomatis: taruh motor langsung di tujuan.
func debug_arrive() -> void:
	bike.global_position = dest_pos + Vector3(0, 0.2, 0)
	speed = 0.0


# ---------- Bantuan ----------

func _label(parent: Node, text: String, font_px: int, color: Color) -> Label:
	var l := Label.new()
	l.text = text
	l.add_theme_font_size_override("font_size", font_px)
	l.add_theme_color_override("font_color", color)
	l.mouse_filter = Control.MOUSE_FILTER_IGNORE
	parent.add_child(l)
	return l


func _sb(color: Color, radius: int, margin: int) -> StyleBoxFlat:
	var s := StyleBoxFlat.new()
	s.bg_color = color
	s.set_corner_radius_all(radius)
	s.set_content_margin_all(margin)
	s.anti_aliasing = true
	s.set_border_width_all(2)
	s.border_color = Color("3a4157")
	s.shadow_color = Color(0, 0, 0, 0.28)
	s.shadow_size = 6
	s.shadow_offset = Vector2(0, 3)
	return s


func _anchor(c: Control, ax: float, ay: float, ox: float, oy: float) -> void:
	c.anchor_left = ax
	c.anchor_right = ax
	c.anchor_top = ay
	c.anchor_bottom = ay
	c.offset_left = ox
	c.offset_right = ox
	c.offset_top = oy
	c.offset_bottom = oy
	c.grow_horizontal = Control.GROW_DIRECTION_BEGIN if ax >= 1.0 else (Control.GROW_DIRECTION_BOTH if ax > 0.0 else Control.GROW_DIRECTION_END)
	c.grow_vertical = Control.GROW_DIRECTION_BEGIN if ay >= 1.0 else (Control.GROW_DIRECTION_BOTH if ay > 0.0 else Control.GROW_DIRECTION_END)
