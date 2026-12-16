extends Label

# Shape a complete line once. Revealing glyphs must never change word wrapping.
const FACE := preload("res://assets/pink_step/russoone.ttf")
const RATE := 54.0
const TICK := 0.081
var _letters := 0.0
var _until_tick := 0.0

func _ready() -> void:
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_theme_font_override("font",FACE)
	add_theme_font_size_override("font_size",21)
	add_theme_color_override("font_color",Color("EAE6DF"))
	add_theme_constant_override("line_spacing",5)
	autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	visible_characters_behavior = TextServer.VC_CHARS_AFTER_SHAPING
	set_process(false)

func say(line: String,instant:=false) -> void:
	text = line
	_letters = 0.0
	_until_tick = 0.0
	visible_characters = line.length() if instant else 0
	set_process(not instant)

func _process(delta: float) -> void:
	_letters += delta*RATE
	_until_tick -= delta
	var shown := mini(text.length(),int(_letters))
	if shown==visible_characters:
		return
	visible_characters = shown
	if _until_tick<=0 and shown>0 and text[shown-1] not in " —….,!?«»":
		AudioSynth.play_sfx("type",0.0,-13)
		_until_tick = TICK
	if shown==text.length():
		set_process(false)
