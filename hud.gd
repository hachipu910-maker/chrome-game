extends Control

var game: Node3D
var move_id: int = -1
var look_id: int = -1
var jump_id: int = -1
var origin := Vector2.ZERO
var last_touch: int = -10000
const MOUSE: int = -2

func _ready() -> void:
	mouse_filter = Control.MOUSE_FILTER_IGNORE

func area() -> Vector2:
	return get_viewport_rect().size

func ui_scale() -> float:
	return maxf(0.4,minf(area().x/960.0,area().y/540.0))

func pad() -> Vector2:
	return Vector2(140,area().y/ui_scale()-113)*ui_scale()

func jump_pos() -> Vector2:
	return area()-Vector2(125,110)*ui_scale()

func reset_pos() -> Vector2:
	return Vector2(area().x-95*ui_scale(),48*ui_scale())

func set_axis(p: Vector2) -> void:
	var v := ((p-origin)/(56.0*ui_scale())).limit_length()
	game.set("stick",Vector2.ZERO if v.length()<0.08 else v)

func down(id: int,p: Vector2) -> void:
	if p.distance_to(reset_pos()) < 36.0*ui_scale():
		game.call("reset")
	elif p.distance_to(jump_pos()) < 65.0*ui_scale() and jump_id == -1:
		jump_id = id
		game.call("jump")
	elif p.x < area().x*0.48 and p.y>area().y*0.35 and move_id == -1:
		move_id = id
		origin = pad() if p.distance_to(pad())<95.0*ui_scale() else p
		set_axis(p)
	elif look_id == -1:
		look_id = id

func up(id: int) -> void:
	if id == move_id:
		move_id = -1
		game.set("stick",Vector2.ZERO)
	if id == look_id:
		look_id = -1
	if id == jump_id:
		jump_id = -1

func drag(id: int,p: Vector2,relative: Vector2) -> void:
	if id == move_id:
		set_axis(p)
	elif id == look_id:
		game.call("look",relative/ui_scale())

func _notification(what: int) -> void:
	if what == NOTIFICATION_APPLICATION_FOCUS_OUT or what == NOTIFICATION_APPLICATION_PAUSED:
		move_id = -1
		look_id = -1
		jump_id = -1
		if is_instance_valid(game):
			game.set("stick",Vector2.ZERO)

func _input(event: InputEvent) -> void:
	if not is_instance_valid(game):
		return
	if event is InputEventScreenTouch or event is InputEventScreenDrag:
		if move_id == MOUSE or look_id == MOUSE or jump_id == MOUSE:
			up(MOUSE)
		last_touch = Time.get_ticks_msec()
		if event is InputEventScreenTouch:
			if event.pressed:
				down(event.index,event.position)
			else:
				up(event.index)
		else:
			drag(event.index,event.position,event.relative)
	elif Time.get_ticks_msec()-last_touch>450:
		if event is InputEventMouseButton and event.button_index==MOUSE_BUTTON_LEFT:
			if event.pressed:
				down(MOUSE,event.position)
			else:
				up(MOUSE)
		elif event is InputEventMouseMotion:
			drag(MOUSE,event.position,event.relative)

func _process(_dt: float) -> void:
	queue_redraw()

func label_at(p: Vector2,value: String,points: int,color: Color = Color.WHITE) -> void:
	var font := ThemeDB.fallback_font
	if font != null:
		draw_string(font,p,value,HORIZONTAL_ALIGNMENT_LEFT,-1,maxi(9,int(float(points)*ui_scale())),color)

func _draw() -> void:
	if not is_instance_valid(game):
		return
	var s := ui_scale()
	var tint := Color("#67e4da")
	var ink := Color(0.9,0.96,1,0.85)
	var p := origin if move_id!=-1 else pad()
	var v: Vector2 = game.get("stick")
	var sprint: bool = game.get("sprint")
	var wall: bool = game.get("wall_run")
	draw_circle(p,59*s,Color(0.04,0.08,0.13,0.6))
	draw_arc(p,59*s,0,TAU,48,tint if sprint else ink,2*s,true)
	draw_circle(p+v*42*s,23*s,Color(0.7,0.9,1,0.6))
	draw_circle(jump_pos(),49*s,Color(0.04,0.08,0.13,0.65))
	draw_arc(jump_pos(),49*s,0,TAU,48,ink,2*s,true)
	label_at(jump_pos()+Vector2(-23,5)*s,"JUMP",15)
	draw_circle(reset_pos(),28*s,Color(0.04,0.08,0.13,0.65))
	label_at(reset_pos()+Vector2(-22,4)*s,"RESET",12)
	var center := area()*0.5
	draw_line(center-Vector2(6,0)*s,center+Vector2(6,0)*s,ink,1.5*s)
	draw_line(center-Vector2(0,6)*s,center+Vector2(0,6)*s,ink,1.5*s)
	label_at(Vector2(35,32)*s,"NEON / PARKOUR LAB 0.5",20,tint)
	var climb: bool = game.get("wall_climb")
	var kick: float = game.get("kick_lock")
	var mode: String = "WALL CLIMB" if climb else ("WALL RUN" if wall else ("WALL KICK" if kick > 0.0 else ("AUTO DASH" if sprint else "WALK")))
	var player: CharacterBody3D = game.get("body")
	if is_instance_valid(player):
		label_at(Vector2(35,55)*s,"%s   %.1f m/s" % [mode,Vector2(player.velocity.x,player.velocity.z).length()],15,ink)
