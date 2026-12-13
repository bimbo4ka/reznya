extends Area2D

var clue_data: Dictionary = {}
var collected: bool = false
var highlighted: bool = false
var _pulse: float = 0.0

func setup(p_data: Dictionary) -> void:
	clue_data = p_data
	collected = false  # A page in the journal still counts towards this attempt.
	queue_redraw()

func _ready() -> void:
	collision_layer = 16
	collision_mask = 0
	add_to_group("clues")
	var shape := CircleShape2D.new()
	shape.radius = 22.0
	var col := CollisionShape2D.new()
	col.shape = shape
	add_child(col)

func _process(delta: float) -> void:
	_pulse += delta * 4.0
	queue_redraw()

func collect() -> Dictionary:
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

	# Stylized document / folder icon
	draw_rect(Rect2(-9, -11, 18, 22), Color("F8FAFC") if not collected else Color("94A3B8"))
	draw_rect(Rect2(-9, -11, 18, 5), main_col)
	draw_line(Vector2(-5, -1), Vector2(5, -1), Color("334155"), 2.0)
	draw_line(Vector2(-5, 4), Vector2(3, 4), Color("334155"), 2.0)
