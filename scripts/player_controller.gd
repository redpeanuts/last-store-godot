extends CharacterBody3D

# GTA-style 3rd-person Backview Controller v0.2 (SpringArm3D + articulated clay animation + bat swing + build preview)
@export var move_speed: float = 4.9
@export var turn_speed: float = 11.0
@export var gravity: float = 18.0
@export var mouse_sensitivity: float = 0.0065
@export var spring_length_outdoor: float = 4.0
@export var spring_length_indoor: float = 2.6

var joy_input: Vector2 = Vector2.ZERO
var yaw: float = 0.0
var pitch: float = -0.24
var attack_cd: float = 0.0
var swing_t: float = 0.0
var walk_t: float = 0.0
var breath_t: float = 0.0
var shake_amt: float = 0.0
var rig: Dictionary = {}
var build_ghost: MeshInstance3D = null
var slash_arc: MeshInstance3D = null
var base_cam_offset: Vector3 = Vector3.ZERO

@onready var visual_root: Node3D = $VisualRoot
@onready var cam_pivot: Node3D = $CamPivot
@onready var spring_arm: SpringArm3D = $CamPivot/SpringArm3D
@onready var cam: Camera3D = $CamPivot/SpringArm3D/Camera3D
@onready var flashlight: SpotLight3D = $VisualRoot/Flashlight
@onready var attack_area: Area3D = $VisualRoot/AttackArea

const SURVIVOR_GLB: String = "res://assets/models/survivor.glb"

func _ready() -> void:
	add_to_group("player")
	spring_arm.spring_length = spring_length_indoor if GameState.in_store else spring_length_outdoor
	cam_pivot.rotation.x = pitch
	cam_pivot.rotation.y = yaw
	if cam:
		base_cam_offset = cam.position
	_setup_visual()
	_setup_slash_arc()
	_setup_build_ghost()
	_update_flashlight(GameState.is_night)
	GameState.time_changed.connect(_update_flashlight)
	GameState.build_mode_changed.connect(_on_build_mode_changed)
	GameState.shake_requested.connect(func(a: float): shake_amt = maxf(shake_amt, a))

func _setup_visual() -> void:
	if ResourceLoader.exists(SURVIVOR_GLB):
		var packed: PackedScene = load(SURVIVOR_GLB) as PackedScene
		if packed:
			var model: Node = packed.instantiate()
			visual_root.add_child(model)
			return
	rig = ClayCharacters.build_survivor(visual_root)

func _setup_slash_arc() -> void:
	slash_arc = MeshInstance3D.new()
	var tm: TorusMesh = TorusMesh.new()
	tm.inner_radius = 0.85
	tm.outer_radius = 1.28
	tm.rings = 18
	tm.ring_segments = 6
	slash_arc.mesh = tm
	slash_arc.position = Vector3(0.0, 0.92, -0.55)
	slash_arc.scale = Vector3(1.15, 0.20, 1.15)
	var m: StandardMaterial3D = StandardMaterial3D.new()
	m.albedo_color = Color(1.0, 0.94, 0.72, 0.78)
	m.emission_enabled = true
	m.emission = Color(1.0, 0.86, 0.45)
	m.emission_energy_multiplier = 2.0
	m.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	m.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	slash_arc.material_override = m
	slash_arc.visible = false
	visual_root.add_child(slash_arc)

func _setup_build_ghost() -> void:
	build_ghost = MeshInstance3D.new()
	var bm: BoxMesh = BoxMesh.new()
	bm.size = Vector3(1.3, 0.9, 0.7)
	build_ghost.mesh = bm
	var gm: StandardMaterial3D = StandardMaterial3D.new()
	gm.albedo_color = Color(0.35, 0.95, 0.55, 0.42)
	gm.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	gm.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	build_ghost.material_override = gm
	build_ghost.visible = false
	get_tree().current_scene.call_deferred("add_child", build_ghost)

func _on_build_mode_changed(active: bool, selected_id: String) -> void:
	if not build_ghost:
		return
	build_ghost.visible = active and not GameState.in_store
	var bm: BoxMesh = BoxMesh.new()
	if selected_id == "sandbag":
		bm.size = Vector3(1.6, 0.65, 0.65)
	elif selected_id == "fence":
		bm.size = Vector3(2.4, 1.85, 0.24)
	elif selected_id == "barrel":
		bm.size = Vector3(0.85, 1.05, 0.85)
	else:
		bm.size = Vector3(1.0, 1.15, 1.0)
	build_ghost.mesh = bm

func try_place_current_build() -> void:
	if not GameState.build_mode or not build_ghost or GameState.in_store:
		return
	var pos: Vector3 = build_ghost.global_position
	pos.y = 0.0
	GameState.place_prop(GameState.selected_build, pos, visual_root.rotation.y)

func _update_flashlight(is_night: bool) -> void:
	if flashlight:
		flashlight.visible = is_night or GameState.in_store
	if rig.has("pack_light"):
		var pl: OmniLight3D = rig["pack_light"] as OmniLight3D
		if pl:
			pl.light_energy = 1.2 if (is_night or GameState.in_store) else 0.35

func add_look_delta(delta: Vector2) -> void:
	yaw -= delta.x * mouse_sensitivity
	pitch = clamp(pitch - delta.y * mouse_sensitivity, -0.72, 0.22)
	cam_pivot.rotation.y = yaw
	cam_pivot.rotation.x = pitch

func perform_attack() -> void:
	if GameState.build_mode:
		try_place_current_build()
		return
	if attack_cd > 0.0:
		return
	attack_cd = 0.38
	swing_t = 0.26
	Sfx.play("swing", 0.10, -4.0)
	if slash_arc:
		slash_arc.visible = true
		slash_arc.rotation.y = -1.2
		var m: StandardMaterial3D = slash_arc.material_override as StandardMaterial3D
		if m:
			m.albedo_color.a = 0.78
	for body in attack_area.get_overlapping_bodies():
		if body.is_in_group("zombie") and body.has_method("take_hit"):
			var push: Vector3 = (body.global_position - global_position).normalized()
			body.take_hit(1, push)

func _physics_process(delta: float) -> void:
	if attack_cd > 0.0:
		attack_cd -= delta
	if swing_t > 0.0:
		swing_t = maxf(0.0, swing_t - delta)
		if slash_arc:
			var p: float = 1.0 - (swing_t / 0.26)
			slash_arc.rotation.y = lerpf(-1.2, 1.4, p)
			var m: StandardMaterial3D = slash_arc.material_override as StandardMaterial3D
			if m:
				m.albedo_color.a = (1.0 - p) * 0.72
			if swing_t <= 0.0:
				slash_arc.visible = false

	# Micro camera shake
	if cam and shake_amt > 0.0:
		shake_amt = maxf(0.0, shake_amt - delta * 1.4)
		cam.position = base_cam_offset + Vector3(
			randf_range(-shake_amt, shake_amt),
			randf_range(-shake_amt, shake_amt),
			0.0
		)
	elif cam:
		cam.position = base_cam_offset

	var kb: Vector2 = Input.get_vector("move_left", "move_right", "move_up", "move_down")
	var inp: Vector2 = joy_input if joy_input.length() > 0.08 else kb
	if Input.is_action_just_pressed("attack"):
		perform_attack()

	var cam_basis: Basis = Basis(Vector3.UP, yaw)
	var dir: Vector3 = cam_basis * Vector3(inp.x, 0.0, inp.y)
	dir.y = 0.0
	var moving: bool = dir.length() > 0.08

	if moving:
		var spd: float = move_speed * minf(1.0, dir.length())
		var n: Vector3 = dir.normalized()
		velocity.x = n.x * spd
		velocity.z = n.z * spd
		var target_yaw: float = atan2(-n.x, -n.z)
		visual_root.rotation.y = lerp_angle(visual_root.rotation.y, target_yaw, turn_speed * delta)
	else:
		velocity.x = move_toward(velocity.x, 0.0, move_speed * 9.0 * delta)
		velocity.z = move_toward(velocity.z, 0.0, move_speed * 9.0 * delta)

	# Smooth procedural miniature clay animation!
	if not rig.is_empty():
		var body_node: Node3D = rig["body"]
		var leg_l: Node3D = rig["leg_l"]
		var leg_r: Node3D = rig["leg_r"]
		var arm_l: Node3D = rig["arm_l"]
		var arm_r: Node3D = rig["arm_r"]
		breath_t += delta * 2.4
		if moving:
			walk_t += delta * (9.5 + 3.0 * minf(1.0, dir.length()))
			var s: float = sin(walk_t)
			leg_l.rotation.x = s * 0.62
			leg_r.rotation.x = -s * 0.62
			arm_l.rotation.x = deg_to_rad(24.0) - s * 0.24
			if swing_t <= 0.0:
				arm_r.rotation.x = s * 0.45
				arm_r.rotation.z = 0.0
			body_node.position.y = 0.56 + absf(s) * 0.055
			body_node.rotation.x = 0.09 * minf(1.0, dir.length())
			body_node.rotation.z = s * 0.045
		else:
			leg_l.rotation.x = lerpf(leg_l.rotation.x, 0.0, delta * 10.0)
			leg_r.rotation.x = lerpf(leg_r.rotation.x, 0.0, delta * 10.0)
			arm_l.rotation.x = lerpf(arm_l.rotation.x, deg_to_rad(22.0), delta * 8.0)
			if swing_t <= 0.0:
				arm_r.rotation.x = lerpf(arm_r.rotation.x, sin(breath_t) * 0.05, delta * 8.0)
				arm_r.rotation.z = lerpf(arm_r.rotation.z, 0.0, delta * 8.0)
			body_node.position.y = 0.56 + sin(breath_t) * 0.015
			body_node.rotation.x = lerpf(body_node.rotation.x, 0.0, delta * 8.0)
			body_node.rotation.z = lerpf(body_node.rotation.z, 0.0, delta * 8.0)

		if swing_t > 0.0:
			var p: float = 1.0 - (swing_t / 0.26)
			arm_r.rotation.x = deg_to_rad(lerpf(-65.0, 95.0, p))
			arm_r.rotation.z = deg_to_rad(lerpf(35.0, -55.0, p))
			body_node.rotation.y = deg_to_rad(lerpf(-22.0, 26.0, p))
		else:
			body_node.rotation.y = lerpf(body_node.rotation.y, 0.0, delta * 12.0)

	# Keep build ghost positioned neatly ahead of the survivor
	if build_ghost and build_ghost.visible:
		var fwd: Vector3 = -visual_root.global_transform.basis.z
		var gp: Vector3 = global_position + fwd * 2.2
		gp.y = 0.45
		build_ghost.global_position = gp
		build_ghost.rotation.y = visual_root.rotation.y
		var gm: StandardMaterial3D = build_ghost.material_override as StandardMaterial3D
		if gm:
			var cost: int = int(GameState.BUILD_COSTS.get(GameState.selected_build, 999))
			var can_afford: bool = GameState.scrap >= cost
			gm.albedo_color = Color(0.32, 0.95, 0.55, 0.44) if can_afford else Color(0.95, 0.30, 0.28, 0.44)

	if not is_on_floor():
		velocity.y -= gravity * delta
	move_and_slide()
