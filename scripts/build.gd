extends RefCounted
## Fungsi bantu buat nyusun dunia 3D dari bentuk sederhana.
## Nanti tiap bentuk bisa diganti model Kenney tanpa ngubah logika game.


static func mat(color: Color) -> StandardMaterial3D:
	var m := StandardMaterial3D.new()
	m.albedo_color = color
	m.roughness = 0.9
	return m


## Kotak. collide = bisa ditabrak & diketuk. interact = id interaksi.
## approach = titik tempat pemain berdiri sebelum berinteraksi.
static func box(parent: Node, size: Vector3, pos: Vector3, color: Color, collide := true, interact := "", approach: Variant = null, prompt := "") -> Node3D:
	var mi := MeshInstance3D.new()
	var bm := BoxMesh.new()
	bm.size = size
	bm.material = mat(color)
	mi.mesh = bm
	if not collide:
		mi.position = pos
		parent.add_child(mi)
		return mi
	var body := StaticBody3D.new()
	body.position = pos
	var cs := CollisionShape3D.new()
	var shape := BoxShape3D.new()
	shape.size = size
	cs.shape = shape
	body.add_child(cs)
	body.add_child(mi)
	_set_interact(body, interact, approach, prompt)
	parent.add_child(body)
	return body


static func cylinder(parent: Node, radius: float, height: float, pos: Vector3, color: Color, collide := false) -> Node3D:
	var mi := MeshInstance3D.new()
	var cm := CylinderMesh.new()
	cm.top_radius = radius
	cm.bottom_radius = radius
	cm.height = height
	cm.material = mat(color)
	mi.mesh = cm
	if not collide:
		mi.position = pos
		parent.add_child(mi)
		return mi
	var body := StaticBody3D.new()
	body.position = pos
	var cs := CollisionShape3D.new()
	var shape := CylinderShape3D.new()
	shape.radius = radius
	shape.height = height
	cs.shape = shape
	body.add_child(cs)
	body.add_child(mi)
	parent.add_child(body)
	return body


static func sphere(parent: Node, radius: float, pos: Vector3, color: Color) -> Node3D:
	var mi := MeshInstance3D.new()
	var sm := SphereMesh.new()
	sm.radius = radius
	sm.height = radius * 2.0
	sm.material = mat(color)
	mi.mesh = sm
	mi.position = pos
	parent.add_child(mi)
	return mi


## Tembok tak terlihat buat batas area.
static func wall(parent: Node, size: Vector3, pos: Vector3) -> void:
	var body := StaticBody3D.new()
	body.position = pos
	var cs := CollisionShape3D.new()
	var shape := BoxShape3D.new()
	shape.size = size
	cs.shape = shape
	body.add_child(cs)
	parent.add_child(body)


static func label(parent: Node, text: String, pos: Vector3, font_size := 56, color := Color.WHITE) -> Label3D:
	var l := Label3D.new()
	l.text = text
	l.position = pos
	l.font_size = font_size
	l.outline_size = 14
	l.modulate = color
	l.outline_modulate = Color(0.1, 0.08, 0.07)
	l.billboard = BaseMaterial3D.BILLBOARD_ENABLED
	l.pixel_size = 0.01
	parent.add_child(l)
	return l


static func tree(parent: Node, pos: Vector3) -> void:
	cylinder(parent, 0.18, 1.6, pos + Vector3(0, 0.8, 0), Color("6b4a2e"), true)
	sphere(parent, 1.0, pos + Vector3(0, 2.1, 0), Color("4e7f3a"))


static func spawn(parent: Node, spawn_name: String, pos: Vector3) -> void:
	var m := Marker3D.new()
	m.name = spawn_name
	m.position = pos
	parent.add_child(m)


## NPC: badan yang bisa diketuk + model karakter + nama di atas kepala.
static func npc(parent: Node, pos: Vector3, model_path: String, color: Color, npc_name: String, interact: String, face_y := 0.0) -> Node3D:
	var body := StaticBody3D.new()
	body.position = pos
	var cs := CollisionShape3D.new()
	var shape := CapsuleShape3D.new()
	shape.radius = 0.4
	shape.height = 1.7
	cs.shape = shape
	cs.position.y = 0.85
	body.add_child(cs)
	var visual := character(model_path, color)
	visual.rotation.y = face_y
	body.add_child(visual)
	var anim := find_anim_player(visual)
	if anim:
		var idle := pick_anim(anim, ["idle"])
		if idle != "":
			anim.play(idle)
	label(body, npc_name, Vector3(0, 2.2, 0), 40)
	_set_interact(body, interact, pos + Vector3(sin(face_y), 0, cos(face_y)) * 1.3, "Ngobrol: " + npc_name)
	body.set_meta("npc_name", npc_name)
	parent.add_child(body)
	return body


## Model karakter. Kalau file Kenney (.glb) ada, pakai itu.
## Kalau belum ada, pakai kapsul berwarna sebagai pengganti.
static func character(model_path: String, color: Color) -> Node3D:
	var root := Node3D.new()
	if model_path != "" and ResourceLoader.exists(model_path):
		var scene: Variant = load(model_path)
		if scene is PackedScene:
			var model: Node3D = (scene as PackedScene).instantiate()
			root.add_child(model)
			fit_height(model, 1.7)
			return root
	var body := MeshInstance3D.new()
	var cap := CapsuleMesh.new()
	cap.radius = 0.35
	cap.height = 1.4
	cap.material = mat(color)
	body.mesh = cap
	body.position.y = 0.7
	root.add_child(body)
	var head := MeshInstance3D.new()
	var hm := SphereMesh.new()
	hm.radius = 0.25
	hm.height = 0.5
	hm.material = mat(Color("f3c9a0"))
	head.mesh = hm
	head.position.y = 1.6
	root.add_child(head)
	# "hidung" kecil biar kelihatan arah hadap
	var nose := MeshInstance3D.new()
	var nm := BoxMesh.new()
	nm.size = Vector3(0.12, 0.08, 0.12)
	nm.material = mat(Color("1b2a44"))
	nose.mesh = nm
	nose.position = Vector3(0, 1.62, 0.26)
	root.add_child(nose)
	return root


static func fit_height(model: Node3D, height: float) -> void:
	var have := false
	var box_all := AABB()
	for n in model.find_children("*", "MeshInstance3D", true, false):
		var mi := n as MeshInstance3D
		var a: AABB = _relative_xform(mi, model) * mi.get_aabb()
		if have:
			box_all = box_all.merge(a)
		else:
			box_all = a
			have = true
	if not have or box_all.size.y < 0.001:
		return
	var s := height / box_all.size.y
	model.scale = Vector3.ONE * s
	model.position.y = -box_all.position.y * s


static func find_anim_player(root: Node) -> AnimationPlayer:
	var found := root.find_children("*", "AnimationPlayer", true, false)
	if found.is_empty():
		return null
	return found[0] as AnimationPlayer


## Cari animasi yang namanya mengandung salah satu kata kunci, lalu buat looping.
static func pick_anim(anim: AnimationPlayer, keys: Array) -> String:
	for key in keys:
		for anim_name in anim.get_animation_list():
			if String(anim_name).to_lower().contains(key):
				var a := anim.get_animation(anim_name)
				if a:
					a.loop_mode = Animation.LOOP_LINEAR
				return anim_name
	return ""


static func _relative_xform(node: Node, root: Node) -> Transform3D:
	var t := Transform3D.IDENTITY
	var n: Node = node
	while n != null and n != root:
		if n is Node3D:
			t = (n as Node3D).transform * t
		n = n.get_parent()
	return t


## Benda yang bisa diajak interaksi masuk grup "interactable".
## Kalau pemain dekat titik approach, tombol aksi muncul dengan teks prompt.
static func _set_interact(body: Node, interact: String, approach: Variant, prompt := "") -> void:
	if interact == "":
		return
	body.set_meta("interact", interact)
	body.set_meta("prompt", prompt if prompt != "" else "Lihat")
	if approach != null:
		body.set_meta("approach", approach)
	body.add_to_group("interactable")
