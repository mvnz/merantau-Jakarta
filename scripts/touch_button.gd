extends Control
## Tombol sentuh yang bisa ditahan bareng tombol lain (multi-touch),
## dipakai buat kontrol motor: kiri, kanan, gas, rem.

var label_text := ""
var icon: Texture2D
var icon_rotation := 0.0
var color := Color(0.09, 0.08, 0.07, 0.55)
var pressed := false
var _touches := {}


func _ready() -> void:
	mouse_filter = Control.MOUSE_FILTER_IGNORE


func _input(event: InputEvent) -> void:
	if not is_visible_in_tree():
		if pressed:
			_touches.clear()
			_set_pressed(false)
		return
	var touch := event as InputEventScreenTouch
	if touch:
		if touch.pressed and get_global_rect().has_point(touch.position):
			_touches[touch.index] = true
			get_viewport().set_input_as_handled()
		elif not touch.pressed and _touches.has(touch.index):
			_touches.erase(touch.index)
			get_viewport().set_input_as_handled()
		_set_pressed(not _touches.is_empty())
		return
	var drag := event as InputEventScreenDrag
	if drag:
		var inside := get_global_rect().has_point(drag.position)
		if inside and not _touches.has(drag.index):
			_touches[drag.index] = true
		elif not inside and _touches.has(drag.index):
			_touches.erase(drag.index)
		_set_pressed(not _touches.is_empty())


func _set_pressed(p: bool) -> void:
	if p != pressed:
		pressed = p
		queue_redraw()


func _draw() -> void:
	var r := Rect2(Vector2.ZERO, size)
	var sb := StyleBoxFlat.new()
	sb.bg_color = color.lightened(0.25) if pressed else color
	sb.set_corner_radius_all(int(minf(size.x, size.y) / 2.0))
	sb.border_color = Color(1, 1, 1, 0.8)
	sb.set_border_width_all(3)
	sb.anti_aliasing = true
	draw_style_box(sb, r)
	if icon:
		var s := minf(size.x, size.y) * 0.5
		draw_set_transform(size / 2.0, icon_rotation, Vector2.ONE)
		draw_texture_rect(icon, Rect2(Vector2(-s, -s) / 2.0, Vector2(s, s)), false)
		draw_set_transform(Vector2.ZERO, 0.0, Vector2.ONE)
	if label_text != "":
		var font := get_theme_default_font()
		var fs := 26
		var tw := font.get_string_size(label_text, HORIZONTAL_ALIGNMENT_LEFT, -1, fs).x
		draw_string(font, Vector2((size.x - tw) / 2.0, size.y / 2.0 + fs * 0.35), label_text,
			HORIZONTAL_ALIGNMENT_LEFT, -1, fs, Color.WHITE)
