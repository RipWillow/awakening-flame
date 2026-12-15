extends Control
## On-screen touch controls (phones/tablets, landscape):
## - floating move stick: touch anywhere on the left ~45% of the screen
## - camera: drag anywhere else on the right side
## - buttons: ATK (attack), FIRE (fire-cast), DODGE, USE (interact), II (pause)
## Buttons press the same InputMap actions as the keyboard, so gameplay code reads one path.

const STICK_RADIUS := 70.0

var move_vector: Vector2 = Vector2.ZERO
var _look_accum: Vector2 = Vector2.ZERO
var _stick_index: int = -1
var _stick_origin: Vector2 = Vector2.ZERO
var _stick_pos: Vector2 = Vector2.ZERO
var _look_index: int = -1
var _look_last: Vector2 = Vector2.ZERO
var _button_touch: Dictionary = {}
var _buttons: Array = []


func _ready() -> void:
	# Anchors AND offsets: with set_anchors_preset() alone this Control stayed 0x0 under the CanvasLayer,
	# so the "left 45% = stick" test never matched and every touch became camera-look (phone bug, Dec 2026).
	set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	resized.connect(_layout)
	get_viewport().size_changed.connect(_layout)
	visibility_changed.connect(_on_visibility)
	_layout()


## Screen size in canvas units. Never trust size alone: it can be 0 before the first layout pass.
func _screen() -> Vector2:
	var s := get_viewport_rect().size
	if size.x >= 10.0 and size.y >= 10.0:
		s = size
	return s


func _layout() -> void:
	var s := _screen()
	# Keep the buttons thumb-sized on portrait/narrow screens too.
	var k := clampf(minf(s.x / 1280.0, s.y / 720.0) * 1.0, 0.75, 1.4)
	_buttons = [
		{"action": "attack", "label": "ATK", "center": Vector2(s.x - 120 * k, s.y - 120 * k), "r": 64.0 * k},
		{"action": "cast", "label": "FIRE", "center": Vector2(s.x - 255 * k, s.y - 78 * k), "r": 48.0 * k},
		{"action": "dodge", "label": "DODGE", "center": Vector2(s.x - 98 * k, s.y - 268 * k), "r": 48.0 * k},
		{"action": "interact", "label": "USE", "center": Vector2(s.x - 240 * k, s.y - 215 * k), "r": 44.0 * k},
		{"action": "pause", "label": "II", "center": Vector2(s.x * 0.5, 40 * k), "r": 30.0 * k},
	]
	queue_redraw()


func _on_visibility() -> void:
	if not visible:
		release_all()


func release_all() -> void:
	for idx in _button_touch.keys():
		Input.action_release(str(_button_touch[idx]))
	_button_touch.clear()
	_stick_index = -1
	_look_index = -1
	move_vector = Vector2.ZERO
	_look_accum = Vector2.ZERO
	queue_redraw()


func consume_look() -> Vector2:
	var v := _look_accum
	_look_accum = Vector2.ZERO
	return v


func _button_at(p: Vector2) -> Dictionary:
	for b in _buttons:
		var c: Vector2 = b["center"]
		var r: float = b["r"]
		if p.distance_to(c) <= r * 1.15:
			return b
	return {}


func _input(event: InputEvent) -> void:
	if not visible:
		return
	if event is InputEventScreenTouch:
		var t := event as InputEventScreenTouch
		if t.pressed:
			var b := _button_at(t.position)
			if not b.is_empty():
				_button_touch[t.index] = str(b["action"])
				Input.action_press(str(b["action"]))
			elif _stick_index == -1 and t.position.distance_to(_stick_home()) <= STICK_RADIUS * 1.6:
				# Fixed stick: touching the visible MOVE ring grabs it at its centre.
				_stick_index = t.index
				_stick_origin = _stick_home()
				_update_stick(t.position)
			elif _stick_index == -1 and t.position.x < _screen().x * 0.45:
				# Floating stick: anywhere else on the left side.
				_stick_index = t.index
				_stick_origin = t.position
				_stick_pos = t.position
			elif _look_index == -1:
				_look_index = t.index
				_look_last = t.position
		else:
			if _button_touch.has(t.index):
				Input.action_release(str(_button_touch[t.index]))
				_button_touch.erase(t.index)
			if t.index == _stick_index:
				_stick_index = -1
				move_vector = Vector2.ZERO
			if t.index == _look_index:
				_look_index = -1
		queue_redraw()
	elif event is InputEventScreenDrag:
		var d := event as InputEventScreenDrag
		if _stick_index == -1 and d.index != _look_index and not _button_touch.has(d.index) and d.position.x < _screen().x * 0.45:
			# A finger already down on the left (e.g. its press arrived before the controls were shown): adopt it.
			_stick_index = d.index
			_stick_origin = d.position - d.relative
		if d.index == _stick_index:
			_update_stick(d.position)
		elif d.index == _look_index:
			_look_accum += (d.position - _look_last) * float(GameState.settings.get("touch_look_sensitivity", 1.0))
			_look_last = d.position


func _stick_home() -> Vector2:
	return Vector2(150, _screen().y - 150)


func _update_stick(p: Vector2) -> void:
	_stick_pos = p
	var off := _stick_pos - _stick_origin
	if off.length() > STICK_RADIUS:
		_stick_origin = _stick_pos - off.normalized() * STICK_RADIUS
		off = _stick_pos - _stick_origin
	move_vector = off / STICK_RADIUS
	queue_redraw()


func _draw() -> void:
	var font := ThemeDB.fallback_font
	if _stick_index != -1:
		draw_circle(_stick_origin, STICK_RADIUS, Color(1, 1, 1, 0.1))
		draw_arc(_stick_origin, STICK_RADIUS, 0.0, TAU, 48, Color(1, 1, 1, 0.35), 2.0)
		draw_circle(_stick_origin + move_vector * STICK_RADIUS, 30.0, Color(1, 1, 1, 0.45))
	else:
		var g := _stick_home()
		draw_circle(g, STICK_RADIUS, Color(0.06, 0.07, 0.09, 0.3))
		draw_arc(g, STICK_RADIUS, 0.0, TAU, 48, Color(1.0, 0.75, 0.45, 0.55), 2.0)
		draw_circle(g, 26.0, Color(1, 1, 1, 0.25))
		draw_string(font, g + Vector2(-24, STICK_RADIUS + 22), "MOVE", HORIZONTAL_ALIGNMENT_LEFT, -1, 16, Color(1, 1, 1, 0.5))
	var held: Array = _button_touch.values()
	for b in _buttons:
		var c: Vector2 = b["center"]
		var r: float = b["r"]
		var pressed := held.has(b["action"])
		draw_circle(c, r, Color(1.0, 0.55, 0.2, 0.5) if pressed else Color(0.06, 0.07, 0.09, 0.45))
		draw_arc(c, r, 0.0, TAU, 40, Color(1.0, 0.75, 0.45, 0.7), 2.0)
		var label := str(b["label"])
		var fs := 18
		var w := font.get_string_size(label, HORIZONTAL_ALIGNMENT_LEFT, -1, fs).x
		draw_string(font, c + Vector2(-w * 0.5, fs * 0.35), label, HORIZONTAL_ALIGNMENT_LEFT, -1, fs, Color(1, 1, 1, 0.85))
