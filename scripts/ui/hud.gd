extends CanvasLayer

signal restart_requested
signal menu_requested
signal pause_toggled(is_paused: bool)

var _level_label: Label
var _hp_label: Label
var _enemies_label: Label
var _clues_label: Label
var _weapon_label: Label
var _combo_label: Label
var _prompt_label: Label
var _curator_panel: PanelContainer
var _curator_label: Label
var _curator_timer: float = 0.0
var _damage_flash: ColorRect
var _damage_flash_alpha: float = 0.0

var _clear_banner: PanelContainer
var _death_overlay: ColorRect
var _pause_overlay: ColorRect

var _clue_modal: PanelContainer
var _clue_type_lbl: Label
var _clue_title_lbl: Label
var _clue_body_lbl: Label
var _clue_open: bool = false

func _ready() -> void:
	process_mode = Node.PROCESS_MODE_ALWAYS
	_build_ui()

func _build_ui() -> void:
	var root := Control.new()
	root.set_anchors_preset(Control.PRESET_FULL_RECT)
	root.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(root)

	_damage_flash = ColorRect.new()
	_damage_flash.set_anchors_preset(Control.PRESET_FULL_RECT)
	_damage_flash.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_damage_flash.color = Color(0.85, 0.06, 0.12, 0.0)
	root.add_child(_damage_flash)

	# Top-left status bar
	var tl_panel := _make_panel(Color(0.05, 0.04, 0.09, 0.84), Color("E0218A"))
	tl_panel.position = Vector2(18, 16)
	root.add_child(tl_panel)
	var tl_box := VBoxContainer.new()
	tl_box.add_theme_constant_override("separation", 4)
	tl_panel.add_child(tl_box)

	_level_label = _make_label("01 // PINK STEP", 17, Color("F4A6C1"))
	tl_box.add_child(_level_label)

	_hp_label = _make_label("ЖИЗНИ: ♥ ♥ ♥ ♥ ♥ (5/5)", 16, Color("FB7185"))
	tl_box.add_child(_hp_label)

	var stats_row := HBoxContainer.new()
	stats_row.add_theme_constant_override("separation", 18)
	tl_box.add_child(stats_row)
	_enemies_label = _make_label("ВРАГИ: 0", 15, Color("F8FAFC"))
	_clues_label = _make_label("УЛИКИ: 0/0", 15, Color("FBBF24"))
	stats_row.add_child(_enemies_label)
	stats_row.add_child(_clues_label)

	# Top-right combo
	_combo_label = _make_label("", 28, Color("7CE8D5"))
	_combo_label.set_anchors_preset(Control.PRESET_TOP_RIGHT)
	_combo_label.offset_left = -260
	_combo_label.offset_top = 18
	_combo_label.offset_right = -24
	_combo_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT
	root.add_child(_combo_label)

	# Top-center curator toast
	_curator_panel = _make_panel(Color(0.07, 0.05, 0.12, 0.92), Color("7CE8D5"))
	_curator_panel.set_anchors_preset(Control.PRESET_CENTER_TOP)
	_curator_panel.offset_left = -270
	_curator_panel.offset_right = 270
	_curator_panel.offset_top = 18
	_curator_panel.offset_bottom = 86
	root.add_child(_curator_panel)
	_curator_label = _make_label("", 14, Color("E2E8F0"))
	_curator_label.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	_curator_panel.add_child(_curator_label)
	_curator_panel.visible = false

	# Stage clear banner
	_clear_banner = _make_panel(Color(0.04, 0.12, 0.14, 0.9), Color("7CE8D5"))
	_clear_banner.set_anchors_preset(Control.PRESET_CENTER_TOP)
	_clear_banner.offset_left = -220
	_clear_banner.offset_right = 220
	_clear_banner.offset_top = 92
	_clear_banner.offset_bottom = 136
	root.add_child(_clear_banner)
	var clear_lbl := _make_label("ЗАЧИЩЕНО — ИДИТЕ К ЗОНЕ ВЫХОДА", 16, Color("7CE8D5"))
	clear_lbl.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_clear_banner.add_child(clear_lbl)
	_clear_banner.visible = false

	# Bottom-left weapon & controls
	var bl_panel := _make_panel(Color(0.05, 0.04, 0.09, 0.86), Color("7CE8D5"))
	bl_panel.set_anchors_preset(Control.PRESET_BOTTOM_LEFT)
	bl_panel.offset_left = 18
	bl_panel.offset_top = -94
	bl_panel.offset_right = 560
	bl_panel.offset_bottom = -16
	root.add_child(bl_panel)
	var bl_box := VBoxContainer.new()
	bl_panel.add_child(bl_box)
	_weapon_label = _make_label("КУЛАКИ // БЛИЖНИЙ БОЙ", 19, Color("F8FAFC"))
	var help_lbl := _make_label("WASD: Ход  |  ЛКМ: Удар/Выстрел  |  ПКМ: Бросить/Взять  |  E/Пробел: Добить/Улика  |  R: Рестарт", 12, Color("94A3B8"))
	bl_box.add_child(_weapon_label)
	bl_box.add_child(help_lbl)

	# Bottom-center interaction prompt
	_prompt_label = _make_label("", 18, Color("FDE047"))
	_prompt_label.set_anchors_preset(Control.PRESET_CENTER_BOTTOM)
	_prompt_label.offset_left = -240
	_prompt_label.offset_right = 240
	_prompt_label.offset_top = -138
	_prompt_label.offset_bottom = -104
	_prompt_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	root.add_child(_prompt_label)

	# Clue modal
	_clue_modal = _make_panel(Color(0.06, 0.05, 0.11, 0.96), Color("FBBF24"))
	_clue_modal.set_anchors_preset(Control.PRESET_CENTER)
	_clue_modal.offset_left = -280
	_clue_modal.offset_top = -150
	_clue_modal.offset_right = 280
	_clue_modal.offset_bottom = 150
	_clue_modal.visible = false
	root.add_child(_clue_modal)

	var clue_vbox := VBoxContainer.new()
	clue_vbox.add_theme_constant_override("separation", 10)
	_clue_modal.add_child(clue_vbox)
	_clue_type_lbl = _make_label("УЛИКА", 13, Color("FBBF24"))
	_clue_title_lbl = _make_label("Заголовок", 22, Color("F8FAFC"))
	_clue_body_lbl = _make_label("Текст", 16, Color("CBD5E1"))
	_clue_body_lbl.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	_clue_body_lbl.custom_minimum_size = Vector2(510, 120)
	var close_btn := Button.new()
	close_btn.text = "ЗАКРЫТЬ [E / ПРОБЕЛ]"
	close_btn.pressed.connect(close_clue_modal)
	clue_vbox.add_child(_clue_type_lbl)
	clue_vbox.add_child(_clue_title_lbl)
	clue_vbox.add_child(_clue_body_lbl)
	clue_vbox.add_child(close_btn)

	# Death overlay
	_death_overlay = ColorRect.new()
	_death_overlay.set_anchors_preset(Control.PRESET_FULL_RECT)
	_death_overlay.color = Color(0.45, 0.02, 0.05, 0.42)
	_death_overlay.visible = false
	root.add_child(_death_overlay)
	var death_lbl := _make_label("ПОГИБЛА\nНАЖМИТЕ [R] ДЛЯ РЕСТАРТА", 34, Color("FEE2E2"))
	death_lbl.set_anchors_preset(Control.PRESET_CENTER)
	death_lbl.offset_left = -340
	death_lbl.offset_right = 340
	death_lbl.offset_top = -70
	death_lbl.offset_bottom = 70
	death_lbl.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	death_lbl.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	_death_overlay.add_child(death_lbl)

	# Pause overlay
	_pause_overlay = ColorRect.new()
	_pause_overlay.set_anchors_preset(Control.PRESET_FULL_RECT)
	_pause_overlay.color = Color(0.03, 0.02, 0.06, 0.78)
	_pause_overlay.visible = false
	root.add_child(_pause_overlay)

	var pause_box := VBoxContainer.new()
	pause_box.set_anchors_preset(Control.PRESET_CENTER)
	pause_box.offset_left = -160
	pause_box.offset_right = 160
	pause_box.offset_top = -120
	pause_box.offset_bottom = 120
	pause_box.add_theme_constant_override("separation", 12)
	_pause_overlay.add_child(pause_box)

	var p_title := _make_label("ПАУЗА", 28, Color("F4A6C1"))
	p_title.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	pause_box.add_child(p_title)

	var btn_resume := Button.new()
	btn_resume.text = "ПРОДОЛЖИТЬ"
	btn_resume.pressed.connect(func(): set_pause_visible(false))
	pause_box.add_child(btn_resume)

	var btn_restart := Button.new()
	btn_restart.text = "РЕСТАРТ УРОВНЯ [R]"
	btn_restart.pressed.connect(func():
		set_pause_visible(false)
		restart_requested.emit()
	)
	pause_box.add_child(btn_restart)

	var btn_menu := Button.new()
	btn_menu.text = "В ГЛАВНОЕ МЕНЮ"
	btn_menu.pressed.connect(func():
		set_pause_visible(false)
		menu_requested.emit()
	)
	pause_box.add_child(btn_menu)

func _process(delta: float) -> void:
	if _damage_flash_alpha > 0.0:
		_damage_flash_alpha = maxf(0.0, _damage_flash_alpha - delta * 1.4)
		_damage_flash.color = Color(0.85, 0.06, 0.12, _damage_flash_alpha)
	if _curator_timer > 0.0:
		_curator_timer -= delta
		if _curator_timer <= 0.0:
			_curator_panel.visible = false

func _unhandled_input(event: InputEvent) -> void:
	if _clue_open and (event.is_action_pressed("interact") or event.is_action_pressed("pause")):
		close_clue_modal()
		get_viewport().set_input_as_handled()
		return
	if event.is_action_pressed("pause") and not _death_overlay.visible:
		set_pause_visible(not _pause_overlay.visible)
		get_viewport().set_input_as_handled()

func set_level_info(code: String, level_name: String) -> void:
	_level_label.text = "%s // %s" % [code, level_name.to_upper()]

func set_hp(hp_val: int, max_hp: int) -> void:
	var hearts := ""
	for i in range(max_hp):
		hearts += "♥ " if i < hp_val else "♡ "
	_hp_label.text = "ЖИЗНИ: %s(%d/%d)" % [hearts, hp_val, max_hp]
	if hp_val <= 1:
		_hp_label.add_theme_color_override("font_color", Color("EF4444"))
	elif hp_val <= 2:
		_hp_label.add_theme_color_override("font_color", Color("FBBF24"))
	else:
		_hp_label.add_theme_color_override("font_color", Color("FB7185"))

func flash_damage() -> void:
	_damage_flash_alpha = 0.34
	_damage_flash.color = Color(0.85, 0.06, 0.12, _damage_flash_alpha)

func set_enemies_remaining(alive: int, total: int) -> void:
	_enemies_label.text = "ВРАГИ: %d/%d" % [alive, total]
	_clear_banner.visible = (alive == 0 and total > 0)

func set_clues_count(found: int, total: int) -> void:
	_clues_label.text = "УЛИКИ: %d/%d" % [found, total]

func set_weapon(weapon_id: String, ammo: int) -> void:
	var data: Dictionary = LevelData.WEAPONS.get(weapon_id, LevelData.WEAPONS["fists"])
	var wname: String = data.get("name", weapon_id).to_upper()
	if data.get("type", "melee") == "gun":
		_weapon_label.text = "%s // ПАТРОНЫ: %d" % [wname, ammo]
	else:
		_weapon_label.text = "%s // БЛИЖНИЙ БОЙ" % wname

func set_combo(combo: int) -> void:
	if combo > 1:
		_combo_label.text = "x%d КОМБО!" % combo
	else:
		_combo_label.text = ""

func set_prompt(txt: String) -> void:
	_prompt_label.text = txt

func show_curator_toast(msg: String, duration: float = 6.5) -> void:
	_curator_label.text = msg
	_curator_panel.visible = true
	_curator_timer = duration

func show_clue_modal(data: Dictionary) -> void:
	_clue_open = true
	_clue_type_lbl.text = "УЛИКА // " + str(data.get("type", ""))
	_clue_title_lbl.text = str(data.get("title", ""))
	_clue_body_lbl.text = str(data.get("body", ""))
	_clue_modal.visible = true
	get_tree().paused = true

func close_clue_modal() -> void:
	_clue_open = false
	_clue_modal.visible = false
	if not _pause_overlay.visible:
		get_tree().paused = false

func show_death() -> void:
	_death_overlay.visible = true

func set_pause_visible(vis: bool) -> void:
	_pause_overlay.visible = vis
	get_tree().paused = vis
	pause_toggled.emit(vis)

func _make_panel(bg: Color, border: Color) -> PanelContainer:
	var p := PanelContainer.new()
	var sb := StyleBoxFlat.new()
	sb.bg_color = bg
	sb.border_color = border
	sb.set_border_width_all(2)
	sb.set_corner_radius_all(4)
	sb.content_margin_left = 14
	sb.content_margin_right = 14
	sb.content_margin_top = 10
	sb.content_margin_bottom = 10
	p.add_theme_stylebox_override("panel", sb)
	return p

func _make_label(txt: String, size: int, col: Color) -> Label:
	var l := Label.new()
	l.text = txt
	l.add_theme_font_size_override("font_size", size)
	l.add_theme_color_override("font_color", col)
	return l
