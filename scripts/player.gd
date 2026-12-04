extends CharacterBody3D
## Karakter pemain. Digerakkan joystick (atau tombol panah di komputer).

const B = preload("res://scripts/build.gd")
const MODEL_PATH := "res://assets/characters/player.glb"
const SPEED := 5.0

var move_dir := Vector3.ZERO   # diisi Main tiap frame, panjang 0..1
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


func stop() -> void:
	move_dir = Vector3.ZERO
	velocity = Vector3.ZERO
	_play(idle_anim)


func is_moving() -> bool:
	return move_dir.length() > 0.05


func _physics_process(delta: float) -> void:
	if is_on_floor():
		velocity.y = -0.1
	else:
		velocity.y -= 25.0 * delta

	if is_moving():
		var dir := move_dir.limit_length(1.0)
		velocity.x = dir.x * SPEED
		velocity.z = dir.z * SPEED
		visual.rotation.y = lerp_angle(visual.rotation.y, atan2(dir.x, dir.z), minf(1.0, delta * 12.0))
		_play(walk_anim)
		if anim:
			anim.speed_scale = maxf(0.5, dir.length())
	else:
		velocity.x = 0.0
		velocity.z = 0.0
		_play(idle_anim)
		if anim:
			anim.speed_scale = 1.0

	move_and_slide()


func _play(anim_name: String) -> void:
	if anim and anim_name != "" and anim.current_animation != anim_name:
		anim.play(anim_name, 0.2)
