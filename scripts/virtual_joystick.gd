class_name VirtualJoystick
extends Control

const OUTER_RADIUS := 82.0
const KNOB_RADIUS := 34.0
const DEADZONE := 0.08

var output: Vector2 = Vector2.ZERO
var look_delta: Vector2 = Vector2.ZERO
var input_blocked: bool = false
var split_look_right_half: bool = false

var _move_finger: int = -1
var _look_finger: int = -1
var _origin: Vector2 = Vector2.ZERO
var _knob: Vector2 = Vector2.ZERO
var _last_look_pos: Vector2 = Vector2.ZERO


func _ready() -> void:
	set_anchors_preset(Control.PRESET_FULL_RECT)
	mouse_filter = Control.MOUSE_FILTER_IGNORE


func consume_look_delta() -> Vector2:
	var d: Vector2 = look_delta
	look_delta = Vector2.ZERO
	return d


func _input(event: InputEvent) -> void:
	if input_blocked:
		_reset_touch()
		return

	if event is InputEventScreenTouch:
		var te := event as InputEventScreenTouch
		var vp_size: Vector2 = get_viewport_rect().size
		if te.pressed:
			# Reserve top 138px for HUD pills
			if te.position.y < 138.0:
				return
			if split_look_right_half and te.position.x > vp_size.x * 0.52:
				if _look_finger == -1:
					_look_finger = te.index
					_last_look_pos = te.position
				return
			if _move_finger == -1:
				_move_finger = te.index
				_origin = te.position
				_knob = te.position
				output = Vector2.ZERO
				queue_redraw()
		else:
			if te.index == _move_finger:
				_move_finger = -1
				output = Vector2.ZERO
				queue_redraw()
			elif te.index == _look_finger:
				_look_finger = -1

	elif event is InputEventScreenDrag:
		var de := event as InputEventScreenDrag
		if de.index == _move_finger:
			var delta: Vector2 = de.position - _origin
			var dist: float = delta.length()
			if dist > OUTER_RADIUS:
				delta = delta.normalized() * OUTER_RADIUS
			_knob = _origin + delta
			var norm: Vector2 = delta / OUTER_RADIUS
			if norm.length() < DEADZONE:
				output = Vector2.ZERO
			else:
				output = norm
			queue_redraw()
		elif de.index == _look_finger:
			look_delta += de.position - _last_look_pos
			_last_look_pos = de.position


func _process(_delta: float) -> void:
	if input_blocked:
		output = Vector2.ZERO
		return
	if _move_finger == -1:
		var kb := Vector2.ZERO
		if Input.is_key_pressed(KEY_W) or Input.is_key_pressed(KEY_UP):
			kb.y -= 1.0
		if Input.is_key_pressed(KEY_S) or Input.is_key_pressed(KEY_DOWN):
			kb.y += 1.0
		if Input.is_key_pressed(KEY_A) or Input.is_key_pressed(KEY_LEFT):
			kb.x -= 1.0
		if Input.is_key_pressed(KEY_D) or Input.is_key_pressed(KEY_RIGHT):
			kb.x += 1.0
		if kb.length() > 1.0:
			kb = kb.normalized()
		output = kb


func _reset_touch() -> void:
	if _move_finger != -1 or _look_finger != -1:
		_move_finger = -1
		_look_finger = -1
		output = Vector2.ZERO
		look_delta = Vector2.ZERO
		queue_redraw()


func _draw() -> void:
	if _move_finger != -1:
		draw_circle(_origin, OUTER_RADIUS, Color(1.0, 0.97, 0.90, 0.16))
		draw_arc(_origin, OUTER_RADIUS, 0.0, TAU, 48, Color(1.0, 0.94, 0.80, 0.52), 4.0, true)
		draw_circle(_knob, KNOB_RADIUS + 4.0, Color(0.0, 0.0, 0.0, 0.18))
		draw_circle(_knob, KNOB_RADIUS, Color(0.98, 0.42, 0.24, 0.86))
		draw_arc(_knob, KNOB_RADIUS, 0.0, TAU, 36, Color(1.0, 0.96, 0.88, 0.92), 3.0, true)
	else:
		# Subtle idle touch hint ring at lower center-left
		var vp: Vector2 = get_viewport_rect().size
		var hint_pos := Vector2(vp.x * (0.26 if split_look_right_half else 0.50), vp.y - 190.0)
		draw_arc(hint_pos, 52.0, 0.0, TAU, 36, Color(1.0, 0.96, 0.88, 0.22), 3.0, true)
		draw_circle(hint_pos, 18.0, Color(1.0, 0.96, 0.88, 0.24))
