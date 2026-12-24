extends Node3D

# Procedurally builds the decorated matte-clay Convenience Store interior!
const CLAY_SHADER := preload("res://shaders/clay_matte.gdshader")
var flicker_light: OmniLight3D = null
var t: float = 0.0

func _ready() -> void:
	_build_room()
	_build_cooler_bank()
	_build_counter()
	_build_aisles()
	_build_camp_bed()
	_build_lights()

func _mat(col: Color, emit: float = 0.0) -> Material:
	if emit > 0.0:
		var sm := StandardMaterial3D.new()
		sm.albedo_color = col
		sm.emission_enabled = true
		sm.emission = col
		sm.emission_energy_multiplier = emit
		return sm
	var m := ShaderMaterial.new()
	m.shader = CLAY_SHADER
	m.set_shader_parameter("albedo_color", col)
	return m

func _box(pos: Vector3, sz: Vector3, col: Color, with_col := true, emit := 0.0) -> MeshInstance3D:
	var mi := MeshInstance3D.new()
	var bm := BoxMesh.new()
	bm.size = sz
	mi.mesh = bm
	mi.position = pos
	mi.material_override = _mat(col, emit)
	add_child(mi)
	if with_col:
		var sb := StaticBody3D.new()
		sb.position = pos
		var cs := CollisionShape3D.new()
		var shape := BoxShape3D.new()
		shape.size = sz
		cs.shape = shape
		sb.add_child(cs)
		add_child(sb)
	return mi

func _build_room() -> void:
	# Checkered dusty linoleum floor (10m x 10m)
	for gx in range(-5, 5):
		for gz in range(-5, 5):
			var c := Color(0.54, 0.52, 0.47) if (gx + gz) % 2 == 0 else Color(0.36, 0.38, 0.37)
			_box(Vector3(gx + 0.5, -0.05, gz + 0.5), Vector3(1, 0.1, 1), c, false)
	# Solid floor collider
	var fl := StaticBody3D.new()
	var fl_cs := CollisionShape3D.new()
	var fl_s := BoxShape3D.new()
	fl_s.size = Vector3(10, 0.2, 10)
	fl_cs.shape = fl_s
	fl.position = Vector3(0, -0.1, 0)
	fl.add_child(fl_cs)
	add_child(fl)

	# 4 outer walls + ceiling
	_box(Vector3(0, 1.7, -5.0), Vector3(10.2, 3.4, 0.25), Color(0.55, 0.53, 0.47))
	_box(Vector3(0, 1.7,  5.0), Vector3(10.2, 3.4, 0.25), Color(0.55, 0.53, 0.47))
	_box(Vector3(-5.0, 1.7, 0), Vector3(0.25, 3.4, 10.2), Color(0.50, 0.48, 0.43))
	_box(Vector3( 5.0, 1.7, 0), Vector3(0.25, 3.4, 10.2), Color(0.50, 0.48, 0.43))
	_box(Vector3(0, 3.45, 0), Vector3(10.2, 0.2, 10.2), Color(0.31, 0.34, 0.33), false)

	# EXIT glowing sign above front door
	_box(Vector3(0, 2.5, 4.82), Vector3(1.8, 0.36, 0.12), Color(0.75, 0.22, 0.18), false, 1.6)

func _build_cooler_bank() -> void:
	_box(Vector3(0, 1.25, -4.5), Vector3(7.6, 2.5, 0.72), Color(0.23, 0.27, 0.29))
	for cx in [-2.7, -0.9, 0.9, 2.7]:
		_box(Vector3(cx, 1.25, -4.1), Vector3(1.5, 1.95, 0.08), Color(0.42, 0.68, 0.70), false, 0.85)
		var bcols := [Color(0.8, 0.3, 0.25), Color(0.3, 0.62, 0.45), Color(0.85, 0.66, 0.28)]
		for row in range(3):
			for b in range(3):
				_box(Vector3(cx - 0.42 + b * 0.42, 0.6 + row * 0.54, -4.04), Vector3(0.22, 0.32, 0.12), bcols[(b + row) % 3], false)

func _build_counter() -> void:
	_box(Vector3(-3.3, 0.52, 1.8), Vector3(2.2, 1.04, 1.15), Color(0.46, 0.36, 0.27))
	_box(Vector3(-3.3, 1.08, 1.8), Vector3(2.34, 0.1, 1.28), Color(0.6, 0.56, 0.49), false)
	_box(Vector3(-3.7, 1.32, 1.72), Vector3(0.56, 0.38, 0.48), Color(0.23, 0.25, 0.26), false) # POS
	_box(Vector3(-3.55, 1.44, 1.46), Vector3(0.08, 0.08, 0.05), Color(0.3, 1.0, 0.55), false, 2.5) # Green LED

func _build_aisles() -> void:
	var item_cols := [Color(0.78,0.36,0.24), Color(0.85,0.66,0.3), Color(0.3,0.49,0.39), Color(0.3,0.42,0.54)]
	for cfg in [[ -1.4, -1.0, 3.8 ], [ 1.1, -1.0, 3.8 ], [ 3.5, -0.8, 3.2 ]]:
		var ax: float = cfg[0]
		var az: float = cfg[1]
		var lz: float = cfg[2]
		_box(Vector3(ax, 0.92, az), Vector3(0.72, 1.84, lz), Color(0.36, 0.38, 0.36))
		for shelf in range(3):
			for iz in [-1.4, -0.7, 0.0, 0.7, 1.4]:
				var c1: Color = item_cols[int(abs(ax + iz + shelf) * 3) % item_cols.size()]
				_box(Vector3(ax - 0.38, 0.48 + shelf * 0.52, az + iz), Vector3(0.18, 0.28, 0.42), c1, false)
				_box(Vector3(ax + 0.38, 0.48 + shelf * 0.52, az + iz), Vector3(0.18, 0.28, 0.42), c1.lightened(0.1), false)

func _build_camp_bed() -> void:
	_box(Vector3(3.5, 0.22, 2.7), Vector3(1.5, 0.4, 2.1), Color(0.3, 0.25, 0.21))
	_box(Vector3(3.5, 0.48, 2.7), Vector3(1.42, 0.18, 1.98), Color(0.36, 0.43, 0.34), false)
	_box(Vector3(3.5, 0.62, 3.35), Vector3(0.9, 0.18, 0.46), Color(0.83, 0.80, 0.72), false)

func _build_lights() -> void:
	_box(Vector3(-1.6, 3.3, -0.8), Vector3(0.28, 0.08, 2.2), Color(0.92, 0.98, 1.0), false, 2.2)
	_box(Vector3( 1.6, 3.3, -0.8), Vector3(0.28, 0.08, 2.2), Color(0.90, 0.96, 0.94), false, 2.0)
	flicker_light = OmniLight3D.new()
	flicker_light.position = Vector3(-1.6, 3.0, -0.8)
	flicker_light.omni_range = 11.0
	flicker_light.light_color = Color(0.86, 0.95, 1.0)
	flicker_light.light_energy = 1.6
	add_child(flicker_light)

	var l2 := OmniLight3D.new()
	l2.position = Vector3(1.6, 3.0, -0.8)
	l2.omni_range = 11.0
	l2.light_color = Color(0.95, 0.96, 0.90)
	l2.light_energy = 1.3
	add_child(l2)

func _process(delta: float) -> void:
	t += delta
	if flicker_light:
		var dip := 0.55 if (sin(t * 19.0) > 0.88 or sin(t * 7.3) > 0.95) else 1.0
		flicker_light.light_energy = (1.1 if GameState.is_night else 1.65) * dip

func _on_exit_body_entered(body: Node3D) -> void:
	if body.is_in_group("player"):
		GameState.set_door_prompt(true, "밖으로 나가기", "res://scenes/main.tscn")

func _on_exit_body_exited(body: Node3D) -> void:
	if body.is_in_group("player"):
		GameState.set_door_prompt(false)
