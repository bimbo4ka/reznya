extends Area3D

var clue_data: Dictionary = {}
var collected: bool = false
var highlighted: bool = false
var _pulse: float = 0.0
var _box_mat: StandardMaterial3D
var _ring_mat: StandardMaterial3D

func setup(p_data: Dictionary) -> void:
	clue_data = p_data
	collected = GameState.discovered_clues.has(str(clue_data.get("id", "")))
	_update_visual()

func _ready() -> void:
	add_to_group("clues")
	collision_layer = 16
	collision_mask = 0

	var col := CollisionShape3D.new()
	var sph := SphereShape3D.new()
	sph.radius = 0.6
	col.shape = sph
	col.position = Vector3(0.0, 0.35, 0.0)
	add_child(col)

	var doc := MeshInstance3D.new()
	var b := BoxMesh.new()
	b.size = Vector3(0.42, 0.08, 0.52)
	doc.mesh = b
	doc.position = Vector3(0.0, 0.06, 0.0)
	_box_mat = StandardMaterial3D.new()
	doc.material_override = _box_mat
	add_child(doc)

	var ring := MeshInstance3D.new()
	var t := TorusMesh.new()
	t.inner_radius = 0.38
	t.outer_radius = 0.46
	ring.mesh = t
	ring.position = Vector3(0.0, 0.04, 0.0)
	_ring_mat = StandardMaterial3D.new()
	_ring_mat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	_ring_mat.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	ring.material_override = _ring_mat
	add_child(ring)

	_update_visual()

func _process(delta: float) -> void:
	_pulse += delta * 4.0
	if _ring_mat:
		if highlighted:
			_ring_mat.albedo_color = Color("7CE8D5", 0.95)
		elif collected:
			_ring_mat.albedo_color = Color("64748B", 0.35)
		else:
			_ring_mat.albedo_color = Color("FBBF24", 0.45 + 0.25 * sin(_pulse))

func _update_visual() -> void:
	if not _box_mat:
		return
	var c := Color("94A3B8") if collected else Color("FBBF24")
	_box_mat.albedo_color = c
	_box_mat.emission_enabled = not collected
	_box_mat.emission = Color("FBBF24")
	_box_mat.emission_energy_multiplier = 0.7

func collect() -> Dictionary:
	collected = true
	GameState.record_clue(clue_data)
	AudioSynth.play_sfx("clue")
	_update_visual()
	return clue_data
