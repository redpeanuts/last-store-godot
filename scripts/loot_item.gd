extends Area3D

@export var loot_id: String = ""
@export var loot_kind: String = "scrap" # "scrap" or "food"
@export var amount: int = 10

var visual: Node3D = null
var base_y: float = 0.32
var t: float = 0.0

func _ready() -> void:
	if loot_id != "" and GameState.collected_loot.has(loot_id):
		queue_free()
		return
	var cs: CollisionShape3D = CollisionShape3D.new()
	var sp: SphereShape3D = SphereShape3D.new()
	sp.radius = 0.95
	cs.shape = sp
	cs.position = Vector3(0, 0.4, 0)
	add_child(cs)

	visual = Node3D.new()
	visual.position = Vector3(0, base_y, 0)
	add_child(visual)

	if loot_kind == "food":
		var m_can: ShaderMaterial = ClayCharacters.make_clay_mat(Color(0.84, 0.30, 0.24), 0.72, 0.22)
		var m_lbl: ShaderMaterial = ClayCharacters.make_clay_mat(Color(0.95, 0.90, 0.78), 0.82, 0.12)
		ClayCharacters.add_cyl(visual, Vector3(0, 0, 0), 0.18, 0.18, 0.28, m_can, Vector3.ZERO, 14)
		ClayCharacters.add_cyl(visual, Vector3(0, 0, 0), 0.186, 0.186, 0.14, m_lbl, Vector3.ZERO, 14)
	else:
		var m_box: ShaderMaterial = ClayCharacters.make_clay_mat(Color(0.62, 0.46, 0.28), 0.86, 0.16)
		var m_band: StandardMaterial3D = StandardMaterial3D.new()
		m_band.albedo_color = Color(0.55, 0.62, 0.68)
		m_band.metallic = 0.68
		m_band.roughness = 0.35
		ClayCharacters.add_box(visual, Vector3(0, 0, 0), Vector3(0.42, 0.34, 0.42), m_box)
		ClayCharacters.add_box(visual, Vector3(0, 0, 0), Vector3(0.44, 0.08, 0.44), m_band)

	var gl: OmniLight3D = OmniLight3D.new()
	gl.position = Vector3(0, 0.22, 0)
	gl.light_color = Color(1.0, 0.78, 0.36) if loot_kind == "scrap" else Color(0.55, 1.0, 0.65)
	gl.light_energy = 0.85
	gl.omni_range = 2.8
	visual.add_child(gl)

	body_entered.connect(_on_entered)

func _process(delta: float) -> void:
	t += delta * 2.8
	if visual:
		visual.position.y = base_y + sin(t) * 0.09
		visual.rotation.y += delta * 1.1

func _on_entered(body: Node3D) -> void:
	if not body.is_in_group("player"):
		return
	if loot_id != "":
		GameState.collected_loot[loot_id] = true
	Sfx.play("pickup", 0.08, -2.0)
	if loot_kind == "food":
		GameState.add_food(amount)
		GameState.toast("통조림 +%d 획득! (우측 상단 🥫 버튼으로 회복)" % amount)
	else:
		GameState.add_scrap(amount)
		GameState.toast("고철 +%d 획득!" % amount)
	queue_free()
