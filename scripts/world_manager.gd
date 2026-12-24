extends Node3D

@onready var sun: DirectionalLight3D = $SunLight
@onready var env: WorldEnvironment = $WorldEnvironment
@onready var rain_fx: GPUParticles3D = $RainParticles
@onready var emergency_light: OmniLight3D = $StoreExterior/EmergencyLight

var t: float = 0.0

func _ready() -> void:
	_apply_time(GameState.is_night)
	GameState.time_changed.connect(_apply_time)

func _apply_time(is_night: bool) -> void:
	if sun:
		sun.light_energy = 0.35 if is_night else 1.25
		sun.light_color = Color(0.55, 0.70, 1.0) if is_night else Color(0.95, 0.93, 0.88)
	if env and env.environment:
		var e := env.environment
		e.ambient_light_energy = 0.25 if is_night else 0.65
		e.fog_light_color = Color(0.06, 0.09, 0.14) if is_night else Color(0.32, 0.38, 0.40)
		e.fog_density = 0.032 if is_night else 0.018
		e.background_color = Color(0.04, 0.06, 0.10) if is_night else Color(0.26, 0.32, 0.34)
	if rain_fx:
		rain_fx.emitting = is_night

func _process(delta: float) -> void:
	t += delta
	if emergency_light:
		emergency_light.light_energy = (2.8 if GameState.is_night else 1.2) + sin(t * 7.5) * 0.4

func _on_door_body_entered(body: Node3D) -> void:
	if body.is_in_group("player"):
		GameState.set_door_prompt(true, "편의점 들어가기", "res://scenes/store_interior.tscn")

func _on_door_body_exited(body: Node3D) -> void:
	if body.is_in_group("player"):
		GameState.set_door_prompt(false)
