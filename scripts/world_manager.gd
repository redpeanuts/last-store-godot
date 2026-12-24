extends Node3D

# v0.3 Authentic Korean Corner Convenience Store Diorama (matches concept_v3_korean_street.png!)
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
var interior_flicker: OmniLight3D = null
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

	_build_korean_street()
	_build_korean_convenience_store()
	_build_side_brick_buildings()
	_build_utility_pole_and_wires()
	_build_korean_street_props()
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

func _make_emissive_tex(path: String, energy: float = 0.5, rough: float = 0.65) -> StandardMaterial3D:
	var m: StandardMaterial3D = StandardMaterial3D.new()
	if ResourceLoader.exists(path):
		var tex: Texture2D = load(path)
		if tex:
			m.albedo_texture = tex
			m.emission_enabled = true
			m.emission_texture = tex
			m.emission_energy_multiplier = energy
	m.roughness = rough
	return m

func _build_korean_street() -> void:
	var m_asphalt: ShaderMaterial = ClayCharacters.make_tex_mat("res://assets/textures/kr_asphalt_wet.png", Color(0.88, 0.90, 0.96), Vector2(10, 10), 0.36)
	var m_crosswalk: ShaderMaterial = ClayCharacters.make_tex_mat("res://assets/textures/kr_crosswalk.png", Color(0.95, 0.95, 0.95), Vector2(1.0, 1.0), 0.34)
	var m_sidewalk: ShaderMaterial = ClayCharacters.make_tex_mat("res://assets/textures/kr_sidewalk.png", Color(0.88, 0.90, 0.94), Vector2(10, 2.2), 0.48)
	var m_tactile: ShaderMaterial = ClayCharacters.make_tex_mat("res://assets/textures/kr_tactile.png", Color(0.96, 0.94, 0.88), Vector2(14, 1), 0.62)
	var m_curb: ShaderMaterial = ClayCharacters.make_clay_mat(Color(0.38, 0.40, 0.42), 0.58, 0.14)
	var m_line_white: ShaderMaterial = ClayCharacters.make_clay_mat(Color(0.82, 0.84, 0.86), 0.52, 0.08)
	var m_puddle: StandardMaterial3D = StandardMaterial3D.new()
	m_puddle.albedo_color = Color(0.16, 0.22, 0.30, 0.72)
	m_puddle.roughness = 0.04
	m_puddle.metallic = 0.45
	m_puddle.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA

	# Wet rainy asphalt base across whole playable street
	_add_solid_box(self, Vector3(0, -0.1, 0), Vector3(52, 0.2, 52), m_asphalt)

	# Raised convenience store front sidewalk + yellow braille tactile blocks
	ClayCharacters.add_box(self, Vector3(0, 0.07, 1.2), Vector3(26.0, 0.14, 6.2), m_sidewalk)
	ClayCharacters.add_box(self, Vector3(0, 0.145, 4.02), Vector3(26.0, 0.02, 0.55), m_tactile)
	ClayCharacters.add_box(self, Vector3(0, 0.075, 4.35), Vector3(26.0, 0.15, 0.22), m_curb)

	# Opposite alley sidewalk
	ClayCharacters.add_box(self, Vector3(0, 0.07, 12.6), Vector3(26.0, 0.14, 3.0), m_sidewalk)
	ClayCharacters.add_box(self, Vector3(0, 0.075, 11.1), Vector3(26.0, 0.15, 0.22), m_curb)

	# Iconic Korean YELLOW Crosswalk right in front of the survivor & convenience store!
	ClayCharacters.add_box(self, Vector3(0.0, 0.018, 7.65), Vector3(4.8, 0.02, 6.3), m_crosswalk)
	# Stop lines flanking crosswalk
	ClayCharacters.add_box(self, Vector3(-3.8, 0.02, 6.1), Vector3(0.32, 0.01, 3.1), m_line_white)
	ClayCharacters.add_box(self, Vector3(3.8, 0.02, 9.2), Vector3(0.32, 0.01, 3.1), m_line_white)

	# Shiny rain puddles reflecting warm store light & neon
	var puddles: Array = [
		[Vector3(-3.2, 0.022, 6.8), 1.45],
		[Vector3(2.9, 0.022, 8.9), 1.35],
		[Vector3(-1.1, 0.022, 9.8), 1.1],
		[Vector3(4.6, 0.022, 6.0), 1.2],
	]
	for pp in puddles:
		var r: float = float(pp[1])
		ClayCharacters.add_cyl(self, pp[0], r, r, 0.01, m_puddle, Vector3.ZERO, 16)

func _build_korean_convenience_store() -> void:
	var store: Node3D = Node3D.new()
	store.name = "HeroStore"
	store.position = Vector3(0, 0.14, -1.8)
	add_child(store)

	var m_conc: ShaderMaterial = ClayCharacters.make_tex_mat("res://assets/textures/kr_sidewalk.png", Color(0.76, 0.74, 0.70), Vector2(2.5, 1.5), 0.85)
	var m_dark: ShaderMaterial = ClayCharacters.make_clay_mat(Color(0.24, 0.25, 0.27), 0.86, 0.10)
	var m_tile_in: ShaderMaterial = ClayCharacters.make_tex_mat("res://assets/textures/kr_interior_tile.png", Color(0.95, 0.96, 0.94), Vector2(4, 3), 0.60)
	var m_awn: ShaderMaterial = ClayCharacters.make_tex_mat("res://assets/textures/kr_awning_rust.png", Color(0.96, 0.94, 0.92), Vector2(2.5, 1), 0.82)
	var m_sign: StandardMaterial3D = _make_emissive_tex("res://assets/textures/kr_store_sign.png", 0.55, 0.55)
	var m_vend: StandardMaterial3D = _make_emissive_tex("res://assets/textures/kr_vending_front.png", 1.15, 0.35)
	var m_frame: StandardMaterial3D = StandardMaterial3D.new()
	m_frame.albedo_color = Color(0.26, 0.28, 0.30)
	m_frame.metallic = 0.55
	m_frame.roughness = 0.45
	var m_glass: StandardMaterial3D = StandardMaterial3D.new()
	m_glass.albedo_color = Color(0.74, 0.82, 0.86, 0.22)
	m_glass.roughness = 0.08
	m_glass.metallic = 0.25
	m_glass.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	var m_fluor: StandardMaterial3D = ClayCharacters.make_glow_mat(Color(0.96, 0.98, 0.88), 2.8)
	var m_cardboard: ShaderMaterial = ClayCharacters.make_clay_mat(Color(0.62, 0.48, 0.33), 0.92, 0.08)

	# Upper concrete building story (classic 2-story Korean corner villa/store!)
	_add_solid_box(store, Vector3(0, 4.55, -0.3), Vector3(7.4, 2.7, 5.4), m_conc)
	ClayCharacters.add_box(store, Vector3(0, 5.95, -0.3), Vector3(7.7, 0.22, 5.7), m_dark)
	# Dark upper apartment windows
	for wx in [-2.0, 0.2, 2.2]:
		ClayCharacters.add_box(store, Vector3(wx, 4.75, 2.42), Vector3(1.15, 1.05, 0.12), m_frame)
		ClayCharacters.add_box(store, Vector3(wx, 4.75, 2.46), Vector3(0.98, 0.88, 0.04), ClayCharacters.make_clay_mat(Color(0.16, 0.19, 0.22), 0.25, 0.05))

	# Hollow ground-floor interior shell so you SEE glowing shelves inside through real glass!!
	ClayCharacters.add_box(store, Vector3(0, 0.04, -0.2), Vector3(7.2, 0.08, 5.0), m_tile_in)
	# Back, left, right solid concrete walls
	_add_solid_box(store, Vector3(0, 1.55, -2.6), Vector3(7.4, 3.1, 0.24), m_conc)
	_add_solid_box(store, Vector3(-3.6, 1.55, -0.2), Vector3(0.24, 3.1, 5.0), m_conc)
	_add_solid_box(store, Vector3(3.6, 1.55, -0.2), Vector3(0.24, 3.1, 5.0), m_conc)
	# Storefront corner pillar & waist wall
	_add_solid_box(store, Vector3(-3.45, 1.55, 2.22), Vector3(0.55, 3.1, 0.34), m_conc)
	_add_solid_box(store, Vector3(3.45, 1.55, 2.22), Vector3(0.55, 3.1, 0.34), m_conc)
	_add_solid_box(store, Vector3(-1.95, 0.32, 2.22), Vector3(2.45, 0.64, 0.22), m_conc)
	_add_solid_box(store, Vector3(1.95, 0.32, 2.22), Vector3(2.45, 0.64, 0.22), m_conc)
	# Ceiling slab
	ClayCharacters.add_box(store, Vector3(0, 3.05, -0.2), Vector3(7.45, 0.18, 5.15), m_dark)

	# Glowing cool-white fluorescent ceiling lights visible from outside!
	for lx in [-1.8, 0.0, 1.8]:
		ClayCharacters.add_box(store, Vector3(lx, 2.88, 0.6), Vector3(1.15, 0.07, 0.20), m_fluor)
		ClayCharacters.add_box(store, Vector3(lx, 2.88, -0.9), Vector3(1.15, 0.07, 0.20), m_fluor)
	interior_flicker = OmniLight3D.new()
	interior_flicker.position = Vector3(0, 2.55, 0.55)
	interior_flicker.light_color = Color(0.95, 0.94, 0.80)
	interior_flicker.light_energy = 3.2
	interior_flicker.omni_range = 10.5
	store.add_child(interior_flicker)

	# Stocked mini-shelves visible through glass windows!
	var item_cols: Array[Color] = [
		Color(0.86, 0.28, 0.24), Color(0.28, 0.54, 0.84),
		Color(0.92, 0.72, 0.24), Color(0.32, 0.72, 0.42),
		Color(0.88, 0.50, 0.22), Color(0.86, 0.86, 0.84)
	]
	for sx in [-2.1, -0.6, 1.6]:
		ClayCharacters.add_box(store, Vector3(sx, 0.95, -0.45), Vector3(0.45, 1.85, 2.2), m_dark)
		for row in range(3):
			for slot in range(4):
				var col: Color = item_cols[(row * 4 + slot + int(abs(sx) * 3)) % item_cols.size()]
				ClayCharacters.add_box(store, Vector3(sx + 0.14, 0.55 + row * 0.48, -1.2 + slot * 0.5), Vector3(0.26, 0.28, 0.34), ClayCharacters.make_clay_mat(col, 0.72, 0.1))
				ClayCharacters.add_box(store, Vector3(sx - 0.14, 0.55 + row * 0.48, -1.2 + slot * 0.5), Vector3(0.26, 0.28, 0.34), ClayCharacters.make_clay_mat(col, 0.72, 0.1))

	# Real see-through storefront glass panes + aluminum mullions!
	ClayCharacters.add_box(store, Vector3(-1.95, 1.62, 2.22), Vector3(2.4, 2.0, 0.04), m_glass)
	ClayCharacters.add_box(store, Vector3(1.95, 1.62, 2.22), Vector3(2.4, 2.0, 0.04), m_glass)
	ClayCharacters.add_box(store, Vector3(0.0, 1.32, 2.22), Vector3(1.42, 2.48, 0.05), m_glass)
	for mx in [-3.15, -1.95, -0.72, 0.72, 1.95, 3.15]:
		ClayCharacters.add_box(store, Vector3(mx, 1.45, 2.24), Vector3(0.09, 2.65, 0.12), m_frame)
	ClayCharacters.add_box(store, Vector3(0, 2.65, 2.24), Vector3(6.6, 0.10, 0.12), m_frame)
	ClayCharacters.add_box(store, Vector3(0, 1.15, 2.26), Vector3(1.42, 0.07, 0.08), m_frame) # door bar
	ClayCharacters.add_box(store, Vector3(0, 0.03, 2.75), Vector3(1.5, 0.04, 0.72), ClayCharacters.make_clay_mat(Color(0.32, 0.28, 0.24)))

	# Hero retro Korean "편의점" signboard wrapping front fascia!
	ClayCharacters.add_box(store, Vector3(0, 3.12, 2.48), Vector3(7.55, 1.24, 0.20), m_frame)
	ClayCharacters.add_box(store, Vector3(0, 3.12, 2.60), Vector3(7.32, 1.08, 0.04), m_sign)

	# Rusty orange-brown storefront awning angled out over plastic stools
	ClayCharacters.add_box(store, Vector3(0, 2.38, 3.05), Vector3(7.5, 0.12, 1.55), m_awn, Vector3(16, 0, 0))
	for px in [-3.4, 3.4]:
		ClayCharacters.add_cyl(store, Vector3(px, 1.12, 3.68), 0.045, 0.045, 2.24, m_frame, Vector3.ZERO, 8)

	# Subtle red emergency beacon
	ClayCharacters.add_sphere(store, Vector3(0.88, 2.52, 2.40), 0.09, Vector3(1, 1.1, 1), ClayCharacters.make_glow_mat(Color(1.0, 0.22, 0.16), 2.5), 10)
	emergency_light = OmniLight3D.new()
	emergency_light.position = Vector3(0.88, 2.56, 2.85)
	emergency_light.light_color = Color(1.0, 0.25, 0.20)
	emergency_light.light_energy = 1.2
	emergency_light.omni_range = 6.2
	store.add_child(emergency_light)

	# Glowing Red/White Korean Beverage Vending Machine right outside!
	_add_solid_box(store, Vector3(2.85, 0.98, 2.82), Vector3(1.02, 1.96, 0.80), ClayCharacters.make_clay_mat(Color(0.68, 0.19, 0.18), 0.62, 0.18))
	ClayCharacters.add_box(store, Vector3(2.85, 1.00, 3.24), Vector3(0.92, 1.78, 0.04), m_vend)
	var vl: OmniLight3D = OmniLight3D.new()
	vl.position = Vector3(2.85, 1.20, 3.85)
	vl.light_color = Color(0.98, 0.92, 0.86)
	vl.light_energy = 1.85
	vl.omni_range = 6.0
	store.add_child(vl)

	# AC condenser unit on side wall with spinning fan
	ClayCharacters.add_box(store, Vector3(3.98, 1.95, 1.1), Vector3(0.55, 0.68, 0.88), m_conc)
	ac_fan = Node3D.new()
	ac_fan.position = Vector3(4.28, 1.95, 1.1)
	store.add_child(ac_fan)
	ClayCharacters.add_box(ac_fan, Vector3.ZERO, Vector3(0.05, 0.42, 0.09), m_dark)
	ClayCharacters.add_box(ac_fan, Vector3.ZERO, Vector3(0.05, 0.09, 0.42), m_dark)

	# Cardboard delivery boxes & trash bin outside
	_add_solid_box(store, Vector3(1.75, 0.42, 2.75), Vector3(0.52, 0.84, 0.46), ClayCharacters.make_clay_mat(Color(0.64, 0.66, 0.64), 0.78))
	_add_solid_box(store, Vector3(-1.35, 0.25, 2.65), Vector3(0.56, 0.50, 0.48), m_cardboard)
	_add_solid_box(store, Vector3(-1.28, 0.66, 2.62), Vector3(0.44, 0.34, 0.40), m_cardboard, Vector3(0, 12, 0))

func _build_side_brick_buildings() -> void:
	var m_brick: ShaderMaterial = ClayCharacters.make_tex_mat("res://assets/textures/kr_brick_wall.png", Color(0.84, 0.78, 0.76), Vector2(3, 3), 0.86)
	var m_shutter: ShaderMaterial = ClayCharacters.make_clay_mat(Color(0.28, 0.30, 0.32), 0.62, 0.14)
	var m_dark: ShaderMaterial = ClayCharacters.make_clay_mat(Color(0.20, 0.22, 0.24), 0.88, 0.08)

	# Left brick alley building with rolled metal shutter
	_add_solid_box(self, Vector3(-7.9, 3.1, -1.8), Vector3(5.6, 6.2, 6.2), m_brick)
	ClayCharacters.add_box(self, Vector3(-7.9, 1.35, 1.34), Vector3(3.8, 2.5, 0.14), m_shutter)
	ClayCharacters.add_box(self, Vector3(-7.9, 6.25, -1.8), Vector3(5.9, 0.25, 6.5), m_dark)

	# Right brick alley building framing the street perspective
	_add_solid_box(self, Vector3(8.5, 3.0, -1.8), Vector3(6.2, 6.0, 6.2), m_brick)
	ClayCharacters.add_box(self, Vector3(8.5, 1.35, 1.34), Vector3(4.0, 2.5, 0.14), m_shutter)
	ClayCharacters.add_box(self, Vector3(8.5, 6.05, -1.8), Vector3(6.5, 0.25, 6.5), m_dark)

	# Distant apartment silhouette blocks behind fog (depth framing!)
	for bx in [-11.5, -3.5, 4.5, 12.5]:
		ClayCharacters.add_box(self, Vector3(bx, 4.8, -11.5), Vector3(6.2, 9.6, 5.0), m_brick)

func _build_utility_pole_and_wires() -> void:
	var m_pole: ShaderMaterial = ClayCharacters.make_clay_mat(Color(0.46, 0.47, 0.48), 0.85, 0.12)
	var m_stripe: ShaderMaterial = ClayCharacters.make_tex_mat("res://assets/textures/kr_pole_stripe.png", Color(1, 1, 1), Vector2(1, 1), 0.72)
	var m_wire: ShaderMaterial = ClayCharacters.make_clay_mat(Color(0.10, 0.11, 0.12), 0.90, 0.04)

	var px: float = 5.4
	var pz: float = 4.15
	ClayCharacters.add_cyl(self, Vector3(px, 3.4, pz), 0.16, 0.21, 6.8, m_pole, Vector3.ZERO, 12)
	ClayCharacters.add_cyl(self, Vector3(px, 1.05, pz), 0.205, 0.215, 1.75, m_stripe, Vector3.ZERO, 12)
	ClayCharacters.add_box(self, Vector3(px, 6.05, pz), Vector3(1.9, 0.12, 0.12), m_pole)
	# Overhead power lines across the alley!
	ClayCharacters.add_box(self, Vector3(-1.2, 6.1, pz), Vector3(13.2, 0.035, 0.035), m_wire, Vector3(0, 0, -2))
	ClayCharacters.add_box(self, Vector3(-1.2, 5.85, pz + 0.35), Vector3(13.2, 0.03, 0.03), m_wire, Vector3(0, 0, -1.5))

	# Korean streetlamp glowing warm against cool rainy blue mist
	var sl_arm: Node3D = Node3D.new()
	sl_arm.position = Vector3(px, 5.1, pz)
	add_child(sl_arm)
	ClayCharacters.add_box(sl_arm, Vector3(0, 0, 0.65), Vector3(0.10, 0.09, 1.3), m_pole)
	ClayCharacters.add_sphere(sl_arm, Vector3(0, -0.09, 1.2), 0.16, Vector3(1.1, 0.55, 1.3), ClayCharacters.make_glow_mat(Color(1.0, 0.88, 0.62), 2.5), 10)
	var sl: OmniLight3D = OmniLight3D.new()
	sl.position = Vector3(px, 4.8, pz + 1.2)
	sl.light_color = Color(1.0, 0.88, 0.62)
	sl.light_energy = 3.2
	sl.omni_range = 12.0
	add_child(sl)
	street_lights.append(sl)

func _build_korean_plastic_table_set(pos: Vector3, table_col: Color, stool_col: Color) -> void:
	var g: Node3D = Node3D.new()
	g.position = pos
	add_child(g)
	var m_tab: ShaderMaterial = ClayCharacters.make_clay_mat(table_col, 0.52, 0.18)
	var m_st: ShaderMaterial = ClayCharacters.make_clay_mat(stool_col, 0.52, 0.18)
	var m_leg: ShaderMaterial = ClayCharacters.make_clay_mat(Color(0.58, 0.60, 0.62), 0.45, 0.14)
	# Round plastic convenience store table
	ClayCharacters.add_cyl(g, Vector3(0, 0.68, 0), 0.42, 0.42, 0.05, m_tab, Vector3.ZERO, 14)
	for lx in [-0.26, 0.26]:
		for lz in [-0.22, 0.22]:
			ClayCharacters.add_cyl(g, Vector3(lx, 0.34, lz), 0.025, 0.025, 0.68, m_leg, Vector3.ZERO, 6)
	# Iconic plastic square Korean outdoor stools!
	for sx in [-0.62, 0.62]:
		ClayCharacters.add_box(g, Vector3(sx, 0.40, 0.05), Vector3(0.30, 0.06, 0.30), m_st)
		ClayCharacters.add_box(g, Vector3(sx, 0.20, 0.05), Vector3(0.24, 0.38, 0.24), m_st)

func _build_korean_street_props() -> void:
	# Iconic blue & red outdoor plastic tables/stools in front of the glass windows!
	_build_korean_plastic_table_set(Vector3(-2.65, 0.14, 1.95), Color(0.22, 0.46, 0.78), Color(0.20, 0.42, 0.74))
	_build_korean_plastic_table_set(Vector3(-1.15, 0.14, 2.55), Color(0.76, 0.24, 0.22), Color(0.74, 0.22, 0.20))

	# Stacked blue/green/yellow milk & ramen crates outside vending machine!
	var crate_cols: Array[Color] = [Color(0.22, 0.56, 0.30), Color(0.22, 0.42, 0.74), Color(0.84, 0.68, 0.22)]
	for i in range(3):
		ClayCharacters.add_box(self, Vector3(3.95, 0.30 + float(i) * 0.31, 1.95), Vector3(0.56, 0.28, 0.42), ClayCharacters.make_clay_mat(crate_cols[i % 3], 0.62))
	ClayCharacters.add_box(self, Vector3(4.52, 0.30, 2.10), Vector3(0.52, 0.28, 0.40), ClayCharacters.make_clay_mat(crate_cols[1], 0.62))

	# Korean green curbside trash bin next to utility pole
	_add_solid_box(self, Vector3(6.2, 0.54, 4.15), Vector3(0.48, 0.86, 0.46), ClayCharacters.make_clay_mat(Color(0.24, 0.48, 0.28), 0.72))

	# Defense sandbags + starter crossbow turret on west edge
	_build_sandbag_cluster(self, Vector3(-4.2, 0.14, 3.6), 8.0)
	_build_burning_barrel(self, Vector3(-5.0, 0.14, 2.4))
	var starter_turret: Node3D = Node3D.new()
	starter_turret.set_script(TURRET_SCRIPT)
	starter_turret.position = Vector3(5.0, 0.14, 2.5)
	add_child(starter_turret)

	# Yellow traffic cones framing crosswalk edge
	var m_cone: ShaderMaterial = ClayCharacters.make_clay_mat(Color(0.92, 0.38, 0.14), 0.76, 0.16)
	var m_st: ShaderMaterial = ClayCharacters.make_clay_mat(Color(0.95, 0.92, 0.86), 0.70, 0.10)
	for cp in [Vector3(-2.6, 0.14, 4.4), Vector3(2.8, 0.14, 4.4)]:
		ClayCharacters.add_box(self, cp + Vector3(0, 0.03, 0), Vector3(0.40, 0.06, 0.40), m_cone)
		ClayCharacters.add_cyl(self, cp + Vector3(0, 0.24, 0), 0.05, 0.15, 0.40, m_cone)
		ClayCharacters.add_cyl(self, cp + Vector3(0, 0.25, 0), 0.10, 0.12, 0.08, m_st)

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

func _build_abandoned_car() -> void:
	var car: Node3D = Node3D.new()
	car.position = Vector3(-9.2, 0.0, 8.6)
	car.rotation_degrees = Vector3(0, 14, 0)
	add_child(car)
	var m_body: ShaderMaterial = ClayCharacters.make_clay_mat(Color(0.32, 0.36, 0.42), 0.48, 0.18)
	var m_win: StandardMaterial3D = StandardMaterial3D.new()
	m_win.albedo_color = Color(0.12, 0.16, 0.20)
	m_win.roughness = 0.14
	var m_tire: ShaderMaterial = ClayCharacters.make_clay_mat(Color(0.14, 0.14, 0.16), 0.90, 0.06)
	_add_solid_box(car, Vector3(0, 0.62, 0), Vector3(1.88, 0.70, 4.0), m_body)
	ClayCharacters.add_box(car, Vector3(0, 1.22, -0.2), Vector3(1.62, 0.60, 2.05), m_body)
	ClayCharacters.add_box(car, Vector3(0, 1.22, -0.2), Vector3(1.66, 0.40, 1.80), m_win)
	for wx in [-0.92, 0.92]:
		for wz in [-1.22, 1.22]:
			ClayCharacters.add_cyl(car, Vector3(wx, 0.35, wz), 0.35, 0.35, 0.26, m_tire, Vector3(0, 0, 90), 14)

func _build_fence_segment(parent: Node3D, pos: Vector3, rot_y_deg: float, length: float = 2.4) -> void:
	var g: Node3D = Node3D.new()
	g.position = pos
	g.rotation_degrees = Vector3(0, rot_y_deg, 0)
	parent.add_child(g)
	var m_post: StandardMaterial3D = StandardMaterial3D.new()
	m_post.albedo_color = Color(0.36, 0.36, 0.38)
	m_post.metallic = 0.55
	var m_mesh: StandardMaterial3D = StandardMaterial3D.new()
	m_mesh.albedo_color = Color(0.42, 0.44, 0.46, 0.55)
	m_mesh.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	ClayCharacters.add_cyl(g, Vector3(-length * 0.46, 0.95, 0), 0.05, 0.05, 1.9, m_post, Vector3.ZERO, 8)
	ClayCharacters.add_cyl(g, Vector3(length * 0.46, 0.95, 0), 0.05, 0.05, 1.9, m_post, Vector3.ZERO, 8)
	ClayCharacters.add_box(g, Vector3(0, 1.78, 0), Vector3(length, 0.06, 0.06), m_post)
	ClayCharacters.add_box(g, Vector3(0, 0.92, 0), Vector3(length - 0.1, 1.62, 0.04), m_mesh)

func _spawn_world_loot() -> void:
	var loot_defs: Array = [
		["out_s1", "scrap", 12, Vector3(-6.2, 0.15, 3.2)],
		["out_s2", "scrap", 14, Vector3(7.4, 0.15, 2.8)],
		["out_f1", "food", 1, Vector3(-1.4, 0.15, 10.6)],
		["out_f2", "food", 1, Vector3(4.2, 0.15, 10.4)],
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
		sun.light_energy = 0.28 if is_night else 0.92
		sun.light_color = Color(0.50, 0.65, 0.96) if is_night else Color(0.76, 0.84, 0.94)
	if env and env.environment:
		var e: Environment = env.environment
		e.ambient_light_energy = 0.26 if is_night else 0.56
		e.fog_light_color = Color(0.08, 0.12, 0.18) if is_night else Color(0.32, 0.38, 0.44)
		e.fog_density = 0.036 if is_night else 0.022
		e.background_color = Color(0.05, 0.08, 0.12) if is_night else Color(0.28, 0.34, 0.40)
		e.tonemap_mode = Environment.TONE_MAPPER_ACES
		e.glow_enabled = true
		e.glow_intensity = 0.55
	if rain_fx:
		rain_fx.emitting = true # Always iconic rainy Korean dusk!
	for sl in street_lights:
		sl.light_energy = 4.0 if is_night else 2.2

func _process(delta: float) -> void:
	t += delta
	if ac_fan:
		ac_fan.rotation.x += delta * 3.4
	if emergency_light:
		emergency_light.light_energy = (2.4 if GameState.is_night else 0.9) + sin(t * 7.8) * 0.5
	if interior_flicker:
		var f: float = 3.2 if sin(t * 17.0) > -0.82 else 1.5
		interior_flicker.light_energy = f if GameState.is_night else f * 0.85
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
			var sp: Vector3 = Vector3(side * randf_range(9.5, 13.0), 0.2, randf_range(5.2, 10.6))
			var v: int = 2 if randf() < 0.25 else (1 if randf() < 0.5 else 0)
			_spawn_zombie(sp, v)

func _on_door_body_entered(body: Node3D) -> void:
	if body.is_in_group("player"):
		GameState.set_prompt(true, "편의점 들어가기", "scene", "res://scenes/store_interior.tscn")

func _on_door_body_exited(body: Node3D) -> void:
	if body.is_in_group("player"):
		GameState.set_prompt(false)
