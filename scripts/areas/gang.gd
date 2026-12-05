extends Node3D
## Area 1: gang depan Kos Bu Tini, warteg, dan pangkalan ojol.

const B = preload("res://scripts/build.gd")

var bg_color := Color("9fc7e0")
var place_name := "Gang Kos Bu Tini · Tebet, Jakarta Selatan"
var cam_size := 11.0


func _ready() -> void:
	# Tanah dan jalan
	B.box(self, Vector3(46, 0.2, 32), Vector3(0, -0.1, 1), Color("8db06a"))
	B.box(self, Vector3(46, 0.04, 5), Vector3(0, 0.02, 4), Color("5b5a57"), false)
	for x in range(-22, 23, 4):
		B.box(self, Vector3(2, 0.05, 0.2), Vector3(x, 0.03, 4), Color("e9e4d8"), false)
	B.box(self, Vector3(46, 0.04, 1.2), Vector3(0, 0.02, 0.9), Color("b9b3a6"), false)
	B.box(self, Vector3(46, 0.04, 1.2), Vector3(0, 0.02, 7.1), Color("b9b3a6"), false)

	# Kos Bu Tini (ketuk bangunannya buat masuk)
	B.box(self, Vector3(7, 4, 5), Vector3(-9, 2, -6), Color("e8a27c"), true, "pintu_kos", Vector3(-9, 0, -2.8), "Masuk kos")
	B.box(self, Vector3(7.6, 0.5, 5.6), Vector3(-9, 4.25, -6), Color("b5523b"), false)
	B.box(self, Vector3(1.2, 2.2, 0.1), Vector3(-9, 1.1, -3.45), Color("7a4a35"), false)
	B.box(self, Vector3(1.2, 1.0, 0.1), Vector3(-11, 2.2, -3.45), Color("cfe3ea"), false)
	B.box(self, Vector3(1.2, 1.0, 0.1), Vector3(-7, 2.2, -3.45), Color("cfe3ea"), false)
	B.label(self, "KOS BU TINI", Vector3(-9, 3.4, -3.3), 48, Color("fce9c8"))

	# Warteg Bahari
	B.box(self, Vector3(7, 3.2, 4), Vector3(5, 1.6, -6.5), Color("f2c14e"), true, "warteg", Vector3(5.5, 0, -3.8), "Makan di warteg")
	B.box(self, Vector3(7.4, 0.3, 1.4), Vector3(5, 3.0, -4.2), Color("2f7d6b"), false)
	B.box(self, Vector3(3, 1.0, 0.1), Vector3(5, 1.4, -4.45), Color("fff3cf"), false)
	B.label(self, "WARTEG BAHARI", Vector3(5, 3.7, -4.2), 48, Color("fff6da"))

	# Rumah-rumah tetangga
	# Toko Pak Haji (perlengkapan kamar)
	B.box(self, Vector3(6, 3.5, 5), Vector3(-18, 1.75, -6), Color("d9c7a3"), true, "toko", Vector3(-17, 0, -2.9), "Belanja di toko")
	B.box(self, Vector3(6.4, 0.4, 5.4), Vector3(-18, 3.7, -6), Color("8a5a3b"), false)
	B.box(self, Vector3(6.4, 0.25, 1.4), Vector3(-18, 2.9, -3.2), Color("1d4ed8"), false)
	B.box(self, Vector3(4.0, 1.6, 0.1), Vector3(-18, 1.3, -3.45), Color("cfe3ea"), false)
	B.box(self, Vector3(1.0, 0.5, 0.6), Vector3(-19.6, 0.25, -3.0), Color("e0b23a"), false)
	B.box(self, Vector3(0.8, 0.8, 0.6), Vector3(-16.5, 0.4, -3.0), Color("7a4a35"), false)
	B.label(self, "TOKO PAK HAJI", Vector3(-18, 3.6, -3.2), 48, Color("dbeafe"))
	B.box(self, Vector3(5, 3.0, 5), Vector3(15, 1.5, -6), Color("b7cfd9"))
	B.box(self, Vector3(5.4, 0.4, 5.4), Vector3(15, 3.2, -6), Color("5f6f7a"), false)
	B.box(self, Vector3(6, 3.0, 4), Vector3(-12, 1.5, 12), Color("e3d5b8"))
	B.box(self, Vector3(6, 3.0, 4), Vector3(18, 1.5, 12), Color("cdb4d6"))

	# Pangkalan ojol di seberang jalan
	B.box(self, Vector3(5, 0.2, 3), Vector3(8, 2.6, 10.5), Color("2f7d6b"), false)
	for px in [6.0, 10.0]:
		B.cylinder(self, 0.08, 2.6, Vector3(px, 1.3, 9.2), Color("444441"), true)
	B.box(self, Vector3(0.6, 0.8, 1.6), Vector3(6.8, 0.4, 10.8), Color("3e9a5a"))
	B.box(self, Vector3(0.6, 0.8, 1.6), Vector3(8.4, 0.4, 10.8), Color("3e9a5a"))
	B.label(self, "PANGKALAN OJOL", Vector3(8, 3.3, 10.5), 44, Color("dff5e8"))

	# NPC
	B.npc(self, Vector3(-5.5, 0, -2.5), "res://assets/characters/bu_tini.glb", Color("9c3d6b"), "Bu Tini", "npc_bu_tini", 0.0)
	B.npc(self, Vector3(10.6, 0, 9.4), "res://assets/characters/bang_jali.glb", Color("2f7d6b"), "Bang Jali", "pangkalan_ojol", PI)
	B.npc(self, Vector3(-20.0, 0, -2.6), "res://assets/characters/pak_haji.glb", Color("f4f4f4"), "Pak Haji", "toko", 0.0)
	B.npc(self, Vector3(3.2, 0, -3.6), "res://assets/characters/mbak_warteg.glb", Color("d9824b"), "Mbak Warteg", "warteg", 0.0)

	# Pohon
	for p in [Vector3(-2, 0, -5), Vector3(11, 0, -3.5), Vector3(-15, 0, -1.8), Vector3(0, 0, 11), Vector3(14, 0, 9.5), Vector3(-20, 0, 9)]:
		B.tree(self, p)

	# Batas area
	B.wall(self, Vector3(46, 4, 0.5), Vector3(0, 2, -9.5))
	B.wall(self, Vector3(46, 4, 0.5), Vector3(0, 2, 15))
	B.wall(self, Vector3(0.5, 4, 26), Vector3(-22.5, 2, 2.5))
	B.wall(self, Vector3(0.5, 4, 26), Vector3(22.5, 2, 2.5))

	B.spawn(self, "SpawnStart", Vector3(-9, 0, 1))
	B.spawn(self, "SpawnPintuKos", Vector3(-9, 0, -2.6))
	B.spawn(self, "SpawnPangkalan", Vector3(9.5, 0, 7.6))
