extends Node2D

var _blood_pools: Array[Dictionary] = []
var _splatters: Array[Dictionary] = []
var _casings: Array[Dictionary] = []

func clear_all() -> void:
	_blood_pools.clear()
	_splatters.clear()
	_casings.clear()
	queue_redraw()

func add_blood_splatter(pos: Vector2, dir: Vector2, amount: int = 12, pool_radius: float = 16.0) -> void:
	if _blood_pools.size() > 140:
		_blood_pools.pop_front()
	_blood_pools.append({
		"pos": pos + Vector2(randf_range(-4.0, 4.0), randf_range(-4.0, 4.0)),
		"r": pool_radius * randf_range(0.75, 1.25),
		"color": Color("8A0303") if randf() < 0.5 else Color("C81D25")
	})

	var base_angle := dir.angle() if dir.length_squared() > 0.001 else randf() * TAU
	for i in range(amount):
		if _splatters.size() > 450:
			_splatters.pop_front()
		var ang := base_angle + randf_range(-0.55, 0.55)
		var dist := randf_range(8.0, 58.0)
		var drop_pos := pos + Vector2.from_angle(ang) * dist
		_splatters.append({
			"pos": drop_pos,
			"r": randf_range(2.0, 6.0),
			"stretch": Vector2.from_angle(ang) * randf_range(2.0, 8.0),
			"color": Color("9E0B14") if randf() < 0.6 else Color("C81D25")
		})
	queue_redraw()

func add_shell_casing(pos: Vector2, eject_dir: Vector2) -> void:
	if _casings.size() > 260:
		_casings.pop_front()
	var offset := eject_dir.rotated(randf_range(-0.4, 0.4)) * randf_range(12.0, 26.0)
	_casings.append({
		"pos": pos + offset,
		"rot": randf() * TAU
	})
	queue_redraw()

func _draw() -> void:
	for pool in _blood_pools:
		draw_circle(pool["pos"], pool["r"], Color(pool["color"], 0.88))
	for drop in _splatters:
		var p: Vector2 = drop["pos"]
		var s: Vector2 = drop["stretch"]
		draw_line(p - s * 0.5, p + s * 0.5, drop["color"], drop["r"], true)
		draw_circle(p, drop["r"] * 0.55, drop["color"])
	for c in _casings:
		var p: Vector2 = c["pos"]
		var d := Vector2.from_angle(c["rot"]) * 3.5
		draw_line(p - d, p + d, Color("FBBF24"), 2.2, true)
