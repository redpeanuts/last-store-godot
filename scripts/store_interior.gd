extends Node3D

# Cozy-Creepy Matte Clay Convenience Store Interior v0.2
var flicker_light: OmniLight3D = null
var t: float = 0.0
const LOOT_SCRIPT: Script = preload("res://scripts/loot_item.gd")

func _ready() -> void:
	_build_room()
	_build_cooler_bank()
	_build_counter()
	_build_aisles()
	_build_camp_bed()
	_build_lights()
	_spawn_indoor_loot()

func _add_solid_box(pos: Vector3, sz: Vector3, mat: Material) -> MeshInstance3D:
	var mi: MeshInstance3D = ClayCharacters.add_box(self, pos, sz, mat)
	var sb: StaticBody3D = StaticBody3D.new()
	sb.position = pos
	var cs: CollisionShape3D = CollisionShape3D.new()
	var s: BoxShape3D = BoxShape3D.new()
	s.size = sz
	cs.shape = s
	sb.add_child(cs)
	add_child(sb)
	return mi

func _build_room() -> void:
	var m_tile: ShaderMaterial = ClayCharacters.make_tex_mat("res://assets/textures/kr_interior_tile.png", Color(0.95, 0.96, 0.94), Vector2(5, 5), 0.62)
	var m_wall: ShaderMaterial = ClayCharacters.make_tex_mat("res://assets/textures/tex_concrete.jpg", Color(0.84, 0.80, 0.72), Vector2(3, 1.4), 0.92)
	var m_ceil: ShaderMaterial = ClayCharacters.make_clay_mat(Color(0.30, 0.33, 0.32), 0.94, 0.08)
	var m_trim: ShaderMaterial = ClayCharacters.make_clay_mat(Color(0.28, 0.30, 0.29), 0.90, 0.08)

	_add_solid_box(Vector3(0, -0.1, 0), Vector3(10.2, 0.2, 10.2), m_tile)
	_add_solid_box(Vector3(0, 1.75, -5.0), Vector3(10.2, 3.5, 0.25), m_wall)
	_add_solid_box(Vector3(0, 1.75,  5.0), Vector3(10.2, 3.5, 0.25), m_wall)
	_add_solid_box(Vector3(-5.0, 1.75, 0), Vector3(0.25, 3.5, 10.2), m_wall)
	_add_solid_box(Vector3( 5.0, 1.75, 0), Vector3(0.25, 3.5, 10.2), m_wall)
	ClayCharacters.add_box(self, Vector3(0, 3.5, 0), Vector3(10.2, 0.2, 10.2), m_ceil)

	# Baseboards & glowing EXIT sign
	ClayCharacters.add_box(self, Vector3(0, 0.14, -4.86), Vector3(10.0, 0.28, 0.06), m_trim)
	ClayCharacters.add_box(self, Vector3(0, 2.55, 4.82), Vector3(1.8, 0.38, 0.12), ClayCharacters.make_glow_mat(Color(0.88, 0.24, 0.20), 1.8))

func _build_cooler_bank() -> void:
	_add_solid_box(Vector3(0, 1.25, -4.5), Vector3(7.8, 2.5, 0.72), ClayCharacters.make_clay_mat(Color(0.22, 0.26, 0.28)))
	var bcols: Array[Color] = [Color(0.82, 0.30, 0.24), Color(0.28, 0.65, 0.44), Color(0.86, 0.66, 0.28)]
	for cx in [-2.7, -0.9, 0.9, 2.7]:
		ClayCharacters.add_box(self, Vector3(cx, 1.25, -4.1), Vector3(1.52, 1.96, 0.08), ClayCharacters.make_glow_mat(Color(0.45, 0.78, 0.80), 0.75))
		for row in range(3):
			for b in range(3):
				var bc: Color = bcols[(b + row) % 3]
				ClayCharacters.add_cyl(self, Vector3(cx - 0.42 + b * 0.42, 0.6 + row * 0.54, -4.04), 0.10, 0.10, 0.30, ClayCharacters.make_clay_mat(bc, 0.65, 0.18), Vector3.ZERO, 10)
	var cool_l: OmniLight3D = OmniLight3D.new()
	cool_l.position = Vector3(0, 1.5, -3.2)
	cool_l.light_color = Color(0.55, 0.88, 0.92)
	cool_l.light_energy = 1.4
	cool_l.omni_range = 6.5
	add_child(cool_l)

func _build_counter() -> void:
	_add_solid_box(Vector3(-3.3, 0.52, 1.8), Vector3(2.2, 1.04, 1.15), ClayCharacters.make_clay_mat(Color(0.46, 0.36, 0.26)))
	ClayCharacters.add_box(self, Vector3(-3.3, 1.08, 1.8), Vector3(2.34, 0.1, 1.28), ClayCharacters.make_clay_mat(Color(0.62, 0.58, 0.50)))
	ClayCharacters.add_box(self, Vector3(-3.7, 1.32, 1.72), Vector3(0.56, 0.38, 0.48), ClayCharacters.make_clay_mat(Color(0.22, 0.24, 0.25)))
	ClayCharacters.add_box(self, Vector3(-3.55, 1.44, 1.46), Vector3(0.08, 0.08, 0.05), ClayCharacters.make_glow_mat(Color(0.32, 1.0, 0.58), 2.5))

func _build_aisles() -> void:
	var item_cols: Array[Color] = [Color(0.80, 0.36, 0.24), Color(0.86, 0.66, 0.28), Color(0.30, 0.50, 0.38), Color(0.30, 0.44, 0.56)]
	var cfgs: Array = [[-1.4, -1.0, 3.8], [1.1, -1.0, 3.8], [3.5, -0.8, 3.2]]
	for cfg in cfgs:
		var ax: float = float(cfg[0])
		var az: float = float(cfg[1])
		var lz: float = float(cfg[2])
		_add_solid_box(Vector3(ax, 0.92, az), Vector3(0.72, 1.84, lz), ClayCharacters.make_clay_mat(Color(0.36, 0.38, 0.36)))
		for shelf in range(3):
			for iz in [-1.3, -0.65, 0.0, 0.65, 1.3]:
				var c1: Color = item_cols[int(absf(ax + iz + float(shelf)) * 3.0) % item_cols.size()]
				ClayCharacters.add_box(self, Vector3(ax - 0.38, 0.48 + shelf * 0.52, az + iz), Vector3(0.18, 0.28, 0.40), ClayCharacters.make_clay_mat(c1))
				ClayCharacters.add_box(self, Vector3(ax + 0.38, 0.48 + shelf * 0.52, az + iz), Vector3(0.18, 0.28, 0.40), ClayCharacters.make_clay_mat(c1.lightened(0.1)))

func _build_camp_bed() -> void:
	_add_solid_box(Vector3(3.4, 0.22, 2.7), Vector3(1.5, 0.4, 2.1), ClayCharacters.make_clay_mat(Color(0.32, 0.26, 0.21)))
	ClayCharacters.add_box(self, Vector3(3.4, 0.48, 2.7), Vector3(1.42, 0.18, 1.98), ClayCharacters.make_clay_mat(Color(0.35, 0.44, 0.33)))
	ClayCharacters.add_box(self, Vector3(3.4, 0.62, 3.35), Vector3(0.92, 0.18, 0.46), ClayCharacters.make_clay_mat(Color(0.85, 0.82, 0.74)))

	var bed_area: Area3D = Area3D.new()
	bed_area.position = Vector3(3.4, 0.9, 2.7)
	var cs: CollisionShape3D = CollisionShape3D.new()
	var s: BoxShape3D = BoxShape3D.new()
	s.size = Vector3(2.8, 2.0, 3.2)
	cs.shape = s
	bed_area.add_child(cs)
	bed_area.body_entered.connect(func(body: Node3D):
		if body.is_in_group("player"):
			GameState.set_prompt(true, "침대에서 쉬기 (체력 100%)", "sleep", "")
	)
	bed_area.body_exited.connect(func(body: Node3D):
		if body.is_in_group("player"):
			GameState.set_prompt(false)
	)
	add_child(bed_area)

func _build_lights() -> void:
	ClayCharacters.add_box(self, Vector3(-1.6, 3.35, -0.8), Vector3(0.28, 0.08, 2.2), ClayCharacters.make_glow_mat(Color(0.92, 0.98, 1.0), 2.2))
	ClayCharacters.add_box(self, Vector3( 1.6, 3.35, -0.8), Vector3(0.28, 0.08, 2.2), ClayCharacters.make_glow_mat(Color(0.90, 0.96, 0.94), 2.0))
	flicker_light = OmniLight3D.new()
	flicker_light.position = Vector3(-1.6, 3.0, -0.8)
	flicker_light.omni_range = 11.0
	flicker_light.light_color = Color(0.86, 0.95, 1.0)
	flicker_light.light_energy = 1.6
	add_child(flicker_light)

	var l2: OmniLight3D = OmniLight3D.new()
	l2.position = Vector3(1.6, 3.0, -0.8)
	l2.omni_range = 11.0
	l2.light_color = Color(0.95, 0.96, 0.90)
	l2.light_energy = 1.3
	add_child(l2)

func _spawn_indoor_loot() -> void:
	var defs: Array = [
		["in_f1", "food", 1, Vector3(-0.2, 0, -2.5)],
		["in_s1", "scrap", 10, Vector3(-3.8, 0, -1.6)],
	]
	for d in defs:
		var item: Area3D = Area3D.new()
		item.set_script(LOOT_SCRIPT)
		item.set("loot_id", str(d[0]))
		item.set("loot_kind", str(d[1]))
		item.set("amount", int(d[2]))
		item.position = d[3]
		add_child(item)

func _process(delta: float) -> void:
	t += delta
	if flicker_light:
		var dip: float = 0.52 if (sin(t * 19.0) > 0.88 or sin(t * 7.3) > 0.95) else 1.0
		flicker_light.light_energy = (1.15 if GameState.is_night else 1.7) * dip

func _on_exit_body_entered(body: Node3D) -> void:
	if body.is_in_group("player"):
		GameState.set_prompt(true, "밖으로 나가기", "scene", "res://scenes/main.tscn")

func _on_exit_body_exited(body: Node3D) -> void:
	if body.is_in_group("player"):
		GameState.set_prompt(false)
