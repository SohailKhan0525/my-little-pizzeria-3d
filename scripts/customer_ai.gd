class_name CustomerAI
extends Node3D

enum State {
	TO_COUNTER,
	WAITING_COUNTER,
	TO_TABLE,
	WAITING_TABLE,
	EATING,
	LEAVING,
}

var state: int = State.TO_COUNTER
var target_pos: Vector3 = Vector3.ZERO
var exit_pos: Vector3 = Vector3(0.0, 0.0, 10.5)
var pizzas_needed: int = 1
var pizzas_received: int = 0
var eat_timer: float = 0.0
var move_speed: float = 3.1

var assigned_table: Node3D = null
var assigned_seat_idx: int = -1

var visual_root: Node3D
var bubble_label: Label3D
var _walk_phase: float = 0.0


func setup_counter(start_pos: Vector3, queue_pos: Vector3, exit_p: Vector3, order_qty: int) -> void:
	position = start_pos
	target_pos = queue_pos
	exit_pos = exit_p
	pizzas_needed = order_qty
	state = State.TO_COUNTER


func setup_table(start_pos: Vector3, table_node: Node3D, seat_idx: int, seat_pos: Vector3, exit_p: Vector3, order_qty: int) -> void:
	position = start_pos
	assigned_table = table_node
	assigned_seat_idx = seat_idx
	target_pos = seat_pos
	exit_pos = exit_p
	pizzas_needed = order_qty
	state = State.TO_TABLE


func _ready() -> void:
	visual_root = Node3D.new()
	add_child(visual_root)

	var model := ModelLoader.instantiate_model("customer")
	visual_root.add_child(model)
	_tint_customer_outfit(model)

	bubble_label = Label3D.new()
	bubble_label.position = Vector3(0.0, 2.05, 0.0)
	bubble_label.billboard = BaseMaterial3D.BILLBOARD_ENABLED
	bubble_label.font_size = 42
	bubble_label.outline_size = 10
	add_child(bubble_label)
	_refresh_bubble()


func _tint_customer_outfit(root: Node) -> void:
	var palette: Array[Color] = [
		Color(0.24, 0.56, 0.86),
		Color(0.86, 0.34, 0.42),
		Color(0.56, 0.36, 0.82),
		Color(0.92, 0.56, 0.18),
		Color(0.22, 0.68, 0.62),
	]
	var chosen: Color = palette[randi() % palette.size()]
	_apply_tint_recursive(root, chosen)


func _apply_tint_recursive(node: Node, col: Color) -> void:
	if node is MeshInstance3D:
		var mi := node as MeshInstance3D
		var mesh_name: String = String(mi.name)
		if mesh_name.contains("Torso") or mesh_name.contains("Arm"):
			var mat := StandardMaterial3D.new()
			mat.albedo_color = col
			mat.roughness = 0.6
			mi.material_override = mat
	for child in node.get_children():
		_apply_tint_recursive(child, col)


func update_queue_target(new_pos: Vector3) -> void:
	target_pos = new_pos
	if state == State.WAITING_COUNTER:
		state = State.TO_COUNTER


func is_waiting_for_service() -> bool:
	return state == State.WAITING_COUNTER or state == State.WAITING_TABLE


func receive_pizza() -> bool:
	pizzas_received += 1
	_refresh_bubble()
	if pizzas_received >= pizzas_needed:
		if state == State.WAITING_COUNTER:
			state = State.LEAVING
			target_pos = exit_pos
			bubble_label.text = "YUM!"
			bubble_label.modulate = Color(0.55, 1.0, 0.55)
			return true
		elif state == State.WAITING_TABLE:
			state = State.EATING
			eat_timer = 3.8
			bubble_label.text = "EATING..."
			bubble_label.modulate = Color(1.0, 0.88, 0.42)
			return true
	return false


func _refresh_bubble() -> void:
	if bubble_label == null:
		return
	var left: int = maxi(0, pizzas_needed - pizzas_received)
	if left > 0:
		bubble_label.text = "PIZZA x%d" % left
		bubble_label.modulate = Color(1.0, 0.96, 0.80)
	else:
		bubble_label.text = "THANKS!"
		bubble_label.modulate = Color(0.55, 1.0, 0.62)


func _process(delta: float) -> void:
	match state:
		State.TO_COUNTER, State.TO_TABLE, State.LEAVING:
			var flat_target := Vector3(target_pos.x, 0.0, target_pos.z)
			var flat_pos := Vector3(global_position.x, 0.0, global_position.z)
			var dist: float = flat_pos.distance_to(flat_target)
			if dist > 0.12:
				var dir: Vector3 = (flat_target - flat_pos).normalized()
				global_position += dir * move_speed * delta
				var desired_yaw: float = atan2(dir.x, dir.z)
				rotation.y = lerp_angle(rotation.y, desired_yaw, clampf(delta * 10.0, 0.0, 1.0))
				_walk_phase += delta * 10.0
				visual_root.position.y = absf(sin(_walk_phase)) * 0.09
			else:
				visual_root.position.y = 0.0
				if state == State.TO_COUNTER:
					state = State.WAITING_COUNTER
					rotation.y = PI
				elif state == State.TO_TABLE:
					state = State.WAITING_TABLE
					if assigned_table != null and is_instance_valid(assigned_table):
						var look_dir: Vector3 = assigned_table.global_position - global_position
						rotation.y = atan2(look_dir.x, look_dir.z)
				elif state == State.LEAVING:
					queue_free()

		State.EATING:
			eat_timer -= delta
			visual_root.position.y = absf(sin(Time.get_ticks_msec() * 0.008)) * 0.05
			if eat_timer <= 0.0:
				if assigned_table != null and is_instance_valid(assigned_table):
					assigned_table.release_seat(assigned_seat_idx)
				state = State.LEAVING
				target_pos = exit_pos
				bubble_label.text = "DELICIOUS!"
				bubble_label.modulate = Color(0.55, 1.0, 0.62)
