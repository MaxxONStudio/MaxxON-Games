extends Control

signal look_dragged(amount: Vector2)
signal jump_pressed
signal restart_requested

const INK := Color("#071a27")
const PANEL := Color(0.026, 0.074, 0.11, 0.90)
const LINE := Color(0.54, 0.79, 0.86, 0.27)
const TEXT := Color("#e6f4f4")
const MUTED := Color("#9fc1cc")
const AMBER := Color("#ffc276")
const GREEN := Color("#7deace")
const JOYSTICK_RADIUS := 51.0
const JUMP_RADIUS := 42.0

var mobile_controls := false
var move_vector := Vector2.ZERO
var _move_id := -1
var _look_id := -1
var _jump_id := -1
var _joystick_origin := Vector2.ZERO
var _found := 0
var _total := 0
var _elapsed := ""
var _complete := false
var _font := ThemeDB.fallback_font
var _panel := _style(PANEL, true)
var _replay: Button


func _ready() -> void:
	mobile_controls = OS.has_feature("mobile") or DisplayServer.is_touchscreen_available()
	_replay = Button.new()
	_replay.text = "Сыграть снова"
	_replay.add_theme_font_size_override("font_size", 20)
	_replay.add_theme_color_override("font_color", INK)
	_replay.add_theme_color_override("font_hover_color", INK)
	_replay.add_theme_color_override("font_pressed_color", INK)
	_replay.add_theme_stylebox_override("normal", _style(AMBER))
	_replay.add_theme_stylebox_override("hover", _style(Color("#ffdb9e")))
	_replay.add_theme_stylebox_override("pressed", _style(Color("#e49b52")))
	_replay.pressed.connect(func() -> void: restart_requested.emit())
	_replay.hide()
	add_child(_replay)
	resized.connect(_layout)
	_layout()


func refresh(found: int, total: int) -> void:
	_found = found
	_total = total
	queue_redraw()


func show_result(seconds: float) -> void:
	var elapsed := int(seconds)
	_elapsed = "%02d:%02d" % [floori(seconds / 60.0), elapsed % 60]
	_complete = true
	_clear_touches()
	_replay.show()
	if not mobile_controls:
		_replay.grab_focus()


func reset() -> void:
	_complete = false
	_replay.hide()
	_clear_touches()


func _input(event: InputEvent) -> void:
	if _complete:
		return
	if event is InputEventScreenTouch:
		mobile_controls = true
		_handle_touch(event, make_canvas_position_local(event.position))
		queue_redraw()
	elif event is InputEventScreenDrag:
		if event.index == _move_id:
			var pointer := make_canvas_position_local(event.position)
			move_vector = ((pointer - _joystick_origin) / JOYSTICK_RADIUS).limit_length()
			queue_redraw()
		elif event.index == _look_id:
			var relative := get_global_transform_with_canvas().affine_inverse().basis_xform(event.relative)
			look_dragged.emit(relative * 0.005)


func _handle_touch(event: InputEventScreenTouch, pointer: Vector2) -> void:
	var id := event.index
	if not event.pressed or event.canceled:
		if id == _move_id:
			_move_id = -1
			move_vector = Vector2.ZERO
		if id == _look_id:
			_look_id = -1
		if id == _jump_id:
			_jump_id = -1
		return

	if pointer.distance_to(_jump_center()) <= JUMP_RADIUS + 14.0:
		if _jump_id == -1:
			_jump_id = id
			jump_pressed.emit()
	elif pointer.x < size.x * 0.48:
		if _move_id == -1:
			_move_id = id
			_joystick_origin = pointer.clamp(Vector2(62, 125), size - Vector2(62, 62))
	else:
		if _look_id == -1:
			_look_id = id


func _draw() -> void:
	if _complete:
		_draw_result()
		return
	var top := Vector2(32, 24)
	draw_style_box(_panel, Rect2(top, Vector2(410, 88)))
	draw_rect(Rect2(top + Vector2(14, 14), Vector2(3, 60)), AMBER if _found < _total else GREEN)
	draw_string(_font, top + Vector2(29, 34), "ПОЛЯРНЫЙ СИГНАЛ", HORIZONTAL_ALIGNMENT_LEFT, -1, 21, TEXT)
	var instruction := "Активируйте маяки" if _found < _total else "Вернитесь к зоне эвакуации"
	draw_string(_font, top + Vector2(29, 64), instruction, HORIZONTAL_ALIGNMENT_LEFT, -1, 17, MUTED)
	_draw_progress(top + Vector2(294, 34))
	_draw_reticle()

	if mobile_controls:
		_draw_mobile_controls()
	else:
		var hint := "WASD — движение   •   щелчок — мышь   •   пробел — прыжок   •   Esc — курсор"
		var hint_width := _font.get_string_size(hint, HORIZONTAL_ALIGNMENT_LEFT, -1, 16).x
		draw_style_box(_panel, Rect2((size.x - hint_width) * 0.5 - 16, size.y - 52, hint_width + 32, 34))
		_center_text(hint, Vector2(size.x * 0.5, size.y - 30), 16, MUTED)


func _draw_progress(at: Vector2) -> void:
	draw_string(_font, at, "%d / %d" % [_found, _total], HORIZONTAL_ALIGNMENT_RIGHT, 96, 22, TEXT)
	for index in _total:
		var point := at + Vector2(8 + index * 19, 24)
		draw_circle(point, 5, AMBER if index < _found else LINE, true, -1.0, true)


func _draw_reticle() -> void:
	var center := size * 0.5
	draw_circle(center, 3, Color(INK, 0.65), true, -1.0, true)
	draw_circle(center, 1.5, TEXT, true, -1.0, true)
	for direction in [Vector2.LEFT, Vector2.RIGHT, Vector2.UP, Vector2.DOWN]:
		draw_line(center + direction * 7.0, center + direction * 13.0, Color(INK, 0.75), 3.5, true)
		draw_line(center + direction * 7.0, center + direction * 13.0, Color(TEXT, 0.8), 1.5, true)


func _draw_mobile_controls() -> void:
	var joystick := _joystick_origin if _move_id != -1 else Vector2(116, size.y - 112)
	_draw_control_ring(joystick, JOYSTICK_RADIUS, _move_id != -1)
	draw_circle(joystick + move_vector * JOYSTICK_RADIUS, 20, Color(TEXT, 0.35), true, -1.0, true)
	var jump := _jump_center()
	_draw_control_ring(jump, JUMP_RADIUS, _jump_id != -1)
	draw_polyline(PackedVector2Array([jump + Vector2(-11, 3), jump + Vector2(0, -9), jump + Vector2(11, 3)]), TEXT, 3, true)
	draw_line(jump + Vector2(0, -8), jump + Vector2(0, 12), TEXT, 3, true)
	if _found == 0:
		_center_text("ДВИЖЕНИЕ", Vector2(116, size.y - 44), 13, TEXT)
		_center_text("ПРОВЕДИТЕ СПРАВА ДЛЯ ОБЗОРА", Vector2(size.x * 0.5, size.y - 34), 14, TEXT)
	_center_text("ПРЫЖОК", jump + Vector2(0, 60), 13, TEXT)


func _draw_control_ring(at: Vector2, radius: float, pressed: bool) -> void:
	draw_circle(at, radius, Color(INK, 0.68), true, -1.0, true)
	draw_circle(at, radius, Color(AMBER if pressed else TEXT, 0.68), false, 2.0, true)


func _draw_result() -> void:
	draw_rect(Rect2(Vector2.ZERO, size), Color(INK, 0.77))
	var center := size * 0.5
	draw_style_box(_panel, Rect2(center - Vector2(251, 145), Vector2(502, 290)))
	_center_text("ЭВАКУАЦИЯ ЗАВЕРШЕНА", center + Vector2(0, -90), 17, GREEN)
	_center_text("Станция на связи", center + Vector2(0, -42), 36, TEXT)
	_center_text("Маяки  %d / %d       Время  %s" % [_found, _total, _elapsed], center + Vector2(0, 6), 19, MUTED)


func _center_text(value: String, at: Vector2, font_size: int, color: Color) -> void:
	var width := _font.get_string_size(value, HORIZONTAL_ALIGNMENT_LEFT, -1, font_size).x
	draw_string(_font, at - Vector2(width * 0.5, 0), value, HORIZONTAL_ALIGNMENT_LEFT, -1, font_size, color)


func _style(fill: Color, outlined := false) -> StyleBoxFlat:
	var style := StyleBoxFlat.new()
	style.bg_color = fill
	style.set_corner_radius_all(12)
	if outlined:
		style.set_border_width_all(1)
		style.border_color = LINE
	return style


func _jump_center() -> Vector2:
	return size - Vector2(112, 111)


func _layout() -> void:
	_replay.size = Vector2(230, 52)
	_replay.position = size * 0.5 + Vector2(-115, 47)
	_clear_touches()


func _clear_touches() -> void:
	_move_id = -1
	_look_id = -1
	_jump_id = -1
	move_vector = Vector2.ZERO
	queue_redraw()


func _notification(what: int) -> void:
	if what == NOTIFICATION_APPLICATION_FOCUS_OUT:
		_clear_touches()
