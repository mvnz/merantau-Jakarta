extends Node3D
## Area 2: kamar kos. Tembok depan dibuat pendek biar kamera bisa lihat ke dalam.

const B = preload("res://scripts/build.gd")

var bg_color := Color("3a302a")
var place_name := "Kamar kos · sempit, tapi rumah sendiri"
var cam_size := 8.0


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
	B.box(self, Vector3(1.6, 0.8, 0.9), Vector3(0.6, 0.4, -3.0), Color("a0714c"))
	B.box(self, Vector3(0.5, 0.3, 0.4), Vector3(0.6, 0.95, -3.0), Color("333333"), false)

	# Pintu keluar
	B.box(self, Vector3(1.4, 0.06, 1.0), Vector3(3, 0.03, 3), Color("7a4a35"), false)
	B.box(self, Vector3(1.4, 0.06, 1.0), Vector3(3, -0.5, 3), Color("7a4a35"), true, "pintu_kamar", Vector3(3, 0, 2.4), "Keluar kamar")
	B.label(self, "Keluar", Vector3(3, 1.2, 3), 44)

	B.spawn(self, "SpawnPintu", Vector3(3, 0, 1.8))
	B.spawn(self, "SpawnKasur", Vector3(-1.4, 0, -1.2))
