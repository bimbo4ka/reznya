extends Area2D

const LOCK_LAYER := 1 << 8
var _world: Node2D
var _col := CollisionShape2D.new()

var clue_data: Dictionary = {}
var collected: bool = false
var is_stash := false
var unlocked := true
var highlighted: bool = false
var _pulse: float = 0.0

func setup(p_data: Dictionary,world: Node2D=null) -> void:
	_world = world
	clue_data = p_data
	is_stash = p_data.get("is_stash",false)
	unlocked = not is_stash
	collision_layer = 16 if unlocked else LOCK_LAYER
	if is_stash:
		var door := RectangleShape2D.new()
		door.size = Vector2(38,34)
		_col.shape = door
	else:
		var shape := CircleShape2D.new()
		shape.radius = 22.0
		_col.shape = shape
	collected = false  # A page in the journal still counts towards this attempt.
	queue_redraw()

func _ready() -> void:
	collision_mask = 0
	add_to_group("clues")
	add_child(_col)

func _process(delta: float) -> void:
	_pulse += delta * 4.0
	queue_redraw()

func unlock(forced:=false) -> void:
	if unlocked or not _world or (not forced and not _world.has_stash_code):
		return
	unlocked = true
	collision_layer = 16
	if forced:
		AudioSynth.play_sfx("crack")
		_world.spark(position,Vector2.UP,20)
		_world.emit_noise(position,420.0)
	else:
		AudioSynth.play_sfx("empty")
	queue_redraw()

func collect() -> Dictionary:
	if not unlocked or collected:
		return {}
	collected = true
	GameState.record_clue(clue_data)
	AudioSynth.play_sfx("clue")
	queue_redraw()
	return clue_data

func _draw() -> void:
	var main_col := Color("64748B") if collected else Color("FBBF24")
	var glow := 0.25 + 0.15 * sin(_pulse)
	if not collected:
		draw_circle(Vector2.ZERO, 20.0, Color(main_col.r, main_col.g, main_col.b, glow))
	if highlighted:
		draw_arc(Vector2.ZERO, 22.0, 0.0, TAU, 24, Color("7CE8D5"), 2.0)

	if is_stash:
		draw_rect(Rect2(-17,-14,38,34),Color("0D0A18AA"))
		draw_rect(Rect2(-19,-17,38,34),Color("131322"))
		draw_rect(Rect2(-18,-16,36,32),Color("515366"))
		draw_rect(Rect2(-16,-14,32,28),Color("1B1E2C"))
		var x := 16 if unlocked else -15
		var width := 7 if unlocked else 30
		draw_rect(Rect2(x,-13,width,26),Color("383D50"))
		draw_rect(Rect2(x,-13,width,1),Color("9899A7"))
		draw_rect(Rect2(x+2,-9,4,3),Color("7CE8D5") if unlocked else main_col)
		if not unlocked:
			draw_circle(Vector2(-4,2),6,Color("141626"))
			draw_circle(Vector2(-4,2),4,Color("9298A8"))
			draw_line(Vector2(-4,2),Vector2(-2,-2),Color("323245"),2)
			for i in 9:
				draw_rect(Rect2(5+i%3*3,-3+floori(i/3.0)*4,2,2),Color("A2A8B5"))
			return
		if not collected:
			draw_circle(Vector2.ZERO,14,Color(main_col,glow))
	draw_rect(Rect2(-9, -11, 18, 22), Color("F8FAFC") if not collected else Color("94A3B8"))
	draw_rect(Rect2(-9, -11, 18, 5), main_col)
	draw_line(Vector2(-5, -1), Vector2(5, -1), Color("334155"), 2.0)
	draw_line(Vector2(-5, 4), Vector2(3, 4), Color("334155"), 2.0)
