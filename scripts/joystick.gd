extends Control
## Joystick virtual di kiri bawah. Geser jempol buat jalan.
## Pakai _input supaya jempol tetap terbaca walau keluar dari lingkaran.

const RADIUS := 100.0
const KNOB := 46.0

var value := Vector2.ZERO
var _index := -1
var _knob := Vector2.ZERO


func _ready() -> void:
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	custom_minimum_size = Vector2(RADIUS * 2.6, RADIUS * 2.6)


func _input(event: InputEvent) -> void:
	if not is_visible_in_tree():
		_release()
		return
	var touch := event as InputEventScreenTouch
	if touch:
		if touch.pressed and _index == -1 and _hit(touch.position):
			_index = touch.index
			_update(touch.position)
			get_viewport().set_input_as_handled()
		elif not touch.pressed and touch.index == _index:
			_release()
			get_viewport().set_input_as_handled()
		return
	var drag := event as InputEventScreenDrag
	if drag and drag.index == _index:
		_update(drag.position)
		get_viewport().set_input_as_handled()


func _hit(pos: Vector2) -> bool:
	# Area sentuh sedikit lebih besar dari gambarnya
	return get_global_rect().grow(40.0).has_point(pos)


func _update(pos: Vector2) -> void:
	var center := get_global_rect().get_center()
	var off := (pos - center).limit_length(RADIUS)
	_knob = off
	value = off / RADIUS
	if value.length() < 0.15:
		value = Vector2.ZERO
	queue_redraw()


func _release() -> void:
	if _index == -1 and value == Vector2.ZERO:
		return
	_index = -1
	value = Vector2.ZERO
	_knob = Vector2.ZERO
	queue_redraw()


func _draw() -> void:
	var c := size / 2.0
	draw_circle(c, RADIUS, Color(0.09, 0.08, 0.07, 0.45))
	draw_arc(c, RADIUS, 0.0, TAU, 64, Color(1, 1, 1, 0.55), 4.0, true)
	draw_circle(c + _knob, KNOB, Color("fffdf6"))
	draw_arc(c + _knob, KNOB, 0.0, TAU, 48, Color("2a2622"), 3.0, true)
