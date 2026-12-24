extends CanvasLayer

# Sleek Dark Frosted Mobile Touch HUD v0.2 (circular joystick, build bar, food heal, toast, crossfade)
var player: Node = null
var prompt_kind: String = ""
var prompt_target: String = ""
var joy_touch_id: int = -1
var look_touch_id: int = -1
var joy_center: Vector2 = Vector2.ZERO

var hp_bar: ProgressBar
var hp_lbl: Label
var day_lbl: Label
var scrap_lbl: Label
var food_btn: Button
var mode_btn: Button
var build_btn: Button
var mute_btn: Button
var atk_btn: Button
var prompt_btn: Button
var build_bar: HBoxContainer
var toast_panel: PanelContainer
var toast_lbl: Label
var toast_t: float = 0.0
var fade_rect: ColorRect
var joy_base: Panel
var joy_knob: Panel
var build_buttons: Dictionary = {}

func _ready() -> void:
	_build_ui()
	GameState.stats_changed.connect(_sync_stats)
	GameState.time_changed.connect(_sync_mode)
	GameState.prompt_changed.connect(_sync_prompt)
	GameState.toast_emitted.connect(_show_toast)
	GameState.build_mode_changed.connect(_sync_build_mode)
	GameState.scene_transition_requested.connect(_on_scene_transition)
	_sync_stats()
	_sync_mode(GameState.is_night)
	await get_tree().process_frame
	player = get_tree().get_first_node_in_group("player")
	if fade_rect:
		var tw: Tween = create_tween()
		tw.tween_property(fade_rect, "color:a", 0.0, 0.35)

func _pill_style(bg: Color, radius: int = 18, border_col: Color = Color(1, 1, 1, 0.16), border_w: int = 1) -> StyleBoxFlat:
	var sb: StyleBoxFlat = StyleBoxFlat.new()
	sb.bg_color = bg
	sb.set_corner_radius_all(radius)
	sb.set_border_width_all(border_w)
	sb.border_color = border_col
	sb.content_margin_left = 14
	sb.content_margin_right = 14
	sb.content_margin_top = 8
	sb.content_margin_bottom = 8
	return sb

func _build_ui() -> void:
	var root: Control = Control.new()
	root.set_anchors_preset(Control.PRESET_FULL_RECT)
	root.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(root)

	# Top-left HUD cluster
	var top_left: PanelContainer = PanelContainer.new()
	top_left.position = Vector2(22, 18)
	top_left.add_theme_stylebox_override("panel", _pill_style(Color(0.08, 0.10, 0.11, 0.72), 22))
	root.add_child(top_left)

	var tl_row: HBoxContainer = HBoxContainer.new()
	tl_row.add_theme_constant_override("separation", 14)
	top_left.add_child(tl_row)

	day_lbl = Label.new()
	day_lbl.add_theme_font_size_override("font_size", 18)
	day_lbl.add_theme_color_override("font_color", Color(0.96, 0.84, 0.56))
	day_lbl.text = "DAY 1"
	tl_row.add_child(day_lbl)

	var hp_box: VBoxContainer = VBoxContainer.new()
	hp_box.add_theme_constant_override("separation", 2)
	tl_row.add_child(hp_box)

	hp_bar = ProgressBar.new()
	hp_bar.custom_minimum_size = Vector2(126, 14)
	hp_bar.max_value = 100
	hp_bar.value = 100
	hp_bar.show_percentage = false
	var bar_bg: StyleBoxFlat = _pill_style(Color(0.18, 0.18, 0.18, 0.9), 7, Color(0, 0, 0, 0), 0)
	bar_bg.content_margin_left = 0
	bar_bg.content_margin_right = 0
	bar_bg.content_margin_top = 0
	bar_bg.content_margin_bottom = 0
	var bar_fg: StyleBoxFlat = _pill_style(Color(0.86, 0.30, 0.28, 1.0), 7, Color(0, 0, 0, 0), 0)
	bar_fg.content_margin_left = 0
	bar_fg.content_margin_right = 0
	bar_fg.content_margin_top = 0
	bar_fg.content_margin_bottom = 0
	hp_bar.add_theme_stylebox_override("background", bar_bg)
	hp_bar.add_theme_stylebox_override("fill", bar_fg)
	hp_box.add_child(hp_bar)

	hp_lbl = Label.new()
	hp_lbl.add_theme_font_size_override("font_size", 12)
	hp_lbl.add_theme_color_override("font_color", Color(0.92, 0.92, 0.88))
	hp_lbl.text = "HP 100/100"
	hp_box.add_child(hp_lbl)

	scrap_lbl = Label.new()
	scrap_lbl.add_theme_font_size_override("font_size", 18)
	scrap_lbl.add_theme_color_override("font_color", Color(0.94, 0.94, 0.90))
	scrap_lbl.text = "고철 45"
	tl_row.add_child(scrap_lbl)

	food_btn = Button.new()
	food_btn.text = "식량 2"
	food_btn.add_theme_font_size_override("font_size", 16)
	food_btn.add_theme_stylebox_override("normal", _pill_style(Color(0.26, 0.42, 0.28, 0.85), 14))
	food_btn.pressed.connect(func(): GameState.heal_with_food())
	tl_row.add_child(food_btn)

	# Top-right buttons
	var tr_row: HBoxContainer = HBoxContainer.new()
	tr_row.set_anchors_preset(Control.PRESET_TOP_RIGHT)
	tr_row.position = Vector2(-330, 18)
	tr_row.add_theme_constant_override("separation", 10)
	root.add_child(tr_row)

	build_btn = Button.new()
	build_btn.text = "건설"
	build_btn.custom_minimum_size = Vector2(92, 46)
	build_btn.add_theme_font_size_override("font_size", 17)
	build_btn.add_theme_stylebox_override("normal", _pill_style(Color(0.16, 0.20, 0.22, 0.78), 16))
	build_btn.pressed.connect(func(): GameState.toggle_build_mode())
	tr_row.add_child(build_btn)

	mode_btn = Button.new()
	mode_btn.text = "밤으로"
	mode_btn.custom_minimum_size = Vector2(102, 46)
	mode_btn.add_theme_font_size_override("font_size", 17)
	mode_btn.add_theme_stylebox_override("normal", _pill_style(Color(0.24, 0.22, 0.36, 0.82), 16))
	mode_btn.pressed.connect(func(): GameState.toggle_night())
	tr_row.add_child(mode_btn)

	mute_btn = Button.new()
	mute_btn.text = "소리ON"
	mute_btn.custom_minimum_size = Vector2(94, 46)
	mute_btn.add_theme_font_size_override("font_size", 15)
	mute_btn.add_theme_stylebox_override("normal", _pill_style(Color(0.14, 0.16, 0.18, 0.76), 16))
	mute_btn.pressed.connect(func():
		var m: bool = Sfx.toggle_mute()
		mute_btn.text = "무음" if m else "소리ON"
	)
	tr_row.add_child(mute_btn)

	# Build Selector Bar (shown only in Build Mode)
	build_bar = HBoxContainer.new()
	build_bar.set_anchors_preset(Control.PRESET_CENTER_BOTTOM)
	build_bar.position = Vector2(-248, -110)
	build_bar.add_theme_constant_override("separation", 10)
	build_bar.visible = false
	root.add_child(build_bar)
	for id in ["sandbag", "fence", "barrel", "turret"]:
		var b: Button = Button.new()
		var nm: String = str(GameState.BUILD_NAMES.get(id, id))
		var cost: int = int(GameState.BUILD_COSTS.get(id, 0))
		b.text = "%s\n%d" % [nm, cost]
		b.custom_minimum_size = Vector2(116, 66)
		b.add_theme_font_size_override("font_size", 15)
		var bid: String = str(id)
		b.pressed.connect(func(): GameState.select_build(bid))
		build_bar.add_child(b)
		build_buttons[bid] = b

	# Toast Banner
	toast_panel = PanelContainer.new()
	toast_panel.set_anchors_preset(Control.PRESET_CENTER_TOP)
	toast_panel.position = Vector2(-190, 82)
	toast_panel.custom_minimum_size = Vector2(380, 42)
	toast_panel.add_theme_stylebox_override("panel", _pill_style(Color(0.08, 0.10, 0.11, 0.85), 18, Color(0.95, 0.78, 0.36, 0.55), 1))
	toast_panel.visible = false
	toast_panel.mouse_filter = Control.MOUSE_FILTER_IGNORE
	root.add_child(toast_panel)

	toast_lbl = Label.new()
	toast_lbl.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	toast_lbl.add_theme_font_size_override("font_size", 16)
	toast_lbl.add_theme_color_override("font_color", Color(0.98, 0.94, 0.84))
	toast_panel.add_child(toast_lbl)

	# Contextual Door / Bed Prompt Button
	prompt_btn = Button.new()
	prompt_btn.set_anchors_preset(Control.PRESET_CENTER_BOTTOM)
	prompt_btn.position = Vector2(-130, -182)
	prompt_btn.custom_minimum_size = Vector2(260, 56)
	prompt_btn.add_theme_font_size_override("font_size", 19)
	prompt_btn.add_theme_stylebox_override("normal", _pill_style(Color(0.24, 0.44, 0.30, 0.92), 24, Color(0.86, 0.96, 0.82, 0.65), 2))
	prompt_btn.visible = false
	prompt_btn.pressed.connect(func():
		if prompt_kind == "scene" and prompt_target != "":
			GameState.enter_scene(prompt_target, not GameState.in_store)
		elif prompt_kind == "sleep":
			GameState.sleep_to_morning()
	)
	root.add_child(prompt_btn)

	# Bottom-left Circular Virtual Joystick
	joy_base = Panel.new()
	joy_base.set_anchors_preset(Control.PRESET_BOTTOM_LEFT)
	joy_base.position = Vector2(44, -188)
	joy_base.custom_minimum_size = Vector2(144, 144)
	joy_base.add_theme_stylebox_override("panel", _pill_style(Color(0.08, 0.10, 0.11, 0.42), 72, Color(0.95, 0.95, 0.90, 0.28), 2))
	joy_base.mouse_filter = Control.MOUSE_FILTER_IGNORE
	root.add_child(joy_base)

	joy_knob = Panel.new()
	joy_knob.position = Vector2(42, 42)
	joy_knob.custom_minimum_size = Vector2(60, 60)
	joy_knob.add_theme_stylebox_override("panel", _pill_style(Color(0.96, 0.94, 0.88, 0.62), 30, Color(1, 1, 1, 0.4), 1))
	joy_knob.mouse_filter = Control.MOUSE_FILTER_IGNORE
	joy_base.add_child(joy_knob)

	# Bottom-right Round Attack / Place Button
	atk_btn = Button.new()
	atk_btn.set_anchors_preset(Control.PRESET_BOTTOM_RIGHT)
	atk_btn.position = Vector2(-156, -166)
	atk_btn.custom_minimum_size = Vector2(114, 114)
	atk_btn.text = "공격"
	atk_btn.add_theme_font_size_override("font_size", 22)
	atk_btn.add_theme_stylebox_override("normal", _pill_style(Color(0.62, 0.24, 0.20, 0.86), 57, Color(1.0, 0.88, 0.72, 0.52), 2))
	atk_btn.pressed.connect(func():
		if player and player.has_method("perform_attack"):
			player.perform_attack()
	)
	root.add_child(atk_btn)

	# Fullscreen fade curtain for scene transition
	fade_rect = ColorRect.new()
	fade_rect.set_anchors_preset(Control.PRESET_FULL_RECT)
	fade_rect.color = Color(0.05, 0.06, 0.07, 1.0)
	fade_rect.mouse_filter = Control.MOUSE_FILTER_IGNORE
	root.add_child(fade_rect)

func _process(delta: float) -> void:
	if toast_t > 0.0:
		toast_t -= delta
		if toast_t <= 0.0 and toast_panel:
			toast_panel.visible = false

func _input(event: InputEvent) -> void:
	if not player:
		return
	var vp: Vector2 = get_viewport().get_visible_rect().size
	if event is InputEventScreenTouch:
		if event.pressed:
			if event.position.x < vp.x * 0.40 and event.position.y > vp.y * 0.25 and joy_touch_id == -1:
				joy_touch_id = event.index
				joy_center = joy_base.global_position + joy_base.size * 0.5
				_update_joy(event.position)
			elif event.position.x >= vp.x * 0.40 and look_touch_id == -1:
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
	var max_r: float = 52.0
	var d: Vector2 = pos - joy_center
	if d.length() > max_r:
		d = d.normalized() * max_r
	joy_knob.position = Vector2(42, 42) + d
	player.joy_input = d / max_r

func _sync_stats() -> void:
	if hp_bar:
		hp_bar.value = GameState.hp
	if hp_lbl:
		hp_lbl.text = "HP %d/%d" % [GameState.hp, GameState.max_hp]
	if day_lbl:
		if GameState.is_night:
			day_lbl.text = "NIGHT %d (%d/%d)" % [GameState.day, GameState.wave_kills, GameState.wave_target]
		else:
			day_lbl.text = "DAY %d" % GameState.day
	if scrap_lbl:
		scrap_lbl.text = "고철 %d" % GameState.scrap
	if food_btn:
		food_btn.text = "식량 %d" % GameState.food

func _sync_mode(is_night: bool) -> void:
	if mode_btn:
		mode_btn.text = "낮으로" if is_night else "밤으로"
	_sync_stats()

func _sync_prompt(vis: bool, label: String, action_kind: String, target: String) -> void:
	prompt_kind = action_kind
	prompt_target = target
	if prompt_btn:
		prompt_btn.text = label
		prompt_btn.visible = vis

func _sync_build_mode(active: bool, selected_id: String) -> void:
	if build_bar:
		build_bar.visible = active
	if atk_btn:
		atk_btn.text = "배치" if active else "공격"
		var c: Color = Color(0.24, 0.56, 0.34, 0.90) if active else Color(0.62, 0.24, 0.20, 0.86)
		atk_btn.add_theme_stylebox_override("normal", _pill_style(c, 57, Color(1.0, 0.92, 0.78, 0.55), 2))
	if build_btn:
		build_btn.text = "건설중" if active else "건설"
	for bid in build_buttons.keys():
		var b: Button = build_buttons[bid] as Button
		var sel: bool = (str(bid) == selected_id)
		var bg: Color = Color(0.32, 0.54, 0.34, 0.94) if sel else Color(0.10, 0.12, 0.14, 0.84)
		var br: Color = Color(0.96, 0.86, 0.48, 0.90) if sel else Color(1, 1, 1, 0.18)
		b.add_theme_stylebox_override("normal", _pill_style(bg, 14, br, 2 if sel else 1))

func _show_toast(msg: String) -> void:
	if toast_lbl and toast_panel:
		toast_lbl.text = msg
		toast_panel.visible = true
		toast_t = 2.6

func _on_scene_transition(target_scene: String, entering_store: bool) -> void:
	if not fade_rect:
		GameState.commit_scene_change(target_scene, entering_store)
		return
	var tw: Tween = create_tween()
	tw.tween_property(fade_rect, "color:a", 1.0, 0.28)
	tw.tween_callback(func(): GameState.commit_scene_change(target_scene, entering_store))
