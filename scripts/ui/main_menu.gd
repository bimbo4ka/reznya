extends Control

var _pulse: float = 0.0
var _bg_fx: Control

func _ready() -> void:
	_build_ui()

func _build_ui() -> void:
	var bg := ColorRect.new()
	bg.set_anchors_preset(Control.PRESET_FULL_RECT)
	bg.color = Color("0B0814")
	add_child(bg)

	_bg_fx = Control.new()
	_bg_fx.set_anchors_preset(Control.PRESET_FULL_RECT)
	_bg_fx.draw.connect(_draw_neon_grid)
	add_child(_bg_fx)

	var center_box := VBoxContainer.new()
	center_box.set_anchors_preset(Control.PRESET_CENTER)
	center_box.offset_left = -360
	center_box.offset_right = 360
	center_box.offset_top = -250
	center_box.offset_bottom = 250
	center_box.add_theme_constant_override("separation", 18)
	add_child(center_box)

	var sub_top := Label.new()
	sub_top.text = "РАСШИРЕННЫЙ ПРОТОТИП • GODOT 4.7"
	sub_top.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	sub_top.add_theme_font_size_override("font_size", 14)
	sub_top.add_theme_color_override("font_color", Color("7CE8D5"))
	center_box.add_child(sub_top)

	var title := Label.new()
	title.text = "NEON & BLOOD\nVELVET CROWN"
	title.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	title.add_theme_font_size_override("font_size", 52)
	title.add_theme_color_override("font_color", Color("F4A6C1"))
	center_box.add_child(title)

	var tagline := Label.new()
	tagline.text = "Глянцевый неон сверху. Грязь и правда — на паркете."
	tagline.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	tagline.add_theme_font_size_override("font_size", 16)
	tagline.add_theme_color_override("font_color", Color("CBD5E1"))
	center_box.add_child(tagline)

	var btn_start := Button.new()
	btn_start.text = "НАЧАТЬ ИСТОРИЮ (CS_01 -> УРОВЕНЬ 01)"
	btn_start.custom_minimum_size = Vector2(0, 48)
	btn_start.pressed.connect(func():
		AudioSynth.play_sfx("ui_blip")
		GameState.start_new_campaign()
	)
	center_box.add_child(btn_start)

	var btn_mode := Button.new()
	btn_mode.text = "РЕЖИМ: 3D ИЗОМЕТРИЯ + ПИКСЕЛЬНЫЙ ФИЛЬТР" if GameState.use_isometric else "РЕЖИМ: 2D ВИД СВЕРХУ"
	btn_mode.custom_minimum_size = Vector2(0, 40)
	btn_mode.pressed.connect(func():
		AudioSynth.play_sfx("ui_blip")
		GameState.use_isometric = not GameState.use_isometric
		btn_mode.text = "РЕЖИМ: 3D ИЗОМЕТРИЯ + ПИКСЕЛЬНЫЙ ФИЛЬТР" if GameState.use_isometric else "РЕЖИМ: 2D ВИД СВЕРХУ"
	)
	center_box.add_child(btn_mode)

	var stages_lbl := Label.new()
	stages_lbl.text = "БЫСТРЫЙ ВЫБОР ЭТАПА:"
	stages_lbl.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	stages_lbl.add_theme_font_size_override("font_size", 14)
	stages_lbl.add_theme_color_override("font_color", Color("94A3B8"))
	center_box.add_child(stages_lbl)

	var row := HBoxContainer.new()
	row.add_theme_constant_override("separation", 10)
	center_box.add_child(row)

	var levels := LevelData.get_levels()
	for lvl in levels:
		var idx: int = lvl["index"]
		var b := Button.new()
		b.text = "%s. %s" % [lvl["code"], lvl["name"]]
		b.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		b.custom_minimum_size = Vector2(0, 40)
		b.pressed.connect(func():
			AudioSynth.play_sfx("ui_blip")
			GameState.start_level(idx)
		)
		row.add_child(b)

	var controls_panel := PanelContainer.new()
	var sb := StyleBoxFlat.new()
	sb.bg_color = Color(0.08, 0.06, 0.14, 0.88)
	sb.border_color = Color("E0218A")
	sb.set_border_width_all(2)
	sb.set_corner_radius_all(6)
	sb.content_margin_left = 18
	sb.content_margin_right = 18
	sb.content_margin_top = 14
	sb.content_margin_bottom = 14
	controls_panel.add_theme_stylebox_override("panel", sb)
	center_box.add_child(controls_panel)

	var ctrl_lbl := Label.new()
	ctrl_lbl.text = "УПРАВЛЕНИЕ:\n• WASD / Стрелки — движение   |   Мышь — прицел и обзор\n• ЛКМ — удар / выстрел   |   ПКМ — бросить оружие (оглушает!) / подобрать\n• E или Пробел — добить сбитого врага / осмотреть улику / взять оружие\n• R — мгновенный рестарт уровня   |   ESC — пауза"
	ctrl_lbl.add_theme_font_size_override("font_size", 14)
	ctrl_lbl.add_theme_color_override("font_color", Color("E2E8F0"))
	controls_panel.add_child(ctrl_lbl)

	var clues_lbl := Label.new()
	clues_lbl.text = "СОБРАНО УЛИК В ЭТОЙ СЕССИИ: %d / 6" % GameState.discovered_clues.size()
	clues_lbl.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	clues_lbl.add_theme_font_size_override("font_size", 13)
	clues_lbl.add_theme_color_override("font_color", Color("FBBF24"))
	center_box.add_child(clues_lbl)

func _process(delta: float) -> void:
	_pulse += delta * 2.0
	_bg_fx.queue_redraw()

func _draw_neon_grid() -> void:
	var sz := size
	var step := 64.0
	for x in range(0, int(sz.x), int(step)):
		_bg_fx.draw_line(Vector2(x, 0), Vector2(x, sz.y), Color(0.88, 0.13, 0.54, 0.08), 1.0)
	for y in range(0, int(sz.y), int(step)):
		_bg_fx.draw_line(Vector2(0, y), Vector2(sz.x, y), Color(0.49, 0.91, 0.84, 0.07), 1.0)
	_bg_fx.draw_circle(Vector2(sz.x * 0.5, sz.y * 0.35), 220.0 + sin(_pulse) * 14.0, Color(0.78, 0.11, 0.15, 0.08))
