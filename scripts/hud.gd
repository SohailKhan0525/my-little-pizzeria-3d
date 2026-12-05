class_name GameHUD
extends CanvasLayer

signal shop_visibility_changed(is_open: bool)
signal reset_requested()

var cash_label: Label
var served_label: Label
var carry_label: Label
var cam_btn: Button
var sfx_btn: Button
var tutorial_panel: PanelContainer
var toast_panel: PanelContainer
var toast_label: Label
var shop_overlay: Control
var upgrade_rows: Dictionary = {}

var _toast_timer: float = 0.0


func _ready() -> void:
	layer = 10
	_build_top_bar()
	_build_tutorial_banner()
	_build_toast()
	_build_shop_modal()

	GameState.money_changed.connect(_on_money_changed)
	GameState.stats_changed.connect(_refresh_stats)
	GameState.camera_mode_changed.connect(_on_cam_changed)
	_on_money_changed(GameState.money)
	_refresh_stats()


func _process(delta: float) -> void:
	if _toast_timer > 0.0:
		_toast_timer -= delta
		if _toast_timer <= 0.0:
			toast_panel.visible = false


func _pill_style(bg: Color, border: Color = Color(1, 1, 1, 0.16), radius: int = 18) -> StyleBoxFlat:
	var sb := StyleBoxFlat.new()
	sb.bg_color = bg
	sb.border_color = border
	sb.set_border_width_all(2)
	sb.set_corner_radius_all(radius)
	sb.content_margin_left = 14
	sb.content_margin_right = 14
	sb.content_margin_top = 8
	sb.content_margin_bottom = 8
	return sb


func _build_top_bar() -> void:
	var root := MarginContainer.new()
	root.set_anchors_preset(Control.PRESET_TOP_WIDE)
	root.add_theme_constant_override("margin_left", 16)
	root.add_theme_constant_override("margin_right", 16)
	root.add_theme_constant_override("margin_top", 44)
	add_child(root)

	var vbox := VBoxContainer.new()
	vbox.add_theme_constant_override("separation", 10)
	root.add_child(vbox)

	# Row 1: Stats pills
	var row1 := HBoxContainer.new()
	row1.add_theme_constant_override("separation", 10)
	vbox.add_child(row1)

	cash_label = _make_stat_pill(row1, "$45", Color(0.11, 0.42, 0.22, 0.92), Color(0.45, 0.95, 0.56))
	served_label = _make_stat_pill(row1, "SERVED 0", Color(0.56, 0.18, 0.14, 0.92), Color(1.0, 0.72, 0.42))
	carry_label = _make_stat_pill(row1, "HAND 0/4", Color(0.22, 0.20, 0.28, 0.90), Color(0.95, 0.88, 0.72))

	# Row 2: Action buttons
	var row2 := HBoxContainer.new()
	row2.add_theme_constant_override("separation", 10)
	vbox.add_child(row2)

	var up_btn := _make_action_btn("UPGRADES", Color(0.84, 0.42, 0.12, 0.95))
	up_btn.pressed.connect(_open_shop)
	row2.add_child(up_btn)

	cam_btn = _make_action_btn("CAM: 3RD", Color(0.18, 0.45, 0.72, 0.95))
	cam_btn.pressed.connect(func() -> void: GameState.toggle_camera_mode())
	row2.add_child(cam_btn)

	sfx_btn = _make_action_btn("SFX: ON", Color(0.24, 0.24, 0.30, 0.92))
	sfx_btn.pressed.connect(_toggle_sfx)
	row2.add_child(sfx_btn)


func _make_stat_pill(parent: HBoxContainer, txt: String, bg: Color, border: Color) -> Label:
	var pc := PanelContainer.new()
	pc.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	pc.add_theme_stylebox_override("panel", _pill_style(bg, border, 18))
	parent.add_child(pc)

	var lbl := Label.new()
	lbl.text = txt
	lbl.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	lbl.add_theme_font_size_override("font_size", 24)
	lbl.add_theme_color_override("font_color", Color(1.0, 0.98, 0.92))
	pc.add_child(lbl)
	return lbl


func _make_action_btn(txt: String, bg: Color) -> Button:
	var btn := Button.new()
	btn.text = txt
	btn.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	btn.add_theme_font_size_override("font_size", 20)
	btn.add_theme_color_override("font_color", Color.WHITE)
	btn.add_theme_stylebox_override("normal", _pill_style(bg, Color(1, 1, 1, 0.28), 16))
	btn.add_theme_stylebox_override("hover", _pill_style(bg.lightened(0.12), Color(1, 1, 1, 0.42), 16))
	btn.add_theme_stylebox_override("pressed", _pill_style(bg.darkened(0.15), Color(1, 1, 1, 0.35), 16))
	return btn


func _build_tutorial_banner() -> void:
	tutorial_panel = PanelContainer.new()
	tutorial_panel.set_anchors_preset(Control.PRESET_BOTTOM_WIDE)
	tutorial_panel.offset_left = 24
	tutorial_panel.offset_right = -24
	tutorial_panel.offset_top = -94
	tutorial_panel.offset_bottom = -28
	tutorial_panel.mouse_filter = Control.MOUSE_FILTER_IGNORE
	tutorial_panel.add_theme_stylebox_override("panel", _pill_style(Color(0.12, 0.09, 0.07, 0.84), Color(1.0, 0.78, 0.36), 18))
	add_child(tutorial_panel)

	var lbl := Label.new()
	lbl.text = "Drag anywhere to walk! Grab hot pizzas at the Brick Oven -> Serve customers!"
	lbl.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	lbl.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	lbl.add_theme_font_size_override("font_size", 19)
	lbl.add_theme_color_override("font_color", Color(1.0, 0.95, 0.84))
	tutorial_panel.add_child(lbl)


func _build_toast() -> void:
	toast_panel = PanelContainer.new()
	toast_panel.set_anchors_preset(Control.PRESET_TOP_WIDE)
	toast_panel.offset_left = 40
	toast_panel.offset_right = -40
	toast_panel.offset_top = 186
	toast_panel.offset_bottom = 244
	toast_panel.visible = false
	toast_panel.mouse_filter = Control.MOUSE_FILTER_IGNORE
	toast_panel.add_theme_stylebox_override("panel", _pill_style(Color(0.14, 0.56, 0.32, 0.96), Color(0.75, 1.0, 0.80), 20))
	add_child(toast_panel)

	toast_label = Label.new()
	toast_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	toast_label.add_theme_font_size_override("font_size", 22)
	toast_label.add_theme_color_override("font_color", Color.WHITE)
	toast_panel.add_child(toast_label)


func _build_shop_modal() -> void:
	shop_overlay = ColorRect.new()
	shop_overlay.set_anchors_preset(Control.PRESET_FULL_RECT)
	shop_overlay.color = Color(0.05, 0.04, 0.03, 0.72)
	shop_overlay.visible = false
	add_child(shop_overlay)

	var center := CenterContainer.new()
	center.set_anchors_preset(Control.PRESET_FULL_RECT)
	shop_overlay.add_child(center)

	var card := PanelContainer.new()
	card.custom_minimum_size = Vector2(620, 620)
	card.add_theme_stylebox_override("panel", _pill_style(Color(0.15, 0.11, 0.09, 0.98), Color(0.95, 0.68, 0.30), 26))
	center.add_child(card)

	var vbox := VBoxContainer.new()
	vbox.add_theme_constant_override("separation", 16)
	card.add_child(vbox)

	var title := Label.new()
	title.text = "PIZZERIA UPGRADES"
	title.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	title.add_theme_font_size_override("font_size", 32)
	title.add_theme_color_override("font_color", Color(1.0, 0.88, 0.52))
	vbox.add_child(title)

	var defs: Array = [
		{"id": "speed", "name": "Chef Sneakers", "desc": "Walk faster between ovens & tables"},
		{"id": "carry", "name": "Pizza Stack +2", "desc": "Carry taller stacks of hot pizzas"},
		{"id": "oven", "name": "Turbo Wood Fire", "desc": "Brick ovens bake pizzas faster"},
		{"id": "price", "name": "Artisan Recipe", "desc": "Earn +$6 more per pizza sold"},
	]
	for d in defs:
		var uid: String = String(d["id"])
		var row := HBoxContainer.new()
		row.add_theme_constant_override("separation", 12)
		vbox.add_child(row)

		var info := VBoxContainer.new()
		info.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		row.add_child(info)

		var name_lbl := Label.new()
		name_lbl.add_theme_font_size_override("font_size", 24)
		name_lbl.add_theme_color_override("font_color", Color(1.0, 0.96, 0.90))
		info.add_child(name_lbl)

		var desc_lbl := Label.new()
		desc_lbl.text = String(d["desc"])
		desc_lbl.add_theme_font_size_override("font_size", 17)
		desc_lbl.add_theme_color_override("font_color", Color(0.80, 0.74, 0.66))
		info.add_child(desc_lbl)

		var buy_btn := _make_action_btn("$50", Color(0.18, 0.66, 0.32))
		buy_btn.size_flags_horizontal = Control.SIZE_SHRINK_END
		buy_btn.custom_minimum_size = Vector2(148, 56)
		buy_btn.pressed.connect(func() -> void: _on_buy_upgrade(uid))
		row.add_child(buy_btn)

		upgrade_rows[uid] = {"name": name_lbl, "title": String(d["name"]), "btn": buy_btn}

	var footer := HBoxContainer.new()
	footer.add_theme_constant_override("separation", 14)
	vbox.add_child(footer)

	var reset_btn := _make_action_btn("RESET SAVE", Color(0.68, 0.20, 0.18))
	reset_btn.pressed.connect(func() -> void:
		_close_shop()
		reset_requested.emit()
	)
	footer.add_child(reset_btn)

	var close_btn := _make_action_btn("BACK TO KITCHEN", Color(0.86, 0.44, 0.14))
	close_btn.pressed.connect(_close_shop)
	footer.add_child(close_btn)


func _on_buy_upgrade(uid: String) -> void:
	if GameState.buy_upgrade(uid):
		SoundFX.play_unlock()
		_refresh_shop()
	else:
		SoundFX.play_error()


func _open_shop() -> void:
	_refresh_shop()
	shop_overlay.visible = true
	shop_visibility_changed.emit(true)


func _close_shop() -> void:
	shop_overlay.visible = false
	shop_visibility_changed.emit(false)


func _refresh_shop() -> void:
	for uid in upgrade_rows.keys():
		var entry: Dictionary = upgrade_rows[uid]
		var lvl: int = GameState.get_upgrade_level(uid)
		var cost: int = GameState.get_upgrade_cost(uid)
		var name_lbl: Label = entry["name"]
		var btn: Button = entry["btn"]
		name_lbl.text = "%s (Lv.%d)" % [String(entry["title"]), lvl]
		if lvl >= 10:
			btn.text = "MAX"
			btn.disabled = true
		else:
			btn.text = "$%d" % cost
			btn.disabled = GameState.money < cost


func _toggle_sfx() -> void:
	GameState.sound_enabled = not GameState.sound_enabled
	sfx_btn.text = "SFX: ON" if GameState.sound_enabled else "SFX: OFF"
	GameState.save_game()


func _on_cam_changed(is_fp: bool) -> void:
	cam_btn.text = "CAM: 1ST" if is_fp else "CAM: 3RD"
	show_toast("1st-Person POV! Drag right side to look." if is_fp else "3rd-Person Follow Cam!")


func _on_money_changed(amount: int) -> void:
	cash_label.text = "$%d" % amount
	if shop_overlay.visible:
		_refresh_shop()


func _refresh_stats() -> void:
	served_label.text = "SERVED %d" % GameState.pizzas_served
	if GameState.pizzas_served >= 2:
		tutorial_panel.visible = false


func update_carry(count: int, max_count: int) -> void:
	carry_label.text = "HAND %d/%d" % [count, max_count]


func show_toast(msg: String) -> void:
	toast_label.text = msg
	toast_panel.visible = true
	_toast_timer = 3.2
