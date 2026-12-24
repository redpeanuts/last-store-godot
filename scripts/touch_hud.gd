extends CanvasLayer

var player: Node = null
var target_scene: String = ""
var joy_touch_id: int = -1
var look_touch_id: int = -1
var joy_center: Vector2 = Vector2.ZERO

var hp_bar: ProgressBar
var scrap_label: Label
var mode_btn: Button
var door_btn: Button
var joy_base: Control
var joy_knob: Control

func _ready() -> void:
	_build_ui()
	GameState.stats_changed.connect(_sync_stats)
	GameState.time_changed.connect(_sync_mode)
	GameState.door_prompt_changed.connect(_sync_door)
	_sync_stats()
	_sync_mode(GameState.is_night)
	await get_tree().process_frame
	player = get_tree().get_first_node_in_group("player")

func _build_ui() -> void:
	var root := Control.new()
	root.set_anchors_preset(Control.PRESET_FULL_RECT)
	root.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(root)

	# Top-left HUD pill (HP + Scrap)
	var top_bar := HBoxContainer.new()
	top_bar.position = Vector2(20, 18)
	top_bar.add_theme_constant_override("separation", 14)
	root.add_child(top_bar)

	hp_bar = ProgressBar.new()
	hp_bar.custom_minimum_size = Vector2(120, 20)
	hp_bar.max_value = 100
	hp_bar.value = 100
	hp_bar.show_percentage = false
	top_bar.add_child(hp_bar)

	scrap_label = Label.new()
	scrap_label.add_theme_font_size_override("font_size", 22)
	scrap_label.text = "🔩 40"
	top_bar.add_child(scrap_label)

	# Top-right Day/Night button
	mode_btn = Button.new()
	mode_btn.set_anchors_preset(Control.PRESET_TOP_RIGHT)
	mode_btn.position = Vector2(-130, 16)
	mode_btn.custom_minimum_size = Vector2(110, 46)
	mode_btn.text = "밤으로"
	mode_btn.pressed.connect(func(): GameState.toggle_night())
	root.add_child(mode_btn)

	# Contextual Door Enter/Exit button
	door_btn = Button.new()
	door_btn.set_anchors_preset(Control.PRESET_CENTER_BOTTOM)
	door_btn.position = Vector2(-115, -135)
	door_btn.custom_minimum_size = Vector2(230, 56)
	door_btn.visible = false
	door_btn.pressed.connect(func():
		if target_scene != "":
			GameState.enter_scene(target_scene, not GameState.in_store)
	)
	root.add_child(door_btn)

	# Bottom-left Virtual Joystick visual
	joy_base = Panel.new()
	joy_base.set_anchors_preset(Control.PRESET_BOTTOM_LEFT)
	joy_base.position = Vector2(44, -188)
	joy_base.custom_minimum_size = Vector2(140, 140)
	joy_base.modulate = Color(1, 1, 1, 0.45)
	joy_base.mouse_filter = Control.MOUSE_FILTER_IGNORE
	root.add_child(joy_base)

	joy_knob = Panel.new()
	joy_knob.position = Vector2(42, 42)
	joy_knob.custom_minimum_size = Vector2(56, 56)
	joy_knob.mouse_filter = Control.MOUSE_FILTER_IGNORE
	joy_base.add_child(joy_knob)

	# Bottom-right Attack button
	var atk_btn := Button.new()
	atk_btn.set_anchors_preset(Control.PRESET_BOTTOM_RIGHT)
	atk_btn.position = Vector2(-152, -162)
	atk_btn.custom_minimum_size = Vector2(108, 108)
	atk_btn.text = "공격"
	atk_btn.add_theme_font_size_override("font_size", 22)
	atk_btn.pressed.connect(func():
		if player and player.has_method("perform_attack"):
			player.perform_attack()
	)
	root.add_child(atk_btn)

func _input(event: InputEvent) -> void:
	if not player:
		return
	var vp := get_viewport().get_visible_rect().size
	if event is InputEventScreenTouch:
		if event.pressed:
			if event.position.x < vp.x * 0.42 and joy_touch_id == -1:
				joy_touch_id = event.index
				joy_center = joy_base.global_position + joy_base.size * 0.5
				_update_joy(event.position)
			elif event.position.x >= vp.x * 0.42 and look_touch_id == -1:
				look_touch_id = event.index
		else:
			if event.index == joy_touch_id:
				joy_touch_id = -1
				player.joy_input = Vector2.ZERO
				joy_knob.position = Vector2(42, 42)
			elif event.index == look_touch_id:
				look_touch_id = -1
	elif event is InputEventScreenDrag:
		if event.index == joy_touch_id:
			_update_joy(event.position)
		elif event.index == look_touch_id:
			player.add_look_delta(event.relative)

func _update_joy(pos: Vector2) -> void:
	var max_r := 56.0
	var d := pos - joy_center
	if d.length() > max_r:
		d = d.normalized() * max_r
	joy_knob.position = Vector2(42, 42) + d
	player.joy_input = d / max_r

func _sync_stats() -> void:
	if hp_bar:
		hp_bar.value = GameState.hp
	if scrap_label:
		scrap_label.text = "🔩 %d" % GameState.scrap

func _sync_mode(is_night: bool) -> void:
	if mode_btn:
		mode_btn.text = "낮으로" if is_night else "밤으로"

func _sync_door(vis: bool, label: String, scene_path: String) -> void:
	target_scene = scene_path
	if door_btn:
		door_btn.text = label
		door_btn.visible = vis
