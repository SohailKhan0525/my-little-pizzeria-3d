class_name HelperAI
extends Node3D

enum Role {
	WAITER,
	BAKER,
}

var role: int = Role.WAITER
var move_speed: float = 4.5
var max_carry: int = 3

var visual_root: Node3D
var carry_anchor: Node3D
var held_nodes: Array[Node3D] = []
var held_types: Array[String] = []
var role_label: Label3D

var _walk_phase: float = 0.0
var _action_cd: float = 0.0


func setup(helper_role: int, start_pos: Vector3) -> void:
	role = helper_role
	position = start_pos


func _ready() -> void:
	visual_root = Node3D.new()
	add_child(visual_root)
	var model := ModelLoader.instantiate_model("helper_staff")
	visual_root.add_child(model)

	carry_anchor = Node3D.new()
	carry_anchor.position = Vector3(0.0, 0.88, 0.50)
	add_child(carry_anchor)

	role_label = Label3D.new()
	role_label.text = "WAITER" if role == Role.WAITER else "BAKER"
	role_label.position = Vector3(0.0, 2.05, 0.0)
	role_label.billboard = BaseMaterial3D.BILLBOARD_ENABLED
	role_label.font_size = 34
	role_label.outline_size = 8
	role_label.modulate = Color(0.68, 1.0, 0.78)
	add_child(role_label)


func tick_helper(delta: float, ovens: Array, counter: Node3D, tables: Array, cash_piles: Array) -> void:
	_action_cd = maxf(0.0, _action_cd - delta)

	var target: Vector3 = Vector3(-1.5, 0.0, -1.5) if role == Role.BAKER else Vector3(1.5, 0.0, 1.8)
	var has_task: bool = false

	# 1. Waiter prioritizes grabbing stray floor cash if not carrying pizzas
	if role == Role.WAITER and held_nodes.is_empty() and not cash_piles.is_empty():
		var best_cash: Node3D = null
		var best_d: float = 999.0
		for cp in cash_piles:
			if is_instance_valid(cp):
				var d: float = global_position.distance_to(cp.global_position)
				if d < best_d:
					best_d = d
					best_cash = cp
		if best_cash != null:
			target = best_cash.global_position
			has_task = true

	# 2. If carrying pizzas, deliver to hungry dining table or counter rack
	if not has_task and not held_nodes.is_empty():
		var hungry_table: Node3D = null
		for tbl in tables:
			if is_instance_valid(tbl) and tbl.has_hungry_diner():
				hungry_table = tbl
				break
		if hungry_table != null and (role == Role.WAITER or counter == null):
			target = hungry_table.global_position + Vector3(0.0, 0.0, 1.35)
			has_task = true
			if _action_cd <= 0.0 and global_position.distance_to(hungry_table.global_position) < 2.2:
				var ptype: String = _pop_pizza()
				if hungry_table.serve_one_diner(ptype):
					_action_cd = 0.35
		elif counter != null and is_instance_valid(counter):
			target = counter.get_serve_pad_world_pos()
			has_task = true
			if _action_cd <= 0.0 and global_position.distance_to(target) < 1.35:
				var ptype: String = _pop_pizza()
				if ptype != "":
					if not counter.deposit_pizza_to_rack(ptype):
						_push_pizza(ptype)
					else:
						_action_cd = 0.30

	# 3. If hands have space, fetch hot pizzas from any oven with stock
	if not has_task and held_nodes.size() < max_carry:
		var best_oven: Node3D = null
		for ov in ovens:
			if is_instance_valid(ov) and ov.has_pizza():
				best_oven = ov
				break
		if best_oven != null:
			target = best_oven.get_pickup_world_pos()
			has_task = true
			if _action_cd <= 0.0 and global_position.distance_to(target) < 1.35:
				var ptype: String = best_oven.take_one_pizza()
				if ptype != "":
					_push_pizza(ptype)
					_action_cd = 0.25

	# Move toward target smoothly
	var flat_target := Vector3(target.x, 0.0, target.z)
	var flat_pos := Vector3(global_position.x, 0.0, global_position.z)
	var dist: float = flat_pos.distance_to(flat_target)
	if dist > 0.25:
		var dir: Vector3 = (flat_target - flat_pos).normalized()
		global_position += dir * move_speed * delta
		rotation.y = lerp_angle(rotation.y, atan2(dir.x, dir.z), clampf(delta * 10.0, 0.0, 1.0))
		_walk_phase += delta * 10.5
		visual_root.position.y = absf(sin(_walk_phase)) * 0.10
	else:
		visual_root.position.y = lerpf(visual_root.position.y, 0.0, clampf(delta * 10.0, 0.0, 1.0))


func _push_pizza(ptype: String) -> void:
	var m := ModelLoader.instantiate_model(ptype)
	m.scale = Vector3(0.9, 0.9, 0.9)
	m.position = Vector3(0.0, float(held_nodes.size()) * 0.11, 0.0)
	carry_anchor.add_child(m)
	held_nodes.append(m)
	held_types.append(ptype)


func _pop_pizza() -> String:
	if held_nodes.is_empty():
		return ""
	var top: Node3D = held_nodes.pop_back()
	var ptype: String = held_types.pop_back()
	if is_instance_valid(top):
		top.queue_free()
	return ptype
