extends CharacterBody3D

@export var move_speed: float = 1.35
@export var max_hp: int = 3

var hp: int = 3
var flash_timer: float = 0.0
var dmg_cd: float = 0.0
var player: Node3D = null
var anim_player: AnimationPlayer = null

const CLAY_SHADER := preload("res://shaders/clay_matte.gdshader")
const ZOMBIE_GLB := "res://assets/models/zombie.glb"

func _ready() -> void:
	add_to_group("zombie")
	hp = max_hp
	_build_visual()

func _build_visual() -> void:
	if ResourceLoader.exists(ZOMBIE_GLB):
		var packed := load(ZOMBIE_GLB) as PackedScene
		if packed:
			var model := packed.instantiate()
			add_child(model)
			return
	var mat := ShaderMaterial.new()
	mat.shader = CLAY_SHADER
	mat.set_shader_parameter("albedo_color", Color(0.55, 0.65, 0.60))

	var body := MeshInstance3D.new()
	var cap := CapsuleMesh.new()
	cap.radius = 0.25
	cap.height = 1.05
	body.mesh = cap
	body.position.y = 0.56
	body.material_override = mat
	add_child(body)

	var head := MeshInstance3D.new()
	var sph := SphereMesh.new()
	sph.radius = 0.27
	head.mesh = sph
	head.position.y = 1.24
	head.material_override = mat
	add_child(head)

func take_hit(dmg: int, push_dir: Vector3) -> void:
	hp -= dmg
	flash_timer = 0.14
	velocity.x = push_dir.x * 5.0
	velocity.z = push_dir.z * 5.0
	if hp <= 0:
		GameState.add_scrap(4)
		queue_free()

func _physics_process(delta: float) -> void:
	if not player:
		player = get_tree().get_first_node_in_group("player")
		return
	if dmg_cd > 0.0:
		dmg_cd -= delta
	var to_p := player.global_position - global_position
	to_p.y = 0.0
	var dist := to_p.length()
	if dist > 1.05:
		var spd := move_speed * (1.45 if GameState.is_night else 0.75)
		var n := to_p.normalized()
		velocity.x = move_toward(velocity.x, n.x * spd, 8.0 * delta)
		velocity.z = move_toward(velocity.z, n.z * spd, 8.0 * delta)
		rotation.y = lerp_angle(rotation.y, atan2(-n.x, -n.z), 6.0 * delta)
	elif dmg_cd <= 0.0:
		dmg_cd = 1.0
		GameState.change_hp(-8)
	if not is_on_floor():
		velocity.y -= 18.0 * delta
	move_and_slide()
