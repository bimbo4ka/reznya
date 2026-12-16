extends RefCounted
const FILE := "user://pink_step_settings.cfg"
const HEART_OPTIONS := [2,4,6,8]
const DEFAULT_HEARTS := 6
const KEYS := {
	"move_up":["Вверх",KEY_W], "move_down":["Вниз",KEY_S],
	"move_left":["Влево",KEY_A], "move_right":["Вправо",KEY_D],
	"interact":["Действие",KEY_E], "restart":["Заново",KEY_R],
	"look_ahead":["Обзор",KEY_SHIFT],
	"attack":["Атака",0], "throw_weapon":["Оружие",0]
}
const PAD := {"interact":JOY_BUTTON_A,"throw_weapon":JOY_BUTTON_X,"look_ahead":JOY_BUTTON_RIGHT_SHOULDER,"restart":JOY_BUTTON_BACK}
const BLOCKED := [KEY_ESCAPE,KEY_TAB,KEY_ENTER,KEY_KP_ENTER,KEY_SPACE,KEY_LEFT,KEY_RIGHT,KEY_UP,KEY_DOWN,KEY_F2,KEY_F3,KEY_F11,KEY_1,KEY_2,KEY_3,KEY_4,KEY_5,KEY_6]
var hearts := DEFAULT_HEARTS
var music := 100
var effects := 100
var shake := 100
var lights := true
var shadows := true
var fullscreen := false
var bound := {}
var capture := ""
var hint := ""
var source := FILE
var defaults := {}
var added: Array[String] = []

func open(path:=FILE) -> void:
	source = path
	var cfg := ConfigFile.new()
	if source and FileAccess.file_exists(source):
		cfg.load(source)
	var saved_hearts = cfg.get_value("game","hearts",DEFAULT_HEARTS)
	hearts = saved_hearts if saved_hearts is int and saved_hearts in HEART_OPTIONS else DEFAULT_HEARTS
	music = clampi(int(cfg.get_value("view","music",100)),0,100)
	effects = clampi(int(cfg.get_value("view","effects",100)),0,100)
	shake = clampi(int(cfg.get_value("view","shake",100)),0,100)
	shadows = cfg.get_value("view","shadows",true)
	lights = cfg.get_value("view","lights",true)
	fullscreen = cfg.get_value("view","fullscreen",false)
	# Older saves stored the old default even for untouched actions.
	var legacy := not cfg.has_section_key("keys","version")
	var reserved_r := KEYS.keys().any(func(action): return action!="restart" and cfg.get_value("keys",action,0)==KEY_R)
	for id in KEYS:
		if not InputMap.has_action(id):
			added.append(id)
			InputMap.add_action(id,0.22)
		defaults[id] = InputMap.action_get_events(id)
		var key := int(cfg.get_value("keys",id,KEYS[id][1]))
		if legacy and id=="restart" and key in [KEY_P,KEY_R]:
			key = KEY_P if reserved_r else KEY_R
		bound[id] = KEYS[id][1] if key in BLOCKED or key<0 else key
		_bind(id)

func close() -> void:
	for id in defaults:
		if id in added:
			InputMap.erase_action(id)
		else:
			InputMap.action_erase_events(id)
			for event in defaults[id]:
				InputMap.action_add_event(id,event)

func save() -> void:
	if not source:
		return
	var cfg := ConfigFile.new()
	cfg.set_value("game","hearts",hearts)
	cfg.set_value("keys","version",2)
	for key in ["music","effects","shake","shadows","fullscreen","lights"]:
		cfg.set_value("view",key,get(key))
	for id in bound:
		cfg.set_value("keys",id,bound[id])
	if cfg.save(source)!=OK:
		hint = "Настройки не сохранены"

func _bind(id: String) -> void:
	InputMap.action_erase_events(id)
	for ev in defaults[id]:
		if ev is InputEventKey and ev.physical_keycode==KEYS[id][1]:
			continue
		InputMap.action_add_event(id,ev)
	if bound[id]:
		var key := InputEventKey.new()
		key.physical_keycode = bound[id]
		InputMap.action_add_event(id,key)
	if id in PAD:
		var pad := InputEventJoypadButton.new()
		pad.button_index = PAD[id]
		InputMap.action_add_event(id,pad)
	if id.begins_with("move_") or id=="attack":
		var stick := InputEventJoypadMotion.new()
		stick.axis = JOY_AXIS_TRIGGER_RIGHT if id=="attack" else JOY_AXIS_LEFT_X if id in ["move_left","move_right"] else JOY_AXIS_LEFT_Y
		stick.axis_value = -1.0 if id in ["move_left","move_up"] else 1.0
		InputMap.action_add_event(id,stick)

func rebind(code: Key) -> void:
	if capture.is_empty():
		return
	if code==KEY_ESCAPE:
		capture = ""
		hint = ""
		return
	if not code or code in BLOCKED or (code in bound.values() and bound[capture]!=code):
		hint = "Клавиша занята. Выбери другую или нажми Esc."
		return
	bound[capture] = code
	_bind(capture)
	capture = ""
	hint = ""
	save()

func restore_keys() -> void:
	for id in KEYS:
		bound[id] = KEYS[id][1]
		_bind(id)
	capture = ""
	hint = ""
	save()

func label(id: String) -> String:
	if not bound[id]:
		return "ЛКМ" if id=="attack" else "ПКМ"
	return OS.get_keycode_string(bound[id]).to_upper()

func set_hearts(count: int) -> void:
	if count in HEART_OPTIONS and count!=hearts:
		hearts = count
		save()

func change(id: String) -> void:
	match id:
		"fullscreen": fullscreen = not fullscreen
		"lights": lights = not lights
		"shadows": shadows = not shadows
		"shake": shake = posmod(shake-50,150)
		"music": music = posmod(music-20,120)
		"effects": effects = posmod(effects-20,120)
	save()

func apply(window: Window,window_changed:=false) -> void:
	AudioSynth.mix_levels(music,effects)
	if window_changed and DisplayServer.get_name()!="headless" and not window.is_embedded() and not OS.has_feature("movie"):
		window.mode = Window.MODE_FULLSCREEN if fullscreen else Window.MODE_WINDOWED
