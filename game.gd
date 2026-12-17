extends Node3D

const WALK: float = 5.0
const DASH: float = 10.5
const JUMP: float = 7.8
const GRAVITY: float = 20.0
const WALL_LIMIT: float = 1.4
const CLIMB_SPEED: float = 5.8
const KICK_SIDE: float = 9.5
const KICK_UP: float = 8.5
const SPAWN := Vector3(0, 0.1, 8)
var body: CharacterBody3D
var head: Node3D
var camera: Camera3D
var hud: Control
var stick := Vector2.ZERO
var jump_buffer: float = 0.0
var coyote: float = 0.0
var sprint: bool = false
var wall_run: bool = false
var wall_climb: bool = false
var wall_id: int = 0
var last_wall_id: int = 0
var last_wall_normal := Vector3.ZERO
var reattach_delay: float = 0.0
var wall_time: float = 0.0
var wall_normal := Vector3.ZERO
var kick_lock: float = 0.0

func _ready() -> void:
	build_world()
	body = CharacterBody3D.new()
	body.name = "Player"
	body.floor_snap_length = 0.2
	add_child(body)
	body.position = SPAWN
	var collider := CollisionShape3D.new()
	var capsule := CapsuleShape3D.new()
	capsule.radius = 0.35
	capsule.height = 1.8
	collider.shape = capsule
	collider.position.y = 0.9
	body.add_child(collider)
	head = Node3D.new()
	head.position.y = 1.62
	body.add_child(head)
	camera = Camera3D.new()
	camera.fov = 82.0
	camera.near = 0.06
	camera.far = 100.0
	head.add_child(camera)
	camera.current = true
	var layer := CanvasLayer.new()
	add_child(layer)
	hud = Control.new()
	hud.set_script(preload("res://hud.gd"))
	hud.set("game", self)
	layer.add_child(hud)
	hud.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)

func block(at: Vector3, dimensions: Vector3, color: Color, solid: bool = true) -> void:
	var mesh := BoxMesh.new()
	mesh.size = dimensions
	var mat := StandardMaterial3D.new()
	mat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	mat.albedo_color = color
	mesh.material = mat
	var visual := MeshInstance3D.new()
	visual.mesh = mesh
	visual.position = at
	if solid:
		var obstacle := StaticBody3D.new()
		add_child(obstacle)
		obstacle.position = at
		visual.position = Vector3.ZERO
		obstacle.add_child(visual)
		var shape := BoxShape3D.new()
		shape.size = dimensions
		var collision := CollisionShape3D.new()
		collision.shape = shape
		obstacle.add_child(collision)
	else:
		add_child(visual)

func build_world() -> void:
	var floor_color := Color("#202c40")
	var wall_color := Color("#34435d")
	var platform_color := Color("#4e6077")
	var cyan := Color("#31dacd")
	var pink := Color("#ed498b")
	block(Vector3(0,-0.5,0), Vector3(60,1,60),floor_color)
	# Two long, clearly marked walls for running along either side.
	for side in [-1,1]:
		var x: float = float(side) * 3.0
		block(Vector3(x,4.0,-5),Vector3(0.55,8.0,25),wall_color)
		block(Vector3(x,8.03,-5),Vector3(0.6,0.06,25),cyan if side == -1 else pink,false)
		for z in [4,-2,-8,-14]:
			block(Vector3(x-float(side)*0.282,1.45,float(z)),Vector3(0.015,0.12,2.0),cyan if side == -1 else pink,false)
	# Front-facing climb wall with a reachable roof.
	block(Vector3(0,2.7,-19.0),Vector3(5.0,5.4,3.0),platform_color)
	block(Vector3(0,5.43,-19.0),Vector3(5.0,0.06,3.0),cyan,false)
	for h in [1.0,2.0,3.0,4.0,5.0]:
		block(Vector3(0,float(h),-17.49),Vector3(4.8,0.06,0.015),cyan,false)
	# A separate staircase and rooftop course.
	for i in range(5):
		var h: float = 0.65 + float(i)*0.7
		var z: float = 5.0-float(i)*4.0
		block(Vector3(9,h*0.5,z),Vector3(4,h,3.6),platform_color)
		block(Vector3(9,h+0.025,z+1.7),Vector3(4,0.05,0.15),cyan,false)
	block(Vector3(9,2.15,-16),Vector3(5,4.3,4.5),platform_color)
	block(Vector3(9,4.33,-16),Vector3(5,0.06,4.5),Color("#596f85"),false)
	# Sparse low-poly skyline, deliberately without lights or textures.
	for i in range(6):
		var x: float = -24.0+float(i)*9.0
		var h: float = 6.0+float(i%3)*4.0
		block(Vector3(x,h*0.5,-25),Vector3(6,h,4),Color("#26374d"))
		block(Vector3(x,h+0.03,-25),Vector3(6,0.06,4),pink if i%2==0 else cyan,false)
	for i in range(12):
		block(Vector3(0,0.012,12.0-float(i)*2.6),Vector3(0.12,0.024,1.3),Color("#64798d"),false)

func look(relative: Vector2) -> void:
	body.rotate_y(-relative.x*0.0036)
	head.rotation.x = clampf(head.rotation.x-relative.y*0.0036,-1.43,1.43)

func jump() -> void:
	jump_buffer = 0.15

func reset() -> void:
	body.position = SPAWN
	body.velocity = Vector3.ZERO
	body.rotation = Vector3.ZERO
	head.rotation = Vector3.ZERO
	camera.rotation = Vector3.ZERO
	camera.fov = 82.0
	jump_buffer = 0.0
	coyote = 0.0
	wall_run = false
	wall_climb = false
	wall_id = 0
	last_wall_id = 0
	last_wall_normal = Vector3.ZERO
	wall_normal = Vector3.ZERO
	wall_time = 0.0
	reattach_delay = 0.0
	kick_lock = 0.0
	stick = Vector2.ZERO

func _input(event: InputEvent) -> void:
	if body == null:
		return
	if event is InputEventKey and event.pressed and not event.echo:
		if event.physical_keycode == KEY_SPACE:
			jump()
		elif event.physical_keycode == KEY_R:
			reset()

func detect_wall(direction: Vector3) -> Dictionary:
	if direction.length_squared() < 0.01:
		return {}
	var start := body.global_position + Vector3.UP * 0.72
	var move_dir := direction.normalized()
	var best: Dictionary = {}
	var best_score: float = INF
	for i in range(8):
		var angle: float = float(i) * TAU / 8.0
		var ray_dir := body.global_transform.basis * Vector3(sin(angle),0.0,-cos(angle))
		var query := PhysicsRayQueryParameters3D.create(start,start+ray_dir*0.95,body.collision_mask,[body.get_rid()])
		var hit := get_world_3d().direct_space_state.intersect_ray(query)
		if hit.is_empty():
			continue
		var normal: Vector3 = hit["normal"]
		if absf(normal.y) > 0.2:
			continue
		normal = Vector3(normal.x,0.0,normal.z).normalized()
		var id: int = hit["collider_id"]
		var approach: float = move_dir.dot(normal)
		# Accept motion parallel to a wall or directed into it.
		if approach > 0.42:
			continue
		if wall_run:
			if id != wall_id or normal.dot(wall_normal) < 0.85:
				continue
		elif id == last_wall_id and normal.dot(last_wall_normal) > 0.85:
			continue
		var point: Vector3 = hit["position"]
		var score: float = start.distance_to(point) + approach * 0.12
		if score < best_score:
			best_score = score
			best = {"normal":normal,"id":id}
	return best

func stop_wall() -> void:
	wall_run = false
	wall_climb = false

func _physics_process(dt: float) -> void:
	if body == null:
		return
	var axis := stick
	var keys := Vector2(float(Input.is_physical_key_pressed(KEY_D))-float(Input.is_physical_key_pressed(KEY_A)),float(Input.is_physical_key_pressed(KEY_S))-float(Input.is_physical_key_pressed(KEY_W)))
	var keyboard := keys.length_squared() > 0.0
	if keyboard:
		axis = keys.limit_length()
	sprint = axis.length() >= 0.93 and (not keyboard or Input.is_physical_key_pressed(KEY_SHIFT))
	var dir := body.global_transform.basis * Vector3(axis.x,0,axis.y)
	var grounded := body.is_on_floor()
	kick_lock = maxf(0.0,kick_lock-dt)
	reattach_delay = maxf(0.0,reattach_delay-dt)
	if grounded:
		body.velocity.y = 0.0
		coyote = 0.1
		stop_wall()
		wall_id = 0
		last_wall_id = 0
		last_wall_normal = Vector3.ZERO
		wall_time = 0.0
		kick_lock = 0.0
		reattach_delay = 0.0
	else:
		coyote = maxf(0.0,coyote-dt)
		if (sprint or (kick_lock > 0.0 and axis.length() > 0.2)) and reattach_delay <= 0.0:
			var candidate := detect_wall(dir)
			if not candidate.is_empty():
				var new_normal: Vector3 = candidate["normal"]
				var new_id: int = candidate["id"]
				var climb: bool = dir.normalized().dot(new_normal) < -0.66
				if not wall_run:
					wall_run = true
					wall_id = new_id
					last_wall_id = new_id
					last_wall_normal = new_normal
					wall_time = WALL_LIMIT
					kick_lock = 0.0
					body.velocity.y = CLIMB_SPEED if climb else clampf(body.velocity.y,0.2,3.0)
				wall_normal = new_normal
				wall_climb = climb
			else:
				stop_wall()
		else:
			stop_wall()
		if wall_run:
			wall_time -= dt
			if wall_time <= 0.0:
				stop_wall()
		if wall_run:
			if wall_climb:
				body.velocity.y = CLIMB_SPEED
			else:
				body.velocity.y = maxf(-1.8,body.velocity.y-3.0*dt)
		else:
			body.velocity.y -= GRAVITY*dt
	if jump_buffer > 0.0:
		if wall_run:
			var tangent := dir.slide(wall_normal)
			var launch := tangent.normalized()*7.5 + wall_normal*KICK_SIDE
			if wall_climb:
				launch = tangent.limit_length()*4.0 + wall_normal*7.5
			body.velocity = Vector3(launch.x,KICK_UP,launch.z)
			stop_wall()
			# Keep the kick velocity long enough to cross the training alley.
			# A different wall can be acquired before this timer expires.
			kick_lock = 0.65
			reattach_delay = 0.12
			jump_buffer = 0.0
			coyote = 0.0
		elif coyote > 0.0:
			body.velocity.y = JUMP
			jump_buffer = 0.0
			coyote = 0.0
		else:
			jump_buffer = maxf(0.0,jump_buffer-dt)
	if wall_run:
		var tangent := dir.slide(wall_normal)
		var travel := tangent.normalized()*DASH-wall_normal*1.5
		if wall_climb:
			travel = tangent.limit_length()*3.0-wall_normal*2.5
		body.velocity.x = travel.x
		body.velocity.z = travel.z
	elif kick_lock <= 0.0:
		var target := dir*(DASH if sprint else WALK)
		var h := Vector2(body.velocity.x,body.velocity.z).move_toward(Vector2(target.x,target.z),(32.0 if grounded else 13.0)*dt)
		body.velocity.x = h.x
		body.velocity.z = h.y
	body.move_and_slide()
	if body.is_on_floor():
		stop_wall()
	var fov_goal: float = 92.0 if sprint else 82.0
	camera.fov = lerpf(camera.fov,fov_goal,1.0-exp(-8.0*dt))
	# Reverse the camera roll from v0.4; front climbs keep the horizon level.
	var tilt: float = -wall_normal.dot(body.global_transform.basis.x)*0.10 if wall_run and not wall_climb else 0.0
	camera.rotation.z = lerpf(camera.rotation.z,tilt,1.0-exp(-10.0*dt))
	if body.position.y < -10.0:
		reset()
