extends Node3D

# First-person free-roam 3D rainy Seoul night street (Godot 4.3 Web & Android)
# Explicit static types everywhere for zero GDScript parse errors.

var cam_pivot: Node3D
var cam: Camera3D
var rain_fx: CPUParticles3D
var rain_audio: AudioStreamPlayer
var step_audio_1: AudioStreamPlayer
var step_audio_2: AudioStreamPlayer
var step_toggle: bool = false

var yaw: float = 0.0
var pitch: float = -0.02
var player_pos: Vector3 = Vector3(0.0, 1.66, 18.0)
var bob_phase: float = 0.0
var last_bob_half: int = 0
var steps: int = 0
var running: bool = false
var sound_on: bool = true
var rain_on: bool = true
var umb_on: bool = false

# Touch virtual joystick + look drag
var move_touch_id: int = -1
var look_touch_id: int = -1
var move_origin: Vector2 = Vector2.ZERO
var move_vec: Vector2 = Vector2.ZERO
var mouse_drag: bool = false

# Dynamic scene elements
var ped_green_mat: StandardMaterial3D
var ped_red_mat: StandardMaterial3D
var ped_timer: float = 0.0
var cars: Array[Node3D] = []
var car_speeds: Array[float] = []
var steam_fx: CPUParticles3D

# Minimal HUD labels & controls
var loc_label: Label
var step_label: Label
var joy_base: Panel
var joy_knob: Panel
var umb_overlay: ColorRect
var btn_sound: Button
var btn_rain: Button
var btn_run: Button
var btn_umb: Button

func _ready() -> void:
	_setup_env()
	_build_city()
	_setup_player()
	_setup_audio()
	_build_hud()

func _setup_env() -> void:
	var we: WorldEnvironment = WorldEnvironment.new()
	var env: Environment = Environment.new()
	env.background_mode = Environment.BG_COLOR
	env.background_color = Color(0.045, 0.055, 0.088)
	env.ambient_light_source = Environment.AMBIENT_SOURCE_COLOR
	env.ambient_light_color = Color(0.22, 0.25, 0.36)
	env.ambient_light_energy = 0.85
	env.tonemap_mode = Environment.TONE_MAPPER_ACES
	env.tonemap_exposure = 1.15
	env.fog_enabled = true
	env.fog_light_color = Color(0.075, 0.088, 0.135)
	env.fog_density = 0.020
	env.fog_aerial_perspective = 0.35
	env.glow_enabled = true
	env.glow_intensity = 0.65
	env.glow_strength = 0.95
	env.glow_bloom = 0.22
	we.environment = env
	add_child(we)

	# Cool moonlight overhead fill
	var moon: DirectionalLight3D = DirectionalLight3D.new()
	moon.rotation_degrees = Vector3(-52.0, 28.0, 0.0)
	moon.light_color = Color(0.56, 0.66, 0.92)
	moon.light_energy = 0.55
	moon.shadow_enabled = false
	add_child(moon)

func _load_tex(path: String) -> Texture2D:
	return load(path) as Texture2D

func _make_mat(albedo: Color, rough: float = 0.8, metal: float = 0.0, tex_path: String = "", uv: Vector3 = Vector3(1, 1, 1), em_tex_path: String = "", em_energy: float = 0.0) -> StandardMaterial3D:
	var m: StandardMaterial3D = StandardMaterial3D.new()
	m.albedo_color = albedo
	m.roughness = rough
	m.metallic = metal
	if tex_path != "":
		var t: Texture2D = _load_tex(tex_path)
		if t != null:
			m.albedo_texture = t
			m.uv1_scale = uv
	if em_tex_path != "":
		var et: Texture2D = _load_tex(em_tex_path)
		if et != null:
			m.emission_enabled = true
			m.emission_texture = et
			m.emission_energy_multiplier = em_energy
	return m

func _add_box(pos: Vector3, sz: Vector3, mat: Material, rot_deg: Vector3 = Vector3.ZERO) -> MeshInstance3D:
	var mi: MeshInstance3D = MeshInstance3D.new()
	var bm: BoxMesh = BoxMesh.new()
	bm.size = sz
	mi.mesh = bm
	mi.material_override = mat
	mi.position = pos
	mi.rotation_degrees = rot_deg
	add_child(mi)
	return mi

func _add_light(pos: Vector3, col: Color, energy: float, rng: float) -> OmniLight3D:
	var l: OmniLight3D = OmniLight3D.new()
	l.position = pos
	l.light_color = col
	l.light_energy = energy
	l.omni_range = rng
	l.omni_attenuation = 1.65
	add_child(l)
	return l

func _build_city() -> void:
	# Road (wet glossy asphalt)
	var asphalt: StandardMaterial3D = _make_mat(Color(1, 1, 1), 0.24, 0.14, "res://assets/seoul/asphalt_wet.jpg", Vector3(3.0, 22.0, 1.0))
	var ar_tex: Texture2D = _load_tex("res://assets/seoul/asphalt_rough.png")
	if ar_tex != null:
		asphalt.roughness_texture = ar_tex
		asphalt.roughness = 0.72
	_add_box(Vector3(0.0, -0.05, -8.0), Vector3(11.0, 0.1, 110.0), asphalt)

	# Cross avenue at z = -12
	var cross_asphalt: StandardMaterial3D = asphalt.duplicate() as StandardMaterial3D
	cross_asphalt.uv1_scale = Vector3(16.0, 3.0, 1.0)
	_add_box(Vector3(0.0, -0.04, -12.0), Vector3(84.0, 0.1, 12.0), cross_asphalt)

	# Wet sidewalks left & right
	var sw_mat: StandardMaterial3D = _make_mat(Color(0.9, 0.92, 0.95), 0.34, 0.08, "res://assets/seoul/sidewalk_wet.jpg", Vector3(1.8, 28.0, 1.0))
	_add_box(Vector3(-7.6, 0.06, 16.0), Vector3(4.2, 0.12, 44.0), sw_mat)
	_add_box(Vector3(7.6, 0.06, 16.0), Vector3(4.2, 0.12, 44.0), sw_mat)
	_add_box(Vector3(-7.6, 0.06, -34.0), Vector3(4.2, 0.12, 32.0), sw_mat)
	_add_box(Vector3(7.6, 0.06, -34.0), Vector3(4.2, 0.12, 32.0), sw_mat)

	# Side Euljiro Alleyway branching left around z = +6
	var alley_asph: StandardMaterial3D = asphalt.duplicate() as StandardMaterial3D
	alley_asph.uv1_scale = Vector3(6.0, 1.5, 1.0)
	_add_box(Vector3(-22.0, -0.03, 6.0), Vector3(26.0, 0.1, 5.4), alley_asph)

	# Yellow lane markings & crisp white crosswalk stripes at z = -5.5
	var yellow_mat: StandardMaterial3D = _make_mat(Color(0.88, 0.68, 0.14), 0.45)
	var white_mat: StandardMaterial3D = _make_mat(Color(0.86, 0.88, 0.90), 0.36)
	var zi: float = -2.0
	while zi <= 38.0:
		_add_box(Vector3(0.0, 0.01, zi), Vector3(0.18, 0.02, 2.2), yellow_mat)
		zi += 4.6
	var xi: float = -4.2
	while xi <= 4.3:
		_add_box(Vector3(xi, 0.012, -5.6), Vector3(0.55, 0.02, 3.2), white_mat)
		_add_box(Vector3(xi, 0.012, -18.4), Vector3(0.55, 0.02, 3.2), white_mat)
		xi += 1.15

	# Yellow tactile paving blocks near crosswalk curb
	var tact_mat: StandardMaterial3D = _make_mat(Color(0.95, 0.78, 0.18), 0.5)
	var tt: Texture2D = _load_tex("res://assets/textures/kr_tactile.png")
	if tt != null:
		tact_mat.albedo_texture = tt
	_add_box(Vector3(-5.8, 0.125, -5.6), Vector3(0.55, 0.02, 3.8), tact_mat)
	_add_box(Vector3(5.8, 0.125, -5.6), Vector3(0.55, 0.02, 3.8), tact_mat)

	# Building Facade Materials with lit emitting Korean windows!
	var f_brick: StandardMaterial3D = _make_mat(Color(1, 1, 1), 0.78, 0.0, "res://assets/seoul/facade_brick.jpg", Vector3(1.5, 1.5, 1.0), "res://assets/seoul/facade_brick_em.jpg", 1.35)
	var f_tile: StandardMaterial3D = _make_mat(Color(1, 1, 1), 0.65, 0.05, "res://assets/seoul/facade_tile.jpg", Vector3(1.8, 2.0, 1.0), "res://assets/seoul/facade_tile_em.jpg", 1.15)
	var f_apt: StandardMaterial3D = _make_mat(Color(1, 1, 1), 0.80, 0.0, "res://assets/seoul/facade_apt.jpg", Vector3(1.4, 1.6, 1.0), "res://assets/seoul/facade_apt_em.jpg", 1.25)
	var dark_trim: StandardMaterial3D = _make_mat(Color(0.14, 0.15, 0.18), 0.6, 0.25)

	# Left Side Buildings (south of crosswalk)
	_add_box(Vector3(-13.5, 8.0, 26.0), Vector3(8.5, 16.0, 16.0), f_brick)
	_add_box(Vector3(-13.5, 6.5, 14.5), Vector3(8.5, 13.0, 7.0), f_apt)
	# Corner gap at z = +6 opens the Euljiro alley!
	# 24시 편의점 building right at left corner (z = -0.5)
	_add_box(Vector3(-12.2, 6.0, -1.5), Vector3(7.6, 12.0, 7.2), f_brick)
	# Bright glowing convenience store front window + interior shelf strip
	var store_glow: StandardMaterial3D = _make_mat(Color(0.95, 1.0, 0.96), 0.2)
	store_glow.emission_enabled = true
	store_glow.emission = Color(0.92, 0.98, 0.90)
	store_glow.emission_energy_multiplier = 2.6
	_add_box(Vector3(-8.32, 1.55, -1.5), Vector3(0.18, 2.7, 6.0), store_glow)
	# Glowing 24시 편의점 sign band
	var s_store: StandardMaterial3D = _make_mat(Color(1, 1, 1), 0.3, 0.0, "res://assets/seoul/sign_store.png", Vector3(1, 1, 1), "res://assets/seoul/sign_store.png", 1.85)
	_add_box(Vector3(-8.15, 3.25, -1.5), Vector3(0.25, 0.95, 6.4), s_store)
	# Blue plastic convenience store table + 2 stools outside
	var blue_pl: StandardMaterial3D = _make_mat(Color(0.14, 0.42, 0.86), 0.35)
	_add_box(Vector3(-7.0, 0.72, -1.5), Vector3(0.95, 0.06, 0.95), blue_pl)
	_add_box(Vector3(-7.0, 0.36, -1.5), Vector3(0.12, 0.72, 0.12), dark_trim)
	_add_box(Vector3(-7.0, 0.24, -0.55), Vector3(0.36, 0.46, 0.36), blue_pl)
	_add_box(Vector3(-7.0, 0.24, -2.45), Vector3(0.36, 0.46, 0.36), blue_pl)
	_add_light(Vector3(-6.4, 2.8, -1.5), Color(0.92, 1.0, 0.92), 3.4, 14.0)

	# Right Side Buildings (south of crosswalk)
	_add_box(Vector3(13.5, 9.5, 25.0), Vector3(8.5, 19.0, 18.0), f_tile)
	_add_box(Vector3(13.5, 7.2, 8.0), Vector3(8.5, 14.4, 14.0), f_brick)
	_add_box(Vector3(13.5, 10.5, -2.2), Vector3(8.5, 21.0, 6.2), f_tile)

	# North of crosswalk (distant skyline & shops framing the view!)
	_add_box(Vector3(-13.8, 12.0, -32.0), Vector3(9.0, 24.0, 24.0), f_tile)
	_add_box(Vector3(13.8, 13.5, -32.0), Vector3(9.0, 27.0, 24.0), f_apt)
	_add_box(Vector3(0.0, 14.0, -56.0), Vector3(28.0, 28.0, 12.0), f_tile)

	# Glowing Orange Tarp 포장마차 on Right Sidewalk (z = +10.5)
	var tarp_mat: StandardMaterial3D = _make_mat(Color(0.92, 0.34, 0.10), 0.55)
	tarp_mat.emission_enabled = true
	tarp_mat.emission = Color(0.95, 0.42, 0.12)
	tarp_mat.emission_energy_multiplier = 0.85
	_add_box(Vector3(6.8, 2.35, 10.5), Vector3(2.8, 0.18, 5.2), tarp_mat)
	_add_box(Vector3(8.15, 1.25, 10.5), Vector3(0.14, 2.2, 5.2), tarp_mat)
	var steel_mat: StandardMaterial3D = _make_mat(Color(0.70, 0.72, 0.76), 0.28, 0.82)
	_add_box(Vector3(6.25, 0.90, 10.5), Vector3(0.68, 0.08, 4.4), steel_mat)
	var red_stool: StandardMaterial3D = _make_mat(Color(0.84, 0.16, 0.14), 0.4)
	for sz in [8.8, 9.8, 10.8, 11.8]:
		_add_box(Vector3(5.65, 0.24, sz), Vector3(0.36, 0.48, 0.36), red_stool)
	var s_pocha: StandardMaterial3D = _make_mat(Color(1, 1, 1), 0.3, 0.0, "res://assets/seoul/sign_pocha.png", Vector3(1, 1, 1), "res://assets/seoul/sign_pocha.png", 1.8)
	_add_box(Vector3(5.45, 2.45, 10.5), Vector3(0.12, 0.65, 2.3), s_pocha)
	_add_light(Vector3(6.4, 2.0, 10.5), Color(1.0, 0.64, 0.28), 3.6, 13.0)

	# Rising Pocha Broth Steam!
	steam_fx = CPUParticles3D.new()
	steam_fx.position = Vector3(6.3, 1.05, 10.2)
	steam_fx.amount = 18
	steam_fx.lifetime = 2.0
	steam_fx.emission_shape = CPUParticles3D.EMISSION_SHAPE_BOX
	steam_fx.emission_box_extents = Vector3(0.25, 0.05, 0.8)
	steam_fx.direction = Vector3(0, 1, 0)
	steam_fx.spread = 18.0
	steam_fx.gravity = Vector3(0, 0.45, 0)
	steam_fx.initial_velocity_min = 0.25
	steam_fx.initial_velocity_max = 0.55
	var st_mesh: SphereMesh = SphereMesh.new()
	st_mesh.radius = 0.18
	st_mesh.height = 0.36
	var st_mat: StandardMaterial3D = StandardMaterial3D.new()
	st_mat.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	st_mat.albedo_color = Color(0.95, 0.92, 0.88, 0.22)
	st_mat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	st_mesh.material = st_mat
	steam_fx.mesh = st_mesh
	add_child(steam_fx)

	# Vertical Korean Hanging Neon Signs lining both sides!
	var signs: Array[Array] = [
		[Vector3(-8.55, 5.2, 22.0), "sign_hof.png",     Color(1.0, 0.84, 0.38)],
		[Vector3(-8.55, 6.2, 14.0), "sign_sikdang.png", Color(1.0, 0.34, 0.22)],
		[Vector3(8.55,  5.6, 20.5), "sign_karaoke.png", Color(1.0, 0.36, 0.84)],
		[Vector3(8.55,  4.8, 15.0), "sign_pharm.png",   Color(0.24, 0.94, 0.66)],
		[Vector3(8.55,  6.4, 3.5),  "sign_hof.png",     Color(1.0, 0.82, 0.34)],
		[Vector3(-8.55, 6.2, -26.0),"sign_karaoke.png", Color(0.32, 0.88, 1.0)],
		[Vector3(8.55,  5.8, -28.0),"sign_sikdang.png", Color(1.0, 0.36, 0.20)],
	]
	for s in signs:
		var sp: Vector3 = s[0] as Vector3
		var sf: String = s[1] as String
		var lc: Color = s[2] as Color
		var sm: StandardMaterial3D = _make_mat(Color(1, 1, 1), 0.28, 0.0, "res://assets/seoul/" + sf, Vector3(1, 1, 1), "res://assets/seoul/" + sf, 2.2)
		_add_box(sp, Vector3(1.15, 3.3, 0.22), sm)
		_add_light(sp + Vector3(0.0 if abs(sp.x) < 2.0 else (-sign(sp.x) * 1.4), -1.0, 0.0), lc, 2.6, 13.0)

	# Subway 3·4호선 Entrance sign on North-Right sidewalk!
	var s_sub: StandardMaterial3D = _make_mat(Color(1, 1, 1), 0.3, 0.0, "res://assets/seoul/sign_subway.png", Vector3(1, 1, 1), "res://assets/seoul/sign_subway.png", 1.75)
	_add_box(Vector3(7.4, 2.6, -21.5), Vector3(3.2, 0.85, 0.26), s_sub)
	_add_box(Vector3(5.9, 1.3, -21.5), Vector3(0.16, 2.6, 0.16), steel_mat)
	_add_box(Vector3(8.9, 1.3, -21.5), Vector3(0.16, 2.6, 0.16), steel_mat)
	_add_light(Vector3(7.4, 2.2, -21.2), Color(0.55, 0.78, 1.0), 2.2, 11.0)

	# Korean Utility Poles & Overhead Wires
	var pole_mat: StandardMaterial3D = _make_mat(Color(0.28, 0.29, 0.31), 0.7)
	var wire_mat: StandardMaterial3D = _make_mat(Color(0.08, 0.08, 0.10), 0.9)
	for pz in [18.0, 6.0, -4.2, -21.0]:
		_add_box(Vector3(-5.85, 4.4, pz), Vector3(0.24, 8.8, 0.24), pole_mat)
		_add_box(Vector3(5.85, 4.4, pz), Vector3(0.24, 8.8, 0.24), pole_mat)
		# Streetlight warm glow arm
		var lamp_col: Color = Color(1.0, 0.80, 0.48)
		var lm: StandardMaterial3D = _make_mat(lamp_col, 0.2)
		lm.emission_enabled = true
		lm.emission = lamp_col
		lm.emission_energy_multiplier = 3.2
		_add_box(Vector3(-4.5, 6.8, pz), Vector3(0.95, 0.12, 0.32), lm)
		_add_box(Vector3(4.5, 6.8, pz), Vector3(0.95, 0.12, 0.32), lm)
		_add_box(Vector3(-5.15, 6.8, pz), Vector3(1.4, 0.08, 0.08), dark_trim)
		_add_box(Vector3(5.15, 6.8, pz), Vector3(1.4, 0.08, 0.08), dark_trim)
		# Overhead power lines crossing street
		_add_box(Vector3(0.0, 8.1, pz), Vector3(12.0, 0.04, 0.04), wire_mat)
		_add_box(Vector3(0.0, 7.6, pz), Vector3(12.0, 0.03, 0.03), wire_mat)
		if pz == 18.0 or pz == -4.2:
			_add_light(Vector3(-3.8, 6.2, pz), lamp_col, 2.8, 17.0)
			_add_light(Vector3(3.8, 6.2, pz), lamp_col, 2.8, 17.0)

	# Animated Pedestrian Traffic Signal at Crosswalk!
	_add_box(Vector3(5.9, 2.1, -6.9), Vector3(0.18, 4.2, 0.18), dark_trim)
	_add_box(Vector3(5.9, 3.6, -6.9), Vector3(0.56, 1.05, 0.36), dark_trim)
	ped_red_mat = _make_mat(Color(0.22, 0.04, 0.04), 0.2)
	ped_green_mat = _make_mat(Color(0.15, 1.0, 0.58), 0.2)
	ped_green_mat.emission_enabled = true
	ped_green_mat.emission = Color(0.15, 1.0, 0.58)
	ped_green_mat.emission_energy_multiplier = 3.8
	_add_box(Vector3(5.9, 3.85, -6.68), Vector3(0.32, 0.32, 0.06), ped_red_mat)
	_add_box(Vector3(5.9, 3.35, -6.68), Vector3(0.32, 0.32, 0.06), ped_green_mat)

	# Passing Cars along Cross Avenue (z = -10.0 & z = -14.0)!
	_spawn_car(Vector3(-28.0, 0.0, -9.8),  Color(0.12, 0.34, 0.78), 10.5)  # Seoul blue bus feel
	_spawn_car(Vector3(18.0,  0.0, -14.2), Color(0.82, 0.84, 0.88), -12.0) # White sedan
	_spawn_car(Vector3(-5.0,  0.0, -14.2), Color(0.18, 0.56, 0.28), -9.2)  # Green bus feel

func _spawn_car(pos: Vector3, col: Color, spd: float) -> void:
	var car: Node3D = Node3D.new()
	car.position = pos
	var bm: StandardMaterial3D = _make_mat(col, 0.32, 0.45)
	var body: MeshInstance3D = MeshInstance3D.new()
	var bx: BoxMesh = BoxMesh.new()
	bx.size = Vector3(4.2, 1.35, 1.95)
	body.mesh = bx; body.material_override = bm; body.position = Vector3(0, 0.9, 0)
	car.add_child(body)
	var hl_mat: StandardMaterial3D = _make_mat(Color(1.0, 0.96, 0.86), 0.1)
	hl_mat.emission_enabled = true; hl_mat.emission = Color(1.0, 0.96, 0.82); hl_mat.emission_energy_multiplier = 4.2
	var tl_mat: StandardMaterial3D = _make_mat(Color(1.0, 0.16, 0.12), 0.1)
	tl_mat.emission_enabled = true; tl_mat.emission = Color(1.0, 0.12, 0.10); tl_mat.emission_energy_multiplier = 4.0
	var dir_x: float = 1.0 if spd >= 0.0 else -1.0
	for side_z in [-0.65, 0.65]:
		var hl: MeshInstance3D = MeshInstance3D.new()
		var hbm: BoxMesh = BoxMesh.new(); hbm.size = Vector3(0.12, 0.22, 0.36)
		hl.mesh = hbm; hl.material_override = hl_mat
		hl.position = Vector3(dir_x * 2.12, 0.72, side_z)
		car.add_child(hl)
		var tl: MeshInstance3D = MeshInstance3D.new()
		tl.mesh = hbm; tl.material_override = tl_mat
		tl.position = Vector3(-dir_x * 2.12, 0.72, side_z)
		car.add_child(tl)
	add_child(car)
	cars.append(car)
	car_speeds.append(spd)

func _setup_player() -> void:
	cam_pivot = Node3D.new()
	cam_pivot.position = player_pos
	add_child(cam_pivot)
	cam = Camera3D.new()
	cam.fov = 72.0
	cam.far = 140.0
	cam_pivot.add_child(cam)

	# Continuous 3D Falling Rain attached to camera!
	rain_fx = CPUParticles3D.new()
	rain_fx.amount = 340
	rain_fx.lifetime = 0.85
	rain_fx.preprocess = 0.8
	rain_fx.emission_shape = CPUParticles3D.EMISSION_SHAPE_BOX
	rain_fx.emission_box_extents = Vector3(14.0, 2.0, 14.0)
	rain_fx.position = Vector3(0.0, 9.5, -2.0)
	rain_fx.direction = Vector3(-0.08, -1.0, 0.0)
	rain_fx.spread = 3.0
	rain_fx.gravity = Vector3(0.0, -4.0, 0.0)
	rain_fx.initial_velocity_min = 18.0
	rain_fx.initial_velocity_max = 22.0
	var rm: BoxMesh = BoxMesh.new()
	rm.size = Vector3(0.018, 0.65, 0.018)
	var rmat: StandardMaterial3D = StandardMaterial3D.new()
	rmat.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	rmat.albedo_color = Color(0.84, 0.90, 1.0, 0.42)
	rmat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	rm.material = rmat
	rain_fx.mesh = rm
	cam_pivot.add_child(rain_fx)

func _setup_audio() -> void:
	rain_audio = AudioStreamPlayer.new()
	var rs: AudioStreamWAV = load("res://assets/seoul/rain_loop.wav") as AudioStreamWAV
	if rs != null:
		rs.loop_mode = AudioStreamWAV.LOOP_FORWARD
		rs.loop_end = int(rs.get_length() * rs.mix_rate)
		rain_audio.stream = rs
	rain_audio.volume_db = -8.0
	add_child(rain_audio)
	rain_audio.play()

	step_audio_1 = AudioStreamPlayer.new()
	step_audio_1.stream = load("res://assets/seoul/step_wet_1.wav") as AudioStream
	step_audio_1.volume_db = -6.0
	add_child(step_audio_1)

	step_audio_2 = AudioStreamPlayer.new()
	step_audio_2.stream = load("res://assets/seoul/step_wet_2.wav") as AudioStream
	step_audio_2.volume_db = -6.0
	add_child(step_audio_2)

func _make_pill(text: String, pos: Vector2, sz: Vector2, bg: Color) -> Button:
	var b: Button = Button.new()
	b.text = text
	b.position = pos
	b.size = sz
	var sb: StyleBoxFlat = StyleBoxFlat.new()
	sb.bg_color = bg
	sb.set_corner_radius_all(22)
	sb.set_border_width_all(1)
	sb.border_color = Color(1, 1, 1, 0.22)
	b.add_theme_stylebox_override("normal", sb)
	b.add_theme_stylebox_override("hover", sb)
	b.add_theme_stylebox_override("pressed", sb)
	b.add_theme_color_override("font_color", Color(0.96, 0.97, 0.99))
	b.add_theme_font_size_override("font_size", 15)
	return b

func _build_hud() -> void:
	var cl: CanvasLayer = CanvasLayer.new()
	add_child(cl)

	# Umbrella darkened translucent rim at top of view (optional)
	umb_overlay = ColorRect.new()
	umb_overlay.color = Color(0.04, 0.05, 0.08, 0.62)
	umb_overlay.anchor_left = 0.0; umb_overlay.anchor_right = 1.0
	umb_overlay.anchor_top = 0.0; umb_overlay.anchor_bottom = 0.16
	umb_overlay.mouse_filter = Control.MOUSE_FILTER_IGNORE
	umb_overlay.visible = false
	cl.add_child(umb_overlay)

	# Top-left status card
	var badge: Panel = Panel.new()
	badge.position = Vector2(18, 16)
	badge.size = Vector2(250, 62)
	var bsb: StyleBoxFlat = StyleBoxFlat.new()
	bsb.bg_color = Color(0.05, 0.07, 0.10, 0.68)
	bsb.set_corner_radius_all(16)
	bsb.set_border_width_all(1)
	bsb.border_color = Color(1, 1, 1, 0.18)
	badge.add_theme_stylebox_override("panel", bsb)
	cl.add_child(badge)

	loc_label = Label.new()
	loc_label.text = "을지로 네온 거리"
	loc_label.position = Vector2(14, 8)
	loc_label.add_theme_font_size_override("font_size", 17)
	loc_label.add_theme_color_override("font_color", Color(0.97, 0.98, 1.0))
	badge.add_child(loc_label)

	step_label = Label.new()
	step_label.text = "좌측 조이스틱 이동 · 우측 드래그 360° 회전"
	step_label.position = Vector2(14, 34)
	step_label.add_theme_font_size_override("font_size", 12)
	step_label.add_theme_color_override("font_color", Color(0.78, 0.84, 0.92))
	badge.add_child(step_label)

	# Top-right compact buttons
	btn_sound = _make_pill("🔊 소리", Vector2(880, 18), Vector2(88, 42), Color(0.06, 0.08, 0.12, 0.68))
	btn_sound.pressed.connect(func() -> void:
		sound_on = !sound_on
		rain_audio.stream_paused = !sound_on
		btn_sound.text = "🔊 소리" if sound_on else "🔇 무음"
	)
	cl.add_child(btn_sound)

	btn_rain = _make_pill("🌧️ 비", Vector2(976, 18), Vector2(80, 42), Color(0.06, 0.08, 0.12, 0.68))
	btn_rain.pressed.connect(func() -> void:
		rain_on = !rain_on
		rain_fx.emitting = rain_on
		btn_rain.text = "🌧️ 비" if rain_on else "☁️ 그침"
	)
	cl.add_child(btn_rain)

	btn_umb = _make_pill("☔ 우산", Vector2(1064, 18), Vector2(88, 42), Color(0.06, 0.08, 0.12, 0.68))
	btn_umb.pressed.connect(func() -> void:
		umb_on = !umb_on
		umb_overlay.visible = umb_on
	)
	cl.add_child(btn_umb)

	var btn_mode: Button = _make_pill("편의점 생존", Vector2(1160, 18), Vector2(104, 42), Color(0.45, 0.22, 0.14, 0.78))
	btn_mode.pressed.connect(func() -> void:
		get_tree().change_scene_to_file("res://scenes/main.tscn")
	)
	cl.add_child(btn_mode)

	# Bottom-right Run hold button
	btn_run = _make_pill("달리기", Vector2(1140, 616), Vector2(112, 68), Color(0.84, 0.42, 0.16, 0.78))
	btn_run.button_down.connect(func() -> void: running = true)
	btn_run.button_up.connect(func() -> void: running = false)
	cl.add_child(btn_run)

	# Virtual Joystick ring
	joy_base = Panel.new()
	joy_base.visible = false
	joy_base.size = Vector2(124, 124)
	var jsb: StyleBoxFlat = StyleBoxFlat.new()
	jsb.bg_color = Color(1, 1, 1, 0.12)
	jsb.set_corner_radius_all(62)
	jsb.set_border_width_all(2)
	jsb.border_color = Color(1, 1, 1, 0.32)
	joy_base.add_theme_stylebox_override("panel", jsb)
	joy_base.mouse_filter = Control.MOUSE_FILTER_IGNORE
	cl.add_child(joy_base)

	joy_knob = Panel.new()
	joy_knob.size = Vector2(48, 48)
	var ksb: StyleBoxFlat = StyleBoxFlat.new()
	ksb.bg_color = Color(1, 1, 1, 0.55)
	ksb.set_corner_radius_all(24)
	joy_knob.add_theme_stylebox_override("panel", ksb)
	joy_knob.mouse_filter = Control.MOUSE_FILTER_IGNORE
	joy_base.add_child(joy_knob)

func _unhandled_input(event: InputEvent) -> void:
	var vw: float = get_viewport().get_visible_rect().size.x
	if event is InputEventScreenTouch:
		var te: InputEventScreenTouch = event as InputEventScreenTouch
		if te.pressed:
			if te.position.x < vw * 0.48 and move_touch_id == -1:
				move_touch_id = te.index
				move_origin = te.position
				move_vec = Vector2.ZERO
				joy_base.visible = true
				joy_base.position = move_origin - Vector2(62, 62)
				joy_knob.position = Vector2(38, 38)
			elif look_touch_id == -1:
				look_touch_id = te.index
		else:
			if te.index == move_touch_id:
				move_touch_id = -1
				move_vec = Vector2.ZERO
				joy_base.visible = false
			elif te.index == look_touch_id:
				look_touch_id = -1
	elif event is InputEventScreenDrag:
		var td: InputEventScreenDrag = event as InputEventScreenDrag
		if td.index == move_touch_id:
			var d: Vector2 = td.position - move_origin
			if d.length() > 52.0:
				d = d.normalized() * 52.0
			move_vec = d / 52.0
			joy_knob.position = Vector2(38, 38) + d
		elif td.index == look_touch_id:
			yaw -= td.relative.x * 0.0046
			pitch = clampf(pitch - td.relative.y * 0.0040, -1.15, 1.15)
	elif event is InputEventMouseButton:
		var mb: InputEventMouseButton = event as InputEventMouseButton
		if mb.button_index == MOUSE_BUTTON_LEFT:
			mouse_drag = mb.pressed
	elif event is InputEventMouseMotion and mouse_drag:
		var mm: InputEventMouseMotion = event as InputEventMouseMotion
		yaw -= mm.relative.x * 0.0038
		pitch = clampf(pitch - mm.relative.y * 0.0034, -1.15, 1.15)

func _process(delta: float) -> void:
	# Animate crosswalk pedestrian signal (10s cycle)
	ped_timer += delta
	var green_on: bool = fmod(ped_timer, 12.0) < 7.5
	ped_green_mat.emission_enabled = green_on
	ped_red_mat.emission_enabled = !green_on
	if !green_on:
		ped_red_mat.emission = Color(1.0, 0.16, 0.12)
		ped_red_mat.emission_energy_multiplier = 3.8

	# Move cars along cross avenue
	for i in range(cars.size()):
		var c: Node3D = cars[i]
		c.position.x += car_speeds[i] * delta
		if car_speeds[i] > 0.0 and c.position.x > 40.0:
			c.position.x = -40.0
		elif car_speeds[i] < 0.0 and c.position.x < -40.0:
			c.position.x = 40.0

	# Read movement vector (Touch joystick OR PC WASD/Arrows)
	var inp: Vector2 = move_vec
	if inp.length() < 0.05:
		var kx: float = 0.0
		var ky: float = 0.0
		if Input.is_action_pressed("move_left") or Input.is_key_pressed(KEY_LEFT): kx -= 1.0
		if Input.is_action_pressed("move_right") or Input.is_key_pressed(KEY_RIGHT): kx += 1.0
		if Input.is_action_pressed("move_up") or Input.is_key_pressed(KEY_UP): ky -= 1.0
		if Input.is_action_pressed("move_down") or Input.is_key_pressed(KEY_DOWN): ky += 1.0
		inp = Vector2(kx, ky)
		if inp.length() > 1.0:
			inp = inp.normalized()
	var is_sprint: bool = running or Input.is_key_pressed(KEY_SHIFT)
	var speed: float = 7.4 if is_sprint else 3.8

	var forward: Vector3 = Vector3(-sin(yaw), 0.0, -cos(yaw))
	var right: Vector3 = Vector3(cos(yaw), 0.0, -sin(yaw))
	var vel: Vector3 = (forward * (-inp.y) + right * inp.x) * speed

	if vel.length() > 0.1:
		player_pos.x += vel.x * delta
		player_pos.z += vel.z * delta
		# Keep comfortably inside street + alleyway + sidewalks
		if player_pos.z > 3.2 and player_pos.z < 8.6 and player_pos.x < -8.0:
			player_pos.x = clampf(player_pos.x, -32.0, 9.0)
		else:
			player_pos.x = clampf(player_pos.x, -8.5, 8.5)
		player_pos.z = clampf(player_pos.z, -44.0, 36.0)

		bob_phase += delta * (11.5 if is_sprint else 7.2)
		var bh: int = int(floor(bob_phase / PI))
		if bh != last_bob_half:
			last_bob_half = bh
			steps += 1
			if sound_on:
				step_toggle = !step_toggle
				if step_toggle:
					step_audio_1.pitch_scale = randf_range(0.92, 1.08)
					step_audio_1.play()
				else:
					step_audio_2.pitch_scale = randf_range(0.92, 1.08)
					step_audio_2.play()
	else:
		bob_phase += delta * 0.9

	var bob_y: float = abs(cos(bob_phase)) * (0.075 if vel.length() > 0.1 else 0.012)
	var bob_x: float = sin(bob_phase) * (0.032 if vel.length() > 0.1 else 0.0)
	cam_pivot.position = Vector3(player_pos.x, 1.66 + bob_y, player_pos.z)
	cam_pivot.rotation = Vector3(0.0, yaw, 0.0)
	cam.position = Vector3(bob_x, 0.0, 0.0)
	cam.rotation = Vector3(pitch, 0.0, 0.0)

	# Update live neighborhood sign label based on position!
	var area: String = "을지로 네온 거리"
	if player_pos.x < -9.0:
		area = "을지로 노가리 골목"
	elif player_pos.z < -2.0 and player_pos.z > -18.0:
		area = "종로 큰 횡단보도"
	elif player_pos.z <= -18.0:
		area = "3·4호선 지하철 입구 앞"
	elif player_pos.x < -3.0 and player_pos.z < 3.5:
		area = "골목 24시 편의점 앞"
	elif player_pos.x > 3.0 and player_pos.z > 6.5 and player_pos.z < 14.5:
		area = "심야 포장마차 앞"
	loc_label.text = area
	step_label.text = "%d걸음 · %s" % [steps, "달리기" if is_sprint and vel.length() > 0.1 else "산책 중"]
