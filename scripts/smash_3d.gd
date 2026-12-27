extends Node3D

# 다 부숴! 3D — Full 3D first-person stress-relief destruction game (Godot 4.3 Web / Android)
# Everything (rooms, furniture, weapons, fragments, audio, UI) is built procedurally in code.
# Explicit static types everywhere so GDScript 4.3 parses cleanly.

const ROOM_HALF: float = 6.5
const WALL_H: float = 3.3
const MAX_FRAGMENTS: int = 210
const PITCH_LIMIT: float = 0.9599          # 55 degrees
const ATTACK_RANGE: float = 3.4            # aim highlight / melee reach hint
const SPAWN_POS: Vector3 = Vector3(0.0, 0.05, 4.9)

const MAP_NAMES: PackedStringArray = ["사무실", "교실", "병원"]
const WEAPON_NAMES: PackedStringArray = ["해머", "방망이", "폭탄", "드릴"]
const WEAPON_ICONS: PackedStringArray = ["◆", "▶", "●", "▲"]


# ---------------------------------------------------------------------------
# Inner classes
# ---------------------------------------------------------------------------
class Breakable extends RigidBody3D:
	var display_name: String = ""
	var price: int = 0
	var max_hp: float = 100.0
	var hp: float = 100.0
	var broken: bool = false
	var kind: String = "solid"              # solid / glass / paper / water
	var frag_count: int = 10
	var frag_kind: String = "solid"         # solid / glass / paper / water
	var frag_color: Color = Color(0.7, 0.7, 0.7)
	var half_extents: Vector3 = Vector3(0.5, 0.5, 0.5)
	var center_y: float = 0.5
	var is_wall_item: bool = false
	var overlay_mat: StandardMaterial3D = null
	var flash_t: float = 0.0
	var dmg_t: float = 0.0
	var last_impact_time: float = -10.0


class Crosshair extends Control:
	var hot: bool = false

	func _draw() -> void:
		var c: Vector2 = size * 0.5
		var col: Color = Color(1.0, 0.82, 0.25, 0.98) if hot else Color(1.0, 1.0, 1.0, 0.92)
		var sh: Color = Color(0.0, 0.0, 0.0, 0.55)
		var dirs: Array[Vector2] = [Vector2(1, 0), Vector2(-1, 0), Vector2(0, 1), Vector2(0, -1)]
		for d in dirs:
			draw_line(c + d * 5.0 + Vector2(0.8, 0.8), c + d * 14.0 + Vector2(0.8, 0.8), sh, 3.4)
			draw_line(c + d * 5.0, c + d * 14.0, col, 2.2)
		draw_circle(c + Vector2(0.7, 0.7), 3.0, sh)
		draw_circle(c, 2.4, col)


# ---------------------------------------------------------------------------
# State
# ---------------------------------------------------------------------------
var map_root: Node3D = null
var world_body: StaticBody3D = null
var env_node: WorldEnvironment = null
var env: Environment = null
var sky_env: Sky = null
var sun: DirectionalLight3D = null
var room_lights: Array[OmniLight3D] = []

var breakables: Array[Breakable] = []
var receipt_items: Array[Dictionary] = []
var fragments: Array[RigidBody3D] = []
var fx_nodes: Array[Dictionary] = []
var bombs: Array[Dictionary] = []
var fish_nodes: Array[Node3D] = []
var fish_base: Array[Vector3] = []
var fish_phase: Array[float] = []
var spinner_nodes: Array[Dictionary] = []

var current_map: int = 0
var total_items: int = 0
var destroyed_count: int = 0
var damage_total: int = 0
var receipt_shown: bool = false
var receipt_delay: float = -1.0
var game_time: float = 0.0

# player
var player: CharacterBody3D = null
var cam_pivot: Node3D = null
var cam: Camera3D = null
var yaw: float = 0.0
var pitch: float = 0.0
var bob_phase: float = 0.0
var joy_vec: Vector2 = Vector2.ZERO
var shake_amt: float = 0.0
var is_moving: bool = false

# input
var touch_mode: bool = false
var move_touch_id: int = -1
var look_touch_id: int = -1
var look_touch_drag: float = 0.0
var move_origin: Vector2 = Vector2.ZERO
var mouse_down: bool = false
var mouse_drag_moved: bool = false
var mouse_down_pos: Vector2 = Vector2.ZERO
var mouse_r_down: bool = false
var fire_held: bool = false

# weapons
var current_weapon: int = 0
var weapon_root: Node3D = null
var weapon_nodes: Array[Node3D] = []
var drill_bit: Node3D = null
var swing_t: float = 0.0
var swing_dur: float = 0.4
var swing_weapon: int = 0
var cooldown: float = 0.0
var pending_hit: float = -1.0
var pending_weapon: int = 0
var drill_tick: float = 0.0
var drilling: bool = false
var spark_fx: CPUParticles3D = null
var drill_audio: AudioStreamPlayer = null

# aim
var aim_target: Breakable = null
var aim_point: Vector3 = Vector3.ZERO
var aim_normal: Vector3 = Vector3.UP
var aim_has_wall: bool = false
var aim_wall_point: Vector3 = Vector3.ZERO
var aim_wall_normal: Vector3 = Vector3.UP

# audio
var sounds: Dictionary = {}
var sfx_players: Array[AudioStreamPlayer] = []
var sfx_index: int = 0

# fonts / hud
var ui_font: Font = null
var ui_font_bold: Font = null
var hud: CanvasLayer = null
var hud_root: Control = null
var map_btns: Array[Button] = []
var weapon_btns: Array[Button] = []
var dmg_label: Label = null
var count_label: Label = null
var aim_label: Label = null
var crosshair: Crosshair = null
var hint_label: Label = null
var lock_btn: Button = null
var joy_base: Panel = null
var joy_knob: Panel = null
var joy_rest_pos: Vector2 = Vector2(34.0, 540.0)
var fire_btn: Button = null
var receipt_root: ColorRect = null
var receipt_panel: PanelContainer = null
var receipt_title: Label = null
var receipt_sub: Label = null
var receipt_list: VBoxContainer = null
var receipt_total: Label = null
var receipt_meta: Label = null
var receipt_scroll: ScrollContainer = null
var btn_restore: Button = null
var btn_next: Button = null


# ---------------------------------------------------------------------------
# Ready
# ---------------------------------------------------------------------------
func _ready() -> void:
	touch_mode = OS.has_feature("mobile") or OS.has_feature("web_android") or OS.has_feature("web_ios")
	_load_fonts()
	_setup_environment()
	_setup_player()
	_setup_weapons()
	_setup_audio()
	_setup_spark_fx()
	_build_hud()
	_load_map(0)
	get_viewport().size_changed.connect(_layout_hud)
	_layout_hud()


func _load_fonts() -> void:
	var reg: FontFile = null
	var bold: FontFile = null
	if ResourceLoader.exists("res://assets/fonts/NotoSansKR-Regular.otf"):
		reg = load("res://assets/fonts/NotoSansKR-Regular.otf") as FontFile
	if ResourceLoader.exists("res://assets/fonts/NotoSansKR-Bold.otf"):
		bold = load("res://assets/fonts/NotoSansKR-Bold.otf") as FontFile
	ui_font = reg if reg != null else ThemeDB.fallback_font
	ui_font_bold = bold if bold != null else ui_font


# ---------------------------------------------------------------------------
# Material helpers
# ---------------------------------------------------------------------------
func _sm(color: Color, rough: float = 0.7, metal: float = 0.0, emis: float = 0.0, alpha: float = 1.0, unshaded: bool = false) -> StandardMaterial3D:
	var m: StandardMaterial3D = StandardMaterial3D.new()
	m.albedo_color = color
	m.roughness = rough
	m.metallic = metal
	if emis > 0.0:
		m.emission_enabled = true
		m.emission = Color(color.r, color.g, color.b)
		m.emission_energy_multiplier = emis
	if alpha < 1.0:
		m.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
		m.albedo_color = Color(color.r, color.g, color.b, alpha)
	if unshaded:
		m.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	return m


func _glass_mat(tint: Color = Color(0.72, 0.9, 1.0), alpha: float = 0.24) -> StandardMaterial3D:
	var m: StandardMaterial3D = _sm(tint, 0.04, 0.1, 0.0, alpha)
	m.cull_mode = BaseMaterial3D.CULL_DISABLED
	return m


func _water_mat(emis: float = 0.35) -> StandardMaterial3D:
	var m: StandardMaterial3D = _sm(Color(0.14, 0.52, 0.88), 0.05, 0.0, emis, 0.44)
	m.cull_mode = BaseMaterial3D.CULL_DISABLED
	return m


# ---------------------------------------------------------------------------
# Environment / sky / sun
# ---------------------------------------------------------------------------
func _setup_environment() -> void:
	env_node = WorldEnvironment.new()
	env = Environment.new()
	env.background_mode = Environment.BG_COLOR
	env.background_color = Color(0.05, 0.06, 0.08)
	env.ambient_light_source = Environment.AMBIENT_SOURCE_COLOR
	env.ambient_light_color = Color(0.5, 0.47, 0.42)
	env.ambient_light_energy = 0.7
	env.tonemap_mode = Environment.TONE_MAPPER_ACES
	env.tonemap_exposure = 1.05
	env.glow_enabled = true
	env.glow_intensity = 0.5
	env.glow_strength = 0.9
	env.glow_bloom = 0.12
	env.adjustment_enabled = true
	env.adjustment_contrast = 1.04
	env.adjustment_saturation = 1.08
	env_node.environment = env
	add_child(env_node)

	sky_env = Sky.new()
	var sky_mat: ProceduralSkyMaterial = ProceduralSkyMaterial.new()
	sky_mat.sky_top_color = Color(0.2, 0.45, 0.88)
	sky_mat.sky_horizon_color = Color(0.78, 0.88, 0.97)
	sky_mat.sky_curve = 0.12
	sky_mat.ground_bottom_color = Color(0.34, 0.42, 0.32)
	sky_mat.ground_horizon_color = Color(0.75, 0.84, 0.92)
	sky_mat.sun_angle_max = 16.0
	sky_env.sky_material = sky_mat

	sun = DirectionalLight3D.new()
	sun.shadow_enabled = true
	sun.directional_shadow_max_distance = 34.0
	sun.directional_shadow_mode = DirectionalLight3D.SHADOW_PARALLEL_2_SPLITS
	sun.light_energy = 1.4
	add_child(sun)


func _apply_env(mode: int) -> void:
	# clear old room lights
	for l in room_lights:
		if is_instance_valid(l):
			l.queue_free()
	room_lights.clear()
	if mode == 2:
		env.background_mode = Environment.BG_COLOR
		env.background_color = Color(0.06, 0.08, 0.09)
		env.ambient_light_color = Color(0.55, 0.58, 0.55)
		env.ambient_light_energy = 0.72
		sun.visible = false
		sun.light_energy = 0.0
	else:
		env.background_mode = Environment.BG_SKY
		env.sky = sky_env
		if mode == 0:
			env.sky_rotation = Vector3(0.0, deg_to_rad(150.0), 0.0)
			env.ambient_light_color = Color(0.47, 0.41, 0.35)
			env.ambient_light_energy = 0.72
			sun.visible = true
			sun.light_color = Color(1.0, 0.9, 0.74)
			sun.light_energy = 1.6
			sun.rotation_degrees = Vector3(-32.0, 172.0, 0.0)
		else:
			env.sky_rotation = Vector3(0.0, deg_to_rad(-60.0), 0.0)
			env.ambient_light_color = Color(0.49, 0.47, 0.42)
			env.ambient_light_energy = 0.74
			sun.visible = true
			sun.light_color = Color(1.0, 0.96, 0.86)
			sun.light_energy = 1.5
			sun.rotation_degrees = Vector3(-34.0, 92.0, 0.0)


func _add_room_light(pos: Vector3, col: Color, energy: float, rng: float) -> OmniLight3D:
	var l: OmniLight3D = OmniLight3D.new()
	l.position = pos
	l.light_color = col
	l.light_energy = energy
	l.omni_range = rng
	l.omni_attenuation = 1.3
	l.shadow_enabled = false
	if map_root != null:
		map_root.add_child(l)
	else:
		add_child(l)
	room_lights.append(l)
	return l


# ---------------------------------------------------------------------------
# Player
# ---------------------------------------------------------------------------
func _setup_player() -> void:
	player = CharacterBody3D.new()
	player.name = "SmashPlayer"
	player.collision_layer = 8
	player.collision_mask = 3
	player.floor_max_angle = deg_to_rad(50.0)
	player.floor_snap_length = 0.25
	player.position = SPAWN_POS
	var cs: CollisionShape3D = CollisionShape3D.new()
	var cap: CapsuleShape3D = CapsuleShape3D.new()
	cap.radius = 0.3
	cap.height = 1.7
	cs.shape = cap
	cs.position = Vector3(0.0, 0.85, 0.0)
	player.add_child(cs)
	add_child(player)

	cam_pivot = Node3D.new()
	cam_pivot.name = "CamPivot"
	cam_pivot.position = Vector3(0.0, 1.52, 0.0)
	player.add_child(cam_pivot)

	cam = Camera3D.new()
	cam.name = "Cam"
	cam.fov = 78.0
	cam.near = 0.04
	cam.far = 400.0
	cam_pivot.add_child(cam)
	cam.current = true


# ---------------------------------------------------------------------------
# Weapons (first-person 3D models)
# ---------------------------------------------------------------------------
func _setup_weapons() -> void:
	weapon_root = Node3D.new()
	weapon_root.name = "WeaponRoot"
	weapon_root.position = Vector3(0.34, -0.30, -0.56)
	cam.add_child(weapon_root)
	for i in range(4):
		var n: Node3D = Node3D.new()
		n.name = "Weapon%d" % i
		weapon_root.add_child(n)
		weapon_nodes.append(n)
	_build_hammer_model(weapon_nodes[0])
	_build_bat_model(weapon_nodes[1])
	_build_bomb_model(weapon_nodes[2])
	_build_drill_model(weapon_nodes[3])
	_select_weapon(0)


func _build_hammer_model(v: Node3D) -> void:
	var wood: StandardMaterial3D = _sm(Color(0.62, 0.42, 0.24), 0.6)
	var steel: StandardMaterial3D = _sm(Color(0.66, 0.69, 0.74), 0.28, 0.85)
	var steel_l: StandardMaterial3D = _sm(Color(0.84, 0.86, 0.9), 0.2, 0.9)
	var red: StandardMaterial3D = _sm(Color(0.82, 0.18, 0.14), 0.75)
	var blue: StandardMaterial3D = _sm(Color(0.18, 0.42, 0.82), 0.6)
	var skin: StandardMaterial3D = _sm(Color(0.9, 0.72, 0.58), 0.8)
	# handle (along Z)
	_m_cyl(v, 0.02, 0.025, 0.52, wood, Vector3(0.0, 0.0, 0.02), Vector3(90, 0, 0))
	# red rubber grip
	_m_cyl(v, 0.028, 0.028, 0.17, red, Vector3(0.0, 0.0, 0.2), Vector3(90, 0, 0))
	_m_cyl(v, 0.032, 0.032, 0.035, blue, Vector3(0.0, 0.0, 0.1), Vector3(90, 0, 0))
	# neck collar
	_m_cyl(v, 0.036, 0.036, 0.05, steel, Vector3(0.0, 0.0, -0.19), Vector3(90, 0, 0))
	# heavy steel head
	_m_box(v, Vector3(0.25, 0.095, 0.105), steel, Vector3(0.0, 0.0, -0.27))
	_m_box(v, Vector3(0.03, 0.11, 0.12), steel_l, Vector3(-0.13, 0.0, -0.27))
	_m_box(v, Vector3(0.03, 0.11, 0.12), steel_l, Vector3(0.13, 0.0, -0.27))
	_m_box(v, Vector3(0.06, 0.045, 0.14), steel_l, Vector3(0.1, -0.01, -0.33), Vector3(0, 0, 0))
	# hand / forearm
	_m_capsule(v, 0.036, 0.16, skin, Vector3(0.0, -0.02, 0.26), Vector3(70, 0, 0))


func _build_bat_model(v: Node3D) -> void:
	var wood: StandardMaterial3D = _sm(Color(0.8, 0.6, 0.38), 0.5)
	var dark: StandardMaterial3D = _sm(Color(0.15, 0.15, 0.18), 0.6)
	var grip: StandardMaterial3D = _sm(Color(0.14, 0.2, 0.36), 0.75)
	var skin: StandardMaterial3D = _sm(Color(0.9, 0.72, 0.58), 0.8)
	# barrel: wide end forward (-Z)
	_m_cyl(v, 0.054, 0.026, 0.62, wood, Vector3(0.0, 0.0, -0.1), Vector3(-90, 0, 0))
	_m_cyl(v, 0.056, 0.056, 0.022, dark, Vector3(0.0, 0.0, -0.32), Vector3(-90, 0, 0))
	_m_cyl(v, 0.056, 0.056, 0.022, dark, Vector3(0.0, 0.0, -0.24), Vector3(-90, 0, 0))
	_m_cyl(v, 0.03, 0.028, 0.17, grip, Vector3(0.0, 0.0, 0.14), Vector3(-90, 0, 0))
	_m_sphere(v, 0.034, dark, Vector3(0.0, 0.0, 0.235))
	_m_capsule(v, 0.036, 0.16, skin, Vector3(0.0, -0.02, 0.22), Vector3(70, 0, 0))


func _build_bomb_model(v: Node3D) -> void:
	var black: StandardMaterial3D = _sm(Color(0.07, 0.07, 0.09), 0.25, 0.35)
	var band: StandardMaterial3D = _sm(Color(1.0, 0.5, 0.12), 0.4, 0.0, 2.6)
	var rope: StandardMaterial3D = _sm(Color(0.8, 0.68, 0.46), 0.9)
	var spark: StandardMaterial3D = _sm(Color(1.0, 0.8, 0.3), 0.3, 0.0, 5.0)
	var skin: StandardMaterial3D = _sm(Color(0.9, 0.72, 0.58), 0.8)
	_m_sphere(v, 0.1, black, Vector3(0.0, 0.01, -0.14))
	_m_torus(v, 0.088, 0.106, band, Vector3(0.0, 0.01, -0.14), Vector3(90, 0, 0))
	_m_cyl(v, 0.036, 0.036, 0.045, black, Vector3(0.0, 0.115, -0.14))
	_m_cyl(v, 0.009, 0.009, 0.1, rope, Vector3(0.02, 0.17, -0.14), Vector3(0, 0, -24))
	_m_sphere(v, 0.024, spark, Vector3(0.045, 0.215, -0.14))
	_m_capsule(v, 0.036, 0.16, skin, Vector3(0.0, -0.1, 0.02), Vector3(58, 0, 0))


func _build_drill_model(v: Node3D) -> void:
	var yellow: StandardMaterial3D = _sm(Color(0.95, 0.72, 0.1), 0.45, 0.1)
	var dark: StandardMaterial3D = _sm(Color(0.15, 0.16, 0.18), 0.6, 0.15)
	var silver: StandardMaterial3D = _sm(Color(0.78, 0.8, 0.84), 0.22, 0.9)
	var trig: StandardMaterial3D = _sm(Color(0.95, 0.35, 0.15), 0.5)
	var skin: StandardMaterial3D = _sm(Color(0.9, 0.72, 0.58), 0.8)
	# body
	_m_box(v, Vector3(0.1, 0.11, 0.24), yellow, Vector3(0.0, 0.01, -0.05))
	_m_box(v, Vector3(0.102, 0.03, 0.07), dark, Vector3(0.0, 0.04, 0.0))
	_m_cyl(v, 0.03, 0.052, 0.07, dark, Vector3(0.0, 0.01, -0.2), Vector3(-90, 0, 0))
	_m_cyl(v, 0.03, 0.03, 0.05, silver, Vector3(0.0, 0.01, -0.255), Vector3(-90, 0, 0))
	# grip & battery
	_m_box(v, Vector3(0.06, 0.13, 0.075), dark, Vector3(0.0, -0.085, 0.06), Vector3(-12, 0, 0))
	_m_box(v, Vector3(0.09, 0.04, 0.11), dark, Vector3(0.0, -0.16, 0.075))
	_m_box(v, Vector3(0.02, 0.03, 0.03), trig, Vector3(0.0, -0.025, -0.0))
	# spinning bit
	drill_bit = Node3D.new()
	drill_bit.name = "DrillBit"
	drill_bit.position = Vector3(0.0, 0.01, -0.28)
	v.add_child(drill_bit)
	_m_cyl(drill_bit, 0.004, 0.02, 0.17, silver, Vector3(0.0, 0.0, -0.085), Vector3(-90, 0, 0))
	_m_box(drill_bit, Vector3(0.03, 0.008, 0.14), silver, Vector3(0.0, 0.0, -0.085), Vector3(0, 0, 25))
	_m_box(drill_bit, Vector3(0.03, 0.008, 0.14), silver, Vector3(0.0, 0.0, -0.085), Vector3(0, 0, -35))
	# hand
	_m_capsule(v, 0.036, 0.16, skin, Vector3(0.0, -0.13, 0.11), Vector3(55, 0, 0))


func _select_weapon(i: int) -> void:
	if i < 0 or i > 3:
		return
	current_weapon = i
	for k in range(weapon_nodes.size()):
		weapon_nodes[k].visible = (k == i)
	for k in range(weapon_btns.size()):
		_style_weapon_btn(k, k == i)
	if fire_btn != null:
		var action_txt: String = "휘두르기"
		if i == 1:
			action_txt = "스윙"
		elif i == 2:
			action_txt = "던지기"
		elif i == 3:
			action_txt = "꾹 눌러 드릴"
		fire_btn.text = "%s\n%s" % [WEAPON_ICONS[i], action_txt]
	swing_t = 0.0
	swing_weapon = i
	pending_hit = -1.0
	drilling = false
	if spark_fx != null:
		spark_fx.emitting = false
	if drill_audio != null and drill_audio.playing:
		drill_audio.stop()
	_sfx("ui", -12.0, 1.25)


# ---------------------------------------------------------------------------
# Audio (procedural WAV synthesis — always safe, silent if anything fails)
# ---------------------------------------------------------------------------
func _setup_audio() -> void:
	_make_all_sounds()
	for i in range(12):
		var p: AudioStreamPlayer = AudioStreamPlayer.new()
		p.volume_db = -4.0
		add_child(p)
		sfx_players.append(p)
	drill_audio = AudioStreamPlayer.new()
	drill_audio.volume_db = -11.0
	add_child(drill_audio)
	if sounds.has("buzz"):
		drill_audio.stream = sounds["buzz"] as AudioStream


func _make_all_sounds() -> void:
	sounds["swing"] = _synth_wav(0.22, "whoosh", 120.0, 0.55, false)
	sounds["throw"] = _synth_wav(0.2, "whoosh", 160.0, 0.5, false)
	sounds["hammer_hit"] = _synth_wav(0.32, "thud", 95.0, 0.95, false)
	sounds["bat_hit"] = _synth_wav(0.26, "thud", 150.0, 0.85, false)
	sounds["collide"] = _synth_wav(0.18, "thud", 110.0, 0.6, false)
	sounds["glass_break"] = _synth_wav(0.55, "glass", 2000.0, 0.8, false)
	sounds["solid_break"] = _synth_wav(0.48, "crash", 150.0, 0.85, false)
	sounds["paper_break"] = _synth_wav(0.42, "paper", 40.0, 0.7, false)
	sounds["water_break"] = _synth_wav(0.6, "splash", 380.0, 0.9, false)
	sounds["boom"] = _synth_wav(0.95, "boom", 68.0, 1.0, false)
	sounds["spark"] = _synth_wav(0.09, "spark", 1700.0, 0.6, false)
	sounds["buzz"] = _synth_wav(0.3, "buzz", 100.0, 0.5, true)
	sounds["ui"] = _synth_wav(0.07, "spark", 900.0, 0.35, false)


func _synth_wav(dur: float, kind: String, base_freq: float, vol: float, loop: bool) -> AudioStreamWAV:
	var rate: int = 16000
	var count: int = maxi(1, int(dur * float(rate)))
	var data: PackedByteArray = PackedByteArray()
	data.resize(count * 2)
	var rng: RandomNumberGenerator = RandomNumberGenerator.new()
	rng.seed = 991 + int(base_freq) + kind.length() * 13
	for i in range(count):
		var t: float = float(i) / float(rate)
		var s: float = 0.0
		var env: float = 1.0 - (t / dur)
		if kind == "thud":
			var f: float = base_freq * (1.0 - t * 1.6)
			s = sin(TAU * f * t) * exp(-t * 15.0) * 0.9 + rng.randf_range(-1.0, 1.0) * 0.45 * exp(-t * 32.0)
		elif kind == "glass":
			s = rng.randf_range(-1.0, 1.0) * 0.55 * exp(-t * 9.0)
			s += sin(TAU * (2300.0 + 500.0 * rng.randf()) * t) * 0.4 * exp(-t * 11.0)
			s += sin(TAU * 3700.0 * t) * 0.28 * exp(-t * 15.0)
			s += sin(TAU * 5200.0 * t) * 0.16 * exp(-t * 19.0)
		elif kind == "crash":
			s = sin(TAU * base_freq * t) * exp(-t * 6.0) * 0.5 + rng.randf_range(-1.0, 1.0) * 0.55 * exp(-t * 10.0)
			s += sin(TAU * base_freq * 1.63 * t) * 0.25 * exp(-t * 8.0) + sin(TAU * base_freq * 2.4 * t) * 0.15 * exp(-t * 12.0)
		elif kind == "paper":
			s = rng.randf_range(-1.0, 1.0) * 0.55 * env * (0.55 + 0.45 * sin(TAU * 33.0 * t))
		elif kind == "splash":
			s = rng.randf_range(-1.0, 1.0) * 0.6 * exp(-t * 7.0) + sin(TAU * base_freq * (1.0 - t * 0.9) * t) * 0.4 * exp(-t * 7.5)
		elif kind == "boom":
			s = sin(TAU * base_freq * (1.0 - t * 0.85) * t) * exp(-t * 4.0) * 0.95 + rng.randf_range(-1.0, 1.0) * 0.75 * exp(-t * 5.0)
			s += rng.randf_range(-1.0, 1.0) * 0.35 * exp(-t * 2.2)
		elif kind == "whoosh":
			s = rng.randf_range(-1.0, 1.0) * 0.4 * sin(PI * t / dur) * (0.55 + 0.45 * sin(TAU * 14.0 * t))
		elif kind == "buzz":
			s = (fmod(t * base_freq, 1.0) * 2.0 - 1.0) * 0.55 + rng.randf_range(-1.0, 1.0) * 0.22
			env = 1.0
		elif kind == "spark":
			s = rng.randf_range(-1.0, 1.0) * 0.6 * exp(-t * 28.0) + sin(TAU * base_freq * t) * 0.35 * exp(-t * 30.0)
		s = clampf(s * vol * env, -1.0, 1.0)
		var v: int = int(s * 32767.0)
		data.encode_s16(i * 2, v)
	var wav: AudioStreamWAV = AudioStreamWAV.new()
	wav.format = AudioStreamWAV.FORMAT_16_BITS
	wav.mix_rate = rate
	wav.stereo = false
	wav.data = data
	if loop:
		wav.loop_mode = AudioStreamWAV.LOOP_FORWARD
		wav.loop_begin = 0
		wav.loop_end = count
	return wav


func _sfx(nm: String, vol_db: float = -4.0, pitch_val: float = 1.0) -> void:
	if not sounds.has(nm) or sfx_players.size() == 0:
		return
	var target: AudioStreamPlayer = null
	for i in range(sfx_players.size()):
		var idx: int = (sfx_index + i) % sfx_players.size()
		if not sfx_players[idx].playing:
			target = sfx_players[idx]
			sfx_index = idx
			break
	if target == null:
		target = sfx_players[0]
	target.stream = sounds[nm] as AudioStream
	target.volume_db = vol_db
	target.pitch_scale = clampf(pitch_val + randf_range(-0.06, 0.06), 0.5, 1.8)
	target.play()


func _setup_spark_fx() -> void:
	spark_fx = CPUParticles3D.new()
	spark_fx.name = "SparkFX"
	spark_fx.amount = 36
	spark_fx.lifetime = 0.32
	spark_fx.emitting = false
	spark_fx.local_coords = false
	spark_fx.emission_shape = CPUParticles3D.EMISSION_SHAPE_SPHERE
	spark_fx.emission_sphere_radius = 0.04
	spark_fx.direction = Vector3(0, 1, 0)
	spark_fx.spread = 55.0
	spark_fx.gravity = Vector3(0, -7.0, 0)
	spark_fx.initial_velocity_min = 1.8
	spark_fx.initial_velocity_max = 4.6
	spark_fx.scale_amount_min = 0.6
	spark_fx.scale_amount_max = 1.3
	spark_fx.color = Color(1.0, 0.78, 0.25)
	var pm: BoxMesh = BoxMesh.new()
	pm.size = Vector3(0.022, 0.022, 0.022)
	pm.material = _sm(Color(1.0, 0.85, 0.35), 0.3, 0.0, 0.0, 1.0, true)
	spark_fx.mesh = pm
	add_child(spark_fx)


# ---------------------------------------------------------------------------
# HUD
# ---------------------------------------------------------------------------
func _flat(bg: Color, radius: int = 18, border: Color = Color(1, 1, 1, 0.22), bw: int = 1) -> StyleBoxFlat:
	var sb: StyleBoxFlat = StyleBoxFlat.new()
	sb.bg_color = bg
	sb.set_corner_radius_all(radius)
	sb.set_border_width_all(bw)
	sb.border_color = border
	sb.content_margin_left = 10.0
	sb.content_margin_right = 10.0
	sb.content_margin_top = 4.0
	sb.content_margin_bottom = 4.0
	return sb


func _make_btn(text: String, font_size: int = 16, bold: bool = true) -> Button:
	var b: Button = Button.new()
	b.text = text
	b.focus_mode = Control.FOCUS_NONE
	b.add_theme_font_size_override("font_size", font_size)
	if bold and ui_font_bold != null:
		b.add_theme_font_override("font", ui_font_bold)
	b.add_theme_color_override("font_color", Color(0.97, 0.98, 1.0))
	b.add_theme_color_override("font_hover_color", Color(1.0, 1.0, 1.0))
	b.add_theme_color_override("font_pressed_color", Color(1.0, 0.9, 0.7))
	b.mouse_default_cursor_shape = Control.CURSOR_POINTING_HAND
	return b


func _style_btn(b: Button, bg: Color, border: Color = Color(1, 1, 1, 0.22), bw: int = 1) -> void:
	b.add_theme_stylebox_override("normal", _flat(bg, 16, border, bw))
	b.add_theme_stylebox_override("hover", _flat(Color(bg.r * 1.15, bg.g * 1.15, bg.b * 1.15, bg.a), 16, border, bw))
	b.add_theme_stylebox_override("pressed", _flat(Color(bg.r * 0.8, bg.g * 0.8, bg.b * 0.8, bg.a), 16, border, bw))
	b.add_theme_stylebox_override("disabled", _flat(Color(bg.r, bg.g, bg.b, bg.a * 0.5), 16, border, bw))


func _style_weapon_btn(i: int, active: bool) -> void:
	if i < 0 or i >= weapon_btns.size():
		return
	var b: Button = weapon_btns[i]
	if active:
		_style_btn(b, Color(0.95, 0.5, 0.14, 0.92), Color(1.0, 0.9, 0.7, 0.9), 2)
		b.add_theme_color_override("font_color", Color(1, 1, 1))
	else:
		_style_btn(b, Color(0.07, 0.09, 0.12, 0.72), Color(1, 1, 1, 0.18), 1)
		b.add_theme_color_override("font_color", Color(0.86, 0.9, 0.95))


func _build_hud() -> void:
	hud = CanvasLayer.new()
	hud.layer = 5
	add_child(hud)
	hud_root = Control.new()
	hud_root.name = "HudRoot"
	hud_root.mouse_filter = Control.MOUSE_FILTER_IGNORE
	hud.add_child(hud_root)
	hud_root.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	var th: Theme = Theme.new()
	th.default_font = ui_font
	th.default_font_size = 16
	hud_root.theme = th

	# --- top-left: back link + hint ---
	var btn_back: Button = _make_btn("◀ 서울 밤거리", 13)
	_style_btn(btn_back, Color(0.06, 0.08, 0.12, 0.7))
	btn_back.position = Vector2(16, 14)
	btn_back.size = Vector2(124, 38)
	btn_back.pressed.connect(_on_back_pressed)
	hud_root.add_child(btn_back)

	hint_label = Label.new()
	hint_label.text = "WASD 이동 · 드래그/우클릭 시선 · 좌클릭·Space 타격 · 1~4 무기"
	if touch_mode:
		hint_label.text = "왼쪽 조이스틱 이동 · 오른쪽 드래그 시선 · 오른쪽 버튼으로 타격"
	hint_label.position = Vector2(16, 56)
	hint_label.add_theme_font_size_override("font_size", 12)
	hint_label.add_theme_color_override("font_color", Color(0.95, 0.96, 0.98, 0.86))
	hint_label.add_theme_color_override("font_outline_color", Color(0.0, 0.0, 0.0, 0.75))
	hint_label.add_theme_constant_override("outline_size", 5)
	hud_root.add_child(hint_label)

	# --- top-center: map buttons ---
	var map_bar: HBoxContainer = HBoxContainer.new()
	map_bar.alignment = BoxContainer.ALIGNMENT_CENTER
	map_bar.add_theme_constant_override("separation", 8)
	map_bar.name = "MapBar"
	hud_root.add_child(map_bar)
	map_bar.set_anchors_preset(Control.PRESET_CENTER_TOP)
	map_bar.offset_left = -200.0
	map_bar.offset_right = 200.0
	map_bar.offset_top = 12.0
	map_bar.offset_bottom = 56.0
	var map_icons: PackedStringArray = ["사무실", "교실", "병원"]
	for i in range(3):
		var mb: Button = _make_btn(map_icons[i], 16)
		mb.custom_minimum_size = Vector2(126, 42)
		mb.pressed.connect(_on_map_button.bind(i))
		map_bar.add_child(mb)
		map_btns.append(mb)

	# --- top-right: damage stats + mouse lock ---
	var stat_panel: PanelContainer = PanelContainer.new()
	stat_panel.add_theme_stylebox_override("panel", _flat(Color(0.05, 0.07, 0.1, 0.72), 16, Color(1, 1, 1, 0.16), 1))
	stat_panel.mouse_filter = Control.MOUSE_FILTER_IGNORE
	hud_root.add_child(stat_panel)
	stat_panel.set_anchors_preset(Control.PRESET_TOP_RIGHT)
	stat_panel.offset_left = -250.0
	stat_panel.offset_right = -16.0
	stat_panel.offset_top = 12.0
	stat_panel.offset_bottom = 96.0
	var stat_vb: VBoxContainer = VBoxContainer.new()
	stat_vb.mouse_filter = Control.MOUSE_FILTER_IGNORE
	stat_vb.add_theme_constant_override("separation", 0)
	stat_panel.add_child(stat_vb)
	dmg_label = Label.new()
	dmg_label.text = "₩ 0"
	dmg_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT
	dmg_label.add_theme_font_size_override("font_size", 26)
	if ui_font_bold != null:
		dmg_label.add_theme_font_override("font", ui_font_bold)
	dmg_label.add_theme_color_override("font_color", Color(1.0, 0.72, 0.25))
	stat_vb.add_child(dmg_label)
	count_label = Label.new()
	count_label.text = "파괴 0 / 0"
	count_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT
	count_label.add_theme_font_size_override("font_size", 15)
	count_label.add_theme_color_override("font_color", Color(0.92, 0.95, 0.98))
	stat_vb.add_child(count_label)

	lock_btn = _make_btn("시점 잠금", 12)
	_style_btn(lock_btn, Color(0.06, 0.08, 0.12, 0.7))
	lock_btn.set_anchors_preset(Control.PRESET_TOP_RIGHT)
	lock_btn.offset_left = -250.0
	lock_btn.offset_right = -122.0
	lock_btn.offset_top = 106.0
	lock_btn.offset_bottom = 142.0
	lock_btn.pressed.connect(_on_lock_pressed)
	lock_btn.visible = not touch_mode
	hud_root.add_child(lock_btn)
	# --- crosshair (full-rect) ---
	crosshair = Crosshair.new()
	crosshair.mouse_filter = Control.MOUSE_FILTER_IGNORE
	hud_root.add_child(crosshair)
	crosshair.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)

	# --- aim label (center, below crosshair) ---
	aim_label = Label.new()
	aim_label.text = ""
	aim_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	aim_label.vertical_alignment = VERTICAL_ALIGNMENT_TOP
	aim_label.mouse_filter = Control.MOUSE_FILTER_IGNORE
	aim_label.add_theme_font_size_override("font_size", 18)
	if ui_font_bold != null:
		aim_label.add_theme_font_override("font", ui_font_bold)
	aim_label.add_theme_color_override("font_color", Color(1.0, 0.98, 0.9))
	aim_label.add_theme_color_override("font_outline_color", Color(0.0, 0.0, 0.0, 0.82))
	aim_label.add_theme_constant_override("outline_size", 7)
	hud_root.add_child(aim_label)
	aim_label.set_anchors_preset(Control.PRESET_CENTER)
	aim_label.offset_left = -330.0
	aim_label.offset_right = 330.0
	aim_label.offset_top = 32.0
	aim_label.offset_bottom = 62.0

	# --- joystick (positioned in _layout_hud) ---
	joy_base = Panel.new()
	joy_base.mouse_filter = Control.MOUSE_FILTER_IGNORE
	joy_base.size = Vector2(132, 132)
	var jsb: StyleBoxFlat = StyleBoxFlat.new()
	jsb.bg_color = Color(1, 1, 1, 0.08)
	jsb.set_corner_radius_all(66)
	jsb.set_border_width_all(2)
	jsb.border_color = Color(1, 1, 1, 0.3)
	joy_base.add_theme_stylebox_override("panel", jsb)
	hud_root.add_child(joy_base)
	joy_knob = Panel.new()
	joy_knob.mouse_filter = Control.MOUSE_FILTER_IGNORE
	joy_knob.size = Vector2(50, 50)
	joy_knob.position = Vector2(41, 41)
	var ksb: StyleBoxFlat = StyleBoxFlat.new()
	ksb.bg_color = Color(1, 1, 1, 0.55)
	ksb.set_corner_radius_all(25)
	joy_knob.add_theme_stylebox_override("panel", ksb)
	joy_base.add_child(joy_knob)

	# --- bottom-center: weapon dock ---
	var dock: HBoxContainer = HBoxContainer.new()
	dock.name = "WeaponDock"
	dock.add_theme_constant_override("separation", 8)
	dock.alignment = BoxContainer.ALIGNMENT_CENTER
	hud_root.add_child(dock)
	dock.set_anchors_preset(Control.PRESET_CENTER_BOTTOM)
	dock.offset_left = -230.0
	dock.offset_right = 230.0
	dock.offset_top = -76.0
	dock.offset_bottom = -20.0
	for i in range(4):
		var wb: Button = _make_btn("%s %s" % [WEAPON_ICONS[i], WEAPON_NAMES[i]], 16)
		wb.custom_minimum_size = Vector2(108, 54)
		wb.pressed.connect(_on_weapon_button.bind(i))
		dock.add_child(wb)
		weapon_btns.append(wb)

	# --- bottom-right: fire / action button ---
	fire_btn = _make_btn("◆\n타격", 18)
	fire_btn.focus_mode = Control.FOCUS_NONE
	var fsb: StyleBoxFlat = _flat(Color(0.94, 0.44, 0.13, 0.9), 62, Color(1.0, 0.9, 0.75, 0.75), 3)
	fire_btn.add_theme_stylebox_override("normal", fsb)
	fire_btn.add_theme_stylebox_override("hover", fsb)
	fire_btn.add_theme_stylebox_override("pressed", _flat(Color(0.75, 0.32, 0.08, 0.95), 62, Color(1.0, 0.9, 0.75, 0.9), 3))
	hud_root.add_child(fire_btn)
	fire_btn.set_anchors_preset(Control.PRESET_BOTTOM_RIGHT)
	fire_btn.offset_left = -146.0
	fire_btn.offset_right = -22.0
	fire_btn.offset_top = -146.0
	fire_btn.offset_bottom = -22.0
	fire_btn.button_down.connect(_on_fire_button_down)
	fire_btn.button_up.connect(_on_fire_button_up)

	# --- receipt popup ---
	receipt_root = ColorRect.new()
	receipt_root.color = Color(0.02, 0.02, 0.03, 0.58)
	receipt_root.visible = false
	receipt_root.mouse_filter = Control.MOUSE_FILTER_STOP
	hud_root.add_child(receipt_root)
	receipt_root.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)

	receipt_panel = PanelContainer.new()
	var rsb: StyleBoxFlat = StyleBoxFlat.new()
	rsb.bg_color = Color(0.98, 0.96, 0.9, 0.98)
	rsb.set_corner_radius_all(16)
	rsb.set_border_width_all(2)
	rsb.border_color = Color(0.75, 0.68, 0.56, 0.9)
	rsb.set_content_margin_all(22)
	receipt_panel.add_theme_stylebox_override("panel", rsb)
	receipt_root.add_child(receipt_panel)
	receipt_panel.set_anchors_preset(Control.PRESET_CENTER)
	receipt_panel.offset_left = -330.0
	receipt_panel.offset_right = 330.0
	receipt_panel.offset_top = -300.0
	receipt_panel.offset_bottom = 300.0

	var rvb: VBoxContainer = VBoxContainer.new()
	rvb.add_theme_constant_override("separation", 6)
	receipt_panel.add_child(rvb)

	receipt_title = Label.new()
	receipt_title.text = "파괴 영수증"
	receipt_title.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	receipt_title.add_theme_font_size_override("font_size", 30)
	if ui_font_bold != null:
		receipt_title.add_theme_font_override("font", ui_font_bold)
	receipt_title.add_theme_color_override("font_color", Color(0.13, 0.1, 0.08))
	rvb.add_child(receipt_title)

	receipt_sub = Label.new()
	receipt_sub.text = ""
	receipt_sub.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	receipt_sub.add_theme_font_size_override("font_size", 15)
	receipt_sub.add_theme_color_override("font_color", Color(0.36, 0.3, 0.24))
	rvb.add_child(receipt_sub)

	var div1: ColorRect = ColorRect.new()
	div1.color = Color(0.3, 0.25, 0.2, 0.35)
	div1.custom_minimum_size = Vector2(0, 2)
	rvb.add_child(div1)

	receipt_scroll = ScrollContainer.new()
	receipt_scroll.custom_minimum_size = Vector2(0, 300)
	receipt_scroll.size_flags_vertical = Control.SIZE_EXPAND_FILL
	receipt_scroll.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	rvb.add_child(receipt_scroll)

	receipt_list = VBoxContainer.new()
	receipt_list.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	receipt_list.add_theme_constant_override("separation", 3)
	receipt_scroll.add_child(receipt_list)

	var div2: ColorRect = ColorRect.new()
	div2.color = Color(0.3, 0.25, 0.2, 0.35)
	div2.custom_minimum_size = Vector2(0, 2)
	rvb.add_child(div2)

	receipt_total = Label.new()
	receipt_total.text = "총 피해액   ₩ 0"
	receipt_total.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT
	receipt_total.add_theme_font_size_override("font_size", 24)
	if ui_font_bold != null:
		receipt_total.add_theme_font_override("font", ui_font_bold)
	receipt_total.add_theme_color_override("font_color", Color(0.78, 0.26, 0.1))
	rvb.add_child(receipt_total)

	receipt_meta = Label.new()
	receipt_meta.text = ""
	receipt_meta.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	receipt_meta.add_theme_font_size_override("font_size", 12)
	receipt_meta.add_theme_color_override("font_color", Color(0.45, 0.4, 0.35))
	rvb.add_child(receipt_meta)

	var rbtn_row: HBoxContainer = HBoxContainer.new()
	rbtn_row.alignment = BoxContainer.ALIGNMENT_CENTER
	rbtn_row.add_theme_constant_override("separation", 16)
	rvb.add_child(rbtn_row)

	btn_restore = _make_btn("◆ 원상복구", 18)
	btn_restore.custom_minimum_size = Vector2(210, 54)
	_style_btn(btn_restore, Color(0.2, 0.24, 0.3), Color(1, 1, 1, 0.3), 1)
	btn_restore.pressed.connect(_on_restore_pressed)
	rbtn_row.add_child(btn_restore)

	btn_next = _make_btn("다음 맵 ▶", 18)
	btn_next.custom_minimum_size = Vector2(210, 54)
	_style_btn(btn_next, Color(0.9, 0.45, 0.13), Color(1.0, 0.9, 0.7, 0.8), 1)
	btn_next.pressed.connect(_on_next_pressed)
	rbtn_row.add_child(btn_next)

	_layout_hud()


func _layout_hud() -> void:
	if hud_root == null:
		return
	var vp: Vector2 = get_viewport().get_visible_rect().size
	joy_rest_pos = Vector2(30.0, vp.y - 30.0 - 132.0 - 10.0)
	if move_touch_id == -1:
		_reset_joy_visual()


func _reset_joy_visual() -> void:
	if joy_base != null:
		joy_base.position = joy_rest_pos
	if joy_knob != null:
		joy_knob.position = Vector2(41, 41)


func _update_map_buttons() -> void:
	for i in range(map_btns.size()):
		if i == current_map:
			_style_btn(map_btns[i], Color(0.94, 0.48, 0.14, 0.94), Color(1.0, 0.9, 0.7, 0.9), 2)
		else:
			_style_btn(map_btns[i], Color(0.07, 0.09, 0.12, 0.72), Color(1, 1, 1, 0.18), 1)


func _update_stat_labels() -> void:
	if dmg_label != null:
		dmg_label.text = "₩ %s" % _comma(damage_total)
	if count_label != null:
		count_label.text = "파괴 %d / %d" % [destroyed_count, total_items]


func _update_lock_btn() -> void:
	if lock_btn == null:
		return
	var captured: bool = Input.mouse_mode == Input.MOUSE_MODE_CAPTURED
	lock_btn.text = "잠금 해제" if captured else "시점 잠금"


# ---------------------------------------------------------------------------
# HUD button callbacks
# ---------------------------------------------------------------------------
func _on_back_pressed() -> void:
	get_tree().change_scene_to_file("res://scenes/seoul_walk.tscn")


func _on_map_button(i: int) -> void:
	if i == current_map and not receipt_shown:
		return
	_load_map(i)


func _on_weapon_button(i: int) -> void:
	_select_weapon(i)


func _on_lock_pressed() -> void:
	if Input.mouse_mode == Input.MOUSE_MODE_CAPTURED:
		Input.mouse_mode = Input.MOUSE_MODE_VISIBLE
	else:
		Input.mouse_mode = Input.MOUSE_MODE_CAPTURED
	_update_lock_btn()


func _on_fire_button_down() -> void:
	fire_held = true
	if current_weapon != 3:
		_do_fire_press()


func _on_fire_button_up() -> void:
	fire_held = false


func _on_restore_pressed() -> void:
	receipt_root.visible = false
	_load_map(current_map)


func _on_next_pressed() -> void:
	receipt_root.visible = false
	_load_map((current_map + 1) % 3)


# ---------------------------------------------------------------------------
# Input
# ---------------------------------------------------------------------------
func _unhandled_input(event: InputEvent) -> void:
	if event is InputEventKey:
		var ke: InputEventKey = event as InputEventKey
		if ke.pressed and not ke.echo:
			_handle_key(ke)
		return
	if receipt_shown:
		return
	if event is InputEventScreenTouch:
		if touch_mode:
			_handle_touch(event as InputEventScreenTouch)
	elif event is InputEventScreenDrag:
		if touch_mode:
			_handle_drag(event as InputEventScreenDrag)
	elif event is InputEventMouseButton:
		if not touch_mode:
			_handle_mouse_button(event as InputEventMouseButton)
	elif event is InputEventMouseMotion:
		if not touch_mode:
			_handle_mouse_motion(event as InputEventMouseMotion)


func _rotate_view(dx: float, dy: float) -> void:
	yaw -= dx * 0.0046
	pitch = clampf(pitch - dy * 0.0042, -PITCH_LIMIT, PITCH_LIMIT)


func _handle_key(ke: InputEventKey) -> void:
	match ke.keycode:
		KEY_1:
			_select_weapon(0)
		KEY_2:
			_select_weapon(1)
		KEY_3:
			_select_weapon(2)
		KEY_4:
			_select_weapon(3)
		KEY_TAB:
			_select_weapon((current_weapon + 1) % 4)
		KEY_SPACE, KEY_F:
			if receipt_shown:
				return
			if current_weapon != 3:
				_do_fire_press()
		KEY_ESCAPE:
			if Input.mouse_mode == Input.MOUSE_MODE_CAPTURED:
				Input.mouse_mode = Input.MOUSE_MODE_VISIBLE
				_update_lock_btn()


func _handle_touch(te: InputEventScreenTouch) -> void:
	var vp: Vector2 = get_viewport().get_visible_rect().size
	if te.pressed:
		if te.position.x < vp.x * 0.42 and te.position.y > 90.0 and move_touch_id == -1:
			move_touch_id = te.index
			move_origin = te.position
			joy_vec = Vector2.ZERO
			if joy_base != null:
				joy_base.position = move_origin - Vector2(66, 66)
			if joy_knob != null:
				joy_knob.position = Vector2(41, 41)
		elif look_touch_id == -1 and te.position.y > 90.0:
			look_touch_id = te.index
			look_touch_drag = 0.0
	else:
		if te.index == move_touch_id:
			move_touch_id = -1
			joy_vec = Vector2.ZERO
			_reset_joy_visual()
		elif te.index == look_touch_id:
			look_touch_id = -1
			if look_touch_drag < 12.0:
				_do_fire_press()


func _handle_drag(td: InputEventScreenDrag) -> void:
	if td.index == move_touch_id:
		var d: Vector2 = td.position - move_origin
		if d.length() > 54.0:
			d = d.normalized() * 54.0
		joy_vec = d / 54.0
		if joy_knob != null:
			joy_knob.position = Vector2(41, 41) + d
	elif td.index == look_touch_id:
		look_touch_drag += td.relative.length()
		_rotate_view(td.relative.x, td.relative.y)


func _handle_mouse_button(mb: InputEventMouseButton) -> void:
	var captured: bool = Input.mouse_mode == Input.MOUSE_MODE_CAPTURED
	if mb.button_index == MOUSE_BUTTON_LEFT:
		if mb.pressed:
			mouse_down = true
			mouse_drag_moved = false
			mouse_down_pos = mb.position
			fire_held = true
			if captured and current_weapon != 3:
				_do_fire_press()
		else:
			if mouse_down and not mouse_drag_moved and not captured:
				_do_fire_press()
			mouse_down = false
			fire_held = false
	elif mb.button_index == MOUSE_BUTTON_RIGHT:
		mouse_r_down = mb.pressed


func _handle_mouse_motion(mm: InputEventMouseMotion) -> void:
	var captured: bool = Input.mouse_mode == Input.MOUSE_MODE_CAPTURED
	if captured:
		_rotate_view(mm.relative.x * 0.72, mm.relative.y * 0.66)
	elif mouse_r_down or mouse_down:
		if mouse_down and not mouse_r_down:
			if not mouse_drag_moved and mm.position.distance_to(mouse_down_pos) > 8.0:
				mouse_drag_moved = true
				fire_held = false
			if not mouse_drag_moved:
				return
		_rotate_view(mm.relative.x * 0.9, mm.relative.y * 0.85)


# ---------------------------------------------------------------------------
# Map loading
# ---------------------------------------------------------------------------
func _load_map(idx: int) -> void:
	current_map = idx
	receipt_shown = false
	receipt_delay = -1.0
	if receipt_root != null:
		receipt_root.visible = false
	Input.mouse_mode = Input.MOUSE_MODE_VISIBLE
	_update_lock_btn()

	breakables.clear()
	receipt_items.clear()
	fragments.clear()
	fx_nodes.clear()
	bombs.clear()
	fish_nodes.clear()
	fish_base.clear()
	fish_phase.clear()
	spinner_nodes.clear()
	aim_target = null
	aim_has_wall = false
	pending_hit = -1.0
	swing_t = 0.0
	cooldown = 0.0
	drilling = false
	fire_held = false
	mouse_down = false
	mouse_r_down = false
	move_touch_id = -1
	look_touch_id = -1
	joy_vec = Vector2.ZERO
	if spark_fx != null:
		spark_fx.emitting = false
	if drill_audio != null and drill_audio.playing:
		drill_audio.stop()
	if map_root != null:
		remove_child(map_root)
		map_root.queue_free()
		map_root = null
	world_body = null

	if player != null:
		player.velocity = Vector3.ZERO
		player.position = SPAWN_POS
	yaw = 0.0
	pitch = 0.0
	bob_phase = 0.0

	_apply_env(idx)
	_build_room(idx)
	_populate(idx)
	total_items = breakables.size()
	destroyed_count = 0
	damage_total = 0
	_update_map_buttons()
	_update_stat_labels()
	_reset_joy_visual()


func _build_room(map_idx: int) -> void:
	map_root = Node3D.new()
	map_root.name = "MapRoot"
	add_child(map_root)
	world_body = StaticBody3D.new()
	world_body.name = "RoomBody"
	world_body.collision_layer = 1
	world_body.collision_mask = 0
	map_root.add_child(world_body)
	if map_idx == 0:
		_room_office()
	elif map_idx == 1:
		_room_classroom()
	else:
		_room_hospital()


# ---------------------------------------------------------------------------
# Static mesh / collision helpers
# ---------------------------------------------------------------------------
func _add_static_box(pos: Vector3, size: Vector3, mat: Material, collide: bool = true) -> MeshInstance3D:
	var mi: MeshInstance3D = MeshInstance3D.new()
	var bm: BoxMesh = BoxMesh.new()
	bm.size = size
	mi.mesh = bm
	mi.material_override = mat
	mi.position = pos
	if world_body != null:
		world_body.add_child(mi)
	if collide and world_body != null:
		var cs: CollisionShape3D = CollisionShape3D.new()
		var shape: BoxShape3D = BoxShape3D.new()
		shape.size = size
		cs.shape = shape
		cs.position = pos
		world_body.add_child(cs)
	return mi


func _fin(mi: MeshInstance3D, parent: Node3D, shadow: bool) -> MeshInstance3D:
	if not shadow:
		mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	if parent is Breakable:
		var b: Breakable = parent as Breakable
		if b.overlay_mat != null:
			mi.material_overlay = b.overlay_mat
	return mi


func _m_box(parent: Node3D, size: Vector3, mat: Material, pos: Vector3, rot_deg: Vector3 = Vector3.ZERO, shadow: bool = true) -> MeshInstance3D:
	var mi: MeshInstance3D = MeshInstance3D.new()
	var mesh: BoxMesh = BoxMesh.new()
	mesh.size = size
	mi.mesh = mesh
	mi.material_override = mat
	mi.position = pos
	mi.rotation_degrees = rot_deg
	parent.add_child(mi)
	return _fin(mi, parent, shadow)


func _m_cyl(parent: Node3D, r_top: float, r_bot: float, h: float, mat: Material, pos: Vector3, rot_deg: Vector3 = Vector3.ZERO, shadow: bool = true) -> MeshInstance3D:
	var mi: MeshInstance3D = MeshInstance3D.new()
	var mesh: CylinderMesh = CylinderMesh.new()
	mesh.top_radius = r_top
	mesh.bottom_radius = r_bot
	mesh.height = h
	mesh.radial_segments = 16
	mesh.rings = 1
	mi.mesh = mesh
	mi.material_override = mat
	mi.position = pos
	mi.rotation_degrees = rot_deg
	parent.add_child(mi)
	return _fin(mi, parent, shadow)


func _m_sphere(parent: Node3D, radius: float, mat: Material, pos: Vector3, scale_v: Vector3 = Vector3.ONE, rot_deg: Vector3 = Vector3.ZERO, shadow: bool = true) -> MeshInstance3D:
	var mi: MeshInstance3D = MeshInstance3D.new()
	var mesh: SphereMesh = SphereMesh.new()
	mesh.radius = radius
	mesh.height = radius * 2.0
	mesh.radial_segments = 16
	mesh.rings = 8
	mi.mesh = mesh
	mi.material_override = mat
	mi.position = pos
	mi.scale = scale_v
	mi.rotation_degrees = rot_deg
	parent.add_child(mi)
	return _fin(mi, parent, shadow)


func _m_capsule(parent: Node3D, radius: float, height: float, mat: Material, pos: Vector3, rot_deg: Vector3 = Vector3.ZERO) -> MeshInstance3D:
	var mi: MeshInstance3D = MeshInstance3D.new()
	var mesh: CapsuleMesh = CapsuleMesh.new()
	mesh.radius = radius
	mesh.height = height
	mesh.radial_segments = 12
	mesh.rings = 4
	mi.mesh = mesh
	mi.material_override = mat
	mi.position = pos
	mi.rotation_degrees = rot_deg
	parent.add_child(mi)
	return _fin(mi, parent, true)


func _m_torus(parent: Node3D, inner_r: float, outer_r: float, mat: Material, pos: Vector3, rot_deg: Vector3 = Vector3.ZERO, shadow: bool = true) -> MeshInstance3D:
	var mi: MeshInstance3D = MeshInstance3D.new()
	var mesh: TorusMesh = TorusMesh.new()
	mesh.inner_radius = inner_r
	mesh.outer_radius = outer_r
	mesh.rings = 20
	mesh.ring_segments = 10
	mi.mesh = mesh
	mi.material_override = mat
	mi.position = pos
	mi.rotation_degrees = rot_deg
	parent.add_child(mi)
	return _fin(mi, parent, shadow)


func _col_box(body: CollisionObject3D, size: Vector3, pos: Vector3, rot_deg: Vector3 = Vector3.ZERO) -> void:
	var cs: CollisionShape3D = CollisionShape3D.new()
	var sh: BoxShape3D = BoxShape3D.new()
	sh.size = size
	cs.shape = sh
	cs.position = pos
	cs.rotation_degrees = rot_deg
	body.add_child(cs)


func _col_cyl(body: CollisionObject3D, radius: float, h: float, pos: Vector3) -> void:
	var cs: CollisionShape3D = CollisionShape3D.new()
	var sh: CylinderShape3D = CylinderShape3D.new()
	sh.radius = radius
	sh.height = h
	cs.shape = sh
	cs.position = pos
	body.add_child(cs)


func _sign3d(parent: Node3D, text: String, pos: Vector3, rot_deg: Vector3, font_size: int = 64, color: Color = Color(0.2, 0.2, 0.25), pixel: float = 0.0038) -> Label3D:
	var l: Label3D = Label3D.new()
	l.text = text
	l.font = ui_font_bold
	l.font_size = font_size
	l.pixel_size = pixel
	l.modulate = color
	l.outline_size = 0
	l.position = pos
	l.rotation_degrees = rot_deg
	l.double_sided = false
	l.shaded = false
	parent.add_child(l)
	return l


func _build_floor_ceiling(floor_mat: Material, ceil_mat: Material, panel_mat: Material) -> void:
	_add_static_box(Vector3(0.0, -0.1, 0.0), Vector3(13.9, 0.2, 13.9), floor_mat)
	_add_static_box(Vector3(0.0, 3.4, 0.0), Vector3(13.9, 0.2, 13.9), ceil_mat)
	var xs: Array[float] = [-2.9, 2.9]
	var zs: Array[float] = [-2.9, 2.9]
	for sx in xs:
		for sz in zs:
			_add_static_box(Vector3(sx, 3.27, sz), Vector3(1.3, 0.05, 0.62), panel_mat, false)


func _wainscot_and_trim(wain_mat: Material, wain_h: float, trim_mat: Material) -> void:
	var yh: float = wain_h * 0.5
	_add_static_box(Vector3(0.0, yh, -6.483), Vector3(13.0, wain_h, 0.034), wain_mat, false)
	_add_static_box(Vector3(0.0, yh, 6.483), Vector3(13.0, wain_h, 0.034), wain_mat, false)
	_add_static_box(Vector3(-6.483, yh, 0.0), Vector3(0.034, wain_h, 13.0), wain_mat, false)
	_add_static_box(Vector3(6.483, yh, 0.0), Vector3(0.034, wain_h, 13.0), wain_mat, false)
	var yt: float = wain_h + 0.03
	_add_static_box(Vector3(0.0, yt, -6.468), Vector3(13.0, 0.06, 0.065), trim_mat, false)
	_add_static_box(Vector3(0.0, yt, 6.468), Vector3(13.0, 0.06, 0.065), trim_mat, false)
	_add_static_box(Vector3(-6.468, yt, 0.0), Vector3(0.065, 0.06, 13.0), trim_mat, false)
	_add_static_box(Vector3(6.468, yt, 0.0), Vector3(0.065, 0.06, 13.0), trim_mat, false)


func _add_door(x: float, door_mat: Material, trim_mat: Material) -> void:
	_add_static_box(Vector3(x, 1.03, 6.46), Vector3(0.98, 2.06, 0.07), door_mat, false)
	_add_static_box(Vector3(x - 0.53, 1.1, 6.45), Vector3(0.08, 2.2, 0.12), trim_mat, false)
	_add_static_box(Vector3(x + 0.53, 1.1, 6.45), Vector3(0.08, 2.2, 0.12), trim_mat, false)
	_add_static_box(Vector3(x, 2.2, 6.45), Vector3(1.14, 0.08, 0.12), trim_mat, false)
	_m_box(world_body, Vector3(0.14, 0.03, 0.06), _sm(Color(0.78, 0.8, 0.84), 0.25, 0.85), Vector3(x + 0.38, 1.02, 6.41))
	_m_box(world_body, Vector3(0.36, 0.62, 0.02), _glass_mat(Color(0.78, 0.88, 0.95), 0.3), Vector3(x, 1.45, 6.415), Vector3.ZERO, false)


# ---------------------------------------------------------------------------
# Rooms
# ---------------------------------------------------------------------------
func _room_office() -> void:
	var wall_mat: StandardMaterial3D = _sm(Color(0.93, 0.88, 0.80), 0.92)
	var wain_mat: StandardMaterial3D = _sm(Color(0.56, 0.41, 0.29), 0.68)
	var trim_mat: StandardMaterial3D = _sm(Color(0.94, 0.93, 0.9), 0.5)
	var ceil_mat: StandardMaterial3D = _sm(Color(0.95, 0.95, 0.94), 0.9)
	var floor_mat: StandardMaterial3D = _sm(Color(0.74, 0.73, 0.71), 0.5)
	if ResourceLoader.exists("res://assets/textures/interior_tile.png"):
		var ft: Texture2D = load("res://assets/textures/interior_tile.png") as Texture2D
		if ft != null:
			floor_mat.albedo_texture = ft
			floor_mat.uv1_scale = Vector3(6.0, 6.0, 1.0)
	var panel_mat: StandardMaterial3D = _sm(Color(1.0, 0.96, 0.88), 0.4, 0.0, 2.2)
	_build_floor_ceiling(floor_mat, ceil_mat, panel_mat)
	var lpos: Array[Vector3] = [Vector3(-2.9, 2.72, -2.9), Vector3(2.9, 2.72, -2.9), Vector3(-2.9, 2.72, 2.9), Vector3(2.9, 2.72, 2.9)]
	for lp in lpos:
		_add_room_light(lp, Color(1.0, 0.84, 0.62), 1.55, 10.5)

	# walls
	_add_static_box(Vector3(0.0, 1.65, 6.65), Vector3(13.9, 3.3, 0.3), wall_mat)
	_add_static_box(Vector3(-6.65, 1.65, 0.0), Vector3(0.3, 3.3, 13.9), wall_mat)
	_add_static_box(Vector3(6.65, 1.65, 0.0), Vector3(0.3, 3.3, 13.9), wall_mat)
	# north wall with window opening (x -3.3..0.3, y 1.1..2.8)
	_add_static_box(Vector3(-5.05, 1.65, -6.65), Vector3(3.5, 3.3, 0.3), wall_mat)
	_add_static_box(Vector3(3.55, 1.65, -6.65), Vector3(6.5, 3.3, 0.3), wall_mat)
	_add_static_box(Vector3(-1.5, 0.55, -6.65), Vector3(3.6, 1.1, 0.3), wall_mat)
	_add_static_box(Vector3(-1.5, 3.05, -6.65), Vector3(3.6, 0.5, 0.3), wall_mat)
	_add_static_box(Vector3(-1.5, 1.045, -6.5), Vector3(3.95, 0.08, 0.44), trim_mat, false)
	_add_static_box(Vector3(-1.5, 2.86, -6.5), Vector3(3.95, 0.08, 0.4), trim_mat, false)
	_wainscot_and_trim(wain_mat, 0.95, trim_mat)
	_add_door(3.5, _sm(Color(0.5, 0.34, 0.22), 0.62), trim_mat)
	# carpet rug in the middle
	_add_static_box(Vector3(0.4, 0.006, -0.2), Vector3(3.4, 0.012, 2.2), _sm(Color(0.36, 0.3, 0.3), 0.98), false)
	_add_static_box(Vector3(0.4, 0.008, -0.2), Vector3(3.0, 0.012, 1.8), _sm(Color(0.46, 0.36, 0.32), 0.98), false)
	# signs
	_sign3d(map_root, "사무실", Vector3(3.5, 2.48, 6.44), Vector3(0.0, 180.0, 0.0), 84, Color(0.28, 0.22, 0.16), 0.0042)
	_sign3d(map_root, "OFFICE", Vector3(3.5, 2.22, 6.44), Vector3(0.0, 180.0, 0.0), 40, Color(0.4, 0.33, 0.26), 0.0036)
	_outside_office()


func _outside_office() -> void:
	var lawn: StandardMaterial3D = _sm(Color(0.42, 0.56, 0.36), 1.0)
	_m_box(map_root, Vector3(70.0, 0.1, 60.0), lawn, Vector3(0.0, -0.5, -32.0), Vector3.ZERO, false)
	var bcol: Array[Color] = [Color(0.78, 0.78, 0.8), Color(0.86, 0.82, 0.74), Color(0.62, 0.68, 0.76)]
	var bpos: Array[Vector3] = [Vector3(-2.5, 6.5, -20.0), Vector3(4.6, 10.0, -27.0), Vector3(-10.0, 7.0, -25.0)]
	var bsize: Array[Vector3] = [Vector3(7.0, 14.0, 8.0), Vector3(7.0, 20.0, 8.0), Vector3(7.0, 15.0, 8.0)]
	var win_mat: StandardMaterial3D = _sm(Color(0.55, 0.75, 0.92), 0.2, 0.0, 0.5)
	for i in range(3):
		var bm: StandardMaterial3D = _sm(bcol[i], 0.8)
		_m_box(map_root, bsize[i], bm, bpos[i], Vector3.ZERO, false)
		var sz: float = bsize[i].z * 0.5 + 0.05
		for row in range(4):
			for col in range(3):
				var wx: float = bpos[i].x - 2.6 + float(col) * 2.6
				var wy: float = 2.4 + float(row) * 3.2
				if wy < bpos[i].y + bsize[i].y * 0.5 - 1.5:
					_m_box(map_root, Vector3(1.3, 1.5, 0.06), win_mat, Vector3(wx, wy, bpos[i].z + sz), Vector3.ZERO, false)
	var cm: StandardMaterial3D = _sm(Color(0.98, 0.99, 1.0), 1.0, 0.0, 0.45)
	_m_sphere(map_root, 3.2, cm, Vector3(-5.0, 12.0, -38.0), Vector3(2.2, 0.55, 1.0), Vector3.ZERO, false)
	_m_sphere(map_root, 2.6, cm, Vector3(7.0, 15.0, -44.0), Vector3(2.6, 0.55, 1.0), Vector3.ZERO, false)
	_m_sphere(map_root, 2.2, cm, Vector3(18.0, 12.0, -34.0), Vector3(2.0, 0.55, 1.0), Vector3.ZERO, false)


func _room_classroom() -> void:
	var wall_mat: StandardMaterial3D = _sm(Color(0.96, 0.92, 0.82), 0.92)
	var wain_mat: StandardMaterial3D = _sm(Color(0.68, 0.8, 0.64), 0.75)
	var trim_mat: StandardMaterial3D = _sm(Color(0.92, 0.9, 0.84), 0.55)
	var ceil_mat: StandardMaterial3D = _sm(Color(0.96, 0.96, 0.94), 0.9)
	var floor_mat: StandardMaterial3D = _sm(Color(0.74, 0.56, 0.37), 0.6)
	var panel_mat: StandardMaterial3D = _sm(Color(0.96, 0.98, 1.0), 0.4, 0.0, 2.3)
	_build_floor_ceiling(floor_mat, ceil_mat, panel_mat)
	var lpos: Array[Vector3] = [Vector3(-2.9, 2.72, -2.9), Vector3(2.9, 2.72, -2.9), Vector3(-2.9, 2.72, 2.9), Vector3(2.9, 2.72, 2.9)]
	for lp in lpos:
		_add_room_light(lp, Color(0.95, 0.97, 1.0), 1.45, 10.5)

	# floor plank seams (visual)
	var seam_mat: StandardMaterial3D = _sm(Color(0.63, 0.46, 0.3), 0.8)
	for k in range(11):
		var pz: float = -6.0 + float(k) * 1.2
		_add_static_box(Vector3(0.0, 0.004, pz), Vector3(13.0, 0.006, 0.02), seam_mat, false)

	# walls: north, south, west full; east with window hole (z -1.6..1.6, y 1.05..2.65)
	_add_static_box(Vector3(0.0, 1.65, -6.65), Vector3(13.9, 3.3, 0.3), wall_mat)
	_add_static_box(Vector3(0.0, 1.65, 6.65), Vector3(13.9, 3.3, 0.3), wall_mat)
	_add_static_box(Vector3(-6.65, 1.65, 0.0), Vector3(0.3, 3.3, 13.9), wall_mat)
	_add_static_box(Vector3(6.65, 1.65, -4.25), Vector3(0.3, 3.3, 5.1), wall_mat)
	_add_static_box(Vector3(6.65, 1.65, 4.25), Vector3(0.3, 3.3, 5.1), wall_mat)
	_add_static_box(Vector3(6.65, 0.525, 0.0), Vector3(0.3, 1.05, 3.2), wall_mat)
	_add_static_box(Vector3(6.65, 2.975, 0.0), Vector3(0.3, 0.65, 3.2), wall_mat)
	_add_static_box(Vector3(6.5, 0.995, 0.0), Vector3(0.44, 0.08, 3.55), trim_mat, false)
	_add_static_box(Vector3(6.5, 2.71, 0.0), Vector3(0.4, 0.08, 3.55), trim_mat, false)
	_wainscot_and_trim(wain_mat, 0.95, trim_mat)
	_add_door(-3.6, _sm(Color(0.55, 0.42, 0.28), 0.62), trim_mat)
	# signs / class plaque
	_sign3d(map_root, "2학년 3반", Vector3(0.35, 2.72, -6.44), Vector3.ZERO, 56, Color(0.25, 0.3, 0.26), 0.0042)
	_sign3d(map_root, "급식 안내", Vector3(-6.44, 2.25, 3.6), Vector3(0.0, 90.0, 0.0), 44, Color(0.3, 0.34, 0.3), 0.0038)
	_outside_classroom()


func _outside_classroom() -> void:
	var lawn: StandardMaterial3D = _sm(Color(0.42, 0.58, 0.34), 1.0)
	_m_box(map_root, Vector3(50.0, 0.1, 60.0), lawn, Vector3(31.0, -0.5, 0.0), Vector3.ZERO, false)
	var trunk: StandardMaterial3D = _sm(Color(0.42, 0.3, 0.2), 0.9)
	var leaf1: StandardMaterial3D = _sm(Color(0.24, 0.52, 0.26), 0.9)
	var leaf2: StandardMaterial3D = _sm(Color(0.32, 0.62, 0.3), 0.9)
	var tpos: Array[Vector3] = [Vector3(11.5, 0.0, -4.0), Vector3(14.0, 0.0, 1.8), Vector3(10.6, 0.0, 5.2), Vector3(18.0, 0.0, -7.0)]
	for i in range(tpos.size()):
		var tp: Vector3 = tpos[i]
		_m_cyl(map_root, 0.22, 0.3, 2.6, trunk, tp + Vector3(0.0, 0.8, 0.0), Vector3.ZERO, false)
		_m_sphere(map_root, 1.7, leaf1 if i % 2 == 0 else leaf2, tp + Vector3(0.0, 3.4, 0.0), Vector3(1.0, 0.9, 1.0), Vector3.ZERO, false)
		_m_sphere(map_root, 1.2, leaf2 if i % 2 == 0 else leaf1, tp + Vector3(0.7, 4.1, 0.3), Vector3(1.0, 0.9, 1.0), Vector3.ZERO, false)
	var sb: StandardMaterial3D = _sm(Color(0.88, 0.84, 0.76), 0.85)
	_m_box(map_root, Vector3(12.0, 15.0, 26.0), sb, Vector3(34.0, 7.0, -2.0), Vector3.ZERO, false)
	var wm: StandardMaterial3D = _sm(Color(0.55, 0.75, 0.92), 0.2, 0.0, 0.5)
	for row in range(4):
		for col in range(5):
			_m_box(map_root, Vector3(0.06, 1.4, 1.6), wm, Vector3(27.95, 2.6 + float(row) * 3.2, -10.0 + float(col) * 4.0), Vector3.ZERO, false)
	var cm: StandardMaterial3D = _sm(Color(0.98, 0.99, 1.0), 1.0, 0.0, 0.45)
	_m_sphere(map_root, 3.0, cm, Vector3(30.0, 18.0, 6.0), Vector3(2.4, 0.55, 1.0), Vector3.ZERO, false)
	_m_sphere(map_root, 2.4, cm, Vector3(24.0, 21.0, -8.0), Vector3(2.0, 0.55, 1.0), Vector3.ZERO, false)


func _room_hospital() -> void:
	var cream: StandardMaterial3D = _sm(Color(0.95, 0.94, 0.89), 0.88)
	var trim_mat: StandardMaterial3D = _sm(Color(0.72, 0.86, 0.82), 0.5, 0.2)
	var ceil_mat: StandardMaterial3D = _sm(Color(0.96, 0.97, 0.97), 0.9)
	var tile_tex: Texture2D = null
	if ResourceLoader.exists("res://assets/textures/kr_interior_tile.png"):
		tile_tex = load("res://assets/textures/kr_interior_tile.png") as Texture2D
	var wain_mat: StandardMaterial3D = _sm(Color(0.88, 1.0, 0.95), 0.35)
	if tile_tex != null:
		wain_mat.albedo_texture = tile_tex
		wain_mat.uv1_scale = Vector3(4.0, 0.95, 1.0)
	var floor_mat: StandardMaterial3D = _sm(Color(0.85, 0.96, 0.93), 0.25)
	if tile_tex != null:
		floor_mat.albedo_texture = tile_tex
		floor_mat.uv1_scale = Vector3(8.5, 8.5, 1.0)
	var panel_mat: StandardMaterial3D = _sm(Color(0.94, 1.0, 0.98), 0.4, 0.0, 2.4)
	_build_floor_ceiling(floor_mat, ceil_mat, panel_mat)
	var lpos: Array[Vector3] = [Vector3(-2.9, 2.72, -2.9), Vector3(2.9, 2.72, -2.9), Vector3(-2.9, 2.72, 2.9), Vector3(2.9, 2.72, 2.9)]
	for lp in lpos:
		_add_room_light(lp, Color(0.88, 0.98, 0.95), 1.65, 10.8)
	_add_room_light(Vector3(-3.2, 1.6, -5.5), Color(0.35, 0.8, 1.0), 0.9, 4.0)

	_add_static_box(Vector3(0.0, 1.65, 6.65), Vector3(13.9, 3.3, 0.3), cream)
	_add_static_box(Vector3(0.0, 1.65, -6.65), Vector3(13.9, 3.3, 0.3), cream)
	_add_static_box(Vector3(-6.65, 1.65, 0.0), Vector3(0.3, 3.3, 13.9), cream)
	_add_static_box(Vector3(6.65, 1.65, 0.0), Vector3(0.3, 3.3, 13.9), cream)
	_wainscot_and_trim(wain_mat, 1.25, trim_mat)
	_add_door(-2.6, _sm(Color(0.55, 0.72, 0.7), 0.6), trim_mat)
	# signs
	_sign3d(map_root, "접수 · 수납", Vector3(0.9, 2.8, -6.44), Vector3.ZERO, 72, Color(0.1, 0.42, 0.4), 0.0044)
	_sign3d(map_root, "진료 안내", Vector3(-6.44, 2.15, 2.2), Vector3(0.0, 90.0, 0.0), 52, Color(0.22, 0.4, 0.42), 0.0038)
	_sign3d(map_root, "원무과", Vector3(6.44, 1.7, 4.9), Vector3(0.0, -90.0, 0.0), 44, Color(0.22, 0.4, 0.42), 0.0036)


# ---------------------------------------------------------------------------
# Item factory
# ---------------------------------------------------------------------------
func _new_item(nm: String, price: int, hp: float, kind: String, pos: Vector3, rot_y_deg: float, mass_val: float, frag_count: int, frag_kind: String, frag_color: Color, half: Vector3, center_y: float, wall_item: bool = false) -> Breakable:
	var b: Breakable = Breakable.new()
	b.display_name = nm
	b.price = price
	b.max_hp = hp
	b.hp = hp
	b.kind = kind
	b.frag_count = frag_count
	b.frag_kind = frag_kind
	b.frag_color = frag_color
	b.half_extents = half
	b.center_y = center_y
	b.is_wall_item = wall_item
	b.name = "Item_%s" % nm
	b.mass = mass_val
	b.collision_layer = 2
	b.collision_mask = 7
	b.freeze = wall_item
	b.freeze_mode = RigidBody3D.FREEZE_MODE_STATIC
	b.linear_damp = 0.25
	b.angular_damp = 0.6
	b.can_sleep = true
	b.contact_monitor = true
	b.max_contacts_reported = 3
	var pm: PhysicsMaterial = PhysicsMaterial.new()
	pm.bounce = 0.08
	pm.friction = 0.75
	b.physics_material_override = pm
	b.overlay_mat = StandardMaterial3D.new()
	b.overlay_mat.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	b.overlay_mat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	b.overlay_mat.albedo_color = Color(0.08, 0.055, 0.045, 0.0)
	b.position = pos
	b.rotation_degrees = Vector3(0.0, rot_y_deg, 0.0)
	b.body_entered.connect(_on_item_body_entered.bind(b))
	if map_root != null:
		map_root.add_child(b)
	else:
		add_child(b)
	breakables.append(b)
	receipt_items.append({"name": nm, "price": price})
	return b


func _populate(map_idx: int) -> void:
	breakables.clear()
	receipt_items.clear()
	total_items = 0
	destroyed_count = 0
	damage_total = 0
	receipt_delay = -1.0
	receipt_shown = false
	if receipt_root != null:
		receipt_root.visible = false
	if map_idx == 0:
		_populate_office()
	elif map_idx == 1:
		_populate_classroom()
	else:
		_populate_hospital()


# ---------------------------------------------------------------------------
# Populate maps
# ---------------------------------------------------------------------------
func _populate_office() -> void:
	var b: Breakable = null
	# 1. 대형 유리창 (north wall opening)
	b = _new_item("대형 유리창", 1800000, 200.0, "glass", Vector3(-1.5, 1.95, -6.444), 0.0, 25.0, 18, "glass", Color(0.8, 0.93, 1.0), Vector3(1.8, 0.92, 0.05), 0.0, true)
	_prefab_window(b, 3.6, 1.7, 3, 1)
	# 2. 사무용 캐비닛
	b = _new_item("사무용 캐비닛", 450000, 175.0, "solid", Vector3(-5.2, 0.005, -6.05), 0.0, 90.0, 16, "solid", Color(0.8, 0.83, 0.87), Vector3(0.55, 1.15, 0.32), 1.12)
	_prefab_cabinet(b)
	# 3. 복합기(복사기)
	b = _new_item("복합기(복사기)", 3200000, 160.0, "paper", Vector3(3.6, 0.005, -5.95), 0.0, 55.0, 22, "paper", Color(0.96, 0.96, 0.94), Vector3(0.5, 0.6, 0.36), 0.6)
	_prefab_copier(b)
	# 4. 사무용 책상
	b = _new_item("사무용 책상", 380000, 140.0, "solid", Vector3(-5.55, 0.005, -1.4), 90.0, 60.0, 14, "solid", Color(0.75, 0.6, 0.42), Vector3(0.86, 0.56, 0.42), 0.56)
	_prefab_desk(b)
	# 5. 27인치 모니터 (on desk)
	b = _new_item("27인치 모니터", 350000, 70.0, "glass", Vector3(-5.6, 0.788, -1.1), 90.0, 6.0, 14, "glass", Color(0.7, 0.9, 1.0), Vector3(0.32, 0.3, 0.12), 0.3)
	_prefab_monitor(b, 0.62)
	# 6. 커피머신
	b = _new_item("커피머신", 650000, 90.0, "solid", Vector3(5.55, 0.005, 0.3), -90.0, 35.0, 14, "solid", Color(0.55, 0.58, 0.62), Vector3(0.27, 0.64, 0.25), 0.63)
	_prefab_coffee(b)
	# 7. 회전의자
	b = _new_item("회전의자", 240000, 100.0, "solid", Vector3(-4.3, 0.005, -1.3), -90.0, 14.0, 12, "solid", Color(0.22, 0.3, 0.45), Vector3(0.33, 0.62, 0.33), 0.62)
	_prefab_chair(b)
	# 8. 정수기
	b = _new_item("정수기", 1100000, 110.0, "water", Vector3(6.05, 0.005, -3.0), -90.0, 28.0, 18, "water", Color(0.3, 0.65, 1.0), Vector3(0.22, 0.75, 0.22), 0.75)
	_prefab_purifier(b)
	# 9. 화분
	b = _new_item("화분", 85000, 60.0, "solid", Vector3(0.95, 0.005, -5.85), 0.0, 8.0, 10, "solid", Color(0.3, 0.55, 0.28), Vector3(0.3, 0.68, 0.3), 0.62)
	_prefab_plant(b, false)
	# 10. 벽시계 (wall)
	b = _new_item("벽시계", 45000, 40.0, "glass", Vector3(1.5, 2.5, -6.468), 0.0, 2.0, 10, "glass", Color(0.95, 0.96, 0.98), Vector3(0.21, 0.21, 0.05), 0.0, true)
	_prefab_clock(b)
	# 11. 책장
	b = _new_item("책장", 220000, 120.0, "solid", Vector3(-6.15, 0.005, 3.3), 90.0, 50.0, 14, "solid", Color(0.6, 0.45, 0.3), Vector3(0.6, 1.0, 0.2), 0.98)
	_prefab_bookshelf(b)
	# 12. 화이트보드 (east wall)
	b = _new_item("화이트보드", 180000, 90.0, "solid", Vector3(5.2, 0.005, -1.2), -90.0, 16.0, 12, "solid", Color(0.9, 0.92, 0.95), Vector3(0.68, 0.92, 0.27), 0.96)
	_prefab_whiteboard(b)


func _populate_classroom() -> void:
	var b: Breakable = null
	b = _new_item("칠판", 520000, 120.0, "solid", Vector3(-0.9, 1.62, -6.457), 0.0, 30.0, 16, "solid", Color(0.85, 0.9, 0.85), Vector3(2.1, 0.68, 0.08), 0.0, true)
	_prefab_blackboard(b)
	b = _new_item("벽시계", 35000, 35.0, "glass", Vector3(-2.4, 2.72, -6.468), 0.0, 2.0, 10, "glass", Color(0.95, 0.96, 0.98), Vector3(0.21, 0.21, 0.05), 0.0, true)
	_prefab_clock(b)
	b = _new_item("대형 TV", 2400000, 130.0, "glass", Vector3(3.7, 1.95, -6.437), 0.0, 18.0, 20, "glass", Color(0.65, 0.85, 1.0), Vector3(0.95, 0.54, 0.06), 0.0, true)
	_prefab_tv(b, 1.9, 1.08, Color(0.95, 0.72, 0.3), Color(0.4, 0.82, 0.92))
	b = _new_item("사물함", 680000, 200.0, "solid", Vector3(-6.15, 0.005, -3.2), 90.0, 80.0, 16, "solid", Color(0.66, 0.76, 0.82), Vector3(0.9, 1.08, 0.28), 1.08)
	_prefab_lockers(b)
	b = _new_item("학생 책상 1", 120000, 75.0, "solid", Vector3(-2.5, 0.005, -1.5), 180.0, 16.0, 14, "solid", Color(0.72, 0.58, 0.4), Vector3(0.45, 0.48, 0.52), 0.46)
	_prefab_student_desk(b)
	b = _new_item("학생 책상 2", 120000, 75.0, "solid", Vector3(0.0, 0.005, -1.3), 180.0, 16.0, 14, "solid", Color(0.72, 0.58, 0.4), Vector3(0.45, 0.48, 0.52), 0.46)
	_prefab_student_desk(b)
	b = _new_item("학생 책상 3", 120000, 75.0, "solid", Vector3(2.4, 0.005, -1.55), 180.0, 16.0, 14, "solid", Color(0.72, 0.58, 0.4), Vector3(0.45, 0.48, 0.52), 0.46)
	_prefab_student_desk(b)
	b = _new_item("선풍기", 65000, 60.0, "solid", Vector3(-4.8, 0.005, 0.6), 55.0, 6.0, 12, "solid", Color(0.9, 0.92, 0.95), Vector3(0.3, 0.68, 0.26), 0.68)
	_prefab_fan(b)
	b = _new_item("화분", 75000, 55.0, "solid", Vector3(5.5, 0.005, -5.4), 0.0, 8.0, 10, "solid", Color(0.3, 0.55, 0.28), Vector3(0.3, 0.68, 0.3), 0.62)
	_prefab_plant(b, false)
	b = _new_item("교탁", 320000, 120.0, "solid", Vector3(-0.9, 0.005, -4.1), 0.0, 45.0, 16, "solid", Color(0.6, 0.45, 0.3), Vector3(0.7, 0.65, 0.38), 0.65)
	_prefab_teacher_desk(b)
	b = _new_item("교실 창문", 900000, 150.0, "glass", Vector3(6.444, 1.85, 0.0), -90.0, 20.0, 16, "glass", Color(0.8, 0.93, 1.0), Vector3(1.62, 0.85, 0.05), 0.0, true)
	_prefab_window(b, 3.2, 1.65, 2, 2)


func _populate_hospital() -> void:
	var b: Breakable = null
	b = _new_item("대형 수족관", 4500000, 170.0, "water", Vector3(-3.2, 0.005, -6.08), 0.0, 140.0, 26, "water", Color(0.25, 0.65, 1.0), Vector3(1.2, 1.06, 0.38), 1.05)
	_prefab_aquarium(b)
	b = _new_item("벽걸이 TV", 1900000, 120.0, "glass", Vector3(3.35, 1.95, -6.437), 0.0, 16.0, 20, "glass", Color(0.65, 0.85, 1.0), Vector3(0.85, 0.5, 0.06), 0.0, true)
	_prefab_tv(b, 1.7, 1.0, Color(0.35, 0.8, 0.75), Color(0.95, 0.85, 0.4))
	b = _new_item("벽시계", 40000, 35.0, "glass", Vector3(-1.1, 2.62, -6.468), 0.0, 2.0, 10, "glass", Color(0.95, 0.96, 0.98), Vector3(0.21, 0.21, 0.05), 0.0, true)
	_prefab_clock(b)
	b = _new_item("접수대", 1600000, 230.0, "solid", Vector3(-0.8, 0.005, -3.5), 0.0, 160.0, 20, "solid", Color(0.9, 0.92, 0.9), Vector3(1.53, 0.84, 0.39), 0.84)
	_prefab_reception(b)
	b = _new_item("접수대 모니터", 320000, 70.0, "glass", Vector3(-0.8, 1.078, -3.42), 0.0, 6.0, 14, "glass", Color(0.7, 0.9, 1.0), Vector3(0.32, 0.3, 0.12), 0.3)
	_prefab_monitor(b, 0.62)
	b = _new_item("정수기", 1300000, 110.0, "water", Vector3(5.95, 0.005, -5.2), -90.0, 28.0, 18, "water", Color(0.3, 0.65, 1.0), Vector3(0.22, 0.75, 0.22), 0.75)
	_prefab_purifier(b)
	b = _new_item("대기의자 A", 450000, 160.0, "solid", Vector3(-6.05, 0.005, -1.6), 90.0, 55.0, 14, "solid", Color(0.6, 0.84, 0.78), Vector3(0.96, 0.46, 0.34), 0.44)
	_prefab_bench(b)
	b = _new_item("대기의자 B", 450000, 160.0, "solid", Vector3(6.05, 0.005, 0.6), -90.0, 55.0, 14, "solid", Color(0.6, 0.84, 0.78), Vector3(0.96, 0.46, 0.34), 0.44)
	_prefab_bench(b)
	b = _new_item("약품 캐비닛", 780000, 130.0, "glass", Vector3(6.05, 0.005, 3.4), -90.0, 40.0, 16, "glass", Color(0.8, 0.93, 0.96), Vector3(0.56, 1.1, 0.22), 1.0)
	_prefab_med_cabinet(b)
	b = _new_item("화분", 90000, 60.0, "solid", Vector3(1.7, 0.005, -5.5), 0.0, 8.0, 10, "solid", Color(0.3, 0.55, 0.28), Vector3(0.3, 0.68, 0.3), 0.62)
	_prefab_plant(b, false)


# ---------------------------------------------------------------------------
# Prefabs — shared
# ---------------------------------------------------------------------------
func _prefab_window(b: Breakable, w: float, h: float, cols: int, rows: int) -> void:
	var frame: StandardMaterial3D = _sm(Color(0.9, 0.91, 0.93), 0.4, 0.3)
	var gm: StandardMaterial3D = _glass_mat(Color(0.72, 0.9, 1.0), 0.22)
	var ft: float = 0.07
	_m_box(b, Vector3(w + ft * 2.0, ft, 0.1), frame, Vector3(0.0, h * 0.5 + ft * 0.5, 0.0))
	_m_box(b, Vector3(w + ft * 2.0, ft, 0.1), frame, Vector3(0.0, -h * 0.5 - ft * 0.5, 0.0))
	_m_box(b, Vector3(ft, h + ft * 2.0, 0.1), frame, Vector3(-w * 0.5 - ft * 0.5, 0.0, 0.0))
	_m_box(b, Vector3(ft, h + ft * 2.0, 0.1), frame, Vector3(w * 0.5 + ft * 0.5, 0.0, 0.0))
	for c in range(1, cols):
		var mx: float = -w * 0.5 + w * float(c) / float(cols)
		_m_box(b, Vector3(0.05, h, 0.09), frame, Vector3(mx, 0.0, 0.0))
	for r in range(1, rows):
		var my: float = -h * 0.5 + h * float(r) / float(rows)
		_m_box(b, Vector3(w, 0.05, 0.09), frame, Vector3(0.0, my, 0.0))
	for c in range(cols):
		for r in range(rows):
			var px: float = -w * 0.5 + (float(c) + 0.5) * w / float(cols)
			var py: float = -h * 0.5 + (float(r) + 0.5) * h / float(rows)
			_m_box(b, Vector3(w / float(cols) - 0.04, h / float(rows) - 0.04, 0.016), gm, Vector3(px, py, 0.0), Vector3.ZERO, false)
	_col_box(b, Vector3(w + ft * 2.0, h + ft * 2.0, 0.1), Vector3.ZERO)


func _prefab_clock(b: Breakable) -> void:
	var rim: StandardMaterial3D = _sm(Color(0.14, 0.14, 0.17), 0.4, 0.5)
	var face: StandardMaterial3D = _sm(Color(0.97, 0.97, 0.95), 0.6)
	var ink: StandardMaterial3D = _sm(Color(0.12, 0.12, 0.14), 0.6)
	var red: StandardMaterial3D = _sm(Color(0.85, 0.2, 0.16), 0.5)
	var gm: StandardMaterial3D = _glass_mat(Color(0.85, 0.95, 1.0), 0.18)
	_m_cyl(b, 0.21, 0.21, 0.055, rim, Vector3(0.0, 0.0, 0.0), Vector3(90, 0, 0))
	_m_cyl(b, 0.185, 0.185, 0.06, face, Vector3(0.0, 0.0, 0.004), Vector3(90, 0, 0))
	for i in range(12):
		var a: float = TAU * float(i) / 12.0
		var big: bool = i % 3 == 0
		var len_t: float = 0.032 if big else 0.02
		var wx: float = sin(a) * 0.152
		var wy: float = cos(a) * 0.152
		_m_box(b, Vector3(0.02 if big else 0.012, len_t, 0.006), ink, Vector3(wx, wy, 0.038), Vector3(0.0, 0.0, -rad_to_deg(a)))
	_m_box(b, Vector3(0.016, 0.09, 0.008), ink, Vector3(-0.03, 0.035, 0.042), Vector3(0.0, 0.0, 35.0))
	_m_box(b, Vector3(0.012, 0.125, 0.008), ink, Vector3(0.05, 0.03, 0.045), Vector3(0.0, 0.0, -60.0))
	_m_box(b, Vector3(0.006, 0.16, 0.006), red, Vector3(0.0, 0.0, 0.048), Vector3(0.0, 0.0, 8.0))
	_m_sphere(b, 0.014, red, Vector3(0.0, 0.0, 0.052))
	_m_cyl(b, 0.195, 0.195, 0.008, gm, Vector3(0.0, 0.0, 0.055), Vector3(90, 0, 0), false)
	_col_box(b, Vector3(0.42, 0.42, 0.09), Vector3(0.0, 0.0, 0.01))


func _prefab_plant(b: Breakable, tall: bool) -> void:
	var pot: StandardMaterial3D = _sm(Color(0.72, 0.42, 0.27), 0.8)
	var soil: StandardMaterial3D = _sm(Color(0.24, 0.16, 0.11), 0.95)
	var stem: StandardMaterial3D = _sm(Color(0.28, 0.42, 0.2), 0.8)
	var l1: StandardMaterial3D = _sm(Color(0.2, 0.52, 0.24), 0.85)
	var l2: StandardMaterial3D = _sm(Color(0.3, 0.64, 0.3), 0.85)
	var l3: StandardMaterial3D = _sm(Color(0.15, 0.42, 0.2), 0.85)
	_m_cyl(b, 0.2, 0.14, 0.32, pot, Vector3(0.0, 0.16, 0.0))
	_m_cyl(b, 0.22, 0.22, 0.045, pot, Vector3(0.0, 0.31, 0.0))
	_m_cyl(b, 0.175, 0.175, 0.02, soil, Vector3(0.0, 0.325, 0.0))
	var h_mul: float = 1.25 if tall else 1.0
	_m_cyl(b, 0.02, 0.026, 0.5 * h_mul, stem, Vector3(0.0, 0.32 + 0.25 * h_mul, 0.0))
	var lv: Array[StandardMaterial3D] = [l1, l2, l3]
	for i in range(9):
		var a: float = TAU * float(i) / 9.0 + float(i) * 0.6
		var rad: float = 0.17 + 0.05 * float(i % 3)
		var hh: float = 0.58 + 0.09 * float(i) * h_mul
		var lm: StandardMaterial3D = lv[i % 3]
		_m_sphere(b, 0.17, lm, Vector3(cos(a) * rad, hh * h_mul, sin(a) * rad), Vector3(1.0, 0.14, 0.6), Vector3(0.0, -rad_to_deg(a), 22.0 + 6.0 * float(i % 3)))
	_m_sphere(b, 0.16, l2, Vector3(0.0, 0.32 + 0.62 * h_mul, 0.0), Vector3(1.0, 0.75, 1.0))
	_col_cyl(b, 0.2, 0.34, Vector3(0.0, 0.17, 0.0))
	_col_box(b, Vector3(0.34, 0.55 * h_mul, 0.34), Vector3(0.0, 0.32 + 0.36 * h_mul, 0.0))


func _prefab_tv(b: Breakable, w: float, h: float, ca: Color, cb: Color) -> void:
	var bezel: StandardMaterial3D = _sm(Color(0.07, 0.08, 0.1), 0.4, 0.3)
	var scr: StandardMaterial3D = _sm(Color(0.1, 0.3, 0.6), 0.2, 0.0, 1.2)
	var ba: StandardMaterial3D = _sm(ca, 0.3, 0.0, 1.0)
	var bb: StandardMaterial3D = _sm(cb, 0.3, 0.0, 1.0)
	var white: StandardMaterial3D = _sm(Color(0.95, 0.97, 1.0), 0.3, 0.0, 0.9)
	var red: StandardMaterial3D = _sm(Color(1.0, 0.2, 0.15), 0.4, 0.0, 2.5)
	var wall_m: StandardMaterial3D = _sm(Color(0.2, 0.21, 0.24), 0.6)
	_m_box(b, Vector3(w, h, 0.06), bezel, Vector3(0.0, 0.0, 0.0))
	_m_box(b, Vector3(w - 0.1, h - 0.1, 0.012), scr, Vector3(0.0, 0.0, 0.036), Vector3.ZERO, false)
	_m_box(b, Vector3(w * 0.45, h * 0.42, 0.006), ba, Vector3(-w * 0.2, h * 0.12, 0.044), Vector3.ZERO, false)
	_m_box(b, Vector3(w * 0.3, h * 0.3, 0.006), bb, Vector3(w * 0.24, -h * 0.18, 0.044), Vector3.ZERO, false)
	_m_box(b, Vector3(w * 0.5, h * 0.06, 0.006), white, Vector3(w * 0.05, h * 0.36, 0.044), Vector3.ZERO, false)
	_m_sphere(b, 0.012, red, Vector3(w * 0.5 - 0.04, -h * 0.5 + 0.028, 0.036))
	_m_box(b, Vector3(w * 0.3, h * 0.28, 0.05), wall_m, Vector3(0.0, 0.0, -0.05))
	_col_box(b, Vector3(w, h, 0.12), Vector3(0.0, 0.0, 0.0))


func _prefab_monitor(b: Breakable, w: float) -> void:
	var h: float = w * 0.58
	var stand_h: float = w * 0.3
	var dark: StandardMaterial3D = _sm(Color(0.1, 0.11, 0.13), 0.5, 0.3)
	var scr: StandardMaterial3D = _sm(Color(0.12, 0.38, 0.66), 0.2, 0.0, 1.1)
	var ui1: StandardMaterial3D = _sm(Color(0.82, 0.92, 1.0), 0.3, 0.0, 0.9)
	var ui2: StandardMaterial3D = _sm(Color(0.95, 0.75, 0.35), 0.3, 0.0, 0.9)
	var ui3: StandardMaterial3D = _sm(Color(0.55, 0.9, 0.8), 0.3, 0.0, 0.9)
	_m_box(b, Vector3(w * 0.42, 0.022, w * 0.3), dark, Vector3(0.0, 0.011, -0.02))
	_m_box(b, Vector3(0.055, stand_h, 0.045), dark, Vector3(0.0, 0.02 + stand_h * 0.5, -0.04))
	var py: float = 0.03 + stand_h + h * 0.5
	_m_box(b, Vector3(w, h, 0.04), dark, Vector3(0.0, py, 0.0))
	_m_box(b, Vector3(w - 0.05, h - 0.055, 0.012), scr, Vector3(0.0, py + 0.005, 0.022), Vector3.ZERO, false)
	_m_box(b, Vector3(w * 0.52, h * 0.56, 0.006), ui1, Vector3(-w * 0.18, py + 0.03, 0.03), Vector3.ZERO, false)
	_m_box(b, Vector3(w * 0.3, h * 0.3, 0.006), ui2, Vector3(w * 0.27, py + h * 0.12, 0.03), Vector3.ZERO, false)
	_m_box(b, Vector3(w * 0.36, h * 0.22, 0.006), ui3, Vector3(w * 0.24, py - h * 0.2, 0.03), Vector3.ZERO, false)
	_m_box(b, Vector3(w - 0.08, 0.025, 0.006), ui1, Vector3(0.0, py - h * 0.5 + 0.035, 0.03), Vector3.ZERO, false)
	_m_sphere(b, 0.008, ui3, Vector3(w * 0.5 - 0.03, py - h * 0.5 + 0.02, 0.024))
	_col_box(b, Vector3(w, h, 0.06), Vector3(0.0, py, 0.005))
	_col_box(b, Vector3(w * 0.45, 0.03 + stand_h, w * 0.32), Vector3(0.0, (0.03 + stand_h) * 0.5, -0.02))


func _prefab_purifier(b: Breakable) -> void:
	var white: StandardMaterial3D = _sm(Color(0.93, 0.95, 0.96), 0.3)
	var panel: StandardMaterial3D = _sm(Color(0.72, 0.84, 0.92), 0.35)
	var dark: StandardMaterial3D = _sm(Color(0.18, 0.19, 0.22), 0.5)
	var cyan: StandardMaterial3D = _sm(Color(0.3, 0.85, 0.95), 0.2, 0.0, 1.8)
	var red: StandardMaterial3D = _sm(Color(0.9, 0.25, 0.2), 0.5)
	var blue: StandardMaterial3D = _sm(Color(0.2, 0.5, 0.92), 0.5)
	var wm: StandardMaterial3D = _sm(Color(0.2, 0.58, 0.95), 0.05, 0.0, 0.5, 0.62)
	var wm2: StandardMaterial3D = _sm(Color(0.35, 0.7, 1.0), 0.05, 0.0, 0.5, 0.68)
	var grate: StandardMaterial3D = _sm(Color(0.6, 0.62, 0.66), 0.5)
	_m_box(b, Vector3(0.4, 1.15, 0.4), white, Vector3(0.0, 0.6, 0.0))
	_m_box(b, Vector3(0.34, 0.36, 0.025), panel, Vector3(0.0, 0.9, 0.2))
	_m_box(b, Vector3(0.22, 0.09, 0.012), cyan, Vector3(0.0, 0.99, 0.216), Vector3.ZERO, false)
	_m_box(b, Vector3(0.07, 0.38, 0.02), wm, Vector3(-0.13, 0.42, 0.2), Vector3.ZERO, false)
	_m_cyl(b, 0.022, 0.022, 0.06, red, Vector3(-0.07, 0.78, 0.235), Vector3(90, 0, 0))
	_m_cyl(b, 0.022, 0.022, 0.06, blue, Vector3(0.07, 0.78, 0.235), Vector3(90, 0, 0))
	_m_box(b, Vector3(0.32, 0.03, 0.14), dark, Vector3(0.0, 0.55, 0.26))
	for k in range(4):
		_m_box(b, Vector3(0.26, 0.008, 0.015), grate, Vector3(0.0, 0.568, 0.225 + 0.022 * float(k)))
	_m_cyl(b, 0.036, 0.03, 0.09, white, Vector3(0.0, 0.615, 0.27))
	_m_cyl(b, 0.085, 0.085, 0.26, wm2, Vector3(0.0, 1.3, 0.0), Vector3.ZERO, false)
	_m_cyl(b, 0.04, 0.05, 0.05, blue, Vector3(0.0, 1.45, 0.0))
	_col_box(b, Vector3(0.42, 1.16, 0.42), Vector3(0.0, 0.58, 0.0))
	_col_box(b, Vector3(0.22, 0.3, 0.22), Vector3(0.0, 1.31, 0.0))


# ---------------------------------------------------------------------------
# Prefabs — office
# ---------------------------------------------------------------------------
func _prefab_copier(b: Breakable) -> void:
	var body_w: StandardMaterial3D = _sm(Color(0.88, 0.89, 0.91), 0.45)
	var body_g: StandardMaterial3D = _sm(Color(0.55, 0.58, 0.62), 0.5)
	var dark: StandardMaterial3D = _sm(Color(0.16, 0.17, 0.2), 0.55)
	var beige: StandardMaterial3D = _sm(Color(0.8, 0.78, 0.72), 0.5)
	var paper_white: StandardMaterial3D = _sm(Color(0.97, 0.97, 0.96), 0.9)
	var screen: StandardMaterial3D = _sm(Color(0.25, 0.75, 0.95), 0.2, 0.0, 1.6)
	var led: StandardMaterial3D = _sm(Color(0.95, 0.25, 0.2), 0.4, 0.0, 1.2)
	_m_box(b, Vector3(1.0, 0.62, 0.64), body_w, Vector3(0.0, 0.36, 0.0))
	for i in range(2):
		var dy: float = 0.17 + 0.2 * float(i)
		_m_box(b, Vector3(0.9, 0.16, 0.03), dark, Vector3(0.0, dy, 0.33))
		_m_box(b, Vector3(0.34, 0.03, 0.035), body_g, Vector3(0.0, dy + 0.02, 0.355))
		_m_box(b, Vector3(0.2, 0.02, 0.01), beige, Vector3(-0.28, dy, 0.347))
	_m_box(b, Vector3(0.16, 0.44, 0.52), body_g, Vector3(-0.43, 0.88, -0.02))
	_m_box(b, Vector3(1.0, 0.09, 0.64), body_w, Vector3(0.04, 1.07, 0.0))
	_m_box(b, Vector3(0.78, 0.07, 0.46), body_g, Vector3(0.04, 1.15, -0.03))
	_m_box(b, Vector3(0.5, 0.03, 0.2), beige, Vector3(0.04, 1.2, -0.1))
	_m_box(b, Vector3(0.72, 0.03, 0.34), body_w, Vector3(0.1, 0.7, 0.38), Vector3(6, 0, 0))
	_m_box(b, Vector3(0.58, 0.012, 0.28), paper_white, Vector3(0.1, 0.727, 0.37), Vector3(6, 0, 0))
	var panel_rot: Vector3 = Vector3(-28, 0, 0)
	_m_box(b, Vector3(0.36, 0.045, 0.24), dark, Vector3(0.3, 1.075, 0.28), panel_rot)
	_m_box(b, Vector3(0.16, 0.02, 0.1), screen, Vector3(0.24, 1.09, 0.295), panel_rot)
	for k in range(3):
		_m_box(b, Vector3(0.035, 0.02, 0.035), body_g, Vector3(0.36 + 0.06 * float(k), 1.09, 0.295), panel_rot)
	_m_box(b, Vector3(0.05, 0.025, 0.05), led, Vector3(0.46, 1.085, 0.27), panel_rot)
	_col_box(b, Vector3(1.0, 1.08, 0.64), Vector3(0.0, 0.54, 0.0))
	_col_box(b, Vector3(0.76, 0.08, 0.36), Vector3(0.1, 0.72, 0.38))


func _prefab_cabinet(b: Breakable) -> void:
	var steel: StandardMaterial3D = _sm(Color(0.62, 0.66, 0.7), 0.4, 0.55)
	var front: StandardMaterial3D = _sm(Color(0.8, 0.83, 0.87), 0.4, 0.4)
	var dark: StandardMaterial3D = _sm(Color(0.27, 0.3, 0.34), 0.5, 0.4)
	var chrome: StandardMaterial3D = _sm(Color(0.85, 0.87, 0.9), 0.2, 0.9)
	var paper: StandardMaterial3D = _sm(Color(0.96, 0.96, 0.94), 0.85)
	var paper2: StandardMaterial3D = _sm(Color(0.93, 0.93, 0.9), 0.85)
	var bcols: Array[Color] = [Color(0.2, 0.4, 0.75), Color(0.78, 0.25, 0.2), Color(0.2, 0.6, 0.35)]
	_m_box(b, Vector3(1.06, 1.92, 0.6), steel, Vector3(0.0, 0.96, 0.0))
	_m_box(b, Vector3(1.1, 0.05, 0.64), dark, Vector3(0.0, 1.945, 0.0))
	for k in range(3):
		var dy: float = 0.36 + 0.61 * float(k)
		_m_box(b, Vector3(0.94, 0.56, 0.03), front, Vector3(0.0, dy, 0.31))
		_m_box(b, Vector3(0.5, 0.035, 0.05), chrome, Vector3(0.0, dy + 0.08, 0.34))
		_m_box(b, Vector3(0.14, 0.06, 0.012), paper, Vector3(-0.3, dy - 0.12, 0.328))
	for k in range(3):
		var bm: StandardMaterial3D = _sm(bcols[k], 0.6)
		_m_box(b, Vector3(0.065, 0.3, 0.24), bm, Vector3(-0.28 + 0.09 * float(k), 2.12, -0.05), Vector3(0, 0, -6.0 + 6.0 * float(k)))
	_m_box(b, Vector3(0.32, 0.05, 0.24), paper, Vector3(0.26, 2.0, 0.02))
	_m_box(b, Vector3(0.3, 0.04, 0.23), paper2, Vector3(0.26, 2.045, 0.02), Vector3(0, 8, 0))
	_col_box(b, Vector3(1.06, 1.94, 0.6), Vector3(0.0, 0.97, 0.0))
	_col_box(b, Vector3(0.62, 0.34, 0.28), Vector3(0.0, 2.12, 0.0))


func _prefab_desk(b: Breakable) -> void:
	var wood: StandardMaterial3D = _sm(Color(0.72, 0.55, 0.36), 0.55)
	var wood_l: StandardMaterial3D = _sm(Color(0.84, 0.83, 0.8), 0.5)
	var front: StandardMaterial3D = _sm(Color(0.92, 0.91, 0.88), 0.5)
	var metal: StandardMaterial3D = _sm(Color(0.35, 0.37, 0.41), 0.5, 0.4)
	var steel: StandardMaterial3D = _sm(Color(0.78, 0.8, 0.84), 0.25, 0.85)
	var dark: StandardMaterial3D = _sm(Color(0.16, 0.17, 0.2), 0.6)
	var white: StandardMaterial3D = _sm(Color(0.96, 0.96, 0.95), 0.7)
	var paper: StandardMaterial3D = _sm(Color(0.97, 0.97, 0.95), 0.9)
	var red: StandardMaterial3D = _sm(Color(0.82, 0.22, 0.18), 0.5)
	var yellow: StandardMaterial3D = _sm(Color(0.95, 0.78, 0.2), 0.45, 0.0, 0.8)
	var keys: StandardMaterial3D = _sm(Color(0.32, 0.34, 0.38), 0.6)
	var bulb: StandardMaterial3D = _sm(Color(1.0, 0.95, 0.75), 0.3, 0.0, 3.0)
	_m_box(b, Vector3(1.7, 0.05, 0.8), wood, Vector3(0.0, 0.755, 0.0))
	_m_box(b, Vector3(0.48, 0.68, 0.72), wood_l, Vector3(0.55, 0.37, 0.0))
	for k in range(3):
		var dy: float = 0.16 + 0.22 * float(k)
		_m_box(b, Vector3(0.42, 0.19, 0.025), front, Vector3(0.55, dy, 0.365))
		_m_box(b, Vector3(0.16, 0.028, 0.035), steel, Vector3(0.55, dy + 0.025, 0.395))
	_m_box(b, Vector3(0.055, 0.72, 0.72), metal, Vector3(-0.8, 0.36, 0.0))
	_m_box(b, Vector3(1.1, 0.4, 0.03), metal, Vector3(-0.25, 0.46, -0.35))
	_m_box(b, Vector3(0.46, 0.024, 0.16), dark, Vector3(-0.08, 0.795, 0.2))
	_m_box(b, Vector3(0.4, 0.01, 0.12), keys, Vector3(-0.08, 0.812, 0.2))
	_m_sphere(b, 0.035, white, Vector3(0.3, 0.8, 0.2), Vector3(1.0, 0.55, 1.4))
	_m_box(b, Vector3(0.3, 0.025, 0.22), dark, Vector3(-0.55, 0.792, -0.14))
	_m_box(b, Vector3(0.26, 0.02, 0.2), paper, Vector3(-0.55, 0.815, -0.14))
	_m_cyl(b, 0.045, 0.04, 0.1, red, Vector3(0.68, 0.83, -0.2))
	_m_torus(b, 0.022, 0.036, red, Vector3(0.735, 0.83, -0.2), Vector3(90, 0, 0))
	_m_cyl(b, 0.07, 0.075, 0.022, dark, Vector3(-0.55, 0.79, -0.27))
	_m_cyl(b, 0.012, 0.012, 0.32, dark, Vector3(-0.55, 0.95, -0.27))
	_m_box(b, Vector3(0.022, 0.022, 0.24), dark, Vector3(-0.55, 1.1, -0.17), Vector3(18, 0, 0))
	_m_cyl(b, 0.035, 0.085, 0.1, yellow, Vector3(-0.55, 1.08, -0.05), Vector3(20, 0, 0))
	_m_sphere(b, 0.03, bulb, Vector3(-0.55, 1.035, -0.04))
	_col_box(b, Vector3(1.7, 0.06, 0.8), Vector3(0.0, 0.755, 0.0))
	_col_box(b, Vector3(0.48, 0.7, 0.72), Vector3(0.55, 0.35, 0.0))
	_col_box(b, Vector3(0.06, 0.72, 0.72), Vector3(-0.8, 0.36, 0.0))
	_col_box(b, Vector3(1.1, 0.42, 0.04), Vector3(-0.25, 0.46, -0.35))


func _prefab_coffee(b: Breakable) -> void:
	var cab: StandardMaterial3D = _sm(Color(0.38, 0.27, 0.19), 0.65)
	var topc: StandardMaterial3D = _sm(Color(0.93, 0.93, 0.92), 0.4)
	var handle: StandardMaterial3D = _sm(Color(0.75, 0.76, 0.78), 0.3, 0.6)
	var silver: StandardMaterial3D = _sm(Color(0.78, 0.8, 0.83), 0.28, 0.85)
	var dark: StandardMaterial3D = _sm(Color(0.12, 0.13, 0.15), 0.5)
	var green: StandardMaterial3D = _sm(Color(0.35, 0.95, 0.55), 0.2, 0.0, 1.8)
	var beans: StandardMaterial3D = _sm(Color(0.35, 0.22, 0.12), 0.7)
	var white: StandardMaterial3D = _sm(Color(0.95, 0.95, 0.94), 0.4)
	_m_box(b, Vector3(0.5, 0.6, 0.45), cab, Vector3(0.0, 0.3, 0.0))
	_m_box(b, Vector3(0.54, 0.035, 0.49), topc, Vector3(0.0, 0.617, 0.0))
	_m_box(b, Vector3(0.4, 0.02, 0.02), handle, Vector3(0.0, 0.32, 0.23))
	_m_box(b, Vector3(0.36, 0.42, 0.36), silver, Vector3(0.0, 0.85, -0.03))
	_m_box(b, Vector3(0.3, 0.17, 0.03), dark, Vector3(0.0, 0.92, 0.155))
	_m_box(b, Vector3(0.13, 0.055, 0.012), green, Vector3(0.0, 0.985, 0.173), Vector3.ZERO, false)
	for k in range(3):
		_m_sphere(b, 0.014, white, Vector3(-0.06 + 0.06 * float(k), 0.88, 0.172))
	_m_cyl(b, 0.014, 0.014, 0.07, silver, Vector3(-0.05, 0.64, 0.15))
	_m_cyl(b, 0.014, 0.014, 0.07, silver, Vector3(0.05, 0.64, 0.15))
	_m_box(b, Vector3(0.32, 0.022, 0.17), dark, Vector3(0.0, 0.635, 0.15))
	_m_cyl(b, 0.042, 0.034, 0.09, white, Vector3(0.0, 0.695, 0.17))
	_m_cyl(b, 0.075, 0.095, 0.11, beans, Vector3(-0.08, 1.115, -0.03))
	_m_cyl(b, 0.08, 0.08, 0.015, dark, Vector3(-0.08, 1.175, -0.03))
	_col_box(b, Vector3(0.52, 0.64, 0.47), Vector3(0.0, 0.32, 0.0))
	_col_box(b, Vector3(0.36, 0.46, 0.36), Vector3(0.0, 0.85, -0.03))


func _prefab_chair(b: Breakable) -> void:
	var dark: StandardMaterial3D = _sm(Color(0.14, 0.15, 0.17), 0.6)
	var chrome: StandardMaterial3D = _sm(Color(0.8, 0.82, 0.86), 0.2, 0.9)
	var fabric: StandardMaterial3D = _sm(Color(0.2, 0.28, 0.42), 0.92)
	var fabric2: StandardMaterial3D = _sm(Color(0.26, 0.36, 0.52), 0.92)
	for i in range(5):
		var a: float = TAU * float(i) / 5.0
		_m_box(b, Vector3(0.055, 0.035, 0.3), dark, Vector3(cos(a) * 0.15, 0.075, sin(a) * 0.15), Vector3(0.0, -rad_to_deg(a) + 90.0, 0.0))
		_m_sphere(b, 0.036, dark, Vector3(cos(a) * 0.29, 0.036, sin(a) * 0.29))
	_m_cyl(b, 0.055, 0.065, 0.08, dark, Vector3(0.0, 0.13, 0.0))
	_m_cyl(b, 0.028, 0.028, 0.32, chrome, Vector3(0.0, 0.31, 0.0))
	_m_cyl(b, 0.06, 0.075, 0.08, dark, Vector3(0.0, 0.43, 0.0))
	_m_box(b, Vector3(0.5, 0.1, 0.48), fabric, Vector3(0.0, 0.53, 0.0))
	_m_box(b, Vector3(0.46, 0.04, 0.44), fabric2, Vector3(0.0, 0.595, 0.0))
	_m_box(b, Vector3(0.06, 0.34, 0.04), dark, Vector3(0.0, 0.66, -0.25), Vector3(-8, 0, 0))
	_m_box(b, Vector3(0.46, 0.52, 0.09), fabric, Vector3(0.0, 0.98, -0.26), Vector3(-8, 0, 0))
	_m_box(b, Vector3(0.4, 0.1, 0.05), fabric2, Vector3(0.0, 1.02, -0.22), Vector3(-8, 0, 0))
	var sides: Array[float] = [-1.0, 1.0]
	for s in sides:
		_m_box(b, Vector3(0.045, 0.24, 0.045), dark, Vector3(s * 0.27, 0.68, -0.02))
		_m_box(b, Vector3(0.075, 0.035, 0.32), dark, Vector3(s * 0.27, 0.82, 0.0))
	_col_box(b, Vector3(0.56, 0.14, 0.5), Vector3(0.0, 0.56, 0.0))
	_col_box(b, Vector3(0.5, 0.56, 0.1), Vector3(0.0, 0.97, -0.25), Vector3(-8, 0, 0))
	_col_box(b, Vector3(0.64, 0.1, 0.64), Vector3(0.0, 0.05, 0.0))
	_col_box(b, Vector3(0.07, 0.3, 0.34), Vector3(-0.27, 0.76, 0.0))
	_col_box(b, Vector3(0.07, 0.3, 0.34), Vector3(0.27, 0.76, 0.0))


func _prefab_bookshelf(b: Breakable) -> void:
	var wood: StandardMaterial3D = _sm(Color(0.55, 0.39, 0.25), 0.62)
	var wood_l: StandardMaterial3D = _sm(Color(0.68, 0.5, 0.33), 0.6)
	var card: StandardMaterial3D = _sm(Color(0.75, 0.65, 0.45), 0.8)
	var bcols: Array[Color] = [Color(0.75, 0.22, 0.2), Color(0.2, 0.42, 0.75), Color(0.25, 0.55, 0.35), Color(0.9, 0.72, 0.2), Color(0.55, 0.3, 0.65), Color(0.88, 0.85, 0.75), Color(0.15, 0.55, 0.6)]
	_m_box(b, Vector3(1.16, 1.86, 0.03), wood, Vector3(0.0, 0.95, -0.165))
	_m_box(b, Vector3(0.05, 1.88, 0.36), wood_l, Vector3(-0.575, 0.94, 0.0))
	_m_box(b, Vector3(0.05, 1.88, 0.36), wood_l, Vector3(0.575, 0.94, 0.0))
	var shelf_ys: Array[float] = [0.08, 0.52, 0.96, 1.4, 1.85]
	for sy in shelf_ys:
		_m_box(b, Vector3(1.1, 0.04, 0.34), wood_l, Vector3(0.0, sy, 0.0))
	for si in range(4):
		var base_y: float = shelf_ys[si] + 0.02
		var x_cursor: float = -0.5
		var bi: int = 0
		while x_cursor < 0.42 and bi < 14:
			if bi % 7 == 5:
				x_cursor += 0.08
				bi += 1
				continue
			var bw: float = 0.045 + 0.02 * float((bi + si) % 3)
			var bh: float = 0.24 + 0.05 * float((bi * 2 + si) % 3)
			var bm: StandardMaterial3D = _sm(bcols[(bi + si * 3) % bcols.size()], 0.7)
			_m_box(b, Vector3(bw, bh, 0.22), bm, Vector3(x_cursor + bw * 0.5, base_y + bh * 0.5, 0.02))
			x_cursor += bw + 0.008
			bi += 1
	_m_box(b, Vector3(0.3, 0.14, 0.24), card, Vector3(-0.32, 1.94, 0.0))
	_col_box(b, Vector3(1.18, 1.88, 0.36), Vector3(0.0, 0.94, 0.0))


func _prefab_whiteboard(b: Breakable) -> void:
	var board: StandardMaterial3D = _sm(Color(0.97, 0.98, 0.99), 0.25)
	var frame: StandardMaterial3D = _sm(Color(0.72, 0.75, 0.79), 0.3, 0.7)
	var metal: StandardMaterial3D = _sm(Color(0.42, 0.44, 0.48), 0.4, 0.6)
	var blue: StandardMaterial3D = _sm(Color(0.15, 0.4, 0.85), 0.5)
	var red: StandardMaterial3D = _sm(Color(0.85, 0.2, 0.18), 0.5)
	var green: StandardMaterial3D = _sm(Color(0.15, 0.6, 0.3), 0.5)
	var black: StandardMaterial3D = _sm(Color(0.12, 0.12, 0.14), 0.5)
	var note: StandardMaterial3D = _sm(Color(0.98, 0.9, 0.55), 0.6)
	_m_box(b, Vector3(1.3, 0.85, 0.04), board, Vector3(0.0, 1.25, 0.0))
	_m_box(b, Vector3(1.36, 0.04, 0.055), frame, Vector3(0.0, 1.69, 0.0))
	_m_box(b, Vector3(1.36, 0.04, 0.055), frame, Vector3(0.0, 0.81, 0.0))
	_m_box(b, Vector3(0.04, 0.86, 0.055), frame, Vector3(-0.66, 1.25, 0.0))
	_m_box(b, Vector3(0.04, 0.86, 0.055), frame, Vector3(0.66, 1.25, 0.0))
	_m_box(b, Vector3(0.5, 0.022, 0.005), blue, Vector3(-0.3, 1.48, 0.024))
	_m_box(b, Vector3(0.36, 0.022, 0.005), black, Vector3(-0.37, 1.4, 0.024))
	_m_box(b, Vector3(0.42, 0.022, 0.005), red, Vector3(-0.34, 1.2, 0.024))
	_m_box(b, Vector3(0.28, 0.022, 0.005), green, Vector3(0.42, 1.5, 0.024))
	_m_box(b, Vector3(0.24, 0.24, 0.005), note, Vector3(0.42, 1.08, 0.022), Vector3(0, 0, 8))
	_m_box(b, Vector3(0.18, 0.04, 0.006), red, Vector3(0.42, 1.1, 0.026), Vector3(0, 0, 8))
	_m_box(b, Vector3(0.92, 0.03, 0.09), metal, Vector3(0.0, 0.785, 0.06))
	_m_cyl(b, 0.012, 0.012, 0.13, blue, Vector3(-0.25, 0.815, 0.06), Vector3(0, 0, 90))
	_m_cyl(b, 0.012, 0.012, 0.13, red, Vector3(-0.08, 0.815, 0.06), Vector3(0, 0, 90))
	_m_cyl(b, 0.012, 0.012, 0.13, black, Vector3(0.09, 0.815, 0.06), Vector3(0, 0, 90))
	_m_box(b, Vector3(0.13, 0.04, 0.05), black, Vector3(0.3, 0.82, 0.06))
	var xs: Array[float] = [-0.63, 0.63]
	for sx in xs:
		_m_cyl(b, 0.02, 0.02, 1.86, metal, Vector3(sx, 0.95, -0.02))
		_m_box(b, Vector3(0.05, 0.04, 0.5), metal, Vector3(sx, 0.055, -0.02))
		_m_sphere(b, 0.032, black, Vector3(sx, 0.032, -0.24))
		_m_sphere(b, 0.032, black, Vector3(sx, 0.032, 0.2))
	_col_box(b, Vector3(1.36, 0.9, 0.06), Vector3(0.0, 1.25, 0.0))
	_col_box(b, Vector3(1.36, 2.0, 0.08), Vector3(0.0, 0.98, -0.02))
	_col_box(b, Vector3(1.36, 0.1, 0.5), Vector3(0.0, 0.05, 0.0))


# ---------------------------------------------------------------------------
# Prefabs — classroom
# ---------------------------------------------------------------------------
func _prefab_blackboard(b: Breakable) -> void:
	var wood: StandardMaterial3D = _sm(Color(0.5, 0.34, 0.2), 0.65)
	var wood_l: StandardMaterial3D = _sm(Color(0.66, 0.48, 0.3), 0.6)
	var board: StandardMaterial3D = _sm(Color(0.11, 0.23, 0.17), 0.95)
	var chalk: StandardMaterial3D = _sm(Color(0.95, 0.96, 0.94), 0.9)
	var yellow: StandardMaterial3D = _sm(Color(0.95, 0.86, 0.4), 0.85)
	var pink: StandardMaterial3D = _sm(Color(0.95, 0.6, 0.68), 0.85)
	var red: StandardMaterial3D = _sm(Color(0.95, 0.8, 0.3), 0.85)
	var note: StandardMaterial3D = _sm(Color(0.98, 0.92, 0.55), 0.85)
	var felt: StandardMaterial3D = _sm(Color(0.3, 0.3, 0.33), 0.95)
	_m_box(b, Vector3(4.0, 1.1, 0.035), board, Vector3(0.0, 0.0, 0.0))
	_m_box(b, Vector3(4.18, 0.075, 0.085), wood, Vector3(0.0, 0.575, 0.0))
	_m_box(b, Vector3(4.18, 0.075, 0.085), wood, Vector3(0.0, -0.575, 0.0))
	_m_box(b, Vector3(0.075, 1.22, 0.085), wood, Vector3(-2.05, 0.0, 0.0))
	_m_box(b, Vector3(0.075, 1.22, 0.085), wood, Vector3(2.05, 0.0, 0.0))
	_m_box(b, Vector3(3.7, 0.045, 0.13), wood_l, Vector3(0.0, -0.63, 0.08))
	for k in range(5):
		var cm: StandardMaterial3D = chalk
		if k == 1:
			cm = yellow
		elif k == 3:
			cm = pink
		_m_cyl(b, 0.012, 0.012, 0.085, cm, Vector3(-1.2 + 0.35 * float(k), -0.6, 0.085), Vector3(0, 0, 90))
	_m_box(b, Vector3(0.16, 0.055, 0.075), wood_l, Vector3(1.25, -0.585, 0.085))
	_m_box(b, Vector3(0.16, 0.02, 0.075), felt, Vector3(1.25, -0.62, 0.085))
	var wy: Array[float] = [0.34, 0.02, -0.3]
	var widths: Array[float] = [0.8, 1.1, 0.6]
	for r in range(3):
		var x_c: float = -1.8
		var seg: int = 0
		while x_c < 1.4 and seg < 7:
			var sw: float = widths[(r + seg) % 3] * 0.6
			_m_box(b, Vector3(sw, 0.026, 0.005), chalk, Vector3(x_c + sw * 0.5, wy[r], 0.022), Vector3.ZERO, false)
			x_c += sw + 0.14
			seg += 1
	_m_box(b, Vector3(0.7, 0.03, 0.005), red, Vector3(-0.8, -0.08, 0.022), Vector3.ZERO, false)
	_m_box(b, Vector3(0.26, 0.3, 0.006), note, Vector3(1.62, 0.3, 0.024), Vector3(0, 0, -4))
	_m_sphere(b, 0.016, _sm(Color(0.85, 0.2, 0.2), 0.4), Vector3(1.62, 0.44, 0.03))
	_col_box(b, Vector3(4.2, 1.3, 0.13), Vector3(0.0, -0.02, 0.03))


func _prefab_lockers(b: Breakable) -> void:
	var body: StandardMaterial3D = _sm(Color(0.55, 0.65, 0.72), 0.5, 0.35)
	var door: StandardMaterial3D = _sm(Color(0.72, 0.82, 0.88), 0.45, 0.3)
	var dark: StandardMaterial3D = _sm(Color(0.2, 0.23, 0.27), 0.6)
	var chrome: StandardMaterial3D = _sm(Color(0.82, 0.84, 0.88), 0.25, 0.85)
	var white: StandardMaterial3D = _sm(Color(0.96, 0.96, 0.95), 0.7)
	var card: StandardMaterial3D = _sm(Color(0.72, 0.6, 0.42), 0.85)
	var card2: StandardMaterial3D = _sm(Color(0.82, 0.82, 0.78), 0.9)
	_m_box(b, Vector3(1.76, 1.9, 0.46), body, Vector3(0.0, 0.97, 0.0))
	_m_box(b, Vector3(1.8, 0.05, 0.5), dark, Vector3(0.0, 1.945, 0.0))
	for i in range(5):
		var dx: float = -0.68 + 0.34 * float(i)
		_m_box(b, Vector3(0.32, 1.8, 0.025), door, Vector3(dx, 0.97, 0.24))
		for k in range(3):
			_m_box(b, Vector3(0.2, 0.014, 0.01), dark, Vector3(dx, 1.52 + 0.05 * float(k), 0.256))
		_m_box(b, Vector3(0.028, 0.14, 0.04), chrome, Vector3(dx + 0.115, 0.98, 0.27))
		_m_sphere(b, 0.015, chrome, Vector3(dx + 0.115, 1.1, 0.26))
		_m_box(b, Vector3(0.08, 0.05, 0.008), white, Vector3(dx, 1.28, 0.256))
	_m_box(b, Vector3(0.42, 0.2, 0.36), card, Vector3(-0.4, 2.07, 0.0))
	_m_box(b, Vector3(0.36, 0.16, 0.32), card2, Vector3(0.25, 2.05, 0.0))
	_m_box(b, Vector3(0.26, 0.006, 0.3), white, Vector3(0.25, 2.132, 0.0), Vector3.ZERO, false)
	_col_box(b, Vector3(1.78, 1.92, 0.5), Vector3(0.0, 0.96, 0.0))
	_col_box(b, Vector3(0.86, 0.24, 0.38), Vector3(-0.08, 2.06, 0.0))


func _prefab_student_desk(b: Breakable) -> void:
	var wood: StandardMaterial3D = _sm(Color(0.78, 0.62, 0.42), 0.55)
	var wood_d: StandardMaterial3D = _sm(Color(0.62, 0.48, 0.32), 0.6)
	var metal: StandardMaterial3D = _sm(Color(0.5, 0.52, 0.56), 0.45, 0.5)
	var blue: StandardMaterial3D = _sm(Color(0.22, 0.42, 0.72), 0.65)
	var white: StandardMaterial3D = _sm(Color(0.96, 0.96, 0.94), 0.85)
	var yellow: StandardMaterial3D = _sm(Color(0.95, 0.78, 0.22), 0.6)
	_m_box(b, Vector3(0.7, 0.04, 0.5), wood, Vector3(0.0, 0.7, 0.14))
	_m_box(b, Vector3(0.62, 0.03, 0.36), wood_d, Vector3(0.0, 0.52, 0.14))
	var lx: Array[float] = [-0.31, 0.31]
	var lz: Array[float] = [-0.07, 0.35]
	for x0 in lx:
		for z0 in lz:
			_m_box(b, Vector3(0.04, 0.68, 0.04), metal, Vector3(x0, 0.34, z0))
	_m_box(b, Vector3(0.62, 0.03, 0.03), metal, Vector3(0.0, 0.16, 0.35))
	_m_box(b, Vector3(0.24, 0.035, 0.31), blue, Vector3(0.05, 0.738, 0.1), Vector3(0, 12, 0))
	_m_box(b, Vector3(0.22, 0.02, 0.29), white, Vector3(0.055, 0.762, 0.1), Vector3(0, 12, 0))
	_m_cyl(b, 0.008, 0.008, 0.16, yellow, Vector3(-0.17, 0.728, 0.22), Vector3(0, 35, 90))
	_m_box(b, Vector3(0.4, 0.04, 0.38), wood, Vector3(0.0, 0.44, -0.36))
	_m_box(b, Vector3(0.4, 0.3, 0.035), wood_d, Vector3(0.0, 0.72, -0.56), Vector3(-6, 0, 0))
	_m_box(b, Vector3(0.04, 0.34, 0.03), metal, Vector3(-0.17, 0.56, -0.55))
	_m_box(b, Vector3(0.04, 0.34, 0.03), metal, Vector3(0.17, 0.56, -0.55))
	var cz: Array[float] = [-0.2, -0.52]
	for x1 in lx:
		for z1 in cz:
			_m_box(b, Vector3(0.035, 0.42, 0.035), metal, Vector3(x1 * 0.62, 0.21, z1))
	_col_box(b, Vector3(0.72, 0.06, 0.52), Vector3(0.0, 0.69, 0.14))
	_col_box(b, Vector3(0.66, 0.6, 0.42), Vector3(0.0, 0.3, 0.14))
	_col_box(b, Vector3(0.42, 0.06, 0.4), Vector3(0.0, 0.44, -0.36))
	_col_box(b, Vector3(0.42, 0.36, 0.06), Vector3(0.0, 0.7, -0.56))
	_col_box(b, Vector3(0.4, 0.22, 0.36), Vector3(0.0, 0.11, -0.36))


func _prefab_fan(b: Breakable) -> void:
	var white: StandardMaterial3D = _sm(Color(0.93, 0.95, 0.97), 0.4)
	var blue: StandardMaterial3D = _sm(Color(0.2, 0.45, 0.82), 0.45)
	var blade_m: StandardMaterial3D = _sm(Color(0.45, 0.72, 0.95), 0.2, 0.0, 0.0, 0.72)
	var dark: StandardMaterial3D = _sm(Color(0.2, 0.21, 0.24), 0.5)
	var grill: StandardMaterial3D = _sm(Color(0.95, 0.96, 0.98), 0.3, 0.0, 0.0, 0.28)
	_m_cyl(b, 0.24, 0.26, 0.06, white, Vector3(0.0, 0.03, 0.0))
	_m_cyl(b, 0.06, 0.06, 0.03, blue, Vector3(0.0, 0.075, 0.0))
	_m_cyl(b, 0.024, 0.026, 0.86, white, Vector3(0.0, 0.5, 0.0))
	for k in range(3):
		_m_sphere(b, 0.022, blue if k == 1 else dark, Vector3(-0.05 + 0.05 * float(k), 0.88, 0.035))
	_m_cyl(b, 0.085, 0.085, 0.16, white, Vector3(0.0, 1.0, -0.02), Vector3(90, 0, 0))
	_m_cyl(b, 0.095, 0.095, 0.025, blue, Vector3(0.0, 1.0, 0.065), Vector3(90, 0, 0))
	var blades: Node3D = Node3D.new()
	blades.name = "FanBlades"
	blades.position = Vector3(0.0, 1.0, 0.11)
	b.add_child(blades)
	for k in range(3):
		var a: float = TAU * float(k) / 3.0
		_m_box(blades, Vector3(0.085, 0.22, 0.012), blade_m, Vector3(sin(a) * 0.1, cos(a) * 0.1, 0.0), Vector3(0, 0, -rad_to_deg(a)), false)
	_m_sphere(blades, 0.045, blue, Vector3(0.0, 0.0, 0.01))
	spinner_nodes.append({"node": blades, "speed": -9.0})
	_m_torus(b, 0.235, 0.275, white, Vector3(0.0, 1.0, 0.14), Vector3(90, 0, 0))
	_m_torus(b, 0.14, 0.165, white, Vector3(0.0, 1.0, 0.155), Vector3(90, 0, 0))
	_m_cyl(b, 0.26, 0.26, 0.012, grill, Vector3(0.0, 1.0, 0.145), Vector3(90, 0, 0), false)
	_m_sphere(b, 0.035, blue, Vector3(0.0, 1.0, 0.165))
	_col_box(b, Vector3(0.46, 0.1, 0.46), Vector3(0.0, 0.05, 0.0))
	_col_box(b, Vector3(0.1, 0.9, 0.1), Vector3(0.0, 0.5, 0.0))
	_col_box(b, Vector3(0.56, 0.56, 0.26), Vector3(0.0, 1.0, 0.08))


func _prefab_teacher_desk(b: Breakable) -> void:
	var wood: StandardMaterial3D = _sm(Color(0.5, 0.34, 0.22), 0.62)
	var wood_l: StandardMaterial3D = _sm(Color(0.72, 0.55, 0.36), 0.55)
	var wood_m: StandardMaterial3D = _sm(Color(0.6, 0.44, 0.28), 0.6)
	var white: StandardMaterial3D = _sm(Color(0.96, 0.96, 0.94), 0.85)
	var red: StandardMaterial3D = _sm(Color(0.78, 0.22, 0.2), 0.6)
	var blue: StandardMaterial3D = _sm(Color(0.2, 0.42, 0.75), 0.6)
	var green: StandardMaterial3D = _sm(Color(0.2, 0.56, 0.36), 0.6)
	var yellow: StandardMaterial3D = _sm(Color(0.95, 0.78, 0.2), 0.5)
	var ocean: StandardMaterial3D = _sm(Color(0.2, 0.5, 0.85), 0.4)
	var land: StandardMaterial3D = _sm(Color(0.3, 0.62, 0.3), 0.7)
	var dark: StandardMaterial3D = _sm(Color(0.18, 0.2, 0.24), 0.5, 0.4)
	_m_box(b, Vector3(1.25, 0.85, 0.62), wood, Vector3(0.0, 0.48, 0.0))
	_m_box(b, Vector3(1.4, 0.06, 0.76), wood_l, Vector3(0.0, 0.94, 0.0))
	_m_box(b, Vector3(1.0, 0.55, 0.02), wood_m, Vector3(0.0, 0.48, 0.32))
	var bcol: Array[StandardMaterial3D] = [red, blue, green]
	for k in range(3):
		_m_box(b, Vector3(0.3, 0.048, 0.21), bcol[k], Vector3(-0.36, 0.995 + 0.048 * float(k), 0.05), Vector3(0, -8.0 + 8.0 * float(k), 0))
	_m_cyl(b, 0.08, 0.09, 0.025, dark, Vector3(0.42, 0.985, -0.06))
	_m_cyl(b, 0.018, 0.018, 0.1, dark, Vector3(0.42, 1.04, -0.06))
	_m_sphere(b, 0.115, ocean, Vector3(0.42, 1.17, -0.06))
	_m_sphere(b, 0.06, land, Vector3(0.45, 1.19, -0.02), Vector3(1.0, 0.8, 0.5), Vector3(0, 20, 20))
	_m_sphere(b, 0.05, land, Vector3(0.37, 1.16, -0.1), Vector3(1.0, 0.9, 0.5), Vector3(0, -30, 0))
	_m_sphere(b, 0.04, land, Vector3(0.44, 1.13, -0.12), Vector3(1.0, 0.6, 0.6))
	_m_torus(b, 0.12, 0.13, dark, Vector3(0.42, 1.17, -0.06), Vector3(0, 0, 23))
	_m_cyl(b, 0.05, 0.045, 0.11, yellow, Vector3(0.06, 1.025, 0.22))
	_m_cyl(b, 0.008, 0.008, 0.16, red, Vector3(0.03, 1.1, 0.22), Vector3(0, 0, 12))
	_m_cyl(b, 0.008, 0.008, 0.16, blue, Vector3(0.085, 1.1, 0.21), Vector3(10, 0, -10))
	_m_cyl(b, 0.008, 0.008, 0.16, green, Vector3(0.06, 1.1, 0.23))
	_m_box(b, Vector3(0.26, 0.03, 0.34), white, Vector3(0.32, 0.985, 0.22), Vector3(0, -12, 0))
	_col_box(b, Vector3(1.3, 0.92, 0.64), Vector3(0.0, 0.47, 0.0))
	_col_box(b, Vector3(1.4, 0.08, 0.76), Vector3(0.0, 0.94, 0.0))


# ---------------------------------------------------------------------------
# Prefabs — hospital
# ---------------------------------------------------------------------------
func _prefab_reception(b: Breakable) -> void:
	var white: StandardMaterial3D = _sm(Color(0.93, 0.94, 0.93), 0.5)
	var mint: StandardMaterial3D = _sm(Color(0.58, 0.82, 0.78), 0.5)
	var top: StandardMaterial3D = _sm(Color(0.76, 0.62, 0.44), 0.45)
	var dark: StandardMaterial3D = _sm(Color(0.2, 0.22, 0.25), 0.5)
	var steel: StandardMaterial3D = _sm(Color(0.75, 0.78, 0.82), 0.25, 0.85)
	var gm: StandardMaterial3D = _glass_mat(Color(0.8, 0.95, 1.0), 0.2)
	var paper: StandardMaterial3D = _sm(Color(0.97, 0.97, 0.95), 0.9)
	var paper2: StandardMaterial3D = _sm(Color(0.95, 0.95, 0.92), 0.9)
	var blue: StandardMaterial3D = _sm(Color(0.45, 0.65, 0.9), 0.5)
	var sign_m: StandardMaterial3D = _sm(Color(0.95, 0.97, 1.0), 0.4, 0.0, 0.6)
	var s_blue: StandardMaterial3D = _sm(Color(0.2, 0.5, 0.8), 0.5)
	var s_gray: StandardMaterial3D = _sm(Color(0.3, 0.3, 0.34), 0.5)
	var keys: StandardMaterial3D = _sm(Color(0.32, 0.34, 0.38), 0.6)
	_m_box(b, Vector3(2.95, 0.98, 0.66), white, Vector3(0.0, 0.5, 0.0))
	_m_box(b, Vector3(2.7, 0.1, 0.05), dark, Vector3(0.0, 0.05, 0.32))
	_m_box(b, Vector3(2.75, 0.5, 0.025), mint, Vector3(0.0, 0.6, 0.325))
	_m_box(b, Vector3(3.05, 0.07, 0.76), top, Vector3(0.0, 1.03, 0.02))
	var px: Array[float] = [-0.75, 0.75]
	for x0 in px:
		_m_box(b, Vector3(1.1, 0.52, 0.018), gm, Vector3(x0, 1.36, -0.06), Vector3.ZERO, false)
	var posts: Array[float] = [-1.36, -0.18, 0.18, 1.36]
	for x1 in posts:
		_m_box(b, Vector3(0.035, 0.62, 0.035), steel, Vector3(x1, 1.36, -0.06))
	_m_box(b, Vector3(2.75, 0.035, 0.04), steel, Vector3(0.0, 1.66, -0.06))
	_m_box(b, Vector3(0.42, 0.025, 0.15), dark, Vector3(0.0, 1.078, 0.18))
	_m_box(b, Vector3(0.36, 0.01, 0.115), keys, Vector3(0.0, 1.094, 0.18))
	_m_box(b, Vector3(0.17, 0.05, 0.2), dark, Vector3(-0.48, 1.09, 0.02))
	_m_capsule(b, 0.026, 0.17, dark, Vector3(-0.48, 1.125, 0.02), Vector3(0, 0, 90))
	_m_box(b, Vector3(0.3, 0.02, 0.22), paper, Vector3(-1.12, 1.08, 0.12), Vector3(0, 8, 0))
	_m_box(b, Vector3(0.28, 0.015, 0.2), paper2, Vector3(-1.1, 1.098, 0.12), Vector3(0, -4, 0))
	_m_box(b, Vector3(0.24, 0.17, 0.02), sign_m, Vector3(0.62, 1.15, 0.2), Vector3(-12, 0, 0))
	_m_box(b, Vector3(0.2, 0.025, 0.01), s_blue, Vector3(0.62, 1.185, 0.212), Vector3(-12, 0, 0))
	_m_box(b, Vector3(0.15, 0.02, 0.01), s_gray, Vector3(0.62, 1.14, 0.222), Vector3(-12, 0, 0))
	_m_cyl(b, 0.045, 0.04, 0.1, blue, Vector3(1.2, 1.115, 0.12))
	_m_cyl(b, 0.008, 0.008, 0.14, dark, Vector3(1.2, 1.2, 0.12), Vector3(0, 0, 10))
	_m_sphere(b, 0.035, steel, Vector3(-0.15, 1.085, 0.3), Vector3(1.0, 0.6, 1.0))
	_col_box(b, Vector3(3.05, 1.07, 0.76), Vector3(0.0, 0.535, 0.02))
	_col_box(b, Vector3(2.75, 0.6, 0.06), Vector3(0.0, 1.36, -0.06))


func _prefab_aquarium(b: Breakable) -> void:
	var cab: StandardMaterial3D = _sm(Color(0.16, 0.2, 0.27), 0.6)
	var cab_d: StandardMaterial3D = _sm(Color(0.26, 0.34, 0.44), 0.55)
	var steel: StandardMaterial3D = _sm(Color(0.78, 0.8, 0.84), 0.25, 0.85)
	var gm: StandardMaterial3D = _glass_mat(Color(0.72, 0.92, 1.0), 0.2)
	var wm: StandardMaterial3D = _water_mat(0.32)
	var top_m: StandardMaterial3D = _sm(Color(0.1, 0.12, 0.16), 0.5)
	var cyan_m: StandardMaterial3D = _sm(Color(0.55, 0.92, 1.0), 0.3, 0.0, 2.4)
	var sand: StandardMaterial3D = _sm(Color(0.86, 0.78, 0.58), 0.95)
	var rock: StandardMaterial3D = _sm(Color(0.45, 0.47, 0.5), 0.9)
	var rock2: StandardMaterial3D = _sm(Color(0.33, 0.35, 0.38), 0.9)
	var plant: StandardMaterial3D = _sm(Color(0.2, 0.58, 0.32), 0.85)
	var plant2: StandardMaterial3D = _sm(Color(0.3, 0.7, 0.42), 0.85)
	var chest: StandardMaterial3D = _sm(Color(0.5, 0.33, 0.18), 0.7)
	var gold: StandardMaterial3D = _sm(Color(0.95, 0.78, 0.25), 0.35, 0.8, 0.4)
	var bubble: StandardMaterial3D = _sm(Color(0.85, 0.95, 1.0), 0.05, 0.0, 0.3, 0.55)
	var surf_m: StandardMaterial3D = _sm(Color(0.6, 0.88, 1.0), 0.05, 0.0, 0.5, 0.5)
	var fish_o: StandardMaterial3D = _sm(Color(1.0, 0.52, 0.12), 0.5, 0.0, 0.4)
	var fish_y: StandardMaterial3D = _sm(Color(1.0, 0.85, 0.2), 0.5, 0.0, 0.4)
	var fish_b: StandardMaterial3D = _sm(Color(0.3, 0.62, 1.0), 0.5, 0.0, 0.4)
	var eye: StandardMaterial3D = _sm(Color(0.05, 0.05, 0.06), 0.3)
	_m_box(b, Vector3(2.36, 0.82, 0.72), cab, Vector3(0.0, 0.42, 0.0))
	var dxs: Array[float] = [-0.61, 0.61]
	for sx in dxs:
		_m_box(b, Vector3(1.14, 0.68, 0.03), cab_d, Vector3(sx, 0.42, 0.365))
		_m_box(b, Vector3(0.035, 0.22, 0.04), steel, Vector3(sx + (0.06 if sx < 0.0 else -0.06), 0.44, 0.39))
	_m_box(b, Vector3(2.46, 0.05, 0.8), top_m, Vector3(0.0, 0.855, 0.0))
	_m_box(b, Vector3(2.3, 0.04, 0.66), gm, Vector3(0.0, 0.9, 0.0), Vector3.ZERO, false)
	_m_box(b, Vector3(2.3, 1.14, 0.02), gm, Vector3(0.0, 1.48, 0.33), Vector3.ZERO, false)
	_m_box(b, Vector3(2.3, 1.14, 0.02), gm, Vector3(0.0, 1.48, -0.33), Vector3.ZERO, false)
	_m_box(b, Vector3(0.02, 1.14, 0.66), gm, Vector3(-1.15, 1.48, 0.0), Vector3.ZERO, false)
	_m_box(b, Vector3(0.02, 1.14, 0.66), gm, Vector3(1.15, 1.48, 0.0), Vector3.ZERO, false)
	_m_box(b, Vector3(2.22, 0.97, 0.6), wm, Vector3(0.0, 1.42, 0.0), Vector3.ZERO, false)
	_m_box(b, Vector3(2.22, 0.02, 0.6), surf_m, Vector3(0.0, 1.91, 0.0), Vector3.ZERO, false)
	_m_box(b, Vector3(2.36, 0.055, 0.72), top_m, Vector3(0.0, 2.075, 0.0))
	_m_box(b, Vector3(2.0, 0.025, 0.1), cyan_m, Vector3(0.0, 2.03, 0.0), Vector3.ZERO, false)
	_m_box(b, Vector3(2.2, 0.05, 0.58), sand, Vector3(0.0, 0.945, 0.0))
	_m_sphere(b, 0.14, rock, Vector3(-0.7, 1.03, 0.05), Vector3(1.3, 0.85, 1.0))
	_m_sphere(b, 0.11, rock2, Vector3(-0.45, 1.01, -0.08), Vector3(1.2, 0.8, 1.0))
	_m_sphere(b, 0.12, rock, Vector3(0.55, 1.02, -0.05), Vector3(1.4, 0.8, 1.0))
	for k in range(5):
		_m_sphere(b, 0.11, plant if k % 2 == 0 else plant2, Vector3(-0.95 + 0.08 * float(k), 1.18 + 0.06 * float(k % 2), -0.2 + 0.05 * float(k)), Vector3(0.35, 1.7, 0.35), Vector3(0, 0, -12.0 + 8.0 * float(k)))
	for k in range(4):
		_m_sphere(b, 0.1, plant2 if k % 2 == 0 else plant, Vector3(0.86 + 0.07 * float(k), 1.14 + 0.05 * float(k % 2), 0.18 - 0.04 * float(k)), Vector3(0.35, 1.5, 0.35), Vector3(0, 0, 10.0 - 6.0 * float(k)))
	_m_box(b, Vector3(0.3, 0.18, 0.2), chest, Vector3(0.1, 1.03, 0.12))
	_m_box(b, Vector3(0.32, 0.05, 0.22), chest, Vector3(0.1, 1.135, 0.12))
	_m_box(b, Vector3(0.08, 0.09, 0.03), gold, Vector3(0.1, 1.04, 0.225))
	var bub_pos: Array[Vector3] = [Vector3(-0.5, 1.2, 0.2), Vector3(-0.42, 1.45, 0.18), Vector3(-0.36, 1.7, 0.15), Vector3(-0.52, 1.82, 0.12), Vector3(0.35, 1.3, 0.22), Vector3(0.42, 1.58, 0.2), Vector3(0.36, 1.84, 0.16), Vector3(0.9, 1.32, -0.1), Vector3(0.94, 1.66, -0.12)]
	for bp in bub_pos:
		_m_sphere(b, 0.025, bubble, bp, Vector3.ONE, Vector3.ZERO, false)
	var fcols: Array[StandardMaterial3D] = [fish_o, fish_o, fish_y, fish_b, fish_o, fish_y]
	var fpos: Array[Vector3] = [Vector3(-0.35, 1.5, 0.1), Vector3(0.3, 1.72, -0.05), Vector3(0.6, 1.28, 0.12), Vector3(-0.1, 1.18, -0.12), Vector3(0.72, 1.6, 0.02), Vector3(-0.75, 1.82, -0.08)]
	for i in range(fpos.size()):
		var fn: Node3D = Node3D.new()
		fn.name = "Fish%d" % i
		fn.position = fpos[i]
		b.add_child(fn)
		_m_sphere(fn, 0.085, fcols[i], Vector3.ZERO, Vector3(1.7, 0.95, 0.5), Vector3.ZERO, false)
		_m_cyl(fn, 0.005, 0.065, 0.11, fcols[i], Vector3(-0.16, 0.0, 0.0), Vector3(0, 0, -90), false)
		_m_sphere(fn, 0.018, eye, Vector3(0.1, 0.02, 0.035), Vector3.ONE, Vector3.ZERO, false)
		fish_nodes.append(fn)
		fish_base.append(fpos[i])
		fish_phase.append(float(i) * 1.7)
	_col_box(b, Vector3(2.4, 0.86, 0.75), Vector3(0.0, 0.43, 0.0))
	_col_box(b, Vector3(2.32, 1.2, 0.68), Vector3(0.0, 1.48, 0.0))


func _prefab_med_cabinet(b: Breakable) -> void:
	var white: StandardMaterial3D = _sm(Color(0.93, 0.95, 0.95), 0.45)
	var back: StandardMaterial3D = _sm(Color(0.84, 0.9, 0.92), 0.6)
	var green: StandardMaterial3D = _sm(Color(0.2, 0.7, 0.4), 0.5, 0.0, 0.5)
	var gm: StandardMaterial3D = _glass_mat(Color(0.8, 0.95, 1.0), 0.2)
	var steel: StandardMaterial3D = _sm(Color(0.78, 0.8, 0.84), 0.25, 0.85)
	var cols: Array[Color] = [Color(0.95, 0.55, 0.2), Color(0.95, 0.95, 0.95), Color(0.3, 0.6, 0.95), Color(0.88, 0.3, 0.3), Color(0.3, 0.78, 0.45), Color(0.95, 0.82, 0.25)]
	_m_box(b, Vector3(1.1, 1.8, 0.38), white, Vector3(0.0, 0.92, 0.0))
	_m_box(b, Vector3(1.04, 1.66, 0.02), back, Vector3(0.0, 0.92, -0.16))
	for k in range(4):
		_m_box(b, Vector3(1.04, 0.025, 0.32), white, Vector3(0.0, 0.36 + 0.42 * float(k), -0.02))
	for row in range(3):
		for c in range(6):
			var bm: StandardMaterial3D = _sm(cols[(row * 2 + c) % cols.size()], 0.4)
			var bx: float = -0.42 + 0.168 * float(c)
			var by: float = 0.41 + 0.42 * float(row)
			_m_cyl(b, 0.036, 0.036, 0.11, bm, Vector3(bx, by + 0.055, 0.02))
			_m_cyl(b, 0.026, 0.026, 0.03, white, Vector3(bx, by + 0.125, 0.02))
	_m_box(b, Vector3(0.5, 1.56, 0.016), gm, Vector3(-0.26, 0.92, 0.19), Vector3.ZERO, false)
	_m_box(b, Vector3(0.5, 1.56, 0.016), gm, Vector3(0.26, 0.92, 0.19), Vector3.ZERO, false)
	_m_box(b, Vector3(0.02, 1.6, 0.03), white, Vector3(0.0, 0.92, 0.2))
	_m_box(b, Vector3(0.035, 0.24, 0.035), steel, Vector3(-0.045, 0.96, 0.225))
	_m_box(b, Vector3(0.035, 0.24, 0.035), steel, Vector3(0.045, 0.96, 0.225))
	_m_box(b, Vector3(0.42, 0.36, 0.05), white, Vector3(0.0, 2.02, 0.0))
	_m_box(b, Vector3(0.24, 0.07, 0.012), green, Vector3(0.0, 2.02, 0.03), Vector3.ZERO, false)
	_m_box(b, Vector3(0.07, 0.24, 0.012), green, Vector3(0.0, 2.02, 0.03), Vector3.ZERO, false)
	_col_box(b, Vector3(1.1, 1.8, 0.4), Vector3(0.0, 0.9, 0.0))
	_col_box(b, Vector3(0.44, 0.36, 0.09), Vector3(0.0, 2.02, 0.0))


func _prefab_bench(b: Breakable) -> void:
	var mint: StandardMaterial3D = _sm(Color(0.56, 0.82, 0.76), 0.55)
	var mint_d: StandardMaterial3D = _sm(Color(0.44, 0.72, 0.66), 0.55)
	var steel: StandardMaterial3D = _sm(Color(0.6, 0.63, 0.68), 0.35, 0.8)
	var dark: StandardMaterial3D = _sm(Color(0.24, 0.26, 0.3), 0.5, 0.5)
	var xs: Array[float] = [-0.62, 0.0, 0.62]
	for sx in xs:
		_m_box(b, Vector3(0.56, 0.08, 0.5), mint, Vector3(sx, 0.46, 0.02))
		_m_box(b, Vector3(0.54, 0.03, 0.46), mint_d, Vector3(sx, 0.512, 0.02))
		_m_box(b, Vector3(0.56, 0.42, 0.07), mint, Vector3(sx, 0.7, -0.22), Vector3(-8, 0, 0))
	_m_box(b, Vector3(1.86, 0.09, 0.56), dark, Vector3(0.0, 0.3, 0.0))
	_m_box(b, Vector3(1.88, 0.06, 0.6), steel, Vector3(0.0, 0.375, 0.0))
	var px: Array[float] = [-0.93, -0.31, 0.31, 0.93]
	for sx in px:
		_m_box(b, Vector3(0.055, 0.34, 0.56), steel, Vector3(sx, 0.16, -0.02))
		_m_box(b, Vector3(0.06, 0.055, 0.5), steel, Vector3(sx, 0.64, 0.02))
		_m_box(b, Vector3(0.06, 0.18, 0.055), steel, Vector3(sx, 0.56, 0.2))
		_m_box(b, Vector3(0.08, 0.05, 0.08), dark, Vector3(sx, 0.025, 0.18))
		_m_box(b, Vector3(0.08, 0.05, 0.08), dark, Vector3(sx, 0.025, -0.22))
	_m_box(b, Vector3(1.84, 0.04, 0.04), steel, Vector3(0.0, 0.48, -0.3))
	_col_box(b, Vector3(1.88, 0.13, 0.55), Vector3(0.0, 0.47, 0.02))
	_col_box(b, Vector3(1.88, 0.46, 0.1), Vector3(0.0, 0.7, -0.22), Vector3(-8, 0, 0))
	_col_box(b, Vector3(1.92, 0.42, 0.6), Vector3(0.0, 0.21, -0.02))


# ---------------------------------------------------------------------------
# Main loop
# ---------------------------------------------------------------------------
func _process(delta: float) -> void:
	game_time += delta
	if cooldown > 0.0:
		cooldown = maxf(0.0, cooldown - delta)
	if shake_amt > 0.0:
		shake_amt = maxf(0.0, shake_amt - delta * 1.9)

	# delayed melee impact
	if pending_hit >= 0.0:
		pending_hit -= delta
		if pending_hit <= 0.0:
			pending_hit = -1.0
			_perform_melee(pending_weapon)

	# bomb fuses
	for i in range(bombs.size() - 1, -1, -1):
		var bd: Dictionary = bombs[i]
		var bt: float = float(bd.get("t", 0.0)) - delta
		bd["t"] = bt
		var bb: RigidBody3D = bd.get("body") as RigidBody3D
		if not is_instance_valid(bb):
			bombs.remove_at(i)
			continue
		if bt <= 0.0:
			var ep: Vector3 = bb.global_position
			bombs.remove_at(i)
			bb.queue_free()
			_explode(ep)
		else:
			var pulse: float = 1.0 + 0.14 * absf(sin(game_time * 24.0))
			bb.scale = Vector3(pulse, pulse, pulse)

	# transient fx cleanup
	for i in range(fx_nodes.size() - 1, -1, -1):
		var fd: Dictionary = fx_nodes[i]
		var ft: float = float(fd.get("t", 0.0)) - delta
		fd["t"] = ft
		if ft <= 0.0:
			var fn_any: Variant = fd.get("node")
			if fn_any != null and is_instance_valid(fn_any) and fn_any is Node:
				(fn_any as Node).queue_free()
			fx_nodes.remove_at(i)

	# item hit flash / damage soot overlay
	for b in breakables:
		if not is_instance_valid(b) or b.broken:
			continue
		if b.flash_t > 0.0:
			b.flash_t = maxf(0.0, b.flash_t - delta)
			if b.overlay_mat != null:
				if b.flash_t > 0.0:
					b.overlay_mat.albedo_color = Color(1.0, 0.93, 0.78, 0.72 * (b.flash_t / 0.14))
				else:
					b.overlay_mat.albedo_color = Color(0.08, 0.055, 0.045, b.dmg_t * 0.45)

	# fish swimming & spinning fans
	for i in range(fish_nodes.size()):
		var f: Node3D = fish_nodes[i]
		if is_instance_valid(f):
			var fb: Vector3 = fish_base[i]
			var ph: float = fish_phase[i]
			var sway: float = sin(game_time * 0.9 + ph)
			f.position = fb + Vector3(sway * 0.26, sin(game_time * 2.3 + ph * 2.0) * 0.035, cos(game_time * 0.7 + ph) * 0.07)
			f.rotation.y = 0.0 if cos(game_time * 0.9 + ph) > 0.0 else PI
	for sp in spinner_nodes:
		var sn_any: Variant = sp.get("node")
		var spd: float = float(sp.get("speed", 0.0))
		if sn_any != null and is_instance_valid(sn_any) and sn_any is Node3D:
			var sn: Node3D = sn_any as Node3D
			sn.rotate_object_local(Vector3(0, 0, 1), delta * spd)

	_update_camera(delta)
	_update_aim()

	# drill: continuous while held
	var holding: bool = fire_held or Input.is_key_pressed(KEY_SPACE) or Input.is_key_pressed(KEY_F)
	if current_weapon == 3 and holding and not receipt_shown:
		drill_tick -= delta
		if drill_tick <= 0.0:
			drill_tick = 0.055
			_drill_strike()
	elif drilling:
		drilling = false
		if spark_fx != null:
			spark_fx.emitting = false
		if drill_audio != null and drill_audio.playing:
			drill_audio.stop()

	_update_weapon_pose(delta)
	_update_hud()

	if receipt_delay > 0.0:
		receipt_delay -= delta
		if receipt_delay <= 0.0:
			receipt_delay = -1.0
			if not receipt_shown:
				_show_receipt()


func _physics_process(delta: float) -> void:
	if player == null:
		return
	var ix: float = joy_vec.x
	var iy: float = joy_vec.y
	if absf(ix) < 0.06 and absf(iy) < 0.06:
		var kx: float = 0.0
		var ky: float = 0.0
		if Input.is_key_pressed(KEY_A) or Input.is_key_pressed(KEY_LEFT):
			kx -= 1.0
		if Input.is_key_pressed(KEY_D) or Input.is_key_pressed(KEY_RIGHT):
			kx += 1.0
		if Input.is_key_pressed(KEY_W) or Input.is_key_pressed(KEY_UP):
			ky -= 1.0
		if Input.is_key_pressed(KEY_S) or Input.is_key_pressed(KEY_DOWN):
			ky += 1.0
		var kl: float = sqrt(kx * kx + ky * ky)
		if kl > 1.0:
			kx /= kl
			ky /= kl
		ix = kx
		iy = ky
	if receipt_shown:
		ix = 0.0
		iy = 0.0
	var speed: float = 5.0 if Input.is_key_pressed(KEY_SHIFT) else 3.7
	var fwd: Vector3 = Vector3(-sin(yaw), 0.0, -cos(yaw))
	var right: Vector3 = Vector3(cos(yaw), 0.0, -sin(yaw))
	var wish: Vector3 = fwd * (-iy) + right * ix
	is_moving = wish.length() > 0.08
	player.velocity.x = wish.x * speed
	player.velocity.z = wish.z * speed
	if player.is_on_floor():
		player.velocity.y = -0.5
	else:
		player.velocity.y -= 18.0 * delta
	player.move_and_slide()


func _update_camera(delta: float) -> void:
	if cam == null or cam_pivot == null:
		return
	if is_moving:
		bob_phase += delta * 8.4
	else:
		bob_phase += delta * 1.1
	var bob_y: float = sin(bob_phase * 2.0) * (0.022 if is_moving else 0.004)
	var sx: float = 0.0
	var sz: float = 0.0
	if shake_amt > 0.0:
		sx = sin(game_time * 57.0) * shake_amt
		sz = sin(game_time * 43.0 + 1.3) * shake_amt * 0.8
	cam_pivot.position = Vector3(0.0, 1.52 + bob_y, 0.0)
	cam_pivot.rotation = Vector3(0.0, yaw, 0.0)
	cam.rotation = Vector3(pitch + sx, 0.0, sz)


func _ray_query(from: Vector3, dir: Vector3, max_dist: float) -> Dictionary:
	var space: PhysicsDirectSpaceState3D = get_world_3d().direct_space_state
	if space == null:
		return {}
	var query: PhysicsRayQueryParameters3D = PhysicsRayQueryParameters3D.create(from, from + dir * max_dist, 3)
	query.collide_with_areas = false
	query.collide_with_bodies = true
	if player != null:
		var ex: Array[RID] = [player.get_rid()]
		query.exclude = ex
	return space.intersect_ray(query)


func _update_aim() -> void:
	aim_target = null
	aim_has_wall = false
	if cam == null:
		return
	var cam_pos: Vector3 = cam.global_position
	var cam_dir: Vector3 = -cam.global_transform.basis.z.normalized()
	var res: Dictionary = _ray_query(cam_pos, cam_dir, 8.0)
	if res.is_empty():
		return
	var collider: Variant = res.get("collider")
	var pos: Vector3 = res.get("position", Vector3.ZERO)
	var nrm: Vector3 = res.get("normal", Vector3.UP)
	if collider is Breakable:
		var b: Breakable = collider as Breakable
		if not b.broken:
			aim_target = b
			aim_point = pos
			aim_normal = nrm
	else:
		aim_has_wall = true
		aim_wall_point = pos
		aim_wall_normal = nrm


func _update_hud() -> void:
	if crosshair != null:
		var hot: bool = false
		if aim_target != null and cam != null:
			hot = cam.global_position.distance_to(aim_point) <= ATTACK_RANGE
		if crosshair.hot != hot:
			crosshair.hot = hot
			crosshair.queue_redraw()
	if aim_label != null:
		if aim_target != null and is_instance_valid(aim_target) and cam != null:
			var d: float = cam.global_position.distance_to(aim_point)
			var hp_pct: int = int(ceil(maxf(0.0, aim_target.hp / aim_target.max_hp * 100.0)))
			if d <= ATTACK_RANGE:
				aim_label.text = "%s  ₩%s  ·  HP %d%%" % [aim_target.display_name, _comma(aim_target.price), hp_pct]
				aim_label.modulate = Color(1.0, 0.98, 0.9, 1.0)
			else:
				aim_label.text = "%s  ₩%s  ·  더 가까이" % [aim_target.display_name, _comma(aim_target.price)]
				aim_label.modulate = Color(0.85, 0.88, 0.92, 0.72)
		elif aim_label.text != "":
			aim_label.text = ""


func _update_weapon_pose(delta: float) -> void:
	if weapon_root == null:
		return
	var base_pos: Vector3 = Vector3(0.34, -0.30, -0.56)
	var p_off: Vector3 = Vector3.ZERO
	var r_off: Vector3 = Vector3.ZERO
	base_pos.y += sin(bob_phase * 2.0) * (0.012 if is_moving else 0.004)
	base_pos.x += cos(bob_phase) * (0.008 if is_moving else 0.002)
	if swing_t > 0.0:
		swing_t = maxf(0.0, swing_t - delta / maxf(0.05, swing_dur))
	var p: float = 1.0 - swing_t
	if swing_t > 0.0 and swing_weapon == current_weapon:
		var wind: float = clampf(p / 0.3, 0.0, 1.0)
		var strike: float = clampf((p - 0.3) / 0.25, 0.0, 1.0)
		var recov: float = clampf((p - 0.55) / 0.45, 0.0, 1.0)
		var sm: float = sin(wind * PI * 0.5)
		var sr: float = 1.0 - (1.0 - strike) * (1.0 - strike)
		var rc: float = recov * recov
		if current_weapon == 0 or current_weapon == 1:
			var amp: float = 42.0 if current_weapon == 0 else 34.0
			var amp_strike: float = 128.0 if current_weapon == 0 else 95.0
			r_off.x = deg_to_rad(-amp * sm + amp_strike * sr - (amp_strike - amp) * rc)
			if current_weapon == 1:
				r_off.z = deg_to_rad(12.0 * sm - 18.0 * sr)
				r_off.y = deg_to_rad(50.0 * sm - 115.0 * sr + 65.0 * rc)
			else:
				r_off.z = deg_to_rad(8.0 * sm - 8.0 * rc)
			p_off.z = -0.14 * sr + 0.14 * rc
			p_off.y = 0.05 * sm - 0.09 * sr + 0.04 * rc
		elif current_weapon == 2:
			var wind2: float = clampf(p / 0.45, 0.0, 1.0)
			var thr: float = clampf((p - 0.45) / 0.3, 0.0, 1.0)
			var rec2: float = clampf((p - 0.75) / 0.25, 0.0, 1.0)
			p_off.y = 0.09 * wind2 - 0.12 * thr + 0.03 * rec2
			p_off.z = 0.10 * wind2 - 0.34 * thr + 0.24 * rec2
			r_off.x = deg_to_rad(18.0 * wind2 - 34.0 * thr + 16.0 * rec2)
	if current_weapon == 3:
		if drilling:
			p_off += Vector3(randf_range(-0.006, 0.006), randf_range(-0.006, 0.006), randf_range(-0.008, 0.004))
		if drill_bit != null:
			drill_bit.rotate_object_local(Vector3(0, 0, 1), delta * (-42.0 if drilling else -10.0))
	if current_weapon == 2 and weapon_nodes.size() > 2:
		if not weapon_nodes[2].visible and cooldown <= 0.0 and swing_t <= 0.0:
			weapon_nodes[2].visible = true
	weapon_root.position = base_pos + p_off
	weapon_root.rotation = r_off


# ---------------------------------------------------------------------------
# Attacking
# ---------------------------------------------------------------------------
func _do_fire_press() -> void:
	if receipt_shown or cooldown > 0.0:
		return
	match current_weapon:
		0:
			cooldown = 0.42
			swing_dur = 0.42
			swing_t = 1.0
			swing_weapon = 0
			pending_weapon = 0
			pending_hit = 0.19
			_sfx("swing", -8.0, 0.9)
		1:
			cooldown = 0.34
			swing_dur = 0.34
			swing_t = 1.0
			swing_weapon = 1
			pending_weapon = 1
			pending_hit = 0.15
			_sfx("swing", -6.0, 1.15)
		2:
			cooldown = 0.55
			swing_dur = 0.55
			swing_t = 1.0
			swing_weapon = 2
			pending_weapon = 2
			pending_hit = 0.24
			_sfx("throw", -8.0, 0.9)
		3:
			cooldown = 0.0
			drill_tick = 0.0


func _perform_melee(wid: int) -> void:
	if wid == 2:
		if weapon_nodes.size() > 2:
			weapon_nodes[2].visible = false
		_throw_bomb()
		return
	if cam == null:
		return
	var cam_pos: Vector3 = cam.global_position
	var cam_dir: Vector3 = -cam.global_transform.basis.z.normalized()
	var max_range: float = 2.9 if wid == 0 else 3.2
	var hit: Dictionary = _ray_query(cam_pos, cam_dir, max_range)
	if hit.is_empty():
		return
	var collider: Variant = hit.get("collider")
	var pos: Vector3 = hit.get("position", Vector3.ZERO)
	var nrm: Vector3 = hit.get("normal", Vector3.UP)
	if collider is Breakable:
		var b: Breakable = collider as Breakable
		if b.broken:
			return
		if wid == 0:
			# hammer: heavy hit + shockwave splash
			var imp_dir: Vector3 = (cam_dir + Vector3(0.0, 0.12, 0.0)).normalized()
			_apply_damage(b, 58.0, pos, imp_dir, b.mass * 2.8, 0)
			shake_amt = maxf(shake_amt, 0.035)
			_sfx("hammer_hit", -3.0, 1.0)
			var c: Vector3 = b.global_transform * Vector3(0.0, b.center_y, 0.0)
			for i in range(breakables.size() - 1, -1, -1):
				var o: Breakable = breakables[i]
				if o == b or not is_instance_valid(o) or o.broken:
					continue
				var oc: Vector3 = o.global_transform * Vector3(0.0, o.center_y, 0.0)
				if oc.distance_to(c) < 1.1:
					_apply_damage(o, 14.0, oc, (oc - c).normalized(), o.mass * 0.7, 0)
		else:
			# bat: launch item across the room (chain collisions!)
			var imp_dir2: Vector3 = (cam_dir + Vector3(0.0, 0.24, 0.0)).normalized()
			_apply_damage(b, 27.0, pos, imp_dir2, b.mass * 7.2, 1)
			shake_amt = maxf(shake_amt, 0.03)
			_sfx("bat_hit", -2.0, 1.0)
	elif collider is StaticBody3D:
		# slammed the wall / floor
		_sfx("collide", -10.0, 1.2)
		_puff(pos + nrm * 0.05, nrm, Color(0.85, 0.85, 0.82), 10, 0.5, 0.07, 0.8, 2.4, -2.0, 70.0, 0.7, true)
		shake_amt = maxf(shake_amt, 0.015)


func _drill_strike() -> void:
	if cam == null:
		return
	var cam_pos: Vector3 = cam.global_position
	var cam_dir: Vector3 = -cam.global_transform.basis.z.normalized()
	var on_target: bool = false
	if aim_target != null and is_instance_valid(aim_target) and not aim_target.broken and cam_pos.distance_to(aim_point) <= 3.1:
		on_target = true
		if spark_fx != null:
			spark_fx.global_position = aim_point + aim_normal * 0.03
			spark_fx.direction = (aim_normal * 0.8 + Vector3(0.0, 0.6, 0.0)).normalized()
			spark_fx.emitting = true
		_apply_damage(aim_target, 5.5, aim_point, (cam_dir + Vector3(0.0, 0.05, 0.0)).normalized(), aim_target.mass * 0.11, 3)
		shake_amt = maxf(shake_amt, 0.02)
		_sfx("spark", -14.0, randf_range(0.9, 1.3))
	elif aim_has_wall and cam_pos.distance_to(aim_wall_point) <= 3.1:
		on_target = true
		if spark_fx != null:
			spark_fx.global_position = aim_wall_point + aim_wall_normal * 0.03
			spark_fx.direction = (aim_wall_normal * 0.8 + Vector3(0.0, 0.6, 0.0)).normalized()
			spark_fx.emitting = true
		shake_amt = maxf(shake_amt, 0.012)
		_sfx("spark", -15.0, randf_range(0.9, 1.3))
	drilling = on_target
	if drilling:
		if drill_audio != null and not drill_audio.playing:
			drill_audio.play()
	elif not on_target:
		if spark_fx != null:
			spark_fx.emitting = false
		if drill_audio != null and drill_audio.playing:
			drill_audio.stop()


func _throw_bomb() -> void:
	if player == null or cam == null:
		return
	var cam_pos: Vector3 = cam.global_position
	var cam_dir: Vector3 = -cam.global_transform.basis.z.normalized()
	var start: Vector3 = cam_pos + cam_dir * 0.75 + Vector3(0.0, -0.08, 0.0)
	var hit: Dictionary = _ray_query(cam_pos, cam_dir, 0.95)
	if not hit.is_empty():
		var hp: Vector3 = hit.get("position", Vector3.ZERO)
		var hd: float = cam_pos.distance_to(hp)
		start = cam_pos + cam_dir * maxf(0.25, hd - 0.22) + Vector3(0.0, -0.06, 0.0)
	var body: RigidBody3D = RigidBody3D.new()
	body.name = "Bomb"
	body.mass = 1.4
	body.collision_layer = 4
	body.collision_mask = 7
	body.continuous_cd = true
	body.linear_damp = 0.25
	var pm: PhysicsMaterial = PhysicsMaterial.new()
	pm.bounce = 0.42
	pm.friction = 0.7
	body.physics_material_override = pm
	var cs: CollisionShape3D = CollisionShape3D.new()
	var sph: SphereShape3D = SphereShape3D.new()
	sph.radius = 0.12
	cs.shape = sph
	body.add_child(cs)
	var mi: MeshInstance3D = MeshInstance3D.new()
	var sm: SphereMesh = SphereMesh.new()
	sm.radius = 0.12
	sm.height = 0.24
	mi.mesh = sm
	mi.material_override = _sm(Color(0.06, 0.06, 0.08), 0.25, 0.3)
	body.add_child(mi)
	_m_torus(body, 0.1, 0.126, _sm(Color(1.0, 0.45, 0.1), 0.4, 0.0, 3.0), Vector3.ZERO, Vector3(90, 0, 0), false)
	var sp: CPUParticles3D = CPUParticles3D.new()
	sp.amount = 14
	sp.lifetime = 0.25
	sp.local_coords = false
	sp.direction = Vector3(0, 1, 0)
	sp.spread = 60.0
	sp.gravity = Vector3(0, 1.5, 0)
	sp.initial_velocity_min = 0.4
	sp.initial_velocity_max = 1.2
	sp.scale_amount_min = 0.5
	sp.scale_amount_max = 1.0
	sp.color = Color(1.0, 0.75, 0.3)
	var pmb: BoxMesh = BoxMesh.new()
	pmb.size = Vector3(0.025, 0.025, 0.025)
	pmb.material = _sm(Color(1.0, 0.8, 0.35), 0.3, 0.0, 0.0, 1.0, true)
	sp.mesh = pmb
	sp.position = Vector3(0, 0.16, 0)
	body.add_child(sp)
	body.position = start
	if map_root != null:
		map_root.add_child(body)
	else:
		add_child(body)
	body.linear_velocity = cam_dir * 11.5 + Vector3(0.0, 2.4, 0.0) + player.velocity * 0.4
	body.angular_velocity = Vector3(randf_range(-6.0, 6.0), randf_range(-6.0, 6.0), randf_range(-6.0, 6.0))
	bombs.append({"body": body, "t": 0.7})


func _explode(pos: Vector3) -> void:
	var radius: float = 5.0
	for i in range(breakables.size() - 1, -1, -1):
		var b: Breakable = breakables[i]
		if not is_instance_valid(b) or b.broken:
			continue
		var bc: Vector3 = b.global_transform * Vector3(0.0, b.center_y, 0.0)
		var d: float = bc.distance_to(pos)
		if d > radius:
			continue
		var fall: float = 1.0 - d / radius
		var dmg: float = 60.0 + 130.0 * fall
		var dir: Vector3 = bc - pos
		if dir.length() < 0.05:
			dir = Vector3(0.0, 1.0, 0.0)
		dir = dir.normalized()
		dir.y = maxf(dir.y, 0.25)
		dir = dir.normalized()
		_apply_damage(b, dmg, bc, dir, b.mass * (3.5 + 4.5 * fall), 2)
	for f in fragments:
		if not is_instance_valid(f):
			continue
		var fd: float = f.global_position.distance_to(pos)
		if fd < radius:
			var fdir: Vector3 = f.global_position - pos
			if fdir.length() < 0.1:
				fdir = Vector3(0.0, 1.0, 0.0)
			fdir = fdir.normalized()
			fdir.y = maxf(fdir.y, 0.3)
			f.linear_velocity += fdir.normalized() * (6.0 * (1.0 - fd / radius) + 1.0)
	# fire burst + smoke
	var fire: CPUParticles3D = _puff(pos + Vector3(0.0, 0.25, 0.0), Vector3.UP, Color(1.0, 0.72, 0.28), 54, 0.65, 0.16, 3.0, 9.5, -4.0, 180.0, 1.0, true)
	fire.scale_amount_min = 0.5
	fire.scale_amount_max = 1.9
	_puff(pos + Vector3(0.0, 0.4, 0.0), Vector3.UP, Color(0.22, 0.22, 0.25), 24, 1.3, 0.42, 1.0, 3.2, 0.8, 180.0, 0.5, true)
	# shockwave sphere
	var shock: MeshInstance3D = MeshInstance3D.new()
	var sm: SphereMesh = SphereMesh.new()
	sm.radius = 0.6
	sm.height = 1.2
	sm.radial_segments = 20
	sm.rings = 10
	shock.mesh = sm
	shock.material_override = _sm(Color(1.0, 0.85, 0.5), 0.2, 0.0, 2.0, 0.32, true)
	shock.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	shock.position = pos
	if map_root != null:
		map_root.add_child(shock)
	else:
		add_child(shock)
	var tw: Tween = create_tween()
	tw.tween_property(shock, "scale", Vector3(7.0, 7.0, 7.0), 0.38)
	tw.tween_callback(shock.queue_free)
	# flash light
	var li: OmniLight3D = OmniLight3D.new()
	li.light_color = Color(1.0, 0.7, 0.35)
	li.light_energy = 14.0
	li.omni_range = 11.0
	li.shadow_enabled = false
	li.position = pos + Vector3(0.0, 0.5, 0.0)
	if map_root != null:
		map_root.add_child(li)
	else:
		add_child(li)
	var tw2: Tween = create_tween()
	tw2.tween_property(li, "light_energy", 0.0, 0.45)
	tw2.tween_callback(li.queue_free)
	shake_amt = maxf(shake_amt, 0.16)
	_sfx("boom", 1.0, 1.0)
	_sfx("solid_break", -3.0, 0.7)


# ---------------------------------------------------------------------------
# Damage / break / fragments
# ---------------------------------------------------------------------------
func _apply_damage(b: Breakable, dmg: float, hit_pos: Vector3, imp_dir: Vector3, imp_mag: float, _weapon_id: int) -> void:
	if b == null or not is_instance_valid(b) or b.broken:
		return
	if b.freeze:
		b.freeze = false
	if imp_mag > 0.0:
		var offset: Vector3 = hit_pos - b.global_position
		b.apply_impulse(imp_dir * imp_mag, offset)
	b.hp -= dmg
	b.flash_t = 0.14
	b.dmg_t = clampf(1.0 - b.hp / b.max_hp, 0.0, 1.0)
	if b.hp <= 0.0:
		_break_item(b, imp_dir, imp_mag)


func _break_item(b: Breakable, dir: Vector3, mag: float) -> void:
	if b.broken:
		return
	b.broken = true
	destroyed_count += 1
	damage_total += b.price
	var gcenter: Vector3 = b.global_transform * Vector3(0.0, b.center_y, 0.0)
	var basis: Basis = b.global_transform.basis
	var push: Vector3 = dir * clampf(mag / maxf(1.0, b.mass) * 0.5, 0.0, 4.5)
	_spawn_fragments(b, gcenter, basis, push)
	_spawn_burst(b.frag_kind, gcenter, b.frag_color)
	_play_break_sound(b.kind)
	shake_amt = maxf(shake_amt, 0.06)
	b.collision_layer = 0
	b.collision_mask = 0
	b.freeze = true
	b.visible = false
	b.queue_free()
	breakables.erase(b)
	if destroyed_count >= total_items and not receipt_shown and receipt_delay < 0.0:
		receipt_delay = 0.9
	_update_stat_labels()


func _spawn_fragments(b: Breakable, gcenter: Vector3, basis: Basis, push: Vector3) -> void:
	var kind: String = b.frag_kind
	var n: int = b.frag_count
	var hex: Vector3 = b.half_extents
	for i in range(n):
		var lx: float = randf_range(-hex.x, hex.x) * 0.85
		var ly: float = randf_range(-hex.y, hex.y) * 0.8
		var lz: float = randf_range(-hex.z, hex.z) * 0.85
		var wp: Vector3 = gcenter + basis * Vector3(lx, ly, lz)
		wp.x = clampf(wp.x, -6.3, 6.3)
		wp.z = clampf(wp.z, -6.3, 6.3)
		wp.y = clampf(wp.y, 0.07, 3.1)
		var frag: RigidBody3D = _make_fragment(kind, b.frag_color, wp)
		if frag == null:
			continue
		var out_v: Vector3 = wp - gcenter
		if out_v.length() < 0.06:
			out_v = Vector3(randf_range(-1.0, 1.0), randf_range(0.2, 1.0), randf_range(-1.0, 1.0))
		out_v = out_v.normalized()
		var vel: Vector3 = out_v * randf_range(1.2, 3.6) + push * randf_range(0.6, 1.3)
		vel.y += randf_range(1.6, 4.0)
		vel += Vector3(randf_range(-0.8, 0.8), 0.0, randf_range(-0.8, 0.8))
		frag.linear_velocity = vel
		frag.angular_velocity = Vector3(randf_range(-7.0, 7.0), randf_range(-7.0, 7.0), randf_range(-7.0, 7.0))


func _make_fragment(kind: String, base_color: Color, wp: Vector3) -> RigidBody3D:
	if fragments.size() >= MAX_FRAGMENTS:
		var old: RigidBody3D = fragments.pop_front()
		if is_instance_valid(old):
			old.queue_free()
	var frag: RigidBody3D = RigidBody3D.new()
	frag.collision_layer = 4
	frag.collision_mask = 7
	frag.can_sleep = true
	frag.linear_damp = 0.15
	frag.angular_damp = 0.4
	var mi: MeshInstance3D = MeshInstance3D.new()
	var cs: CollisionShape3D = CollisionShape3D.new()
	if kind == "paper":
		var sx: float = randf_range(0.14, 0.24)
		var sz: float = randf_range(0.1, 0.2)
		var bm: BoxMesh = BoxMesh.new()
		bm.size = Vector3(sx, 0.008, sz)
		mi.mesh = bm
		var shade: float = randf_range(0.88, 1.0)
		mi.material_override = _sm(Color(base_color.r * shade, base_color.g * shade, base_color.b * shade), 0.85)
		mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		var bs: BoxShape3D = BoxShape3D.new()
		bs.size = Vector3(sx, 0.045, sz)
		cs.shape = bs
		frag.mass = 0.05
		frag.gravity_scale = 0.55
		frag.linear_damp = 1.1
		frag.angular_damp = 1.4
		var pmp: PhysicsMaterial = PhysicsMaterial.new()
		pmp.bounce = 0.05
		pmp.friction = 0.9
		frag.physics_material_override = pmp
	elif kind == "water":
		var r: float = randf_range(0.04, 0.085)
		var sm: SphereMesh = SphereMesh.new()
		sm.radius = r
		sm.height = r * 2.0
		sm.radial_segments = 12
		sm.rings = 6
		mi.mesh = sm
		mi.material_override = _sm(Color(base_color.r, base_color.g, base_color.b), 0.04, 0.0, 0.35, 0.72)
		mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		var ss: SphereShape3D = SphereShape3D.new()
		ss.radius = maxf(r, 0.055)
		cs.shape = ss
		frag.mass = 0.09
		var pmw: PhysicsMaterial = PhysicsMaterial.new()
		pmw.bounce = 0.28
		pmw.friction = 0.3
		frag.physics_material_override = pmw
	elif kind == "glass":
		var gx: float = randf_range(0.09, 0.24)
		var gy: float = randf_range(0.008, 0.02)
		var gz: float = randf_range(0.07, 0.18)
		var bmg: BoxMesh = BoxMesh.new()
		bmg.size = Vector3(gx, gy, gz)
		mi.mesh = bmg
		mi.material_override = _sm(Color(base_color.r, base_color.g, base_color.b), 0.05, 0.15, 0.4, 0.55)
		var bsg: BoxShape3D = BoxShape3D.new()
		bsg.size = Vector3(gx, maxf(gy, 0.045), gz)
		cs.shape = bsg
		frag.mass = 0.12
		var pmg: PhysicsMaterial = PhysicsMaterial.new()
		pmg.bounce = 0.2
		pmg.friction = 0.5
		frag.physics_material_override = pmg
	else:
		var s: float = randf_range(0.08, 0.19)
		var bms: BoxMesh = BoxMesh.new()
		bms.size = Vector3(s, s * randf_range(0.5, 1.1), s * randf_range(0.7, 1.2))
		mi.mesh = bms
		var sh: float = randf_range(0.78, 1.12)
		mi.material_override = _sm(Color(clampf(base_color.r * sh, 0.0, 1.0), clampf(base_color.g * sh, 0.0, 1.0), clampf(base_color.b * sh, 0.0, 1.0)), 0.65, 0.15)
		var bss: BoxShape3D = BoxShape3D.new()
		bss.size = bms.size
		cs.shape = bss
		frag.mass = 0.24
		var pms: PhysicsMaterial = PhysicsMaterial.new()
		pms.bounce = 0.16
		pms.friction = 0.6
		frag.physics_material_override = pms
	frag.add_child(mi)
	frag.add_child(cs)
	frag.position = wp
	frag.rotation = Vector3(randf_range(-0.5, 0.5), randf_range(0.0, TAU), randf_range(-0.5, 0.5))
	if map_root != null:
		map_root.add_child(frag)
	else:
		add_child(frag)
	fragments.append(frag)
	return frag


func _puff(center: Vector3, dir: Vector3, color: Color, amount: int, life: float, size: float, v_min: float, v_max: float, grav: float, spread: float, alpha: float, round_mesh: bool = false) -> CPUParticles3D:
	var p: CPUParticles3D = CPUParticles3D.new()
	p.amount = amount
	p.lifetime = life
	p.one_shot = true
	p.emitting = true
	p.explosiveness = 0.92
	p.randomness = 0.5
	p.local_coords = false
	p.position = center
	p.direction = dir
	p.spread = spread
	p.gravity = Vector3(0.0, grav, 0.0)
	p.initial_velocity_min = v_min
	p.initial_velocity_max = v_max
	p.scale_amount_min = 0.6
	p.scale_amount_max = 1.5
	p.color = Color(color.r, color.g, color.b, alpha)
	var mat: StandardMaterial3D = _sm(Color(color.r, color.g, color.b), 0.5, 0.0, 0.0, alpha, true)
	if round_mesh:
		var sm: SphereMesh = SphereMesh.new()
		sm.radius = size
		sm.height = size * 2.0
		sm.radial_segments = 10
		sm.rings = 5
		sm.material = mat
		p.mesh = sm
	else:
		var bm: BoxMesh = BoxMesh.new()
		bm.size = Vector3(size, size * 0.75, size)
		bm.material = mat
		p.mesh = bm
	if map_root != null:
		map_root.add_child(p)
	else:
		add_child(p)
	fx_nodes.append({"node": p, "t": life + 0.5})
	return p


func _spawn_burst(kind: String, center: Vector3, color: Color) -> void:
	if kind == "paper":
		_puff(center, Vector3.UP, color, 28, 0.85, 0.07, 1.6, 4.6, -4.5, 120.0, 1.0)
		_puff(center, Vector3.UP, Color(0.9, 0.9, 0.88), 10, 1.0, 0.16, 0.6, 1.8, -1.0, 180.0, 0.4, true)
	elif kind == "water":
		_puff(center, Vector3.UP, color, 34, 0.8, 0.06, 2.0, 5.0, -8.0, 120.0, 0.9, true)
		_puff(center, Vector3.UP, Color(0.7, 0.9, 1.0), 14, 1.1, 0.2, 0.5, 1.6, 0.4, 180.0, 0.35, true)
	elif kind == "glass":
		_puff(center, Vector3.UP, Color(0.8, 0.93, 1.0), 30, 0.75, 0.06, 2.2, 5.5, -7.0, 120.0, 0.85)
		_puff(center, Vector3.UP, Color(0.9, 0.95, 1.0), 8, 0.9, 0.18, 0.5, 1.5, 0.3, 180.0, 0.3, true)
	else:
		_puff(center, Vector3.UP, color, 26, 0.75, 0.07, 2.0, 4.8, -7.0, 120.0, 0.95)
		_puff(center, Vector3.UP, Color(0.7, 0.68, 0.65), 12, 1.2, 0.24, 0.5, 1.6, 0.5, 180.0, 0.35, true)


func _play_break_sound(kind: String) -> void:
	if kind == "glass":
		_sfx("glass_break", -1.0, 1.0)
		_sfx("solid_break", -6.0, 1.25)
	elif kind == "paper":
		_sfx("paper_break", -2.0, 1.0)
		_sfx("collide", -8.0, 0.8)
	elif kind == "water":
		_sfx("water_break", -1.0, 1.0)
		_sfx("glass_break", -6.0, 1.3)
	else:
		_sfx("solid_break", -2.0, 1.0)


func _on_item_body_entered(other: Node, b: Breakable) -> void:
	if b == null or not is_instance_valid(b) or b.broken:
		return
	if other == null or not is_instance_valid(other):
		return
	var v: float = b.linear_velocity.length()
	if v < 2.8:
		return
	var now: float = game_time
	if now - b.last_impact_time < 0.22:
		return
	b.last_impact_time = now
	var my_c: Vector3 = b.global_transform * Vector3(0.0, b.center_y, 0.0)
	if other is Breakable:
		var o: Breakable = other as Breakable
		if o.broken:
			return
		var oc: Vector3 = o.global_transform * Vector3(0.0, o.center_y, 0.0)
		var dirv: Vector3 = oc - my_c
		if dirv.length() < 0.05:
			dirv = Vector3(0.0, 1.0, 0.0)
		dirv = dirv.normalized()
		dirv.y = maxf(dirv.y, 0.1)
		dirv = dirv.normalized()
		var dmg_o: float = minf(70.0, 5.0 + v * 9.0)
		_apply_damage(o, dmg_o, oc, dirv, o.mass * minf(4.5, v * 0.75), 1)
		var dmg_s: float = minf(38.0, v * 4.5)
		_apply_damage(b, dmg_s, my_c, -dirv, 0.0, 1)
		_sfx("collide", -5.0, 0.8)
	else:
		var dmg_w: float = minf(30.0, v * 3.8)
		_apply_damage(b, dmg_w, my_c, Vector3.ZERO, 0.0, 0)
		_sfx("collide", -9.0, 1.1)


# ---------------------------------------------------------------------------
# Receipt
# ---------------------------------------------------------------------------
func _show_receipt() -> void:
	if receipt_shown or receipt_root == null:
		return
	receipt_shown = true
	receipt_delay = -1.0
	Input.mouse_mode = Input.MOUSE_MODE_VISIBLE
	_update_lock_btn()
	fire_held = false
	drilling = false
	if spark_fx != null:
		spark_fx.emitting = false
	if drill_audio != null and drill_audio.playing:
		drill_audio.stop()
	for c in receipt_list.get_children():
		c.queue_free()
	for it in receipt_items:
		var nm_txt: String = str(it.get("name", ""))
		var pr: int = int(it.get("price", 0))
		var row: HBoxContainer = HBoxContainer.new()
		row.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		row.custom_minimum_size = Vector2(0.0, 24.0)
		var nl: Label = Label.new()
		nl.text = "✓ " + nm_txt
		nl.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		nl.add_theme_font_size_override("font_size", 15)
		nl.add_theme_color_override("font_color", Color(0.16, 0.13, 0.1))
		var pl: Label = Label.new()
		pl.text = "₩ " + _comma(pr)
		pl.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT
		pl.add_theme_font_size_override("font_size", 15)
		if ui_font_bold != null:
			pl.add_theme_font_override("font", ui_font_bold)
		pl.add_theme_color_override("font_color", Color(0.16, 0.13, 0.1))
		row.add_child(nl)
		row.add_child(pl)
		receipt_list.add_child(row)
	if receipt_sub != null and current_map >= 0 and current_map < MAP_NAMES.size():
		receipt_sub.text = "%s · %d / %d 파괴 완료!" % [MAP_NAMES[current_map], destroyed_count, total_items]
	if receipt_total != null:
		receipt_total.text = "총 피해액   ₩ %s" % _comma(damage_total)
	var dt: Dictionary = Time.get_datetime_dict_from_system()
	if receipt_meta != null:
		receipt_meta.text = "%04d.%02d.%02d %02d:%02d · 다 부숴! 3D" % [int(dt.get("year", 2026)), int(dt.get("month", 1)), int(dt.get("day", 1)), int(dt.get("hour", 0)), int(dt.get("minute", 0))]
	receipt_root.visible = true


# ---------------------------------------------------------------------------
# Small helpers
# ---------------------------------------------------------------------------
func _comma(n: int) -> String:
	var s: String = str(absi(n))
	var out: String = ""
	var cnt: int = 0
	for i in range(s.length() - 1, -1, -1):
		out = s[i] + out
		cnt += 1
		if cnt % 3 == 0 and i > 0:
			out = "," + out
	if n < 0:
		out = "-" + out
	return out
