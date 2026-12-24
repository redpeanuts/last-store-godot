extends Node3D

# Rich Miniature Clay Town Diorama Builder v0.2 (matches dark-zombie-day.png aesthetic!)
@onready var sun: DirectionalLight3D = $SunLight
@onready var env: WorldEnvironment = $WorldEnvironment
@onready var rain_fx: GPUParticles3D = $RainParticles

const ZOMBIE_SCRIPT: Script = preload("res://scripts/zombie.gd")
const TURRET_SCRIPT: Script = preload("res://scripts/turret.gd")
const LOOT_SCRIPT: Script = preload("res://scripts/loot_item.gd")

var t: float = 0.0
var spawn_timer: float = 0.0
var ac_fan: Node3D = null
var emergency_light: OmniLight3D = null
var fire_lights: Array[OmniLight3D] = []
var street_lights: Array[OmniLight3D] = []
var props_root: Node3D = null
var zombies_root: Node3D = null

func _ready() -> void:
	props_root = Node3D.new()
	props_root.name = "PlayerProps"
	add_child(props_root)
	zombies_root = Node3D.new()
	zombies_root.name = "Zombies"
	add_child(zombies_root)

	_build_ground_and_road()
	_build_hero_store()
	_build_yard_landmarks()
	_build_perimeter_and_trees()
	_build_abandoned_car()
	_spawn_world_loot()
	_rebuild_player_props()

	_apply_time(GameState.is_night)
	GameState.time_changed.connect(_apply_time)
	GameState.props_changed.connect(_rebuild_player_props)

func _add_solid_box(parent: Node3D, pos: Vector3, sz: Vector3, mat: Material, rot_deg: Vector3 = Vector3.ZERO) -> MeshInstance3D:
	var mi: MeshInstance3D = ClayCharacters.add_box(parent, pos, sz, mat, rot_deg)
	var sb: StaticBody3D = StaticBody3D.new()
	sb.position = pos
	sb.rotation_degrees = rot_deg
	var cs: CollisionShape3D = CollisionShape3D.new()
	var s: BoxShape3D = BoxShape3D.new()
	s.size = sz
	cs.shape = s
	sb.add_child(cs)
	parent.add_child(sb)
	return mi

func _build_ground_and_road() -> void:
	var m_grass: ShaderMaterial = ClayCharacters.make_tex_mat("res://assets/textures/tex_grass.jpg", Color(0.84, 0.88, 0.78), Vector2(14, 14), 0.94)
	var m_asphalt: ShaderMaterial = ClayCharacters.make_tex_mat("res://assets/textures/tex_asphalt.jpg", Color(0.82, 0.84, 0.84), Vector2(12, 2.6), 0.90)
	var m_conc: ShaderMaterial = ClayCharacters.make_tex_mat("res://assets/textures/tex_concrete.jpg", Color(0.90, 0.88, 0.84), Vector2(5, 3), 0.92)
	var m_curb: ShaderMaterial = ClayCharacters.make_clay_mat(Color(0.50, 0.49, 0.46), 0.92, 0.10)
	var m_line: ShaderMaterial = ClayCharacters.make_clay_mat(Color(0.82, 0.72, 0.34), 0.86, 0.08)
	var m_puddle: StandardMaterial3D = StandardMaterial3D.new()
	m_puddle.albedo_color = Color(0.18, 0.24, 0.28, 0.78)
	m_puddle.roughness = 0.08
	m_puddle.metallic = 0.22
	m_puddle.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA

	# Base mossy ground
	_add_solid_box(self, Vector3(0, -0.1, 0), Vector3(48, 0.2, 48), m_grass)
	# Store concrete apron yard
	ClayCharacters.add_box(self, Vector3(0, 0.015, 0.8), Vector3(11.6, 0.04, 8.8), m_conc)
	# Cracked asphalt road running across front (z = 8.4)
	ClayCharacters.add_box(self, Vector3(0, 0.02, 8.4), Vector3(46, 0.04, 6.4), m_asphalt)
	# Sidewalk & curb
	ClayCharacters.add_box(self, Vector3(0, 0.08, 4.9), Vector3(46, 0.16, 1.0), m_curb)
	ClayCharacters.add_box(self, Vector3(0, 0.08, 11.9), Vector3(46, 0.16, 1.0), m_curb)
	# Faded yellow dashed center line
	for lx in range(-18, 20, 4):
		ClayCharacters.add_box(self, Vector3(float(lx), 0.048, 8.4), Vector3(1.8, 0.01, 0.18), m_line)
	# Shiny rain puddles
	for pp in [Vector3(-2.8, 0.048, 7.1), Vector3(3.4, 0.048, 9.6), Vector3(-5.2, 0.046, 3.8)]:
		ClayCharacters.add_cyl(self, pp, 1.15, 1.15, 0.012, m_puddle, Vector3.ZERO, 16)

func _build_hero_store() -> void:
	var store: Node3D = Node3D.new()
	store.name = "HeroStore"
	store.position = Vector3(0, 0, -1.6)
	add_child(store)

	var m_wall: ShaderMaterial = ClayCharacters.make_tex_mat("res://assets/textures/tex_concrete.jpg", Color(0.92, 0.87, 0.78), Vector2(2, 1.2), 0.92)
	var m_trim: ShaderMaterial = ClayCharacters.make_clay_mat(Color(0.32, 0.34, 0.32), 0.90, 0.10)
	var m_roof: ShaderMaterial = ClayCharacters.make_clay_mat(Color(0.28, 0.31, 0.29), 0.92, 0.12)
	var m_wood: ShaderMaterial = ClayCharacters.make_clay_mat(Color(0.49, 0.35, 0.22), 0.90, 0.10)
	var m_metal: StandardMaterial3D = StandardMaterial3D.new()
	m_metal.albedo_color = Color(0.42, 0.44, 0.43)
	m_metal.metallic = 0.55
	m_metal.roughness = 0.48
	var m_glass_warm: StandardMaterial3D = ClayCharacters.make_glow_mat(Color(0.92, 0.72, 0.42), 0.65)
	var m_sign: StandardMaterial3D = StandardMaterial3D.new()
	if ResourceLoader.exists("res://assets/textures/store_sign.png"):
		m_sign.albedo_texture = load("res://assets/textures/store_sign.png")
		m_sign.emission_enabled = true
		m_sign.emission_texture = m_sign.albedo_texture
		m_sign.emission_energy_multiplier = 0.45
	m_sign.roughness = 0.72
	var m_awn: ShaderMaterial = ClayCharacters.make_tex_mat("res://assets/textures/awning_stripe.png", Color(1, 1, 1), Vector2(3, 1), 0.92)
	var m_vend: StandardMaterial3D = StandardMaterial3D.new()
	if ResourceLoader.exists("res://assets/textures/vending_front.png"):
		m_vend.albedo_texture = load("res://assets/textures/vending_front.png")
		m_vend.emission_enabled = true
		m_vend.emission_texture = m_vend.albedo_texture
		m_vend.emission_energy_multiplier = 0.65
	m_vend.roughness = 0.45

	# Main store concrete shell
	_add_solid_box(store, Vector3(0, 1.55, 0), Vector3(6.4, 3.1, 4.6), m_wall)
	# Dark weathered baseboard trim
	ClayCharacters.add_box(store, Vector3(0, 0.22, 0), Vector3(6.52, 0.44, 4.72), m_trim)
	# Roof slab + raised parapet walls
	ClayCharacters.add_box(store, Vector3(0, 3.18, 0), Vector3(6.75, 0.26, 4.95), m_roof)
	ClayCharacters.add_box(store, Vector3(0, 3.45, -2.35), Vector3(6.75, 0.34, 0.22), m_trim)
	ClayCharacters.add_box(store, Vector3(0, 3.45, 2.35), Vector3(6.75, 0.34, 0.22), m_trim)
	ClayCharacters.add_box(store, Vector3(-3.26, 3.45, 0), Vector3(0.22, 0.34, 4.95), m_trim)
	ClayCharacters.add_box(store, Vector3(3.26, 3.45, 0), Vector3(0.22, 0.34, 4.95), m_trim)

	# Rooftop AC unit with spinning fan + water tank + vent pipe
	ClayCharacters.add_box(store, Vector3(-1.8, 3.68, -0.5), Vector3(1.15, 0.72, 0.95), m_metal)
	ac_fan = Node3D.new()
	ac_fan.position = Vector3(-1.8, 4.06, -0.5)
	store.add_child(ac_fan)
	ClayCharacters.add_box(ac_fan, Vector3.ZERO, Vector3(0.68, 0.05, 0.14), m_trim)
	ClayCharacters.add_box(ac_fan, Vector3.ZERO, Vector3(0.14, 0.05, 0.68), m_trim)
	ClayCharacters.add_cyl(store, Vector3(1.85, 3.92, -0.8), 0.52, 0.52, 1.15, ClayCharacters.make_clay_mat(Color(0.32, 0.42, 0.48), 0.78, 0.14), Vector3.ZERO, 14)
	ClayCharacters.add_cyl(store, Vector3(0.9, 3.85, 0.7), 0.08, 0.08, 1.1, m_metal, Vector3.ZERO, 10)

	# Hero "LAST MART 24" glowing signboard
	ClayCharacters.add_box(store, Vector3(0, 2.95, 2.48), Vector3(4.55, 1.12, 0.18), m_trim)
	ClayCharacters.add_box(store, Vector3(0, 2.95, 2.59), Vector3(4.32, 0.96, 0.04), m_sign)

	# Striped corrugated awning angled over front door & windows
	ClayCharacters.add_box(store, Vector3(0, 2.15, 2.86), Vector3(5.8, 0.10, 1.18), m_awn, Vector3(16, 0, 0))
	for px in [-2.65, 2.65]:
		ClayCharacters.add_cyl(store, Vector3(px, 1.05, 3.30), 0.045, 0.045, 2.1, m_metal, Vector3.ZERO, 8)

	# Recessed front sliding door frame + glowing warm welcome mat
	ClayCharacters.add_box(store, Vector3(0, 1.05, 2.34), Vector3(1.65, 2.1, 0.16), m_trim)
	ClayCharacters.add_box(store, Vector3(-0.36, 1.02, 2.39), Vector3(0.66, 1.9, 0.06), m_glass_warm)
	ClayCharacters.add_box(store, Vector3(0.36, 1.02, 2.39), Vector3(0.66, 1.9, 0.06), m_glass_warm)
	ClayCharacters.add_box(store, Vector3(0, 0.03, 2.95), Vector3(1.5, 0.04, 0.72), ClayCharacters.make_clay_mat(Color(0.36, 0.30, 0.24)))

	# Left & Right Boarded-up Front Windows
	for wx in [-1.92, 1.92]:
		ClayCharacters.add_box(store, Vector3(wx, 1.25, 2.32), Vector3(1.68, 1.22, 0.10), m_trim)
		ClayCharacters.add_box(store, Vector3(wx, 1.25, 2.36), Vector3(1.50, 1.06, 0.04), m_glass_warm)
		ClayCharacters.add_box(store, Vector3(wx, 1.44, 2.41), Vector3(1.72, 0.16, 0.06), m_wood, Vector3(0, 0, -9))
		ClayCharacters.add_box(store, Vector3(wx, 1.08, 2.42), Vector3(1.72, 0.16, 0.06), m_wood, Vector3(0, 0, 11))

	# Pulsing Red Emergency Beacon above door!
	ClayCharacters.add_box(store, Vector3(0.95, 2.24, 2.45), Vector3(0.24, 0.18, 0.24), m_metal)
	ClayCharacters.add_sphere(store, Vector3(0.95, 2.36, 2.45), 0.11, Vector3(1, 1.15, 1), ClayCharacters.make_glow_mat(Color(1.0, 0.24, 0.18), 2.8), 10)
	emergency_light = OmniLight3D.new()
	emergency_light.position = Vector3(0.95, 2.42, 2.85)
	emergency_light.light_color = Color(1.0, 0.25, 0.20)
	emergency_light.light_energy = 1.6
	emergency_light.omni_range = 7.5
	store.add_child(emergency_light)

	# Glowing Retro Vending Machine next to door!
	_add_solid_box(store, Vector3(3.75, 0.96, 1.85), Vector3(0.96, 1.92, 0.78), ClayCharacters.make_clay_mat(Color(0.64, 0.22, 0.18), 0.72, 0.16))
	ClayCharacters.add_box(store, Vector3(3.75, 0.98, 2.26), Vector3(0.84, 1.72, 0.04), m_vend)
	var vl: OmniLight3D = OmniLight3D.new()
	vl.position = Vector3(3.75, 1.15, 2.85)
	vl.light_color = Color(0.75, 0.95, 0.88)
	vl.light_energy = 1.1
	vl.omni_range = 4.6
	store.add_child(vl)

	# Side Wooden Crates & Trash Bags
	_add_solid_box(store, Vector3(-3.85, 0.34, 1.65), Vector3(0.72, 0.68, 0.72), m_wood)
	_add_solid_box(store, Vector3(-3.85, 0.92, 1.55), Vector3(0.56, 0.50, 0.56), m_wood, Vector3(0, 14, 0))
	ClayCharacters.add_sphere(store, Vector3(-3.75, 0.24, 0.75), 0.32, Vector3(1.1, 0.85, 1.0), ClayCharacters.make_clay_mat(Color(0.16, 0.19, 0.18), 0.55, 0.12), 10)
	ClayCharacters.add_sphere(store, Vector3(-4.20, 0.20, 1.15), 0.26, Vector3(1.0, 0.8, 1.1), ClayCharacters.make_clay_mat(Color(0.20, 0.22, 0.20), 0.55, 0.12), 10)

func _build_sandbag_cluster(parent: Node3D, pos: Vector3, rot_y_deg: float) -> void:
	var g: Node3D = Node3D.new()
	g.position = pos
	g.rotation_degrees = Vector3(0, rot_y_deg, 0)
	parent.add_child(g)
	var m_bag: ShaderMaterial = ClayCharacters.make_clay_mat(Color(0.58, 0.52, 0.39), 0.95, 0.14)
	for row in range(2):
		var count: int = 3 - row
		for i in range(count):
			var bx: float = (float(i) - float(count - 1) * 0.5) * 0.52
			ClayCharacters.add_sphere(g, Vector3(bx, 0.14 + row * 0.21, 0.0), 0.22, Vector3(1.32, 0.58, 0.88), m_bag, 10)
	var sb: StaticBody3D = StaticBody3D.new()
	sb.position = pos
	sb.rotation_degrees = Vector3(0, rot_y_deg, 0)
	var cs: CollisionShape3D = CollisionShape3D.new()
	var s: BoxShape3D = BoxShape3D.new()
	s.size = Vector3(1.65, 0.55, 0.6)
	cs.shape = s
	cs.position = Vector3(0, 0.28, 0)
	sb.add_child(cs)
	parent.add_child(sb)

func _build_burning_barrel(parent: Node3D, pos: Vector3) -> void:
	var g: Node3D = Node3D.new()
	g.position = pos
	parent.add_child(g)
	var m_drum: ShaderMaterial = ClayCharacters.make_clay_mat(Color(0.42, 0.26, 0.20), 0.86, 0.16)
	ClayCharacters.add_cyl(g, Vector3(0, 0.48, 0), 0.34, 0.34, 0.96, m_drum, Vector3.ZERO, 14)
	ClayCharacters.add_cyl(g, Vector3(0, 0.92, 0), 0.28, 0.28, 0.08, ClayCharacters.make_glow_mat(Color(1.0, 0.48, 0.12), 2.8), Vector3.ZERO, 12)
	# Animated rising embers & flame
	var flame: GPUParticles3D = GPUParticles3D.new()
	flame.position = Vector3(0, 0.96, 0)
	flame.amount = 22
	flame.lifetime = 0.75
	var pm: ParticleProcessMaterial = ParticleProcessMaterial.new()
	pm.direction = Vector3(0, 1, 0)
	pm.spread = 22.0
	pm.initial_velocity_min = 0.9
	pm.initial_velocity_max = 1.9
	pm.gravity = Vector3(0, 0.6, 0)
	flame.process_material = pm
	var sph: SphereMesh = SphereMesh.new()
	sph.radius = 0.09
	sph.height = 0.18
	sph.material = ClayCharacters.make_glow_mat(Color(1.0, 0.56, 0.18), 2.8)
	flame.draw_pass_1 = sph
	g.add_child(flame)

	var fl: OmniLight3D = OmniLight3D.new()
	fl.position = Vector3(0, 1.38, 0)
	fl.light_color = Color(1.0, 0.62, 0.25)
	fl.light_energy = 2.6
	fl.omni_range = 8.5
	g.add_child(fl)
	fire_lights.append(fl)

	var sb: StaticBody3D = StaticBody3D.new()
	sb.position = pos
	var cs: CollisionShape3D = CollisionShape3D.new()
	var s: CylinderShape3D = CylinderShape3D.new()
	s.radius = 0.36
	s.height = 1.0
	cs.shape = s
	cs.position = Vector3(0, 0.5, 0)
	sb.add_child(cs)
	parent.add_child(sb)

func _build_streetlamp(pos: Vector3, rot_y_deg: float) -> void:
	var g: Node3D = Node3D.new()
	g.position = pos
	g.rotation_degrees = Vector3(0, rot_y_deg, 0)
	add_child(g)
	var m_pole: StandardMaterial3D = StandardMaterial3D.new()
	m_pole.albedo_color = Color(0.24, 0.27, 0.28)
	m_pole.metallic = 0.65
	m_pole.roughness = 0.45
	ClayCharacters.add_cyl(g, Vector3(0, 2.35, 0), 0.07, 0.11, 4.7, m_pole, Vector3.ZERO, 10)
	ClayCharacters.add_box(g, Vector3(0, 4.65, 0.65), Vector3(0.14, 0.12, 1.35), m_pole)
	ClayCharacters.add_sphere(g, Vector3(0, 4.52, 1.18), 0.18, Vector3(1.1, 0.55, 1.4), ClayCharacters.make_glow_mat(Color(1.0, 0.88, 0.58), 2.5), 10)
	var sl: OmniLight3D = OmniLight3D.new()
	sl.position = Vector3(0, 4.3, 1.18)
	sl.light_color = Color(1.0, 0.86, 0.55)
	sl.light_energy = 2.8
	sl.omni_range = 10.5
	g.add_child(sl)
	street_lights.append(sl)

func _build_yard_landmarks() -> void:
	_build_sandbag_cluster(self, Vector3(-2.6, 0.0, 4.3), 12.0)
	_build_sandbag_cluster(self, Vector3(2.8, 0.0, 4.3), -10.0)
	_build_burning_barrel(self, Vector3(4.5, 0.0, 3.2))
	_build_streetlamp(Vector3(-6.2, 0.0, 5.2), 0.0)
	_build_streetlamp(Vector3(7.4, 0.0, 5.2), 0.0)

	# Starter crossbow turret protecting the west flank!
	var starter_turret: Node3D = Node3D.new()
	starter_turret.set_script(TURRET_SCRIPT)
	starter_turret.position = Vector3(-4.2, 0.0, 2.8)
	add_child(starter_turret)

	# Cute warning traffic cones along road
	var m_cone: ShaderMaterial = ClayCharacters.make_clay_mat(Color(0.92, 0.36, 0.14), 0.80, 0.16)
	var m_st: ShaderMaterial = ClayCharacters.make_clay_mat(Color(0.95, 0.92, 0.86), 0.72, 0.10)
	for cp in [Vector3(-1.4, 0.0, 5.8), Vector3(1.5, 0.0, 5.9)]:
		ClayCharacters.add_box(self, cp + Vector3(0, 0.03, 0), Vector3(0.42, 0.06, 0.42), m_cone)
		ClayCharacters.add_cyl(self, cp + Vector3(0, 0.25, 0), 0.05, 0.16, 0.42, m_cone)
		ClayCharacters.add_cyl(self, cp + Vector3(0, 0.26, 0), 0.10, 0.125, 0.08, m_st)

func _build_abandoned_car() -> void:
	var car: Node3D = Node3D.new()
	car.position = Vector3(-10.5, 0.0, 9.2)
	car.rotation_degrees = Vector3(0, 22, 0)
	add_child(car)
	var m_rust: ShaderMaterial = ClayCharacters.make_clay_mat(Color(0.36, 0.44, 0.44), 0.84, 0.18)
	var m_win: StandardMaterial3D = StandardMaterial3D.new()
	m_win.albedo_color = Color(0.14, 0.18, 0.20)
	m_win.roughness = 0.22
	var m_tire: ShaderMaterial = ClayCharacters.make_clay_mat(Color(0.16, 0.16, 0.17), 0.92, 0.06)
	_add_solid_box(car, Vector3(0, 0.62, 0), Vector3(1.9, 0.72, 4.1), m_rust)
	ClayCharacters.add_box(car, Vector3(0, 1.24, -0.2), Vector3(1.62, 0.62, 2.1), m_rust)
	ClayCharacters.add_box(car, Vector3(0, 1.24, -0.2), Vector3(1.66, 0.42, 1.82), m_win)
	for wx in [-0.94, 0.94]:
		for wz in [-1.25, 1.25]:
			ClayCharacters.add_cyl(car, Vector3(wx, 0.36, wz), 0.36, 0.36, 0.28, m_tire, Vector3(0, 0, 90), 14)

func _build_fence_segment(parent: Node3D, pos: Vector3, rot_y_deg: float, length: float = 2.6) -> void:
	var g: Node3D = Node3D.new()
	g.position = pos
	g.rotation_degrees = Vector3(0, rot_y_deg, 0)
	parent.add_child(g)
	var m_post: StandardMaterial3D = StandardMaterial3D.new()
	m_post.albedo_color = Color(0.36, 0.33, 0.30)
	m_post.metallic = 0.55
	m_post.roughness = 0.65
	var m_mesh: StandardMaterial3D = StandardMaterial3D.new()
	m_mesh.albedo_color = Color(0.42, 0.44, 0.40, 0.55)
	m_mesh.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	ClayCharacters.add_cyl(g, Vector3(-length * 0.46, 0.95, 0), 0.05, 0.05, 1.9, m_post, Vector3.ZERO, 8)
	ClayCharacters.add_cyl(g, Vector3(length * 0.46, 0.95, 0), 0.05, 0.05, 1.9, m_post, Vector3.ZERO, 8)
	ClayCharacters.add_box(g, Vector3(0, 1.78, 0), Vector3(length, 0.06, 0.06), m_post)
	ClayCharacters.add_box(g, Vector3(0, 0.92, 0), Vector3(length - 0.1, 1.62, 0.04), m_mesh)
	var sb: StaticBody3D = StaticBody3D.new()
	sb.position = pos
	sb.rotation_degrees = Vector3(0, rot_y_deg, 0)
	var cs: CollisionShape3D = CollisionShape3D.new()
	var s: BoxShape3D = BoxShape3D.new()
	s.size = Vector3(length, 1.85, 0.24)
	cs.shape = s
	cs.position = Vector3(0, 0.92, 0)
	sb.add_child(cs)
	parent.add_child(sb)

func _build_clay_tree(pos: Vector3, scale_f: float, pine: bool) -> void:
	var g: Node3D = Node3D.new()
	g.position = pos
	g.scale = Vector3(scale_f, scale_f, scale_f)
	add_child(g)
	var m_trunk: ShaderMaterial = ClayCharacters.make_clay_mat(Color(0.36, 0.26, 0.19), 0.94, 0.08)
	ClayCharacters.add_cyl(g, Vector3(0, 0.9, 0), 0.18, 0.25, 1.8, m_trunk, Vector3.ZERO, 10)
	if pine:
		var m_p1: ShaderMaterial = ClayCharacters.make_clay_mat(Color(0.20, 0.30, 0.22), 0.94, 0.14)
		var m_p2: ShaderMaterial = ClayCharacters.make_clay_mat(Color(0.25, 0.36, 0.25), 0.94, 0.14)
		ClayCharacters.add_cyl(g, Vector3(0, 1.9, 0), 0.10, 1.15, 1.6, m_p1, Vector3.ZERO, 12)
		ClayCharacters.add_cyl(g, Vector3(0, 2.8, 0), 0.08, 0.88, 1.4, m_p2, Vector3.ZERO, 12)
		ClayCharacters.add_cyl(g, Vector3(0, 3.6, 0), 0.04, 0.56, 1.1, m_p2, Vector3.ZERO, 10)
	else:
		var m_leaf: ShaderMaterial = ClayCharacters.make_clay_mat(Color(0.26, 0.37, 0.24), 0.94, 0.16)
		ClayCharacters.add_sphere(g, Vector3(0, 2.25, 0), 1.05, Vector3(1.1, 0.92, 1.05), m_leaf, 14)
		ClayCharacters.add_sphere(g, Vector3(-0.55, 2.0, 0.35), 0.65, Vector3(1, 0.9, 1), m_leaf, 10)
		ClayCharacters.add_sphere(g, Vector3(0.55, 2.05, -0.3), 0.68, Vector3(1, 0.9, 1), m_leaf, 10)

func _build_perimeter_and_trees() -> void:
	# Backyard chain-link fences flanking the store
	for fx in [-7.2, -5.0, 5.2, 7.6]:
		_build_fence_segment(self, Vector3(fx, 0, -4.4), 0.0, 2.5)
	for fz in [-2.8, -0.2, 2.2]:
		_build_fence_segment(self, Vector3(-8.4, 0, fz), 90.0, 2.5)
		_build_fence_segment(self, Vector3(8.8, 0, fz), 90.0, 2.5)

	# Sculpted miniature clay forest framing the block
	var trees: Array = [
		[Vector3(-12.5, 0, -7.2), 1.15, true],
		[Vector3(-8.4, 0, -9.8), 1.35, false],
		[Vector3(-3.0, 0, -10.5), 1.20, true],
		[Vector3(3.4, 0, -10.2), 1.40, false],
		[Vector3(9.0, 0, -9.0), 1.25, true],
		[Vector3(13.2, 0, -4.2), 1.18, true],
		[Vector3(14.0, 0, 2.8), 1.22, false],
		[Vector3(-13.8, 0, -1.0), 1.28, false],
		[Vector3(-14.6, 0, 4.4), 1.10, true],
		[Vector3(-11.8, 0, 14.8), 1.30, true],
		[Vector3(-4.6, 0, 15.6), 1.18, false],
		[Vector3(4.8, 0, 15.2), 1.25, true],
		[Vector3(12.4, 0, 14.5), 1.32, false],
	]
	for tr in trees:
		_build_clay_tree(tr[0], float(tr[1]), bool(tr[2]))

	# Mossy clay boulders & bushes
	var m_rock: ShaderMaterial = ClayCharacters.make_clay_mat(Color(0.42, 0.44, 0.41), 0.96, 0.10)
	var m_bush: ShaderMaterial = ClayCharacters.make_clay_mat(Color(0.24, 0.34, 0.22), 0.94, 0.12)
	for rp in [Vector3(-6.8, 0.22, 13.0), Vector3(9.2, 0.24, -4.8), Vector3(11.4, 0.2, 5.6)]:
		ClayCharacters.add_sphere(self, rp, 0.55, Vector3(1.25, 0.65, 1.0), m_rock, 10)
	for bp in [Vector3(-5.8, 0.35, -3.4), Vector3(6.2, 0.32, -3.2), Vector3(-9.8, 0.35, 3.6)]:
		ClayCharacters.add_sphere(self, bp, 0.52, Vector3(1.3, 0.85, 1.15), m_bush, 10)

func _spawn_world_loot() -> void:
	var loot_defs: Array = [
		["out_s1", "scrap", 12, Vector3(-6.6, 0, 2.2)],
		["out_s2", "scrap", 14, Vector3(8.0, 0, 1.8)],
		["out_s3", "scrap", 16, Vector3(-8.2, 0, 7.2)],
		["out_f1", "food", 1, Vector3(6.5, 0, 11.4)],
		["out_s4", "scrap", 12, Vector3(1.4, 0, 12.6)],
		["out_f2", "food", 1, Vector3(-11.2, 0, -2.5)],
	]
	for ld in loot_defs:
		var item: Area3D = Area3D.new()
		item.set_script(LOOT_SCRIPT)
		item.set("loot_id", str(ld[0]))
		item.set("loot_kind", str(ld[1]))
		item.set("amount", int(ld[2]))
		item.position = ld[3]
		add_child(item)

func _rebuild_player_props() -> void:
	if not props_root:
		return
	for ch in props_root.get_children():
		ch.queue_free()
	for raw in GameState.placed_props:
		var d: Dictionary = raw
		var kind: String = str(d.get("kind", "sandbag"))
		var p: Vector3 = Vector3(float(d.get("x", 0.0)), 0.0, float(d.get("z", 0.0)))
		var ry: float = rad_to_deg(float(d.get("ry", 0.0)))
		if kind == "sandbag":
			_build_sandbag_cluster(props_root, p, ry)
		elif kind == "fence":
			_build_fence_segment(props_root, p, ry, 2.4)
		elif kind == "barrel":
			_build_burning_barrel(props_root, p)
		elif kind == "turret":
			var tr: Node3D = Node3D.new()
			tr.set_script(TURRET_SCRIPT)
			tr.position = p
			tr.rotation_degrees = Vector3(0, ry, 0)
			props_root.add_child(tr)

func _spawn_zombie(pos: Vector3, variant: int) -> void:
	var z: CharacterBody3D = CharacterBody3D.new()
	z.set_script(ZOMBIE_SCRIPT)
	z.set("variant", variant)
	z.position = pos
	var cs: CollisionShape3D = CollisionShape3D.new()
	var cap: CapsuleShape3D = CapsuleShape3D.new()
	cap.radius = 0.34
	cap.height = 1.45
	cs.shape = cap
	cs.position = Vector3(0, 0.72, 0)
	z.add_child(cs)
	zombies_root.add_child(z)

func _apply_time(is_night: bool) -> void:
	if sun:
		sun.light_energy = 0.32 if is_night else 1.28
		sun.light_color = Color(0.55, 0.70, 1.0) if is_night else Color(0.96, 0.92, 0.85)
	if env and env.environment:
		var e: Environment = env.environment
		e.ambient_light_energy = 0.24 if is_night else 0.62
		e.fog_light_color = Color(0.06, 0.09, 0.14) if is_night else Color(0.34, 0.40, 0.41)
		e.fog_density = 0.032 if is_night else 0.017
		e.background_color = Color(0.04, 0.06, 0.10) if is_night else Color(0.28, 0.34, 0.35)
		e.tonemap_mode = Environment.TONE_MAPPER_ACES
		e.glow_enabled = true
		e.glow_intensity = 0.45
	if rain_fx:
		rain_fx.emitting = is_night
	for sl in street_lights:
		sl.light_energy = 3.6 if is_night else 0.8

func _process(delta: float) -> void:
	t += delta
	if ac_fan:
		ac_fan.rotation.y += delta * 2.8
	if emergency_light:
		emergency_light.light_energy = (2.8 if GameState.is_night else 1.1) + sin(t * 7.8) * 0.6
	for i in range(fire_lights.size()):
		var fl: OmniLight3D = fire_lights[i]
		if is_instance_valid(fl):
			fl.light_energy = (2.8 if GameState.is_night else 1.8) + sin(t * 11.0 + float(i)) * 0.35

	GameState.zombies_alive = get_tree().get_nodes_in_group("zombie").size()
	if GameState.is_night:
		spawn_timer += delta
		if spawn_timer >= 4.2 and GameState.zombies_alive < 6:
			spawn_timer = 0.0
			var side: float = -1.0 if randf() < 0.5 else 1.0
			var sp: Vector3 = Vector3(side * randf_range(11.0, 14.5), 0.2, randf_range(4.0, 12.0))
			var v: int = 2 if randf() < 0.25 else (1 if randf() < 0.5 else 0)
			_spawn_zombie(sp, v)

func _on_door_body_entered(body: Node3D) -> void:
	if body.is_in_group("player"):
		GameState.set_prompt(true, "편의점 들어가기", "scene", "res://scenes/store_interior.tscn")

func _on_door_body_exited(body: Node3D) -> void:
	if body.is_in_group("player"):
		GameState.set_prompt(false)
