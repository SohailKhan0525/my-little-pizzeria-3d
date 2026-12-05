class_name PlayerController
extends CharacterBody3D

signal carry_changed(count: int, max_count: int)

var visual_root: Node3D
var carry_anchor: Node3D
var carry_label: Label3D
var held_pizzas: Array[Node3D] = []
var held_types: Array[String] = []

var yaw_angle: float = 0.0
var is_first_person: bool = false
var _walk_phase: float = 0.0
var _last_vel: Vector3 = Vector3.ZERO


func _ready() -> void:
	collision_layer = 2
	collision_mask = 1

	var col := CollisionShape3D.new()
	var cap := CapsuleShape3D.new()
	cap.radius = 0.36
	cap.height = 1.45
	col.shape = cap
	col.position = Vector3(0.0, 0.725, 0.0)
	add_child(col)

	visual_root = Node3D.new()
	visual_root.name = "ChefVisual"
	add_child(visual_root)

	var model := ModelLoader.instantiate_model("chef_player")
	visual_root.add_child(model)

	carry_anchor = Node3D.new()
	carry_anchor.name = "CarryAnchor"
	carry_anchor.position = Vector3(0.0, 0.88, 0.52)
	add_child(carry_anchor)

	carry_label = Label3D.new()
	carry_label.position = Vector3(0.0, 2.25, 0.0)
	carry_label.billboard = BaseMaterial3D.BILLBOARD_ENABLED
	carry_label.font_size = 44
	carry_label.outline_size = 10
	carry_label.modulate = Color(1.0, 0.96, 0.85)
	carry_label.visible = false
	add_child(carry_label)

	_update_carry_label()


func set_first_person(enabled: bool) -> void:
	is_first_person = enabled
	visual_root.visible = not enabled
	carry_label.visible = (not enabled) and (held_pizzas.size() > 0)
	if enabled:
		carry_anchor.position = Vector3(0.0, 0.96, 0.70)
	else:
		carry_anchor.position = Vector3(0.0, 0.88, 0.52)


func apply_look_yaw(delta_x: float) -> void:
	yaw_angle -= delta_x * 0.0055
	rotation.y = yaw_angle


func move_with_input(input_vec: Vector2, delta: float) -> void:
	var speed: float = GameState.get_move_speed()
	var desired := Vector3.ZERO

	if input_vec.length() > 0.01:
		if is_first_person:
			var forward := Vector3(sin(yaw_angle), 0.0, cos(yaw_angle))
			var right := Vector3(-cos(yaw_angle), 0.0, sin(yaw_angle))
			desired = (forward * (-input_vec.y) + right * input_vec.x) * speed
		else:
			desired = Vector3(input_vec.x, 0.0, input_vec.y) * speed
			var target_yaw: float = atan2(desired.x, desired.z)
			yaw_angle = lerp_angle(yaw_angle, target_yaw, clampf(delta * 13.0, 0.0, 1.0))
			rotation.y = yaw_angle

	velocity.x = lerpf(velocity.x, desired.x, clampf(delta * 14.0, 0.0, 1.0))
	velocity.z = lerpf(velocity.z, desired.z, clampf(delta * 14.0, 0.0, 1.0))
	velocity.y = 0.0
	move_and_slide()

	# Keep inside cozy playable pizzeria + patio bounds
	global_position.x = clampf(global_position.x, -6.5, 6.5)
	global_position.z = clampf(global_position.z, -6.4, 8.8)
	global_position.y = 0.0

	var horiz_speed: float = Vector2(velocity.x, velocity.z).length()
	if horiz_speed > 0.25:
		_walk_phase += delta * (8.5 + horiz_speed * 0.9)
		visual_root.position.y = absf(sin(_walk_phase)) * 0.11
		visual_root.rotation.z = sin(_walk_phase) * 0.07
	else:
		visual_root.position.y = lerpf(visual_root.position.y, 0.0, clampf(delta * 12.0, 0.0, 1.0))
		visual_root.rotation.z = lerpf(visual_root.rotation.z, 0.0, clampf(delta * 12.0, 0.0, 1.0))

	# Juicy pizza stack inertia sway
	var accel: Vector3 = (velocity - _last_vel)
	_last_vel = velocity
	var local_tilt: float = clampf(-horiz_speed * 0.025, -0.18, 0.18)
	for i in range(held_pizzas.size()):
		var p: Node3D = held_pizzas[i]
		var target_y: float = float(i) * 0.115
		var sway: float = float(i) * local_tilt * 0.25
		p.position.x = lerpf(p.position.x, clampf(-accel.x * 0.015 * float(i), -0.14, 0.14), clampf(delta * 10.0, 0.0, 1.0))
		p.position.y = lerpf(p.position.y, target_y, clampf(delta * 15.0, 0.0, 1.0))
		p.position.z = lerpf(p.position.z, sway, clampf(delta * 10.0, 0.0, 1.0))


func can_pickup_pizza() -> bool:
	return held_pizzas.size() < GameState.get_max_carry()


func add_pizza(pizza_type: String = "pizza_pepperoni") -> bool:
	if not can_pickup_pizza():
		return false
	var model := ModelLoader.instantiate_model(pizza_type)
	model.scale = Vector3(0.95, 0.95, 0.95)
	model.position = Vector3(0.0, float(held_pizzas.size()) * 0.115 + 0.15, 0.0)
	carry_anchor.add_child(model)
	held_pizzas.append(model)
	held_types.append(pizza_type)
	SoundFX.play_pickup()
	_haptic(14)
	_update_carry_label()
	return true


func take_pizza() -> String:
	if held_pizzas.is_empty():
		return ""
	var top: Node3D = held_pizzas.pop_back()
	var ptype: String = held_types.pop_back()
	if is_instance_valid(top):
		top.queue_free()
	_update_carry_label()
	return ptype


func clear_pizzas() -> int:
	var cnt: int = held_pizzas.size()
	for p in held_pizzas:
		if is_instance_valid(p):
			p.queue_free()
	held_pizzas.clear()
	held_types.clear()
	_update_carry_label()
	return cnt


func get_pizza_count() -> int:
	return held_pizzas.size()


func _update_carry_label() -> void:
	var cnt: int = held_pizzas.size()
	var max_c: int = GameState.get_max_carry()
	carry_changed.emit(cnt, max_c)
	if is_first_person or cnt == 0:
		carry_label.visible = false
		return
	carry_label.visible = true
	if cnt >= max_c:
		carry_label.text = "MAX %d/%d" % [cnt, max_c]
		carry_label.modulate = Color(1.0, 0.84, 0.22)
	else:
		carry_label.text = "%d/%d" % [cnt, max_c]
		carry_label.modulate = Color(1.0, 0.98, 0.92)


func _haptic(ms: int) -> void:
	if OS.has_feature("mobile"):
		Input.vibrate_handheld(ms)
