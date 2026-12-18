extends Control

var game: Node3D
var move_id: int = -1
var look_id: int = -1
var jump_touches: Dictionary = {}
var slide_id: int = -1
var last_slide_queued: bool = false
var origin := Vector2.ZERO
var last_touch: int = -10000
const MOUSE: int = -2
var last_size := Vector2.ZERO
var last_pad := Vector2.ZERO
var last_axis := Vector2(2,2)
var last_mode: String = ""
var last_speed: int = -1
var last_air_jump: bool = false
var last_sprint: bool = false
var layout_size := Vector2.ZERO
var layout_scale: float = 1.0
var layout_pad := Vector2.ZERO
var layout_jump := Vector2.ZERO
var layout_slide := Vector2.ZERO
var layout_reset := Vector2.ZERO

func _ready() -> void:
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	get_viewport().size_changed.connect(refresh_layout)
	refresh_layout()

func refresh_layout() -> void:
	layout_size = get_viewport_rect().size
	layout_scale = maxf(0.4,minf(layout_size.x/960.0,layout_size.y/540.0))
	layout_pad = Vector2(140,layout_size.y/layout_scale-113)*layout_scale
	layout_jump = layout_size-Vector2(125,110)*layout_scale
	layout_slide = layout_size-Vector2(250,110)*layout_scale
	layout_reset = Vector2(layout_size.x-95*layout_scale,48*layout_scale)
	queue_redraw()

func area() -> Vector2:
	return layout_size

func ui_scale() -> float:
	return layout_scale

func pad() -> Vector2:
	return layout_pad

func jump_pos() -> Vector2:
	return layout_jump

func slide_pos() -> Vector2:
	return layout_slide

func reset_pos() -> Vector2:
	return layout_reset

func set_axis(p: Vector2) -> void:
	var v := ((p-origin)/(56.0*ui_scale())).limit_length()
	game.set("stick",Vector2.ZERO if v.length()<0.08 else v)

func down(id: int,p: Vector2) -> void:
	if p.distance_to(reset_pos()) < 36.0*ui_scale():
		game.call("reset")
	elif p.distance_to(jump_pos()) < 65.0*ui_scale():
		if not jump_touches.has(id):
			jump_touches[id] = true
			game.call("jump")
	elif p.distance_to(slide_pos()) < 50.0*ui_scale() and slide_id == -1:
		slide_id = id
		game.call("slide")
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
	jump_touches.erase(id)
	if id == slide_id:
		slide_id = -1

func drag(id: int,p: Vector2,relative: Vector2) -> void:
	if id == move_id:
		set_axis(p)
	elif id == look_id:
		game.call("look",relative/ui_scale(),relative.x/maxf(area().x,1.0))

func _notification(what: int) -> void:
	if what == NOTIFICATION_APPLICATION_FOCUS_OUT or what == NOTIFICATION_APPLICATION_PAUSED:
		move_id = -1
		look_id = -1
		jump_touches.clear()
		slide_id = -1
		if is_instance_valid(game):
			game.set("stick",Vector2.ZERO)
			game.call("cancel_slide_input")
			game.call("cancel_jump_input")

func _input(event: InputEvent) -> void:
	if not is_instance_valid(game):
		return
	if event is InputEventScreenTouch or event is InputEventScreenDrag:
		if move_id == MOUSE or look_id == MOUSE or jump_touches.has(MOUSE) or slide_id == MOUSE:
			up(MOUSE)
		last_touch = Time.get_ticks_msec()
		if event is InputEventScreenTouch:
			if event.pressed and not event.canceled:
				# A new press can reuse a previously canceled touch index.
				up(event.index)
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

func motion_label() -> String:
	if game.get("slide_active"):
		return "SLIDE"
	if game.get("mantle_active"):
		return "MANTLE"
	if game.get("wall_climb"):
		return "WALL CLIMB"
	if game.get("wall_run"):
		return "WALL RUN"
	if float(game.get("kick_lock")) > 0.0:
		return "WALL KICK"
	return "AUTO DASH" if game.get("sprint") else "WALK"

func _process(_dt: float) -> void:
	# Fallback for stretch changes that do not resize the native viewport.
	if get_viewport_rect().size != layout_size:
		refresh_layout()
	if not is_instance_valid(game):
		return
	var player: CharacterBody3D = game.get("body")
	if not is_instance_valid(player):
		return
	var size_now := area()
	var pad_now := origin if move_id != -1 else pad()
	var axis_now: Vector2 = game.get("stick")
	var mode_now := motion_label()
	var speed_now := roundi(Vector2(player.velocity.x,player.velocity.z).length()*10.0)
	var air_now: bool = game.get("air_jump_ready")
	var sprint_now: bool = game.get("sprint")
	var slide_queued_now: bool = game.get("slide_queued")
	if size_now != last_size or pad_now != last_pad or axis_now != last_axis or mode_now != last_mode or speed_now != last_speed or air_now != last_air_jump or sprint_now != last_sprint or slide_queued_now != last_slide_queued:
		last_size = size_now
		last_pad = pad_now
		last_axis = axis_now
		last_mode = mode_now
		last_speed = speed_now
		last_air_jump = air_now
		last_sprint = sprint_now
		last_slide_queued = slide_queued_now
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
	draw_circle(p,59*s,Color(0.04,0.08,0.13,0.6))
	draw_arc(p,59*s,0,TAU,48,tint if sprint else ink,2*s,true)
	draw_circle(p+v*42*s,23*s,Color(0.7,0.9,1,0.6))
	draw_circle(jump_pos(),49*s,Color(0.04,0.08,0.13,0.65))
	draw_arc(jump_pos(),49*s,0,TAU,48,ink,2*s,true)
	label_at(jump_pos()+Vector2(-23,5)*s,"JUMP",15)
	var slide_on: bool = game.get("slide_active")
	var slide_waiting: bool = game.get("slide_queued")
	var slide_ink: Color = tint if slide_on or slide_waiting else ink
	draw_circle(slide_pos(),42*s,Color(0.04,0.08,0.13,0.65))
	draw_arc(slide_pos(),42*s,0,TAU,48,slide_ink,2*s,true)
	label_at(slide_pos()+Vector2(-22,5)*s,"SLIDE",14,slide_ink)
	draw_circle(reset_pos(),28*s,Color(0.04,0.08,0.13,0.65))
	label_at(reset_pos()+Vector2(-22,4)*s,"RETRY",12)
	var center := area()*0.5
	draw_line(center-Vector2(6,0)*s,center+Vector2(6,0)*s,ink,1.5*s)
	draw_line(center-Vector2(0,6)*s,center+Vector2(0,6)*s,ink,1.5*s)
	label_at(Vector2(35,32)*s,"CHROME / MOVEMENT TEST",20,tint)
	var mode := motion_label()
	var air_ready: bool = game.get("air_jump_ready")
	label_at(Vector2(35,75)*s,"AIR JUMP READY" if air_ready else "AIR JUMP USED",13,tint if air_ready else ink)
	var player: CharacterBody3D = game.get("body")
	if is_instance_valid(player):
		label_at(Vector2(35,55)*s,"%s   %.1f m/s" % [mode,Vector2(player.velocity.x,player.velocity.z).length()],15,ink)
