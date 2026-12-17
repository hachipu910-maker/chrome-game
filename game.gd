extends Node3D

const WALK: float = 5.0
const DASH: float = 10.5
const JUMP: float = 7.8
const GRAVITY: float = 20.0
const WALL_LIMIT: float = 1.4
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
var wall_used: bool = false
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
		block(Vector3(x,2.2,-5),Vector3(0.55,4.4,25),wall_color)
		block(Vector3(x,4.43,-5),Vector3(0.6,0.06,25),cyan if side == -1 else pink,false)
		for z in [4,-2,-8,-14]:
			block(Vector3(x-float(side)*0.282,1.45,float(z)),Vector3(0.015,0.12,2.0),cyan if side == -1 else pink,false)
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
	wall_used = false
	wall_time = 0.0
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

func detect_wall(direction: Vector3) -> Vector3:
	if direction.length_squared() < 0.01:
		return Vector3.ZERO
	var start := body.global_position + Vector3.UP
	var right := body.global_transform.basis.x.normalized()
	var best := Vector3.ZERO
	var distance: float = 1.1
	for side in [-1.0,1.0]:
		var query := PhysicsRayQueryParameters3D.create(start,start+right*float(side)*1.05,body.collision_mask,[body.get_rid()])
		var hit := get_world_3d().direct_space_state.intersect_ray(query)
		if hit.is_empty():
			continue
		var normal: Vector3 = hit["normal"]
		if absf(normal.y) > 0.2 or absf(direction.normalized().dot(normal)) > 0.68:
			continue
		var point: Vector3 = hit["position"]
		if start.distance_to(point) < distance:
			distance = start.distance_to(point)
			best = Vector3(normal.x,0.0,normal.z).normalized()
	return best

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
	if grounded:
		body.velocity.y = 0.0
		coyote = 0.1
		wall_run = false
		wall_used = false
		wall_time = 0.0
	else:
		coyote = maxf(0.0,coyote-dt)
		if sprint and kick_lock <= 0.0 and (wall_run or not wall_used):
			var candidate := detect_wall(dir)
			if candidate != Vector3.ZERO and (not wall_run or candidate.dot(wall_normal)>0.8):
				if not wall_run:
					wall_run = true
					wall_used = true
					wall_time = WALL_LIMIT
					body.velocity.y = clampf(body.velocity.y,-0.3,1.5)
				wall_normal = candidate
			else:
				wall_run = false
		else:
			wall_run = false
		if wall_run:
			wall_time -= dt
			if wall_time <= 0.0:
				wall_run = false
		if wall_run:
			body.velocity.y = maxf(-1.8,body.velocity.y-3.0*dt)
		else:
			body.velocity.y -= GRAVITY*dt
	if jump_buffer > 0.0:
		if wall_run:
			var launch := dir.slide(wall_normal).normalized()*8.5+wall_normal*6.0
			body.velocity = Vector3(launch.x,JUMP,launch.z)
			wall_run = false
			kick_lock = 0.25
			jump_buffer = 0.0
			coyote = 0.0
		elif coyote > 0.0:
			body.velocity.y = JUMP
			jump_buffer = 0.0
			coyote = 0.0
		else:
			jump_buffer = maxf(0.0,jump_buffer-dt)
	if wall_run:
		var tangent := dir.slide(wall_normal).normalized()*DASH-wall_normal*1.5
		body.velocity.x = tangent.x
		body.velocity.z = tangent.z
	elif kick_lock <= 0.0:
		var target := dir*(DASH if sprint else WALK)
		var h := Vector2(body.velocity.x,body.velocity.z).move_toward(Vector2(target.x,target.z),(32.0 if grounded else 13.0)*dt)
		body.velocity.x = h.x
		body.velocity.z = h.y
	body.move_and_slide()
	if body.is_on_floor():
		wall_run = false
	var fov_goal: float = 92.0 if sprint else 82.0
	camera.fov = lerpf(camera.fov,fov_goal,1.0-exp(-8.0*dt))
	var tilt: float = wall_normal.dot(body.global_transform.basis.x)*0.10 if wall_run else 0.0
	camera.rotation.z = lerpf(camera.rotation.z,tilt,1.0-exp(-10.0*dt))
	if body.position.y < -10.0:
		reset()
