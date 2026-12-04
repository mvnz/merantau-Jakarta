extends CharacterBody3D
## Karakter pemain: jalan ke titik yang diketuk (tap-to-move).

signal arrived(interact_id: String)

const B = preload("res://scripts/build.gd")
const MODEL_PATH := "res://assets/characters/player.glb"
const SPEED := 4.5

var target := Vector3.ZERO
var moving := false
var pending := ""
var stuck_time := 0.0
var visual: Node3D
var anim: AnimationPlayer
var walk_anim := ""
var idle_anim := ""


func _ready() -> void:
	collision_layer = 2
	collision_mask = 1
	var cs := CollisionShape3D.new()
	var cap := CapsuleShape3D.new()
	cap.radius = 0.35
	cap.height = 1.6
	cs.shape = cap
	cs.position.y = 0.8
	add_child(cs)
	visual = B.character(MODEL_PATH, Color("2b5fa8"))
	add_child(visual)
	anim = B.find_anim_player(visual)
	if anim:
		walk_anim = B.pick_anim(anim, ["walk", "run"])
		idle_anim = B.pick_anim(anim, ["idle"])
	_play(idle_anim)


func walk_to(pos: Vector3, interact_id := "") -> void:
	target = Vector3(pos.x, global_position.y, pos.z)
	pending = interact_id
	moving = true
	stuck_time = 0.0
	_play(walk_anim)


func stop() -> void:
	moving = false
	pending = ""
	velocity = Vector3.ZERO
	_play(idle_anim)


func _physics_process(delta: float) -> void:
	if is_on_floor():
		velocity.y = -0.1
	else:
		velocity.y -= 25.0 * delta

	if moving:
		var to := target - global_position
		to.y = 0.0
		if to.length() <= 0.2:
			_arrive()
		else:
			var dir := to.normalized()
			velocity.x = dir.x * SPEED
			velocity.z = dir.z * SPEED
			visual.rotation.y = lerp_angle(visual.rotation.y, atan2(dir.x, dir.z), minf(1.0, delta * 12.0))
	else:
		velocity.x = 0.0
		velocity.z = 0.0

	move_and_slide()

	# Kalau nabrak tembok dan gak gerak, berhenti (atau langsung interaksi kalau sudah dekat).
	if moving:
		var rv := get_real_velocity()
		if Vector2(rv.x, rv.z).length() < 0.5:
			stuck_time += delta
		else:
			stuck_time = 0.0
		if stuck_time > 0.4:
			var d := target - global_position
			d.y = 0.0
			if pending != "" and d.length() < 3.0:
				_arrive()
			else:
				stop()


func _arrive() -> void:
	moving = false
	velocity.x = 0.0
	velocity.z = 0.0
	_play(idle_anim)
	if pending != "":
		var p := pending
		pending = ""
		arrived.emit(p)


func _play(anim_name: String) -> void:
	if anim and anim_name != "" and anim.current_animation != anim_name:
		anim.play(anim_name, 0.2)
