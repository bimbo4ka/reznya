extends CharacterBody2D

const Ink := preload("res://scripts/entities/character_ink.gd")
const COLORS := [Color("FFE09B"),Color("A8E8F8"),Color("F9A9CC"),Color("C6EEAE"),Color("D2B9FF")]
enum State { IDLE, PANIC, COWER, DEAD }
var state := State.IDLE
var world
var refuge: Vector2
var jacket: Color
var phase := 0.0
var elapsed := 0.0
var scan := 0.0
var dance := false
var stalled := 0.0
@onready var agent: NavigationAgent2D = $Agent

func setup(level,corner: Vector2,index: int) -> void:
	world = level
	refuge = corner
	jacket = COLORS[index]
	phase = index*2.4
	rotation = phase
	scan = index*0.06
	dance = world.run.chapter in [1,2] and world._in_hall(position)

func panic(source: Vector2) -> void:
	if state!=State.IDLE or not world.run.entered:
		return
	state = State.PANIC
	elapsed = 0
	rotation = source.angle_to_point(position)
	agent.target_position = refuge
	var pan := clampf((position.x-world._player.position.x)/600.0,-1,1)
	AudioSynth.spatial("gasp",pan,-14)
	queue_redraw()

func struck(dir: Vector2) -> void:
	if state==State.DEAD or not world.run.entered:
		return
	state = State.DEAD
	collision_layer = 0
	world.spawn_blood(position,dir,10,12)
	world.civilian_lost()
	world.warn_crowd(position,300)
	set_physics_process(false)
	queue_redraw()

func _physics_process(delta: float) -> void:
	elapsed += delta
	if state==State.IDLE:
		if dance:
			rotation = phase+0.25*sin(world._beat*TAU+phase)
			queue_redraw()
		scan -= delta
		if scan<=0 and world.run.entered:
			scan = 0.32
			for guard in world._enemies:
				if guard.state in [guard.State.DEAD,guard.State.DOWNED] and position.distance_squared_to(guard.position)<90000 and world._ray(position,guard.position,collision_mask).is_empty():
					panic(guard.position)
					break
		return
	if state==State.COWER:
		if int(elapsed*10)!=int((elapsed-delta)*10):
			queue_redraw()
		return
	var before := position
	var next := agent.get_next_path_position()
	velocity = position.direction_to(next)*208
	if velocity.length_squared()>0:
		rotation = velocity.angle()
	move_and_slide()
	stalled = stalled+delta if before.distance_squared_to(position)<0.01 else 0.0
	if position.distance_to(refuge)<11 or stalled>0.6 or elapsed>5:
		state = State.COWER
		velocity = Vector2.ZERO
	queue_redraw()

func _panic_echo() -> bool:
	if not GameState.prefs.lights or not world.run.pills_taken or world.run.chapter not in [4,5]:
		return false
	return state==State.PANIC and world.run.rush>0 and not world._exit_active and fmod(world.run.rush+phase,1.1)<0.18

func _draw() -> void:
	if state==State.DEAD:
		Ink.fallen(self,jacket,false)
		return
	if state==State.COWER:
		draw_set_transform(Vector2(sin(elapsed*42+phase)*1.3,0))
		draw_circle(Vector2.ZERO,16,Ink.OUT)
		draw_circle(Vector2.ZERO,14,jacket)
		draw_circle(Vector2(3,0),9,Color("76455A"))
		for side in [-1,1]:
			Ink.segment(self,Vector2(8,side*10),Vector2(-1,side*5),Ink.SKIN,5)
		draw_set_transform(Vector2.ZERO)
	else:
		var step: float = world._beat*TAU+phase if dance and state==State.IDLE else elapsed*17
		if _panic_echo():
			for side in [-1,1]:
				draw_line(Vector2(-10,side*14),Vector2(12,side*15),Color("FF213E"),14)
			draw_circle(Vector2.ZERO,18,Color("FF213E"))
		Ink.person(self,"civilian",jacket,Ink.WHITE,"fists",step,1 if state==State.PANIC else 0.55 if dance else 0,0,0,0,0)
	if state!=State.IDLE and elapsed<0.82:
		draw_set_transform(Vector2(0,-32).rotated(-rotation),-rotation)
		draw_circle(Vector2.ZERO,11,Ink.OUT)
		draw_rect(Rect2(-2,-8,4,10),Color("FFE67E"))
		draw_circle(Vector2(0,6),2,Ink.WHITE)
