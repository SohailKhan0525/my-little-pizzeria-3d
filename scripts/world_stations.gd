class_name WorldStations
extends RefCounted


static func make_pad_ring(radius: float, col: Color) -> MeshInstance3D:
	var mi := MeshInstance3D.new()
	var cyl := CylinderMesh.new()
	cyl.top_radius = radius
	cyl.bottom_radius = radius
	cyl.height = 0.04
	cyl.radial_segments = 28
	mi.mesh = cyl
	var mat := StandardMaterial3D.new()
	mat.albedo_color = Color(col.r, col.g, col.b, 0.42)
	mat.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	mat.emission_enabled = true
	mat.emission = col
	mat.emission_energy_multiplier = 0.65
	mat.roughness = 0.35
	mi.material_override = mat
	mi.position.y = 0.025
	return mi


static func make_label(txt: String, pos: Vector3, col: Color = Color.WHITE, fsize: int = 40) -> Label3D:
	var lbl := Label3D.new()
	lbl.text = txt
	lbl.position = pos
	lbl.billboard = BaseMaterial3D.BILLBOARD_ENABLED
	lbl.font_size = fsize
	lbl.outline_size = 10
	lbl.modulate = col
	return lbl


class OvenStation extends Node3D:
	const MAX_STOCK := 6
	var pickup_pos: Vector3 = Vector3(0.0, 0.0, 1.75)
	var stock_anchor: Node3D
	var stock_nodes: Array[Node3D] = []
	var stock_types: Array[String] = []
	var status_label: Label3D
	var fire_light: OmniLight3D
	var pad_mesh: MeshInstance3D

	var _bake_timer: float = 0.0
	var _transfer_cd: float = 0.0
	var _toggle_type: bool = false

	func _ready() -> void:
		var model := ModelLoader.instantiate_model("brick_oven")
		add_child(model)

		fire_light = OmniLight3D.new()
		fire_light.light_color = Color(1.0, 0.52, 0.14)
		fire_light.light_energy = 2.4
		fire_light.omni_range = 4.5
		fire_light.position = Vector3(0.0, 1.15, 0.85)
		add_child(fire_light)

		stock_anchor = Node3D.new()
		stock_anchor.position = Vector3(0.0, 0.92, 1.02)
		add_child(stock_anchor)

		pad_mesh = WorldStations.make_pad_ring(1.05, Color(1.0, 0.56, 0.18))
		pad_mesh.position = Vector3(pickup_pos.x, 0.025, pickup_pos.z)
		add_child(pad_mesh)

		status_label = WorldStations.make_label("BAKING...", Vector3(0.0, 2.7, 0.2), Color(1.0, 0.90, 0.62), 38)
		add_child(status_label)

		# Start with 2 hot pizzas ready so player gets instant gratification!
		_spawn_baked_pizza()
		_spawn_baked_pizza()

	func get_pickup_world_pos() -> Vector3:
		return global_position + pickup_pos

	func has_pizza() -> bool:
		return not stock_nodes.is_empty()

	func take_one_pizza() -> String:
		if stock_nodes.is_empty():
			return ""
		var top: Node3D = stock_nodes.pop_back()
		var ptype: String = stock_types.pop_back()
		if is_instance_valid(top):
			top.queue_free()
		return ptype

	func tick_station(delta: float, player: PlayerController) -> void:
		# Flicker firelight subtly
		fire_light.light_energy = 2.2 + sin(Time.get_ticks_msec() * 0.012) * 0.45

		var bake_time: float = GameState.get_oven_bake_time()
		if stock_nodes.size() < MAX_STOCK:
			_bake_timer += delta
			var pct: int = int(clampf(_bake_timer / bake_time, 0.0, 1.0) * 100.0)
			status_label.text = "HOT %d/%d (%d%%)" % [stock_nodes.size(), MAX_STOCK, pct]
			if _bake_timer >= bake_time:
				_bake_timer = 0.0
				_spawn_baked_pizza()
				SoundFX.play_oven_done()
		else:
			status_label.text = "READY %d/%d" % [stock_nodes.size(), MAX_STOCK]

		# Transfer to player when standing on pickup pad
		_transfer_cd = maxf(0.0, _transfer_cd - delta)
		if player != null and _transfer_cd <= 0.0 and not stock_nodes.is_empty() and player.can_pickup_pizza():
			var d: float = player.global_position.distance_to(get_pickup_world_pos())
			if d < 1.45:
				var ptype: String = take_one_pizza()
				if ptype != "":
					player.add_pizza(ptype)
					_transfer_cd = 0.18

	func _spawn_baked_pizza() -> void:
		_toggle_type = not _toggle_type
		var ptype: String = "pizza_pepperoni" if _toggle_type else "pizza_margherita"
		var p := ModelLoader.instantiate_model(ptype)
		p.position = Vector3(0.0, float(stock_nodes.size()) * 0.095, 0.0)
		stock_anchor.add_child(p)
		stock_nodes.append(p)
		stock_types.append(ptype)


class CounterStation extends Node3D:
	signal pizza_sold(cash_pos: Vector3, amount: int)

	const MAX_RACK := 6
	var serve_pad_offset: Vector3 = Vector3(0.0, 0.0, -1.35)
	var cash_drop_offset: Vector3 = Vector3(1.55, 0.0, -1.25)
	var rack_anchor: Node3D
	var rack_nodes: Array[Node3D] = []
	var rack_types: Array[String] = []
	var queue_slots: Array[Vector3] = [
		Vector3(0.0, 0.0, 1.45),
		Vector3(0.0, 0.0, 2.55),
		Vector3(0.0, 0.0, 3.65),
		Vector3(0.0, 0.0, 4.75),
	]
	var queued_customers: Array = []
	var status_label: Label3D

	var _serve_cd: float = 0.0
	var _deposit_cd: float = 0.0

	func _ready() -> void:
		var model := ModelLoader.instantiate_model("serving_counter")
		add_child(model)

		rack_anchor = Node3D.new()
		rack_anchor.position = Vector3(-0.65, 1.06, 0.0)
		add_child(rack_anchor)

		var pad := WorldStations.make_pad_ring(1.15, Color(0.20, 0.85, 0.42))
		pad.position = Vector3(serve_pad_offset.x, 0.025, serve_pad_offset.z)
		add_child(pad)

		status_label = WorldStations.make_label("SERVE COUNTER", Vector3(0.0, 2.15, 0.0), Color(0.85, 1.0, 0.86), 36)
		add_child(status_label)

	func get_serve_pad_world_pos() -> Vector3:
		return global_position + serve_pad_offset

	func get_queue_world_pos(slot_index: int) -> Vector3:
		var idx: int = clampi(slot_index, 0, queue_slots.size() - 1)
		return global_position + queue_slots[idx]

	func has_queue_space() -> bool:
		return queued_customers.size() < queue_slots.size()

	func add_to_queue(cust: Node3D) -> int:
		queued_customers.append(cust)
		return queued_customers.size() - 1

	func deposit_pizza_to_rack(ptype: String) -> bool:
		if rack_nodes.size() >= MAX_RACK:
			return false
		var box := ModelLoader.instantiate_model("pizza_box")
		box.position = Vector3(0.0, float(rack_nodes.size()) * 0.095, 0.0)
		rack_anchor.add_child(box)
		rack_nodes.append(box)
		rack_types.append(ptype)
		return true

	func take_from_rack() -> String:
		if rack_nodes.is_empty():
			return ""
		var top: Node3D = rack_nodes.pop_back()
		var ptype: String = rack_types.pop_back()
		if is_instance_valid(top):
			top.queue_free()
		return ptype

	func tick_station(delta: float, player: PlayerController) -> void:
		_serve_cd = maxf(0.0, _serve_cd - delta)
		_deposit_cd = maxf(0.0, _deposit_cd - delta)

		# Clean dead references
		var idx: int = queued_customers.size() - 1
		while idx >= 0:
			if not is_instance_valid(queued_customers[idx]):
				queued_customers.remove_at(idx)
			idx -= 1

		var player_at_counter: bool = false
		if player != null:
			player_at_counter = player.global_position.distance_to(get_serve_pad_world_pos()) < 1.55

		# Allow player to stock counter tray rack if no one is immediately served
		if player_at_counter and _deposit_cd <= 0.0 and player.get_pizza_count() > 0 and rack_nodes.size() < MAX_RACK:
			var ptype: String = player.take_pizza()
			if ptype != "":
				deposit_pizza_to_rack(ptype)
				SoundFX.play_pickup()
				_deposit_cd = 0.20

		# Serve front queued customer when player is at counter OR rack has stock
		if not queued_customers.is_empty() and _serve_cd <= 0.0:
			var front = queued_customers[0]
			if front.is_waiting_for_service():
				var served_one: bool = false
				if not rack_nodes.is_empty():
					take_from_rack()
					served_one = true
				elif player_at_counter and player.get_pizza_count() > 0:
					player.take_pizza()
					served_one = true
				if served_one:
					_serve_cd = 0.32
					var finished: bool = front.receive_pizza()
					var price: int = GameState.get_pizza_price()
					GameState.record_served(1)
					SoundFX.play_serve()
					var drop_pos: Vector3 = global_position + cash_drop_offset + Vector3(randf_range(-0.4, 0.4), 0.0, randf_range(-0.4, 0.4))
					pizza_sold.emit(drop_pos, price)
					if finished:
						queued_customers.remove_at(0)
						for qi in range(queued_customers.size()):
							queued_customers[qi].update_queue_target(get_queue_world_pos(qi))

		status_label.text = "COUNTER • RACK %d/%d" % [rack_nodes.size(), MAX_RACK]


class DiningTableStation extends Node3D:
	signal tip_dropped(cash_pos: Vector3, amount: int)

	var seat_offsets: Array[Vector3] = [Vector3(-1.02, 0.0, 0.0), Vector3(1.02, 0.0, 0.0)]
	var occupants: Array = [null, null]
	var table_pizza_nodes: Array[Node3D] = []
	var serve_pad: MeshInstance3D
	var _serve_cd: float = 0.0

	func _ready() -> void:
		var model := ModelLoader.instantiate_model("dining_table")
		add_child(model)
		serve_pad = WorldStations.make_pad_ring(1.55, Color(0.95, 0.72, 0.22))
		serve_pad.visible = false
		add_child(serve_pad)

	func get_free_seat_index() -> int:
		for i in range(occupants.size()):
			if occupants[i] == null or not is_instance_valid(occupants[i]):
				occupants[i] = null
				return i
		return -1

	func claim_seat(seat_idx: int, cust: Node3D) -> Vector3:
		occupants[seat_idx] = cust
		return global_position + seat_offsets[seat_idx]

	func release_seat(seat_idx: int) -> void:
		if seat_idx >= 0 and seat_idx < occupants.size():
			occupants[seat_idx] = null
		# Clear finished plates when both seats leave
		if occupants[0] == null and occupants[1] == null:
			for p in table_pizza_nodes:
				if is_instance_valid(p):
					p.queue_free()
			table_pizza_nodes.clear()

	func has_hungry_diner() -> bool:
		for occ in occupants:
			if occ != null and is_instance_valid(occ) and occ.is_waiting_for_service():
				return true
		return false

	func serve_one_diner(ptype: String) -> bool:
		for i in range(occupants.size()):
			var occ = occupants[i]
			if occ != null and is_instance_valid(occ) and occ.is_waiting_for_service():
				var p := ModelLoader.instantiate_model(ptype if ptype != "" else "pizza_margherita")
				p.scale = Vector3(0.75, 0.75, 0.75)
				p.position = Vector3(-0.28 if i == 0 else 0.28, 0.84, randf_range(-0.15, 0.15))
				add_child(p)
				table_pizza_nodes.append(p)
				occ.receive_pizza()
				GameState.record_served(1)
				SoundFX.play_serve()
				# Dine-in pays a 25% tip bonus!
				var payout: int = int(round(float(GameState.get_pizza_price()) * 1.25))
				var cash_pos: Vector3 = global_position + Vector3(randf_range(-0.7, 0.7), 0.0, 1.35)
				tip_dropped.emit(cash_pos, payout)
				return true
		return false

	func tick_station(delta: float, player: PlayerController) -> void:
		_serve_cd = maxf(0.0, _serve_cd - delta)
		var hungry: bool = has_hungry_diner()
		serve_pad.visible = hungry
		if hungry and player != null and _serve_cd <= 0.0 and player.get_pizza_count() > 0:
			if player.global_position.distance_to(global_position) < 2.25:
				var ptype: String = player.take_pizza()
				if serve_one_diner(ptype):
					_serve_cd = 0.28


class UnlockPad extends Node3D:
	signal unlocked(unlock_id: String, pad_node: Node3D)

	var unlock_id: String = ""
	var display_name: String = ""
	var total_cost: int = 60
	var paid: int = 0
	var label: Label3D
	var pad_mesh: MeshInstance3D
	var _tick_cd: float = 0.0

	func setup(id: String, title: String, cost: int, pos: Vector3) -> void:
		unlock_id = id
		display_name = title
		total_cost = cost
		paid = int(GameState.pad_paid.get(id, 0))
		position = pos

	func _ready() -> void:
		pad_mesh = WorldStations.make_pad_ring(1.15, Color(0.18, 0.82, 0.92))
		add_child(pad_mesh)
		label = WorldStations.make_label("", Vector3(0.0, 0.95, 0.0), Color(0.95, 0.98, 1.0), 40)
		add_child(label)
		_refresh_text()

	func _refresh_text() -> void:
		var rem: int = maxi(0, total_cost - paid)
		label.text = "%s\n$%d" % [display_name, rem]

	func tick_pad(delta: float, player: PlayerController) -> void:
		_tick_cd = maxf(0.0, _tick_cd - delta)
		var pulse: float = 1.0 + sin(Time.get_ticks_msec() * 0.006) * 0.06
		pad_mesh.scale = Vector3(pulse, 1.0, pulse)

		if player == null or _tick_cd > 0.0:
			return
		if player.global_position.distance_to(global_position) < 1.35:
			var rem: int = total_cost - paid
			if rem > 0 and GameState.money > 0:
				var chunk: int = mini(rem, mini(GameState.money, maxi(2, int(ceil(float(total_cost) / 22.0)))))
				if GameState.spend_money(chunk):
					paid += chunk
					GameState.pad_paid[unlock_id] = paid
					_refresh_text()
					SoundFX.play_tick(float(paid) / float(max(1, total_cost)))
					_tick_cd = 0.055
					if paid >= total_cost:
						SoundFX.play_unlock()
						GameState.complete_unlock(unlock_id)
						unlocked.emit(unlock_id, self)
						queue_free()


class CashPile extends Node3D:
	signal collected(amount: int, world_pos: Vector3)

	var amount: int = 12
	var _magnet_target: Node3D = null
	var _bob_offset: float = 0.0

	func setup(val: int, pos: Vector3) -> void:
		amount = val
		position = pos
		_bob_offset = randf() * TAU

	func _ready() -> void:
		var model := ModelLoader.instantiate_model("cash_stack")
		model.scale = Vector3(1.15, 1.15, 1.15)
		add_child(model)

	func tick_cash(delta: float, collectors: Array) -> void:
		rotate_y(delta * 1.9)
		if _magnet_target == null:
			position.y = 0.08 + sin(Time.get_ticks_msec() * 0.006 + _bob_offset) * 0.06
			for c in collectors:
				if c != null and is_instance_valid(c):
					if global_position.distance_to(c.global_position) < 2.15:
						_magnet_target = c
						break
		else:
			if not is_instance_valid(_magnet_target):
				_magnet_target = null
				return
			var dest: Vector3 = _magnet_target.global_position + Vector3(0.0, 0.9, 0.0)
			global_position = global_position.move_toward(dest, delta * 14.0)
			if global_position.distance_to(dest) < 0.45:
				GameState.add_money(amount)
				SoundFX.play_cash()
				collected.emit(amount, global_position)
				queue_free()


class TrashStation extends Node3D:
	var _clear_timer: float = 0.0

	func _ready() -> void:
		var pad := WorldStations.make_pad_ring(0.82, Color(0.92, 0.28, 0.24))
		add_child(pad)
		var bin := MeshInstance3D.new()
		var cyl := CylinderMesh.new()
		cyl.top_radius = 0.30
		cyl.bottom_radius = 0.24
		cyl.height = 0.62
		bin.mesh = cyl
		var mat := StandardMaterial3D.new()
		mat.albedo_color = Color(0.32, 0.34, 0.38)
		mat.roughness = 0.55
		bin.material_override = mat
		bin.position = Vector3(0.0, 0.31, 0.0)
		add_child(bin)
		var lbl := WorldStations.make_label("BIN", Vector3(0.0, 1.1, 0.0), Color(1.0, 0.72, 0.70), 34)
		add_child(lbl)

	func tick_trash(delta: float, player: PlayerController) -> void:
		if player == null or player.get_pizza_count() == 0:
			_clear_timer = 0.0
			return
		if player.global_position.distance_to(global_position) < 1.15:
			_clear_timer += delta
			if _clear_timer >= 0.65:
				_clear_timer = 0.0
				player.clear_pizzas()
				SoundFX.play_error()
		else:
			_clear_timer = 0.0
