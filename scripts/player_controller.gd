extends CharacterBody3D

# GTA-style 3rd-person Backview Controller (SpringArm3D prevents wall clipping!)
@export var move_speed: float = 4.6
@export var turn_speed: float = 10.0
@export var gravity: float = 18.0
@export var mouse_sensitivity: float = 0.0065
@export var spring_length_outdoor: float = 4.2
@export var spring_length_indoor: float = 2.6

var joy_input: Vector2 = Vector2.ZERO
var yaw: float = 0.0
var pitch: float = -0.26
var attack_cd: float = 0.0
var anim_player: AnimationPlayer = null

@onready var visual_root: Node3D = $VisualRoot
@onready var cam_pivot: Node3D = $CamPivot
@onready var spring_arm: SpringArm3D = $CamPivot/SpringArm3D
@onready var flashlight: SpotLight3D = $VisualRoot/Flashlight
@onready var attack_area: Area3D = $VisualRoot/AttackArea

const CLAY_SHADER := preload("res://shaders/clay_matte.gdshader")
const SURVIVOR_GLB := "res://assets/models/survivor.glb"

func _ready() -> void:
	add_to_group("player")
	spring_arm.spring_length = spring_length_indoor if GameState.in_store else spring_length_outdoor
	cam_pivot.rotation.x = pitch
	rotation.y = 0.0
	_setup_visual()
	_update_flashlight(GameState.is_night)
	GameState.time_changed.connect(_update_flashlight)

func _setup_visual() -> void:
	if ResourceLoader.exists(SURVIVOR_GLB):
		var packed := load(SURVIVOR_GLB) as PackedScene
		if packed:
			var model := packed.instantiate()
			visual_root.add_child(model)
			_apply_clay_to_tree(model)
			anim_player = _find_anim_player(model)
			return
	# Fallback matte-clay miniature silhouette until survivor.glb is dropped in!
	var body := MeshInstance3D.new()
	var cap := CapsuleMesh.new()
	cap.radius = 0.28
	cap.height = 1.15
	body.mesh = cap
	body.position.y = 0.62
	body.material_override = _make_clay_mat(Color(0.30, 0.36, 0.26))
	visual_root.add_child(body)

	var head := MeshInstance3D.new()
	var sph := SphereMesh.new()
	sph.radius = 0.31
	head.mesh = sph
	head.position.y = 1.38
	head.material_override = _make_clay_mat(Color(0.30, 0.36, 0.26))
	visual_root.add_child(head)

	var pack := MeshInstance3D.new()
	var box := BoxMesh.new()
	box.size = Vector3(0.46, 0.52, 0.26)
	pack.mesh = box
	pack.position = Vector3(0, 0.88, 0.32)
	pack.material_override = _make_clay_mat(Color(0.45, 0.33, 0.22))
	visual_root.add_child(pack)

func _make_clay_mat(col: Color) -> ShaderMaterial:
	var mat := ShaderMaterial.new()
	mat.shader = CLAY_SHADER
	mat.set_shader_parameter("albedo_color", col)
	return mat

func _apply_clay_to_tree(node: Node) -> void:
	if node is MeshInstance3D and node.mesh:
		for i in range(node.mesh.get_surface_count()):
			var base_mat: Material = node.get_active_material(i)
			if base_mat is StandardMaterial3D:
				var std_mat := base_mat as StandardMaterial3D
				var sm := ShaderMaterial.new()
				sm.shader = CLAY_SHADER
				sm.set_shader_parameter("albedo_color", std_mat.albedo_color)
				if std_mat.albedo_texture:
					sm.set_shader_parameter("albedo_tex", std_mat.albedo_texture)
				node.set_surface_override_material(i, sm)
	for child in node.get_children():
		_apply_clay_to_tree(child)

func _find_anim_player(node: Node) -> AnimationPlayer:
	if node is AnimationPlayer:
		return node
	for child in node.get_children():
		var found := _find_anim_player(child)
		if found:
			return found
	return null

func _update_flashlight(is_night: bool) -> void:
	if flashlight:
		flashlight.visible = is_night or GameState.in_store

func add_look_delta(delta: Vector2) -> void:
	yaw -= delta.x * mouse_sensitivity
	pitch = clamp(pitch - delta.y * mouse_sensitivity, -0.75, 0.25)
	cam_pivot.rotation.y = yaw
	cam_pivot.rotation.x = pitch

func perform_attack() -> void:
	if attack_cd > 0.0:
		return
	attack_cd = 0.42
	if anim_player and anim_player.has_animation("attack"):
		anim_player.play("attack")
	for body in attack_area.get_overlapping_bodies():
		if body.is_in_group("zombie") and body.has_method("take_hit"):
			var push := (body.global_position - global_position).normalized()
			body.take_hit(1, push)

func _physics_process(delta: float) -> void:
	if attack_cd > 0.0:
		attack_cd -= delta

	var kb := Input.get_vector("move_left", "move_right", "move_up", "move_down")
	var inp := joy_input if joy_input.length() > 0.1 else kb
	var cam_basis := Basis(Vector3.UP, yaw)
	var dir := (cam_basis * Vector3(inp.x, 0.0, inp.y))
	dir.y = 0.0

	if dir.length() > 0.08:
		var spd: float = move_speed * minf(1.0, dir.length())
		var n := dir.normalized()
		velocity.x = n.x * spd
		velocity.z = n.z * spd
		var target_yaw := atan2(-n.x, -n.z)
		visual_root.rotation.y = lerp_angle(visual_root.rotation.y, target_yaw, turn_speed * delta)
		if anim_player and attack_cd <= 0.0 and anim_player.has_animation("walk"):
			anim_player.play("walk")
	else:
		velocity.x = move_toward(velocity.x, 0.0, move_speed * 8.0 * delta)
		velocity.z = move_toward(velocity.z, 0.0, move_speed * 8.0 * delta)
		if anim_player and attack_cd <= 0.0 and anim_player.has_animation("idle"):
			anim_player.play("idle")

	if not is_on_floor():
		velocity.y -= gravity * delta
	move_and_slide()
