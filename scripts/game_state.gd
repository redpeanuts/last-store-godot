extends Node

signal stats_changed
signal time_changed(is_night: bool)
signal door_prompt_changed(visible: bool, label: String, target_scene: String)

var hp: int = 100
var max_hp: int = 100
var scrap: int = 40
var is_night: bool = false
var in_store: bool = false
var collected_loot: Dictionary = {}

const SAVE_PATH := "user://save.json"

func _ready() -> void:
	load_game()

func add_scrap(amount: int) -> void:
	scrap = max(0, scrap + amount)
	stats_changed.emit()
	save_game()

func change_hp(delta: int) -> void:
	hp = clamp(hp + delta, 0, max_hp)
	stats_changed.emit()

func toggle_night() -> void:
	is_night = not is_night
	time_changed.emit(is_night)

func set_door_prompt(visible: bool, label: String = "", target_scene: String = "") -> void:
	door_prompt_changed.emit(visible, label, target_scene)

func enter_scene(target_scene: String, entering_store: bool) -> void:
	in_store = entering_store
	set_door_prompt(false)
	save_game()
	get_tree().change_scene_to_file(target_scene)

func save_game() -> void:
	var f := FileAccess.open(SAVE_PATH, FileAccess.WRITE)
	if f:
		f.store_string(JSON.stringify({
			"hp": hp,
			"scrap": scrap,
			"collected_loot": collected_loot,
		}))

func load_game() -> void:
	if not FileAccess.file_exists(SAVE_PATH):
		return
	var f := FileAccess.open(SAVE_PATH, FileAccess.READ)
	if not f:
		return
	var parsed = JSON.parse_string(f.get_as_text())
	if typeof(parsed) == TYPE_DICTIONARY:
		hp = int(parsed.get("hp", 100))
		scrap = int(parsed.get("scrap", 40))
		collected_loot = parsed.get("collected_loot", {})
