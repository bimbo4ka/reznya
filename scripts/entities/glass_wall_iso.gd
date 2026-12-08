extends StaticBody3D

const GLASS_HEIGHT := 2.4

var shattered: bool = false
var _size_xz: Vector2 = Vector2(2.0, 0.2)
var _trim_col: Color = Color("7CE8D5")
var _world: Node = null

var _pane_mesh: MeshInstance3D
var _col_shape: CollisionShape3D

func setup(pos_xz: Vector2, sz_xz: Vector2, p_trim: Color, world_ref: Node) -> void:
	_size_xz = sz_xz
	_trim_col = p_trim
	_world = world_ref
	position = Vector3(pos_xz.x + sz_xz.x * 0.5, 0.0, pos_xz.y + sz_xz.y * 0.5)
	_build_geometry()

func _ready() -> void:
	add_to_group("glass_walls")
	collision_layer = 32 # Layer 6: Destructible Glass
	collision_mask = 0

func _build_geometry() -> void:
	_col_shape = CollisionShape3D.new()
	var bshape := BoxShape3D.new()
	bshape.size = Vector3(_size_xz.x, GLASS_HEIGHT, _size_xz.y)
	_col_shape.shape = bshape
	_col_shape.position = Vector3(0.0, GLASS_HEIGHT * 0.5, 0.0)
	add_child(_col_shape)

	_pane_mesh = MeshInstance3D.new()
	var pmesh := BoxMesh.new()
	pmesh.size = Vector3(_size_xz.x, GLASS_HEIGHT, _size_xz.y)
	_pane_mesh.mesh = pmesh
	_pane_mesh.position = Vector3(0.0, GLASS_HEIGHT * 0.5, 0.0)
	var mat := StandardMaterial3D.new()
	mat.albedo_color = Color(0.49, 0.91, 0.84, 0.34)
	mat.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	mat.roughness = 0.15
	mat.metallic = 0.25
	_pane_mesh.material_override = mat
	add_child(_pane_mesh)

	# Bottom frame sill remains on floor even after glass shatters
	var sill := MeshInstance3D.new()
	var smesh := BoxMesh.new()
	smesh.size = Vector3(_size_xz.x + 0.04, 0.10, _size_xz.y + 0.04)
	sill.mesh = smesh
	sill.position = Vector3(0.0, 0.05, 0.0)
	var smat := StandardMaterial3D.new()
	smat.albedo_color = _trim_col
	smat.emission_enabled = true
	smat.emission = _trim_col
	smat.emission_energy_multiplier = 0.55
	sill.material_override = smat
	add_child(sill)

func shatter(hit_dir: Vector3) -> void:
	if shattered:
		return
	shattered = true
	collision_layer = 0
	if _col_shape:
		_col_shape.set_deferred("disabled", true)
	if _pane_mesh:
		_pane_mesh.visible = false

	AudioSynth.play_sfx("glass_break", 0.12, 0.0)
	if _world and _world.has_method("emit_noise"):
		_world.emit_noise(global_position, 7.5)
	if _world and _world.has_method("spawn_hit_sparks"):
		_world.spawn_hit_sparks(global_position + Vector3(0.0, 1.05, 0.0), hit_dir, Color("7CE8D5"), 12)
	if _world and _world.has_method("spawn_glass_shards"):
		_world.spawn_glass_shards(global_position, _size_xz)
