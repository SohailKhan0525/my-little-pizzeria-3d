extends Node3D

var world: PizzeriaWorld
var player: PlayerController
var cam: Camera3D
var joystick: VirtualJoystick
var hud: GameHUD

var _smoke_test: bool = false
var _smoke_frames: int = 0
var _third_person_offset := Vector3(0.0, 9.6, 8.8)


func _ready() -> void:
	var args: PackedStringArray = OS.get_cmdline_user_args()
	_smoke_test = args.has("--smoke-test") or DisplayServer.get_name() == "headless"

	world = PizzeriaWorld.new()
	world.name = "PizzeriaWorld"
	add_child(world)

	player = PlayerController.new()
	player.name = "ChefPlayer"
	player.position = Vector3(0.0, 0.0, -2.2)
	add_child(player)

	cam = Camera3D.new()
	cam.name = "MainCamera"
	cam.fov = 52.0
	cam.near = 0.08
	cam.far = 120.0
	cam.position = player.position + _third_person_offset
	add_child(cam)
	cam.look_at(player.position + Vector3(0.0, 0.8, 0.0), Vector3.UP)
	cam.current = true

	var ui_layer := CanvasLayer.new()
	ui_layer.layer = 5
	add_child(ui_layer)

	joystick = VirtualJoystick.new()
	joystick.name = "VirtualJoystick"
	ui_layer.add_child(joystick)

	hud = GameHUD.new()
	hud.name = "GameHUD"
	add_child(hud)

	player.carry_changed.connect(hud.update_carry)
	world.toast_requested.connect(hud.show_toast)
	hud.shop_visibility_changed.connect(_on_shop_toggled)
	hud.reset_requested.connect(_on_reset_game)
	GameState.camera_mode_changed.connect(_on_camera_mode_changed)

	hud.update_carry(player.get_pizza_count(), GameState.get_max_carry())


func _on_shop_toggled(is_open: bool) -> void:
	joystick.input_blocked = is_open


func _on_camera_mode_changed(is_fp: bool) -> void:
	player.set_first_person(is_fp)
	joystick.split_look_right_half = is_fp
	cam.fov = 68.0 if is_fp else 52.0


func _on_reset_game() -> void:
	GameState.reset_save()
	get_tree().reload_current_scene()


func _physics_process(delta: float) -> void:
	if GameState.first_person_mode:
		var look_d: Vector2 = joystick.consume_look_delta()
		if absf(look_d.x) > 0.01:
			player.apply_look_yaw(look_d.x)

	player.move_with_input(joystick.output, delta)
	world.tick_world(delta, player)
	_update_camera(delta)

	if _smoke_test:
		_smoke_frames += 1
		if _smoke_frames >= 5:
			print("[SMOKE] Passed 5 frames! GLB instances loaded: %d, Ovens: %d, Tables: %d" % [
				ModelLoader.loaded_glb_count,
				world.ovens.size(),
				world.tables.size(),
			])
			get_tree().quit(0)


func _update_camera(delta: float) -> void:
	if GameState.first_person_mode:
		var eye_pos: Vector3 = player.global_position + Vector3(0.0, 1.48, 0.0)
		var forward := Vector3(sin(player.yaw_angle), -0.18, cos(player.yaw_angle)).normalized()
		cam.global_position = cam.global_position.lerp(eye_pos, clampf(delta * 18.0, 0.0, 1.0))
		cam.look_at(eye_pos + forward * 6.0, Vector3.UP)
	else:
		var look_ahead: Vector3 = Vector3(player.velocity.x, 0.0, player.velocity.z) * 0.22
		var target_cam_pos: Vector3 = player.global_position + _third_person_offset + look_ahead
		cam.global_position = cam.global_position.lerp(target_cam_pos, clampf(delta * 7.5, 0.0, 1.0))
		var target_focus: Vector3 = player.global_position + Vector3(0.0, 0.75, 0.4) + look_ahead * 0.45
		cam.look_at(target_focus, Vector3.UP)
