extends Node

var _scene_cache: Dictionary = {}
var loaded_glb_count: int = 0


func instantiate_model(model_name: String) -> Node3D:
	var path: String = "res://assets/models/%s.glb" % model_name
	if ResourceLoader.exists(path):
		var packed: PackedScene = _scene_cache.get(path) as PackedScene
		if packed == null:
			packed = ResourceLoader.load(path) as PackedScene
			if packed != null:
				_scene_cache[path] = packed
		if packed != null:
			var inst: Node3D = packed.instantiate() as Node3D
			if inst != null:
				loaded_glb_count += 1
				_enable_shadows(inst)
				return inst
	return _build_fallback(model_name)


func has_glb(model_name: String) -> bool:
	return ResourceLoader.exists("res://assets/models/%s.glb" % model_name)


func _enable_shadows(node: Node) -> void:
	if node is MeshInstance3D:
		(node as MeshInstance3D).cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_ON
	for child in node.get_children():
		_enable_shadows(child)


func _mat(col: Color, rough: float = 0.6, metal: float = 0.0, emit: Color = Color(0, 0, 0)) -> StandardMaterial3D:
	var m := StandardMaterial3D.new()
	m.albedo_color = col
	m.roughness = rough
	m.metallic = metal
	if emit.r > 0.01 or emit.g > 0.01 or emit.b > 0.01:
		m.emission_enabled = true
		m.emission = emit
		m.emission_energy_multiplier = 2.0
	return m


func _mesh_box(root: Node3D, sz: Vector3, pos: Vector3, m: Material) -> void:
	var mi := MeshInstance3D.new()
	var bm := BoxMesh.new()
	bm.size = sz
	mi.mesh = bm
	mi.material_override = m
	mi.position = pos
	root.add_child(mi)


func _mesh_cyl(root: Node3D, r: float, h: float, pos: Vector3, m: Material) -> void:
	var mi := MeshInstance3D.new()
	var cm := CylinderMesh.new()
	cm.top_radius = r
	cm.bottom_radius = r
	cm.height = h
	mi.mesh = cm
	mi.material_override = m
	mi.position = pos
	root.add_child(mi)


func _mesh_sphere(root: Node3D, r: float, pos: Vector3, m: Material) -> void:
	var mi := MeshInstance3D.new()
	var sm := SphereMesh.new()
	sm.radius = r
	sm.height = r * 2.0
	mi.mesh = sm
	mi.material_override = m
	mi.position = pos
	root.add_child(mi)


func _build_fallback(model_name: String) -> Node3D:
	var root := Node3D.new()
	root.name = "Fallback_%s" % model_name
	match model_name:
		"chef_player":
			_mesh_cyl(root, 0.28, 0.72, Vector3(0, 0.56, 0), _mat(Color(0.96, 0.95, 0.92)))
			_mesh_sphere(root, 0.27, Vector3(0, 1.18, 0), _mat(Color(0.95, 0.76, 0.62)))
			_mesh_cyl(root, 0.26, 0.28, Vector3(0, 1.54, 0), _mat(Color(0.99, 0.99, 1.0)))
			_mesh_box(root, Vector3(0.28, 0.1, 0.14), Vector3(0, 0.90, 0.20), _mat(Color(0.86, 0.18, 0.16)))
		"customer":
			_mesh_cyl(root, 0.26, 0.72, Vector3(0, 0.56, 0), _mat(Color(0.26, 0.58, 0.85)))
			_mesh_sphere(root, 0.26, Vector3(0, 1.16, 0), _mat(Color(0.94, 0.75, 0.60)))
			_mesh_sphere(root, 0.27, Vector3(0, 1.24, -0.02), _mat(Color(0.28, 0.16, 0.10)))
		"helper_staff":
			_mesh_cyl(root, 0.26, 0.72, Vector3(0, 0.56, 0), _mat(Color(0.18, 0.64, 0.36)))
			_mesh_sphere(root, 0.26, Vector3(0, 1.16, 0), _mat(Color(0.95, 0.76, 0.62)))
			_mesh_cyl(root, 0.25, 0.12, Vector3(0, 1.40, 0), _mat(Color(0.16, 0.56, 0.32)))
		"brick_oven":
			_mesh_box(root, Vector3(1.8, 0.9, 1.55), Vector3(0, 0.45, 0), _mat(Color(0.78, 0.74, 0.68)))
			_mesh_sphere(root, 0.82, Vector3(0, 1.15, 0), _mat(Color(0.76, 0.32, 0.19)))
			_mesh_box(root, Vector3(0.65, 0.45, 0.5), Vector3(0, 1.15, 0.68), _mat(Color(0.12, 0.08, 0.06)))
			_mesh_sphere(root, 0.22, Vector3(0, 1.10, 0.60), _mat(Color(1.0, 0.5, 0.1), 0.2, 0.0, Color(1.0, 0.45, 0.08)))
			_mesh_cyl(root, 0.14, 0.95, Vector3(0, 2.0, 0.4), _mat(Color(0.16, 0.16, 0.18), 0.4, 0.8))
		"serving_counter":
			_mesh_box(root, Vector3(2.6, 0.92, 0.92), Vector3(0, 0.46, 0), _mat(Color(0.58, 0.36, 0.19)))
			_mesh_box(root, Vector3(2.7, 0.10, 1.04), Vector3(0, 0.95, 0), _mat(Color(0.95, 0.92, 0.86), 0.25))
			_mesh_box(root, Vector3(0.45, 0.32, 0.38), Vector3(0.8, 1.15, 0), _mat(Color(0.85, 0.66, 0.24), 0.3, 0.8))
		"dining_table":
			_mesh_cyl(root, 0.08, 0.74, Vector3(0, 0.37, 0), _mat(Color(0.42, 0.25, 0.14)))
			_mesh_cyl(root, 0.74, 0.08, Vector3(0, 0.78, 0), _mat(Color(0.95, 0.93, 0.88)))
			_mesh_box(root, Vector3(1.36, 0.09, 0.34), Vector3(0, 0.79, 0), _mat(Color(0.84, 0.20, 0.18)))
			_mesh_box(root, Vector3(0.42, 0.48, 0.42), Vector3(-1.02, 0.24, 0), _mat(Color(0.42, 0.25, 0.14)))
			_mesh_box(root, Vector3(0.42, 0.48, 0.42), Vector3(1.02, 0.24, 0), _mat(Color(0.42, 0.25, 0.14)))
		"pizza_margherita", "pizza_pepperoni":
			_mesh_cyl(root, 0.29, 0.05, Vector3(0, 0.025, 0), _mat(Color(0.86, 0.60, 0.28)))
			_mesh_cyl(root, 0.25, 0.03, Vector3(0, 0.045, 0), _mat(Color(0.96, 0.82, 0.38)))
		"pizza_box":
			_mesh_box(root, Vector3(0.58, 0.085, 0.58), Vector3(0, 0.0425, 0), _mat(Color(0.96, 0.91, 0.82)))
			_mesh_box(root, Vector3(0.50, 0.01, 0.12), Vector3(0, 0.088, 0), _mat(Color(0.84, 0.18, 0.16)))
		"cash_stack":
			_mesh_box(root, Vector3(0.40, 0.11, 0.22), Vector3(0, 0.055, 0), _mat(Color(0.20, 0.68, 0.30)))
			_mesh_box(root, Vector3(0.10, 0.12, 0.24), Vector3(0, 0.055, 0), _mat(Color(0.94, 0.78, 0.22)))
		"pizzeria_plant":
			_mesh_cyl(root, 0.26, 0.44, Vector3(0, 0.22, 0), _mat(Color(0.76, 0.36, 0.22)))
			_mesh_sphere(root, 0.36, Vector3(0, 0.74, 0), _mat(Color(0.22, 0.58, 0.26)))
		_:
			_mesh_box(root, Vector3(0.5, 0.5, 0.5), Vector3(0, 0.25, 0), _mat(Color(0.85, 0.5, 0.3)))
	return root
