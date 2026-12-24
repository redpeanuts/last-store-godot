class_name ClayCharacters
extends RefCounted

const CLAY_SHADER: Shader = preload("res://shaders/clay_matte.gdshader")

static func make_clay_mat(col: Color, rough: float = 0.88, rim: float = 0.14, bump: float = 0.08) -> ShaderMaterial:
	var sm: ShaderMaterial = ShaderMaterial.new()
	sm.shader = CLAY_SHADER
	sm.set_shader_parameter("albedo_color", col)
	sm.set_shader_parameter("clay_roughness", rough)
	sm.set_shader_parameter("rim_amount", rim)
	sm.set_shader_parameter("bump_strength", bump)
	return sm

static func make_tex_mat(tex_path: String, col: Color = Color(1, 1, 1), uv_scale: Vector2 = Vector2(1, 1), rough: float = 0.90) -> ShaderMaterial:
	var sm: ShaderMaterial = ShaderMaterial.new()
	sm.shader = CLAY_SHADER
	sm.set_shader_parameter("albedo_color", col)
	sm.set_shader_parameter("uv_scale", uv_scale)
	sm.set_shader_parameter("clay_roughness", rough)
	if ResourceLoader.exists(tex_path):
		var tex: Texture2D = load(tex_path)
		if tex:
			sm.set_shader_parameter("albedo_tex", tex)
	return sm

static func make_glow_mat(col: Color, energy: float = 2.0) -> StandardMaterial3D:
	var m: StandardMaterial3D = StandardMaterial3D.new()
	m.albedo_color = col
	m.emission_enabled = true
	m.emission = col
	m.emission_energy_multiplier = energy
	m.roughness = 0.35
	return m

static func add_sphere(parent: Node3D, pos: Vector3, r: float, scl: Vector3, mat: Material, segs: int = 16) -> MeshInstance3D:
	var mi: MeshInstance3D = MeshInstance3D.new()
	var sph: SphereMesh = SphereMesh.new()
	sph.radius = r
	sph.height = r * 2.0
	sph.radial_segments = segs
	sph.rings = max(8, segs / 2)
	mi.mesh = sph
	mi.position = pos
	mi.scale = scl
	mi.material_override = mat
	parent.add_child(mi)
	return mi

static func add_capsule(parent: Node3D, pos: Vector3, r: float, h: float, mat: Material, rot_deg: Vector3 = Vector3.ZERO) -> MeshInstance3D:
	var mi: MeshInstance3D = MeshInstance3D.new()
	var cap: CapsuleMesh = CapsuleMesh.new()
	cap.radius = r
	cap.height = h
	cap.radial_segments = 14
	cap.rings = 6
	mi.mesh = cap
	mi.position = pos
	mi.rotation_degrees = rot_deg
	mi.material_override = mat
	parent.add_child(mi)
	return mi

static func add_cyl(parent: Node3D, pos: Vector3, rt: float, rb: float, h: float, mat: Material, rot_deg: Vector3 = Vector3.ZERO, segs: int = 14) -> MeshInstance3D:
	var mi: MeshInstance3D = MeshInstance3D.new()
	var cyl: CylinderMesh = CylinderMesh.new()
	cyl.top_radius = rt
	cyl.bottom_radius = rb
	cyl.height = h
	cyl.radial_segments = segs
	mi.mesh = cyl
	mi.position = pos
	mi.rotation_degrees = rot_deg
	mi.material_override = mat
	parent.add_child(mi)
	return mi

static func add_box(parent: Node3D, pos: Vector3, sz: Vector3, mat: Material, rot_deg: Vector3 = Vector3.ZERO) -> MeshInstance3D:
	var mi: MeshInstance3D = MeshInstance3D.new()
	var bm: BoxMesh = BoxMesh.new()
	bm.size = sz
	mi.mesh = bm
	mi.position = pos
	mi.rotation_degrees = rot_deg
	mi.material_override = mat
	parent.add_child(mi)
	return mi

# Returns Dictionary of articulated joints for smooth procedural animation
static func build_survivor(parent: Node3D) -> Dictionary:
	var root: Node3D = Node3D.new()
	root.name = "ClaySurvivor"
	parent.add_child(root)

	var m_parka: ShaderMaterial = make_clay_mat(Color(0.32, 0.39, 0.28), 0.89, 0.16)
	var m_parka_dark: ShaderMaterial = make_clay_mat(Color(0.24, 0.30, 0.22), 0.90, 0.14)
	var m_fur: ShaderMaterial = make_clay_mat(Color(0.84, 0.79, 0.69), 0.96, 0.12)
	var m_skin: ShaderMaterial = make_clay_mat(Color(0.91, 0.75, 0.63), 0.82, 0.16)
	var m_cheek: ShaderMaterial = make_clay_mat(Color(0.89, 0.57, 0.52), 0.86, 0.08)
	var m_hair: ShaderMaterial = make_clay_mat(Color(0.20, 0.15, 0.13), 0.84, 0.10)
	var m_pants: ShaderMaterial = make_clay_mat(Color(0.28, 0.31, 0.35), 0.91, 0.10)
	var m_boot: ShaderMaterial = make_clay_mat(Color(0.25, 0.18, 0.14), 0.82, 0.12)
	var m_sole: ShaderMaterial = make_clay_mat(Color(0.14, 0.13, 0.12), 0.92, 0.04)
	var m_pack: ShaderMaterial = make_clay_mat(Color(0.46, 0.34, 0.23), 0.90, 0.12)
	var m_roll: ShaderMaterial = make_clay_mat(Color(0.37, 0.44, 0.32), 0.92, 0.10)
	var m_strap: ShaderMaterial = make_clay_mat(Color(0.28, 0.19, 0.13), 0.84, 0.08)
	var m_brass: StandardMaterial3D = StandardMaterial3D.new()
	m_brass.albedo_color = Color(0.82, 0.66, 0.28)
	m_brass.metallic = 0.72
	m_brass.roughness = 0.32
	var m_steel: StandardMaterial3D = StandardMaterial3D.new()
	m_steel.albedo_color = Color(0.68, 0.72, 0.74)
	m_steel.metallic = 0.78
	m_steel.roughness = 0.28
	var m_eye: StandardMaterial3D = StandardMaterial3D.new()
	m_eye.albedo_color = Color(0.08, 0.07, 0.08)
	m_eye.roughness = 0.15
	var m_glint: StandardMaterial3D = make_glow_mat(Color(1, 1, 1), 1.4)
	var m_wood: ShaderMaterial = make_clay_mat(Color(0.58, 0.41, 0.24), 0.86, 0.10)
	var m_tape: ShaderMaterial = make_clay_mat(Color(0.22, 0.22, 0.23), 0.92, 0.05)

	# Body pivot (for walk bob & lean)
	var body_pivot: Node3D = Node3D.new()
	body_pivot.position = Vector3(0, 0.56, 0)
	root.add_child(body_pivot)

	# Puffy Parka Torso
	add_sphere(body_pivot, Vector3(0, 0.16, 0), 0.29, Vector3(1.06, 1.15, 0.94), m_parka)
	# Parka bottom hem skirt
	add_cyl(body_pivot, Vector3(0, -0.09, 0), 0.29, 0.34, 0.22, m_parka_dark)
	# Parka front zipper ridge & brass tab
	add_box(body_pivot, Vector3(0, 0.13, -0.265), Vector3(0.045, 0.46, 0.03), m_strap)
	add_box(body_pivot, Vector3(0, 0.04, -0.278), Vector3(0.055, 0.055, 0.025), m_brass)
	# Belt + pouch
	add_cyl(body_pivot, Vector3(0, -0.02, 0), 0.315, 0.315, 0.065, m_strap)
	add_box(body_pivot, Vector3(0.24, -0.02, -0.14), Vector3(0.11, 0.12, 0.09), m_pack)
	# Backpack straps over shoulders
	add_capsule(body_pivot, Vector3(-0.16, 0.19, -0.19), 0.036, 0.34, m_strap, Vector3(18, 0, -6))
	add_capsule(body_pivot, Vector3(0.16, 0.19, -0.19), 0.036, 0.34, m_strap, Vector3(18, 0, 6))
	add_box(body_pivot, Vector3(-0.15, 0.15, -0.26), Vector3(0.055, 0.055, 0.025), m_brass)
	add_box(body_pivot, Vector3(0.15, 0.15, -0.26), Vector3(0.055, 0.055, 0.025), m_brass)

	# Fluffy cream fur collar beads around neck
	for i in range(10):
		var ang: float = float(i) / 10.0 * TAU
		var fx: float = cos(ang) * 0.25
		var fz: float = sin(ang) * 0.23
		add_sphere(body_pivot, Vector3(fx, 0.43, fz), 0.075, Vector3(1.1, 0.85, 1.0), m_fur, 10)

	# Detailed Hiking Backpack (hero view from GTA backview!)
	var pack_node: Node3D = Node3D.new()
	pack_node.position = Vector3(0, 0.18, 0.28)
	body_pivot.add_child(pack_node)
	add_sphere(pack_node, Vector3(0, 0.0, 0.0), 0.24, Vector3(0.95, 1.08, 0.68), m_pack)
	add_box(pack_node, Vector3(0, 0.16, 0.03), Vector3(0.36, 0.16, 0.26), m_pack.duplicate())
	# Sleeping bag roll strapped across top
	add_cyl(pack_node, Vector3(0, 0.31, 0.01), 0.09, 0.09, 0.46, m_roll, Vector3(0, 0, 90))
	add_cyl(pack_node, Vector3(-0.13, 0.31, 0.01), 0.096, 0.096, 0.03, m_strap, Vector3(0, 0, 90))
	add_cyl(pack_node, Vector3(0.13, 0.31, 0.01), 0.096, 0.096, 0.03, m_strap, Vector3(0, 0, 90))
	# Back lower pocket + leather straps + brass buckles
	add_sphere(pack_node, Vector3(0, -0.09, 0.14), 0.14, Vector3(1.18, 0.68, 0.48), m_parka_dark)
	add_box(pack_node, Vector3(-0.10, 0.06, 0.155), Vector3(0.035, 0.28, 0.025), m_strap)
	add_box(pack_node, Vector3(0.10, 0.06, 0.155), Vector3(0.035, 0.28, 0.025), m_strap)
	add_box(pack_node, Vector3(-0.10, -0.02, 0.168), Vector3(0.05, 0.045, 0.02), m_brass)
	add_box(pack_node, Vector3(0.10, -0.02, 0.168), Vector3(0.05, 0.045, 0.02), m_brass)
	# Steel water canteen on right side of backpack
	add_cyl(pack_node, Vector3(0.25, -0.05, 0.0), 0.058, 0.058, 0.20, m_steel)
	add_cyl(pack_node, Vector3(0.25, 0.065, 0.0), 0.035, 0.035, 0.045, m_strap)
	# Mini hanging camp lantern on left side of backpack
	var lantern_glow: MeshInstance3D = add_cyl(pack_node, Vector3(-0.24, -0.10, 0.06), 0.042, 0.042, 0.09, make_glow_mat(Color(1.0, 0.78, 0.36), 1.8))
	add_cyl(pack_node, Vector3(-0.24, -0.04, 0.06), 0.052, 0.045, 0.03, m_strap)
	add_cyl(pack_node, Vector3(-0.24, -0.155, 0.06), 0.048, 0.052, 0.025, m_strap)
	var pack_light: OmniLight3D = OmniLight3D.new()
	pack_light.position = Vector3(-0.26, -0.10, 0.10)
	pack_light.light_color = Color(1.0, 0.76, 0.38)
	pack_light.light_energy = 0.7
	pack_light.omni_range = 3.6
	pack_node.add_child(pack_light)

	# Chibi Sculpted Head + Puffy Hood
	var head_pivot: Node3D = Node3D.new()
	head_pivot.position = Vector3(0, 0.72, -0.01)
	body_pivot.add_child(head_pivot)
	# Outer parka hood wrapping back & sides of head
	add_sphere(head_pivot, Vector3(0, 0.03, 0.05), 0.35, Vector3(1.04, 1.0, 1.02), m_parka)
	# Hood fur rim frame around face
	for i in range(11):
		var a: float = lerp(-1.95, 1.95, float(i) / 10.0)
		add_sphere(head_pivot, Vector3(sin(a) * 0.275, cos(a) * 0.265 + 0.02, -0.175), 0.058, Vector3(1.0, 1.0, 0.9), m_fur, 10)
	# Cute matte face sphere protruding slightly forward
	add_sphere(head_pivot, Vector3(0, 0.01, -0.06), 0.27, Vector3(1.02, 0.94, 0.96), m_skin)
	# Cute sculpted hair bangs under hood
	for bx in [-0.14, -0.05, 0.04, 0.13]:
		add_sphere(head_pivot, Vector3(bx, 0.17, -0.22), 0.068, Vector3(1.0, 1.15, 0.72), m_hair, 10)
	# Ears peeking subtly
	add_sphere(head_pivot, Vector3(-0.26, 0.0, -0.03), 0.06, Vector3(0.7, 1.0, 0.8), m_skin, 10)
	add_sphere(head_pivot, Vector3(0.26, 0.0, -0.03), 0.06, Vector3(0.7, 1.0, 0.8), m_skin, 10)
	# Glossy dark eyes + cute specular glints
	add_sphere(head_pivot, Vector3(-0.095, 0.01, -0.295), 0.038, Vector3(0.85, 1.15, 0.65), m_eye, 10)
	add_sphere(head_pivot, Vector3(0.095, 0.01, -0.295), 0.038, Vector3(0.85, 1.15, 0.65), m_eye, 10)
	add_sphere(head_pivot, Vector3(-0.085, 0.028, -0.315), 0.013, Vector3(1, 1, 1), m_glint, 6)
	add_sphere(head_pivot, Vector3(0.105, 0.028, -0.315), 0.013, Vector3(1, 1, 1), m_glint, 6)
	# Rosy cheeks
	add_sphere(head_pivot, Vector3(-0.155, -0.06, -0.265), 0.038, Vector3(1.2, 0.7, 0.4), m_cheek, 8)
	add_sphere(head_pivot, Vector3(0.155, -0.06, -0.265), 0.038, Vector3(1.2, 0.7, 0.4), m_cheek, 8)

	# Left Arm holding Flashlight
	var arm_l: Node3D = Node3D.new()
	arm_l.position = Vector3(-0.31, 0.30, 0.0)
	body_pivot.add_child(arm_l)
	add_capsule(arm_l, Vector3(-0.04, -0.15, -0.02), 0.09, 0.32, m_parka, Vector3(12, 0, 12))
	add_sphere(arm_l, Vector3(-0.08, -0.32, -0.07), 0.072, Vector3(1, 1, 1), m_boot, 10) # gloved hand
	# Tactile flashlight
	add_cyl(arm_l, Vector3(-0.09, -0.31, -0.22), 0.036, 0.028, 0.24, m_tape, Vector3(90, 0, 0))
	add_cyl(arm_l, Vector3(-0.09, -0.31, -0.34), 0.052, 0.038, 0.05, m_steel, Vector3(90, 0, 0))
	add_cyl(arm_l, Vector3(-0.09, -0.31, -0.365), 0.044, 0.044, 0.015, make_glow_mat(Color(1.0, 0.96, 0.78), 2.2), Vector3(90, 0, 0))

	# Right Arm holding Nailed Baseball Bat
	var arm_r: Node3D = Node3D.new()
	arm_r.position = Vector3(0.31, 0.30, 0.0)
	body_pivot.add_child(arm_r)
	add_capsule(arm_r, Vector3(0.04, -0.15, -0.02), 0.09, 0.32, m_parka, Vector3(8, 0, -12))
	add_sphere(arm_r, Vector3(0.08, -0.32, -0.08), 0.072, Vector3(1, 1, 1), m_boot, 10)
	# Baseball bat + nails + grip tape
	var bat_pivot: Node3D = Node3D.new()
	bat_pivot.position = Vector3(0.09, -0.32, -0.12)
	bat_pivot.rotation_degrees = Vector3(-50, 0, -18)
	arm_r.add_child(bat_pivot)
	add_cyl(bat_pivot, Vector3(0, 0.04, 0), 0.024, 0.026, 0.22, m_tape) # grip
	add_cyl(bat_pivot, Vector3(0, 0.42, 0), 0.052, 0.026, 0.56, m_wood) # barrel
	add_sphere(bat_pivot, Vector3(0, 0.70, 0), 0.052, Vector3(1, 0.65, 1), m_wood, 10) # dome tip
	# Nails sticking out!
	for ny in [0.49, 0.58, 0.63]:
		add_cyl(bat_pivot, Vector3(0.0, ny, 0.0), 0.006, 0.006, 0.16, m_steel, Vector3(0, 0, 90), 6)
		add_cyl(bat_pivot, Vector3(0.0, ny + 0.03, 0.0), 0.006, 0.006, 0.15, m_steel, Vector3(90, 0, 0), 6)

	# Left & Right Articulated Legs + Chunky Boots
	var leg_l: Node3D = Node3D.new()
	leg_l.position = Vector3(-0.135, 0.42, 0.0)
	root.add_child(leg_l)
	add_capsule(leg_l, Vector3(0, -0.14, 0), 0.088, 0.28, m_pants)
	add_sphere(leg_l, Vector3(0, -0.33, -0.04), 0.095, Vector3(0.95, 0.72, 1.38), m_boot, 12)
	add_box(leg_l, Vector3(0, -0.39, -0.04), Vector3(0.18, 0.05, 0.26), m_sole)

	var leg_r: Node3D = Node3D.new()
	leg_r.position = Vector3(0.135, 0.42, 0.0)
	root.add_child(leg_r)
	add_capsule(leg_r, Vector3(0, -0.14, 0), 0.088, 0.28, m_pants)
	add_sphere(leg_r, Vector3(0, -0.33, -0.04), 0.095, Vector3(0.95, 0.72, 1.38), m_boot, 12)
	add_box(leg_r, Vector3(0, -0.39, -0.04), Vector3(0.18, 0.05, 0.26), m_sole)

	return {
		"root": root,
		"body": body_pivot,
		"head": head_pivot,
		"arm_l": arm_l,
		"arm_r": arm_r,
		"leg_l": leg_l,
		"leg_r": leg_r,
		"lantern_glow": lantern_glow,
		"pack_light": pack_light,
	}

static func build_zombie(parent: Node3D, variant: int = 0) -> Dictionary:
	var root: Node3D = Node3D.new()
	root.name = "ClayZombie"
	parent.add_child(root)

	var skin_col: Color = Color(0.56, 0.66, 0.56) if variant != 1 else Color(0.52, 0.62, 0.60)
	var shirt_col: Color = Color(0.32, 0.36, 0.38)
	if variant == 1:
		shirt_col = Color(0.68, 0.56, 0.24) # faded yellow raincoat
	elif variant == 2:
		shirt_col = Color(0.30, 0.38, 0.48) # worker jacket

	var m_skin: ShaderMaterial = make_clay_mat(skin_col, 0.87, 0.16)
	var m_shirt: ShaderMaterial = make_clay_mat(shirt_col, 0.90, 0.12)
	var m_pants: ShaderMaterial = make_clay_mat(Color(0.24, 0.26, 0.28), 0.92, 0.08)
	var m_shoe: ShaderMaterial = make_clay_mat(Color(0.18, 0.16, 0.15), 0.88, 0.06)
	var m_tie: ShaderMaterial = make_clay_mat(Color(0.68, 0.22, 0.20), 0.90, 0.08)
	var m_hair: ShaderMaterial = make_clay_mat(Color(0.18, 0.20, 0.19), 0.88, 0.08)
	var m_eye: StandardMaterial3D = make_glow_mat(Color(0.95, 0.98, 0.68), 1.3)
	var m_pupil: StandardMaterial3D = StandardMaterial3D.new()
	m_pupil.albedo_color = Color(0.08, 0.10, 0.08)
	var m_mouth: ShaderMaterial = make_clay_mat(Color(0.24, 0.16, 0.16), 0.92, 0.0)

	var body_pivot: Node3D = Node3D.new()
	body_pivot.position = Vector3(0, 0.54, 0)
	body_pivot.rotation_degrees = Vector3(9, 0, 0) # cute-creepy slouch!
	root.add_child(body_pivot)

	add_sphere(body_pivot, Vector3(0, 0.14, 0), 0.25, Vector3(1.0, 1.15, 0.88), m_shirt)
	if variant == 0:
		add_box(body_pivot, Vector3(0, 0.14, -0.22), Vector3(0.055, 0.26, 0.02), m_tie, Vector3(0, 0, 12))
	elif variant == 1:
		add_cyl(body_pivot, Vector3(0, -0.10, 0), 0.25, 0.32, 0.22, m_shirt)

	var head_pivot: Node3D = Node3D.new()
	head_pivot.position = Vector3(0, 0.62, -0.05)
	head_pivot.rotation_degrees = Vector3(6, 0, 8 if variant == 2 else -7)
	body_pivot.add_child(head_pivot)

	add_sphere(head_pivot, Vector3(0, 0.0, 0.0), 0.26, Vector3(1.04, 0.98, 1.0), m_skin)
	# Sparse clay hair tufts
	add_sphere(head_pivot, Vector3(-0.10, 0.21, 0.02), 0.075, Vector3(1.2, 0.6, 1.0), m_hair, 10)
	add_sphere(head_pivot, Vector3(0.11, 0.20, 0.05), 0.065, Vector3(1.0, 0.55, 0.9), m_hair, 10)
	# Variant 0: Korean office-worker cute round black glasses!
	if variant == 0:
		var m_glass_rim: ShaderMaterial = make_clay_mat(Color(0.12, 0.13, 0.15), 0.55, 0.12)
		for gx in [-0.095, 0.095]:
			add_cyl(head_pivot, Vector3(gx, 0.02, -0.242), 0.072, 0.072, 0.018, m_glass_rim, Vector3(90, 0, 0), 12)
		add_box(head_pivot, Vector3(0.0, 0.03, -0.244), Vector3(0.07, 0.018, 0.018), m_glass_rim)
	# Glossy pale-yellow zombie eyes
	add_sphere(head_pivot, Vector3(-0.095, 0.02, -0.225), 0.052, Vector3(1, 1.05, 0.6), m_eye, 10)
	add_sphere(head_pivot, Vector3(0.095, 0.015, -0.225), 0.045, Vector3(1, 1.0, 0.6), m_eye, 10)
	add_sphere(head_pivot, Vector3(-0.092, 0.02, -0.255), 0.018, Vector3(1, 1, 1), m_pupil, 6)
	add_sphere(head_pivot, Vector3(0.092, 0.015, -0.250), 0.016, Vector3(1, 1, 1), m_pupil, 6)
	# Little "ooh" zombie mouth
	add_sphere(head_pivot, Vector3(0.0, -0.10, -0.235), 0.042, Vector3(1.3, 0.85, 0.4), m_mouth, 8)

	# Variant 2: Iconic tilted orange Traffic Cone hat!
	if variant == 2:
		var m_cone: ShaderMaterial = make_clay_mat(Color(0.92, 0.36, 0.14), 0.78, 0.18)
		var m_stripe: ShaderMaterial = make_clay_mat(Color(0.95, 0.92, 0.84), 0.70, 0.14)
		var cone_node: Node3D = Node3D.new()
		cone_node.position = Vector3(0.04, 0.26, 0.0)
		cone_node.rotation_degrees = Vector3(-8, 0, -14)
		head_pivot.add_child(cone_node)
		add_box(cone_node, Vector3(0, 0, 0), Vector3(0.38, 0.04, 0.38), m_cone)
		add_cyl(cone_node, Vector3(0, 0.20, 0), 0.045, 0.16, 0.38, m_cone)
		add_cyl(cone_node, Vector3(0, 0.21, 0), 0.098, 0.118, 0.08, m_stripe)

	# Outstretched zombie arms
	var arm_l: Node3D = Node3D.new()
	arm_l.position = Vector3(-0.27, 0.28, -0.04)
	arm_l.rotation_degrees = Vector3(72, 0, 8)
	body_pivot.add_child(arm_l)
	add_capsule(arm_l, Vector3(0, -0.15, 0), 0.068, 0.34, m_shirt)
	add_sphere(arm_l, Vector3(0, -0.34, 0), 0.062, Vector3(1, 1, 1), m_skin, 10)

	var arm_r: Node3D = Node3D.new()
	arm_r.position = Vector3(0.27, 0.28, -0.04)
	arm_r.rotation_degrees = Vector3(64, 0, -10)
	body_pivot.add_child(arm_r)
	add_capsule(arm_r, Vector3(0, -0.15, 0), 0.068, 0.34, m_shirt)
	add_sphere(arm_r, Vector3(0, -0.34, 0), 0.062, Vector3(1, 1, 1), m_skin, 10)

	var leg_l: Node3D = Node3D.new()
	leg_l.position = Vector3(-0.11, 0.40, 0.0)
	root.add_child(leg_l)
	add_capsule(leg_l, Vector3(0, -0.14, 0), 0.072, 0.26, m_pants)
	add_sphere(leg_l, Vector3(0, -0.32, -0.03), 0.08, Vector3(0.9, 0.65, 1.3), m_shoe, 10)

	var leg_r: Node3D = Node3D.new()
	leg_r.position = Vector3(0.11, 0.40, 0.0)
	root.add_child(leg_r)
	add_capsule(leg_r, Vector3(0, -0.14, 0), 0.072, 0.26, m_pants)
	add_sphere(leg_r, Vector3(0, -0.32, -0.03), 0.08, Vector3(0.9, 0.65, 1.3), m_shoe, 10)

	var all_mats: Array[ShaderMaterial] = []
	for ch in root.find_children("*", "MeshInstance3D", true, false):
		var mi: MeshInstance3D = ch as MeshInstance3D
		if mi and mi.material_override is ShaderMaterial:
			all_mats.append(mi.material_override as ShaderMaterial)

	return {
		"root": root,
		"body": body_pivot,
		"head": head_pivot,
		"arm_l": arm_l,
		"arm_r": arm_r,
		"leg_l": leg_l,
		"leg_r": leg_r,
		"mats": all_mats,
	}
