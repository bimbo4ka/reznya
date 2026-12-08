extends Control

var _cs_data: Dictionary = {}
var _frames: Array = []
var _frame_idx: int = 0
var _full_text: String = ""
var _visible_chars: float = 0.0
var _typing: bool = false

var _bg: ColorRect
var _art_canvas: Control
var _title_lbl: Label
var _tag_lbl: Label
var _speaker_lbl: Label
var _body_lbl: Label
var _hint_lbl: Label
var _progress_lbl: Label
var _pulse: float = 0.0

func _ready() -> void:
	var all_cs := LevelData.get_cutscenes()
	_cs_data = all_cs.get(GameState.current_cutscene_id, all_cs["CS_01"])
	_frames = _cs_data.get("frames", [])
	_build_ui()
	_show_frame(0)

func _build_ui() -> void:
	_bg = ColorRect.new()
	_bg.set_anchors_preset(Control.PRESET_FULL_RECT)
	_bg.color = _cs_data.get("bg_color", Color("120D1A"))
	add_child(_bg)

	_art_canvas = Control.new()
	_art_canvas.set_anchors_preset(Control.PRESET_FULL_RECT)
	_art_canvas.draw.connect(_draw_mood_art)
	add_child(_art_canvas)

	var margin := MarginContainer.new()
	margin.set_anchors_preset(Control.PRESET_FULL_RECT)
	margin.add_theme_constant_override("margin_left", 72)
	margin.add_theme_constant_override("margin_right", 72)
	margin.add_theme_constant_override("margin_top", 42)
	margin.add_theme_constant_override("margin_bottom", 42)
	add_child(margin)

	var vbox := VBoxContainer.new()
	vbox.add_theme_constant_override("separation", 18)
	margin.add_child(vbox)

	# Header bar
	var top_bar := HBoxContainer.new()
	vbox.add_child(top_bar)
	_title_lbl = Label.new()
	_title_lbl.text = _cs_data.get("title", "")
	_title_lbl.add_theme_font_size_override("font_size", 18)
	_title_lbl.add_theme_color_override("font_color", _cs_data.get("accent_color", Color("F4A6C1")))
	_title_lbl.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	top_bar.add_child(_title_lbl)

	var skip_btn := Button.new()
	skip_btn.text = "ПРОПУСТИТЬ >>"
	skip_btn.pressed.connect(_finish_cutscene)
	top_bar.add_child(skip_btn)

	# Spacer for central art
	var spacer := Control.new()
	spacer.size_flags_vertical = Control.SIZE_EXPAND_FILL
	vbox.add_child(spacer)

	# Dialogue card
	var panel := PanelContainer.new()
	var sb := StyleBoxFlat.new()
	sb.bg_color = Color(0.05, 0.04, 0.09, 0.90)
	sb.border_color = _cs_data.get("accent_color", Color("F4A6C1"))
	sb.set_border_width_all(2)
	sb.set_corner_radius_all(6)
	sb.content_margin_left = 26
	sb.content_margin_right = 26
	sb.content_margin_top = 20
	sb.content_margin_bottom = 20
	panel.add_theme_stylebox_override("panel", sb)
	vbox.add_child(panel)

	var card_box := VBoxContainer.new()
	card_box.add_theme_constant_override("separation", 10)
	panel.add_child(card_box)

	var meta_row := HBoxContainer.new()
	meta_row.add_theme_constant_override("separation", 12)
	card_box.add_child(meta_row)

	_tag_lbl = Label.new()
	_tag_lbl.add_theme_font_size_override("font_size", 13)
	_tag_lbl.add_theme_color_override("font_color", Color("7CE8D5"))
	meta_row.add_child(_tag_lbl)

	_speaker_lbl = Label.new()
	_speaker_lbl.add_theme_font_size_override("font_size", 20)
	_speaker_lbl.add_theme_color_override("font_color", Color("F8FAFC"))
	_speaker_lbl.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	meta_row.add_child(_speaker_lbl)

	_progress_lbl = Label.new()
	_progress_lbl.add_theme_font_size_override("font_size", 14)
	_progress_lbl.add_theme_color_override("font_color", Color("94A3B8"))
	meta_row.add_child(_progress_lbl)

	_body_lbl = Label.new()
	_body_lbl.custom_minimum_size = Vector2(0, 96)
	_body_lbl.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	_body_lbl.add_theme_font_size_override("font_size", 21)
	_body_lbl.add_theme_color_override("font_color", Color("E2E8F0"))
	card_box.add_child(_body_lbl)

	_hint_lbl = Label.new()
	_hint_lbl.text = "[ПРОБЕЛ / ENTER / КЛИК] ДАЛЕЕ"
	_hint_lbl.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT
	_hint_lbl.add_theme_font_size_override("font_size", 13)
	_hint_lbl.add_theme_color_override("font_color", Color("94A3B8"))
	card_box.add_child(_hint_lbl)

func _show_frame(idx: int) -> void:
	if idx >= _frames.size():
		_finish_cutscene()
		return
	_frame_idx = idx
	var f: Dictionary = _frames[idx]
	_tag_lbl.text = "[%s]" % f.get("tag", "")
	_speaker_lbl.text = f.get("speaker", "")
	_full_text = f.get("text", "")
	if GameState.current_cutscene_id == "CS_04" and idx == _frames.size() - 1:
		_full_text += "\n\nСобрано улик в прохождении: %d / 6" % GameState.discovered_clues.size()
	_body_lbl.text = _full_text
	_body_lbl.visible_characters = 0
	_visible_chars = 0.0
	_typing = true
	_progress_lbl.text = "%d / %d" % [idx + 1, _frames.size()]
	_art_canvas.queue_redraw()

func _process(delta: float) -> void:
	_pulse += delta * 2.5
	_art_canvas.queue_redraw()
	if _typing:
		_visible_chars += delta * 52.0
		if _visible_chars >= _full_text.length():
			_body_lbl.visible_characters = -1
			_typing = false
		else:
			_body_lbl.visible_characters = int(_visible_chars)

func _input(event: InputEvent) -> void:
	if event.is_action_pressed("interact") or event.is_action_pressed("ui_accept") or (event is InputEventMouseButton and event.pressed and event.button_index == MOUSE_BUTTON_LEFT):
		if _typing:
			_body_lbl.visible_characters = -1
			_typing = false
			AudioSynth.play_sfx("ui_blip")
		else:
			AudioSynth.play_sfx("ui_blip")
			_show_frame(_frame_idx + 1)

func _finish_cutscene() -> void:
	var act: String = _cs_data.get("next_action", "menu")
	if act == "level":
		GameState.start_level(_cs_data.get("next_level", 0))
	else:
		GameState.go_to_main_menu()

func _draw_mood_art() -> void:
	if _frames.is_empty():
		return
	var mood: String = _frames[_frame_idx].get("mood", "dark")
	var sz := size
	var center := Vector2(sz.x * 0.5, sz.y * 0.36)

	# Stylized neon frame / silhouette depending on scene mood
	match mood:
		"pastel":
			_art_canvas.draw_circle(center, 120.0 + sin(_pulse) * 6.0, Color(0.96, 0.65, 0.76, 0.14))
			_art_canvas.draw_arc(center, 100.0, 0.0, TAU, 48, Color("F4A6C1", 0.55), 2.5)
			_art_canvas.draw_arc(center, 132.0, 0.0, TAU, 48, Color("7CE8D5", 0.35), 1.5)
		"curator":
			# Minimalist phone/terminal frame
			var r := Rect2(center - Vector2(140, 85), Vector2(280, 170))
			_art_canvas.draw_rect(r, Color(0.05, 0.08, 0.14, 0.85))
			_art_canvas.draw_rect(r, Color("7CE8D5", 0.75), false, 2.5)
			_art_canvas.draw_line(r.position + Vector2(24, 42), r.position + Vector2(210, 42), Color("7CE8D5", 0.6), 4.0)
			_art_canvas.draw_line(r.position + Vector2(24, 72), r.position + Vector2(240, 72), Color("94A3B8", 0.45), 3.0)
			_art_canvas.draw_line(r.position + Vector2(24, 96), r.position + Vector2(180, 96), Color("94A3B8", 0.45), 3.0)
		"blood":
			_art_canvas.draw_circle(center, 115.0, Color(0.78, 0.11, 0.15, 0.20 + 0.05 * sin(_pulse * 1.6)))
			_art_canvas.draw_arc(center, 90.0, 0.0, TAU, 40, Color("C81D25", 0.8), 3.0)
			_art_canvas.draw_line(center + Vector2(-55, -55), center + Vector2(55, 55), Color("C81D25", 0.5), 4.0)
		_:
			_art_canvas.draw_rect(Rect2(center - Vector2(180, 70), Vector2(360, 140)), Color(1, 1, 1, 0.04))
			_art_canvas.draw_rect(Rect2(center - Vector2(180, 70), Vector2(360, 140)), Color("5E81AC", 0.4), false, 2.0)
