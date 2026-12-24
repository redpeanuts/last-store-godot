extends CharacterBody3D

@export var move_speed: float = 1.45
@export var max_hp: int = 3
@export var variant: int = 0

var hp: int = 3
var flash_timer: float = 0.0
var dmg_cd: float = 0.0
var walk_t: float = 0.0
var player: Node3D = null
var rig: Dictionary = {}

func _ready() -> void:
	add_to_group("zombie")
	if variant == 2:
		max_hp = 5 # Conehead is tougher!
	hp = max_hp
	walk_t = randf() * TAU
	rig = ClayCharacters.build_zombie(self, variant)

func take_hit(dmg: int, push_dir: Vector3) -> void:
	hp -= dmg
	flash_timer = 0.16
	_set_flash(1.0)
	velocity.x = push_dir.x * 6.0
	velocity.z = push_dir.z * 6.0
	Sfx.play("hit", 0.14, -2.0)
	_spawn_damage_popup(dmg)
	GameState.request_shake(0.10)
	if hp <= 0:
		Sfx.play("zombie_die", 0.12, -2.0)
		_spawn_death_burst()
		var reward: int = 8 if variant == 2 else 5
		GameState.add_scrap(reward)
		if randf() < 0.28:
			GameState.add_food(1)
			GameState.toast("좀비 처치! +%d 고철 · +1 통조림!" % reward)
		GameState.notify_zombie_kill()
		queue_free()

func _set_flash(val: float) -> void:
	if rig.has("mats"):
		var mats: Array = rig["mats"]
		for m in mats:
			var sm: ShaderMaterial = m as ShaderMaterial
			if sm:
				sm.set_shader_parameter("flash_amount", val)

func _spawn_damage_popup(dmg: int) -> void:
	var lbl: Label3D = Label3D.new()
	lbl.text = "-%d" % dmg
	lbl.font_size = 42
	lbl.modulate = Color(1.0, 0.88, 0.35)
	lbl.outline_modulate = Color(0.15, 0.08, 0.05)
	lbl.outline_size = 8
	lbl.billboard = BaseMaterial3D.BILLBOARD_ENABLED
	get_tree().current_scene.add_child(lbl)
	lbl.global_position = global_position + Vector3(randf_range(-0.2, 0.2), 1.65, 0)
	var tw: Tween = lbl.create_tween()
	tw.set_parallel(true)
	tw.tween_property(lbl, "global_position:y", lbl.global_position.y + 0.9, 0.55)
	tw.tween_property(lbl, "modulate:a", 0.0, 0.55)
	tw.chain().tween_callback(lbl.queue_free)

func _spawn_death_burst() -> void:
	var burst: GPUParticles3D = GPUParticles3D.new()
	burst.one_shot = true
	burst.explosiveness = 0.95
	burst.amount = 14
	burst.lifetime = 0.55
	var pm: ParticleProcessMaterial = ParticleProcessMaterial.new()
	pm.direction = Vector3(0, 1, 0)
	pm.spread = 70.0
	pm.initial_velocity_min = 2.0
	pm.initial_velocity_max = 4.2
	pm.gravity = Vector3(0, -8.5, 0)
	burst.process_material = pm
	var sph: SphereMesh = SphereMesh.new()
	sph.radius = 0.11
	sph.height = 0.22
	sph.material = ClayCharacters.make_clay_mat(Color(0.55, 0.65, 0.55), 0.90, 0.10)
	burst.draw_pass_1 = sph
	get_tree().current_scene.add_child(burst)
	burst.global_position = global_position + Vector3(0, 0.75, 0)
	burst.emitting = true
	get_tree().create_timer(0.8).timeout.connect(burst.queue_free)

func _physics_process(delta: float) -> void:
	if flash_timer > 0.0:
		flash_timer -= delta
		if flash_timer <= 0.0:
			_set_flash(0.0)
	if not player:
		player = get_tree().get_first_node_in_group("player")
		return
	if dmg_cd > 0.0:
		dmg_cd -= delta

	var to_p: Vector3 = player.global_position - global_position
	to_p.y = 0.0
	var dist: float = to_p.length()
	var moving: bool = false
	if dist > 1.05:
		moving = true
		var spd: float = move_speed * (1.42 if GameState.is_night else 0.78)
		var n: Vector3 = to_p.normalized()
		velocity.x = move_toward(velocity.x, n.x * spd, 8.0 * delta)
		velocity.z = move_toward(velocity.z, n.z * spd, 8.0 * delta)
		rotation.y = lerp_angle(rotation.y, atan2(-n.x, -n.z), 6.0 * delta)
	elif dmg_cd <= 0.0:
		dmg_cd = 1.05
		Sfx.play("hurt", 0.08, -1.0)
		GameState.request_shake(0.22)
		GameState.change_hp(-8)

	# Limping clay zombie animation
	if not rig.is_empty():
		var spd_anim: float = 7.2 if GameState.is_night else 4.2
		walk_t += delta * (spd_anim if moving else 2.0)
		var leg_l: Node3D = rig["leg_l"]
		var leg_r: Node3D = rig["leg_r"]
		var arm_l: Node3D = rig["arm_l"]
		var arm_r: Node3D = rig["arm_r"]
		var body: Node3D = rig["body"]
		var sw: float = sin(walk_t) * (0.48 if moving else 0.06)
		leg_l.rotation.x = sw
		leg_r.rotation.x = -sw * 0.7
		arm_l.rotation.x = deg_to_rad(72.0) + sin(walk_t * 1.1) * 0.14
		arm_r.rotation.x = deg_to_rad(64.0) - sin(walk_t * 1.1) * 0.14
		body.rotation.z = sin(walk_t) * 0.09
		body.position.y = 0.54 + absf(sin(walk_t)) * 0.05

	if not is_on_floor():
		velocity.y -= 18.0 * delta
	move_and_slide()
