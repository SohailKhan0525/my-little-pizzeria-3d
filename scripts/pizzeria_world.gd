class_name PizzeriaWorld
extends Node3D

signal toast_requested(msg: String)

var ovens: Array = []
var tables: Array = []
var unlock_pads: Array = []
var cash_piles: Array = []
var helpers: Array = []
var customers: Array = []

var counter: WorldStations.CounterStation
var trash_bin: WorldStations.TrashStation
var decor_root: Node3D

var _spawn_timer: float = 1.2


func _ready() -> void:
	_build_environment_and_lights()
	_build_restaurant_architecture()
	_build_initial_stations()
	_setup_unlock_pads()
	_restore_unlocked_stations()


func _mat(col: Color, rough: float = 0.72, metal: float = 0.0) -> StandardMaterial3D:
	var m := StandardMaterial3D.new()
	m.albedo_color = col
	m.roughness = rough
	m.metallic = metal
	return m


func _add_box(parent: Node3D, sz: Vector3, pos: Vector3, mat: Material, with_collision: bool = false) -> MeshInstance3D:
	var mi := MeshInstance3D.new()
	var bm := BoxMesh.new()
	bm.size = sz
	mi.mesh = bm
	mi.material_override = mat
	mi.position = pos
	parent.add_child(mi)
	if with_collision:
		var body := StaticBody3D.new()
		var cs := CollisionShape3D.new()
		var sh := BoxShape3D.new()
		sh.size = sz
		cs.shape = sh
		body.add_child(cs)
		body.position = pos
		parent.add_child(body)
	return mi


func _build_environment_and_lights() -> void:
	var world_env := WorldEnvironment.new()
	var env := Environment.new()
	var sky := Sky.new()
	var sky_mat := ProceduralSkyMaterial.new()
	sky_mat.sky_top_color = Color(0.45, 0.73, 0.96)
	sky_mat.sky_horizon_color = Color(0.98, 0.87, 0.72)
	sky_mat.ground_bottom_color = Color(0.68, 0.56, 0.44)
	sky_mat.ground_horizon_color = Color(0.94, 0.84, 0.70)
	sky.sky_material = sky_mat
	env.sky = sky
	env.background_mode = Environment.BG_SKY
	env.ambient_light_source = Environment.AMBIENT_SOURCE_COLOR
	env.ambient_light_color = Color(1.0, 0.94, 0.86)
	env.ambient_light_energy = 0.65
	env.tonemap_mode = Environment.TONE_MAPPER_ACES
	world_env.environment = env
	add_child(world_env)

	var sun := DirectionalLight3D.new()
	sun.light_color = Color(1.0, 0.95, 0.85)
	sun.light_energy = 1.25
	sun.shadow_enabled = true
	sun.rotation_degrees = Vector3(-52.0, 28.0, 0.0)
	add_child(sun)


func _build_restaurant_architecture() -> void:
	var arch := Node3D.new()
	arch.name = "Architecture"
	add_child(arch)

	# Outer sunlit terrace grass & cobblestone sidewalk
	_add_box(arch, Vector3(36.0, 0.2, 34.0), Vector3(0.0, -0.14, 2.0), _mat(Color(0.44, 0.68, 0.34), 0.9))
	_add_box(arch, Vector3(16.0, 0.08, 6.2), Vector3(0.0, -0.04, 9.6), _mat(Color(0.76, 0.72, 0.66), 0.88))

	# Dining room warm oak floor (z: 0.0 to 6.6)
	_add_box(arch, Vector3(14.0, 0.10, 6.8), Vector3(0.0, -0.05, 3.3), _mat(Color(0.74, 0.52, 0.32), 0.62))

	# Kitchen checkered terracotta & cream tiles (z: -6.8 to 0.0)
	var tile_a := _mat(Color(0.96, 0.92, 0.84), 0.55)
	var tile_b := _mat(Color(0.84, 0.42, 0.28), 0.58)
	for ix in range(-7, 7):
		for iz in range(-7, 0):
			var use_a: bool = ((ix + iz) % 2) == 0
			_add_box(arch, Vector3(1.0, 0.10, 1.0), Vector3(float(ix) + 0.5, -0.05, float(iz) + 0.5), tile_a if use_a else tile_b)

	# Warm stucco & brick walls with open front archway
	var wall_cream := _mat(Color(0.96, 0.90, 0.78), 0.80)
	var wall_brick := _mat(Color(0.72, 0.30, 0.20), 0.82)
	var trim_wood := _mat(Color(0.42, 0.24, 0.14), 0.68)

	# Back wall
	_add_box(arch, Vector3(14.4, 3.4, 0.4), Vector3(0.0, 1.7, -7.0), wall_cream, true)
	_add_box(arch, Vector3(14.4, 1.0, 0.46), Vector3(0.0, 0.5, -6.98), wall_brick)
	# Left & Right walls
	_add_box(arch, Vector3(0.4, 3.2, 14.0), Vector3(-7.0, 1.6, -0.2), wall_cream, true)
	_add_box(arch, Vector3(0.4, 3.2, 14.0), Vector3(7.0, 1.6, -0.2), wall_cream, true)
	# Front wall segments leaving a wide 4.4m doorway in the center
	_add_box(arch, Vector3(4.8, 3.0, 0.4), Vector3(-4.6, 1.5, 6.7), wall_brick, true)
	_add_box(arch, Vector3(4.8, 3.0, 0.4), Vector3(4.6, 1.5, 6.7), wall_brick, true)
	_add_box(arch, Vector3(5.2, 0.5, 0.5), Vector3(0.0, 2.85, 6.7), trim_wood)

	# Striped red & white pizzeria entrance awning
	var aw_red := _mat(Color(0.86, 0.18, 0.16), 0.65)
	var aw_white := _mat(Color(0.98, 0.97, 0.95), 0.65)
	for i in range(9):
		var sx: float = -4.0 + float(i) * 1.0
		var stripe := _add_box(arch, Vector3(1.0, 0.12, 1.55), Vector3(sx, 2.75, 7.55), aw_red if (i % 2 == 0) else aw_white)
		stripe.rotation_degrees.x = 18.0

	# Signboard above entrance
	var sign_lbl := WorldStations.make_label("MY LITTLE PIZZERIA", Vector3(0.0, 3.55, 6.95), Color(1.0, 0.94, 0.72), 68)
	sign_lbl.billboard = BaseMaterial3D.BILLBOARD_DISABLED
	arch.add_child(sign_lbl)

	# Entrance potted Mediterranean plants
	for px in [-3.1, 3.1]:
		var plant := ModelLoader.instantiate_model("pizzeria_plant")
		plant.position = Vector3(px, 0.0, 7.55)
		arch.add_child(plant)

	decor_root = Node3D.new()
	decor_root.name = "VIPDecor"
	decor_root.visible = false
	add_child(decor_root)
	for dp in [Vector3(-5.8, 0.0, -5.6), Vector3(5.8, 0.0, -5.6), Vector3(-5.8, 0.0, 5.4), Vector3(5.8, 0.0, 5.4)]:
		var p := ModelLoader.instantiate_model("pizzeria_plant")
		p.position = dp
		decor_root.add_child(p)


func _build_initial_stations() -> void:
	# Primary Brick Oven (Kitchen left-back)
	_spawn_oven(Vector3(-3.0, 0.0, -5.2))

	# Serving Counter (Center dividing kitchen and dining hall)
	counter = WorldStations.CounterStation.new()
	counter.position = Vector3(0.0, 0.0, -0.4)
	counter.pizza_sold.connect(_on_spawn_cash)
	add_child(counter)

	# Kitchen Trash Bin
	trash_bin = WorldStations.TrashStation.new()
	trash_bin.position = Vector3(-5.5, 0.0, -2.8)
	add_child(trash_bin)

	# Starter Dining Table #1 (Dining hall left)
	_spawn_table(Vector3(-3.6, 0.0, 3.1))


func _spawn_oven(pos: Vector3) -> void:
	var ov := WorldStations.OvenStation.new()
	ov.position = pos
	add_child(ov)
	ovens.append(ov)
	_pop_in(ov)


func _spawn_table(pos: Vector3) -> void:
	var tbl := WorldStations.DiningTableStation.new()
	tbl.position = pos
	tbl.tip_dropped.connect(_on_spawn_cash)
	add_child(tbl)
	tables.append(tbl)
	_pop_in(tbl)


func _spawn_helper(role: int, pos: Vector3) -> void:
	var h := HelperAI.new()
	h.setup(role, pos)
	add_child(h)
	helpers.append(h)
	_pop_in(h)


func _pop_in(node: Node3D) -> void:
	node.scale = Vector3(0.1, 0.1, 0.1)
	var tw := create_tween()
	tw.tween_property(node, "scale", Vector3.ONE, 0.38).set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)


func _setup_unlock_pads() -> void:
	var specs: Array = [
		{"id": "table_2", "name": "TABLE #2", "cost": 55, "pos": Vector3(3.6, 0.0, 3.1)},
		{"id": "oven_2", "name": "BRICK OVEN #2", "cost": 110, "pos": Vector3(2.8, 0.0, -5.2)},
		{"id": "helper_waiter", "name": "HIRE WAITER", "cost": 145, "pos": Vector3(4.6, 0.0, -0.4)},
		{"id": "table_3", "name": "TABLE #3", "cost": 200, "pos": Vector3(-3.6, 0.0, 5.2)},
		{"id": "helper_baker", "name": "HIRE BAKER", "cost": 260, "pos": Vector3(-4.6, 0.0, -0.4)},
		{"id": "table_4", "name": "TABLE #4", "cost": 340, "pos": Vector3(3.6, 0.0, 5.2)},
		{"id": "decor_vip", "name": "VIP DECOR (+35%)", "cost": 450, "pos": Vector3(0.0, 0.0, 5.8)},
	]
	for spec in specs:
		var uid: String = String(spec["id"])
		if not GameState.is_unlocked(uid):
			var pad := WorldStations.UnlockPad.new()
			pad.setup(uid, String(spec["name"]), int(spec["cost"]), spec["pos"])
			pad.unlocked.connect(_on_pad_unlocked)
			add_child(pad)
			unlock_pads.append(pad)


func _restore_unlocked_stations() -> void:
	if GameState.is_unlocked("table_2"):
		_spawn_table(Vector3(3.6, 0.0, 3.1))
	if GameState.is_unlocked("oven_2"):
		_spawn_oven(Vector3(2.8, 0.0, -5.2))
	if GameState.is_unlocked("helper_waiter"):
		_spawn_helper(HelperAI.Role.WAITER, Vector3(3.8, 0.0, 0.8))
	if GameState.is_unlocked("table_3"):
		_spawn_table(Vector3(-3.6, 0.0, 5.2))
	if GameState.is_unlocked("helper_baker"):
		_spawn_helper(HelperAI.Role.BAKER, Vector3(-2.6, 0.0, -2.5))
	if GameState.is_unlocked("table_4"):
		_spawn_table(Vector3(3.6, 0.0, 5.2))
	if GameState.is_unlocked("decor_vip"):
		decor_root.visible = true


func _on_pad_unlocked(uid: String, pad_node: Node3D) -> void:
	unlock_pads.erase(pad_node)
	match uid:
		"table_2":
			_spawn_table(Vector3(3.6, 0.0, 3.1))
			toast_requested.emit("Dining Table #2 Unlocked!")
		"oven_2":
			_spawn_oven(Vector3(2.8, 0.0, -5.2))
			toast_requested.emit("Brick Oven #2 Unlocked!")
		"helper_waiter":
			_spawn_helper(HelperAI.Role.WAITER, Vector3(3.8, 0.0, 0.8))
			toast_requested.emit("Waiter Hired! Collects cash & serves tables!")
		"table_3":
			_spawn_table(Vector3(-3.6, 0.0, 5.2))
			toast_requested.emit("Dining Table #3 Unlocked!")
		"helper_baker":
			_spawn_helper(HelperAI.Role.BAKER, Vector3(-2.6, 0.0, -2.5))
			toast_requested.emit("Baker Hired! Stocks counter from ovens!")
		"table_4":
			_spawn_table(Vector3(3.6, 0.0, 5.2))
			toast_requested.emit("Dining Table #4 Unlocked!")
		"decor_vip":
			decor_root.visible = true
			toast_requested.emit("VIP Decor Active! +35% Pizza Prices!")


func _on_spawn_cash(cash_pos: Vector3, amount: int) -> void:
	var pile := WorldStations.CashPile.new()
	pile.setup(amount, cash_pos)
	pile.collected.connect(_on_cash_collected)
	add_child(pile)
	cash_piles.append(pile)


func _on_cash_collected(amount: int, world_pos: Vector3) -> void:
	var pop := WorldStations.make_label("+$%d" % amount, world_pos + Vector3(0.0, 0.6, 0.0), Color(0.45, 1.0, 0.55), 48)
	add_child(pop)
	var tw := create_tween()
	tw.tween_property(pop, "position:y", pop.position.y + 1.2, 0.65).set_ease(Tween.EASE_OUT)
	tw.parallel().tween_property(pop, "modulate:a", 0.0, 0.65)
	tw.tween_callback(pop.queue_free)


func tick_world(delta: float, player: PlayerController) -> void:
	for ov in ovens:
		if is_instance_valid(ov):
			ov.tick_station(delta, player)

	if is_instance_valid(counter):
		counter.tick_station(delta, player)

	for tbl in tables:
		if is_instance_valid(tbl):
			tbl.tick_station(delta, player)

	if is_instance_valid(trash_bin):
		trash_bin.tick_trash(delta, player)

	var pidx: int = unlock_pads.size() - 1
	while pidx >= 0:
		if is_instance_valid(unlock_pads[pidx]):
			unlock_pads[pidx].tick_pad(delta, player)
		else:
			unlock_pads.remove_at(pidx)
		pidx -= 1

	var collectors: Array = [player]
	for h in helpers:
		if is_instance_valid(h):
			h.tick_helper(delta, ovens, counter, tables, cash_piles)
			if h.role == HelperAI.Role.WAITER:
				collectors.append(h)

	var cidx: int = cash_piles.size() - 1
	while cidx >= 0:
		if is_instance_valid(cash_piles[cidx]):
			cash_piles[cidx].tick_cash(delta, collectors)
		else:
			cash_piles.remove_at(cidx)
		cidx -= 1

	# Clean customer array and spawn lively flow of guests
	var kidx: int = customers.size() - 1
	while kidx >= 0:
		if not is_instance_valid(customers[kidx]):
			customers.remove_at(kidx)
		kidx -= 1

	_spawn_timer -= delta
	if _spawn_timer <= 0.0:
		_try_spawn_customer()
		var max_active: int = 4 + tables.size() * 2
		_spawn_timer = 2.6 if customers.size() < max_active / 2 else 3.8


func _try_spawn_customer() -> void:
	var start_pos := Vector3(randf_range(-2.2, 2.2), 0.0, 10.6)
	var exit_pos := Vector3(randf_range(-4.0, 4.0), 0.0, 11.2)
	var qty: int = 1 if randf() < 0.65 else 2

	# 50% chance to prefer a dining table if any seat is open
	var prefer_table: bool = randf() < 0.55
	if prefer_table:
		for tbl in tables:
			var seat_idx: int = tbl.get_free_seat_index()
			if seat_idx != -1:
				var cust := CustomerAI.new()
				var seat_world: Vector3 = tbl.claim_seat(seat_idx, cust)
				cust.setup_table(start_pos, tbl, seat_idx, seat_world, exit_pos, qty)
				add_child(cust)
				customers.append(cust)
				return

	# Otherwise queue at serving counter
	if is_instance_valid(counter) and counter.has_queue_space():
		var cust := CustomerAI.new()
		var slot: int = counter.add_to_queue(cust)
		cust.setup_counter(start_pos, counter.get_queue_world_pos(slot), exit_pos, qty)
		add_child(cust)
		customers.append(cust)
