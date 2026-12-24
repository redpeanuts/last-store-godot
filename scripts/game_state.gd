extends Node

signal stats_changed
signal time_changed(is_night: bool)
signal prompt_changed(visible: bool, label: String, action_kind: String, target: String)
signal toast_emitted(message: String)
signal build_mode_changed(active: bool, selected_id: String)
signal props_changed
signal scene_transition_requested(target_scene: String, entering_store: bool)
signal shake_requested(amount: float)

var hp: int = 100
var max_hp: int = 100
var scrap: int = 45
var food: int = 2
var day: int = 1
var wave_kills: int = 0
var wave_target: int = 4
var zombies_alive: int = 0
var is_night: bool = false
var in_store: bool = false
var build_mode: bool = false
var selected_build: String = "sandbag"
var collected_loot: Dictionary = {}
var placed_props: Array = []

const BUILD_COSTS: Dictionary = {
	"sandbag": 10,
	"fence": 15,
	"barrel": 20,
	"turret": 30,
}

const BUILD_NAMES: Dictionary = {
	"sandbag": "모래주머니",
	"fence": "철망벽",
	"barrel": "드럼통불",
	"turret": "석궁터렛",
}

const SAVE_PATH: String = "user://save_v2.json"

func _ready() -> void:
	load_game()

func add_scrap(amount: int) -> void:
	scrap = max(0, scrap + amount)
	stats_changed.emit()
	save_game()

func add_food(amount: int) -> void:
	food = max(0, food + amount)
	stats_changed.emit()
	save_game()

func change_hp(delta: int) -> void:
	hp = clamp(hp + delta, 0, max_hp)
	stats_changed.emit()
	if hp <= 0:
		toast("쓰러졌어요... 편의점에서 눈을 떴습니다")
		hp = 60
		scrap = max(0, scrap - 10)
		is_night = false
		time_changed.emit(false)
		save_game()
		enter_scene("res://scenes/store_interior.tscn", true)

func heal_with_food() -> void:
	if food <= 0:
		toast("식량이 부족해요! 주변을 탐색해 보세요")
		return
	if hp >= max_hp:
		toast("이미 체력이 가득해요")
		return
	food -= 1
	hp = min(max_hp, hp + 35)
	Sfx.play("pickup", 0.05, -2.0)
	toast("통조림 섭취! 체력 +35")
	stats_changed.emit()
	save_game()

func sleep_to_morning() -> void:
	hp = max_hp
	if is_night:
		is_night = false
		day += 1
		wave_kills = 0
		wave_target = 4 + (day - 1) * 2
		time_changed.emit(false)
	Sfx.play("pickup", 0.04, -1.0)
	toast("푹 쉬었어요! DAY %d 아침 · 체력 100%%" % day)
	stats_changed.emit()
	save_game()

func notify_zombie_kill() -> void:
	wave_kills += 1
	if is_night and wave_kills >= wave_target:
		is_night = false
		day += 1
		wave_kills = 0
		wave_target = 4 + (day - 1) * 2
		add_scrap(15)
		add_food(1)
		time_changed.emit(false)
		toast("새벽이 밝았어요! 보너스 +15 고철 · +1 식량")
	stats_changed.emit()

func toggle_night() -> void:
	is_night = not is_night
	wave_kills = 0
	time_changed.emit(is_night)
	if is_night:
		toast("밤이 됐어요! 비와 함께 좀비가 몰려옵니다")
	else:
		toast("낮이 밝았어요! 주변에서 자원을 모아 보세요")
	stats_changed.emit()

func toggle_build_mode() -> void:
	if in_store:
		toast("건설은 편의점 밖 마당에서 할 수 있어요")
		return
	build_mode = not build_mode
	build_mode_changed.emit(build_mode, selected_build)

func select_build(id: String) -> void:
	selected_build = id
	if not build_mode:
		build_mode = true
	build_mode_changed.emit(build_mode, selected_build)

func place_prop(kind: String, pos: Vector3, rot_y: float) -> bool:
	var cost: int = int(BUILD_COSTS.get(kind, 999))
	if scrap < cost:
		toast("고철이 부족해요! (%d 필요)" % cost)
		return false
	scrap -= cost
	placed_props.append({
		"kind": kind,
		"x": snappedf(pos.x, 0.1),
		"z": snappedf(pos.z, 0.1),
		"ry": snappedf(rot_y, 0.05),
	})
	Sfx.play("build", 0.08, -1.0)
	toast("%s 설치 완료! (-%d 고철)" % [str(BUILD_NAMES.get(kind, kind)), cost])
	stats_changed.emit()
	props_changed.emit()
	save_game()
	return true

func set_prompt(visible: bool, label: String = "", action_kind: String = "", target: String = "") -> void:
	prompt_changed.emit(visible, label, action_kind, target)

func toast(message: String) -> void:
	toast_emitted.emit(message)

func request_shake(amount: float) -> void:
	shake_requested.emit(amount)

func enter_scene(target_scene: String, entering_store: bool) -> void:
	Sfx.play("door", 0.02, -2.0)
	build_mode = false
	build_mode_changed.emit(false, selected_build)
	set_prompt(false)
	save_game()
	scene_transition_requested.emit(target_scene, entering_store)

func commit_scene_change(target_scene: String, entering_store: bool) -> void:
	in_store = entering_store
	get_tree().change_scene_to_file(target_scene)

func save_game() -> void:
	var f: FileAccess = FileAccess.open(SAVE_PATH, FileAccess.WRITE)
	if f:
		f.store_string(JSON.stringify({
			"hp": hp,
			"scrap": scrap,
			"food": food,
			"day": day,
			"collected_loot": collected_loot,
			"placed_props": placed_props,
		}))

func load_game() -> void:
	if not FileAccess.file_exists(SAVE_PATH):
		return
	var f: FileAccess = FileAccess.open(SAVE_PATH, FileAccess.READ)
	if not f:
		return
	var parsed: Variant = JSON.parse_string(f.get_as_text())
	if typeof(parsed) == TYPE_DICTIONARY:
		var d: Dictionary = parsed
		hp = clamp(int(d.get("hp", 100)), 1, max_hp)
		scrap = int(d.get("scrap", 45))
		food = int(d.get("food", 2))
		day = max(1, int(d.get("day", 1)))
		collected_loot = d.get("collected_loot", {})
		placed_props = d.get("placed_props", [])
