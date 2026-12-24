extends Node3D

var fire_cd: float = 0.0
var turret_head: Node3D = null
var muzzle_light: OmniLight3D = null
var t_range: float = 9.5

func _ready() -> void:
	_build_mesh()

func _build_mesh() -> void:
	var m_wood: ShaderMaterial = ClayCharacters.make_clay_mat(Color(0.48, 0.34, 0.21), 0.90, 0.10)
	var m_metal: StandardMaterial3D = StandardMaterial3D.new()
	m_metal.albedo_color = Color(0.32, 0.36, 0.38)
	m_metal.metallic = 0.65
	m_metal.roughness = 0.42
	var m_glow: StandardMaterial3D = ClayCharacters.make_glow_mat(Color(0.95, 0.68, 0.22), 2.0)

	# Tripod legs
	for i in range(3):
		var a: float = float(i) * TAU / 3.0
		var lx: float = cos(a) * 0.34
		var lz: float = sin(a) * 0.34
		ClayCharacters.add_cyl(self, Vector3(lx * 0.5, 0.36, lz * 0.5), 0.045, 0.055, 0.85, m_wood, Vector3(sin(a) * 28.0, 0, -cos(a) * 28.0), 8)
	ClayCharacters.add_cyl(self, Vector3(0, 0.72, 0), 0.18, 0.22, 0.16, m_metal, Vector3.ZERO, 12)

	turret_head = Node3D.new()
	turret_head.position = Vector3(0, 0.90, 0)
	add_child(turret_head)
	# Crossbow rail & bow arms
	ClayCharacters.add_box(turret_head, Vector3(0, 0.0, -0.10), Vector3(0.24, 0.16, 0.72), m_wood)
	ClayCharacters.add_box(turret_head, Vector3(0, 0.02, -0.34), Vector3(0.86, 0.06, 0.09), m_metal)
	ClayCharacters.add_cyl(turret_head, Vector3(0, 0.06, -0.52), 0.02, 0.02, 0.32, m_glow, Vector3(90, 0, 0), 8)
	ClayCharacters.add_sphere(turret_head, Vector3(0, 0.15, 0.12), 0.055, Vector3(1, 1, 1), m_glow, 8)

	muzzle_light = OmniLight3D.new()
	muzzle_light.position = Vector3(0, 0.06, -0.56)
	muzzle_light.light_color = Color(1.0, 0.78, 0.32)
	muzzle_light.light_energy = 0.0
	muzzle_light.omni_range = 4.0
	turret_head.add_child(muzzle_light)

func _process(delta: float) -> void:
	if fire_cd > 0.0:
		fire_cd -= delta
	if muzzle_light and muzzle_light.light_energy > 0.0:
		muzzle_light.light_energy = maxf(0.0, muzzle_light.light_energy - delta * 18.0)

	var nearest: Node3D = null
	var best_d: float = t_range
	for z in get_tree().get_nodes_in_group("zombie"):
		var zn: Node3D = z as Node3D
		if zn and is_instance_valid(zn):
			var d: float = global_position.distance_to(zn.global_position)
			if d < best_d:
				best_d = d
				nearest = zn

	if nearest and turret_head:
		var dir: Vector3 = nearest.global_position - global_position
		dir.y = 0.0
		var target_yaw: float = atan2(-dir.x, -dir.z)
		turret_head.rotation.y = lerp_angle(turret_head.rotation.y, target_yaw, 8.0 * delta)
		if fire_cd <= 0.0:
			fire_cd = 0.92
			_fire_at(nearest)

func _fire_at(target: Node3D) -> void:
	Sfx.play("turret", 0.10, -5.0)
	if muzzle_light:
		muzzle_light.light_energy = 3.2
	# Spawn quick glowing bolt tracer
	var bolt: MeshInstance3D = MeshInstance3D.new()
	var bm: BoxMesh = BoxMesh.new()
	bm.size = Vector3(0.05, 0.05, 0.48)
	bolt.mesh = bm
	bolt.material_override = ClayCharacters.make_glow_mat(Color(1.0, 0.85, 0.35), 2.5)
	get_tree().current_scene.add_child(bolt)
	var start_pos: Vector3 = turret_head.global_position + Vector3(0, 0.05, 0)
	var end_pos: Vector3 = target.global_position + Vector3(0, 0.85, 0)
	bolt.global_position = start_pos
	bolt.look_at(end_pos, Vector3.UP)
	var tw: Tween = create_tween()
	tw.tween_property(bolt, "global_position", end_pos, 0.10)
	tw.tween_callback(bolt.queue_free)

	if target.has_method("take_hit"):
		var push: Vector3 = (target.global_position - global_position).normalized()
		target.take_hit(1, push)
