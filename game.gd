extends Node3D

const WALK: float = 5.0
const DASH: float = 10.5
const JUMP: float = 8.7
const JUMP_BUFFER_TIME: float = 0.22
const GRAVITY: float = 20.0
const WALL_DROP_START: float = 10.0
const WALL_DROP_SLOPE: float = 0.12
const WALL_SLOW_START: float = 18.0
const WALL_SLOW_END: float = 50.0
const WALL_DECAY: float = 0.08
const WALL_MIN_SPEED: float = 6.0
const CLIMB_SPEED: float = 5.8
const CLIMB_LOOK_UP_DEG: float = 60.0
const CLIMB_LOOK_TIME: float = 0.18
const KICK_SIDE: float = 10.8
const KICK_UP: float = 10.4
const KICK_FORWARD: float = 12.5
const AIR_ACCEL: float = 31.0
const AIR_TURN_ACCEL: float = 78.0
const AIR_MAX: float = 24.0
const WALL_KICK_GRACE: float = 0.12
const KICK_STEER_TIME: float = 0.90
const KICK_STEER_KEEP: float = 0.90
const KICK_REVERSE_DELAY: float = 0.20
const KICK_REVERSE_INPUT: float = 0.65
const DOUBLE_JUMP: float = 8.1
const MANTLE_DURATION: float = 0.48
const SLIDE_SPEED: float = 13.0
const SLIDE_JUMP: float = 11.6
const SLIDE_DURATION: float = 0.85
const SLIDE_DRAG: float = 8.0
const LANDING_SLIDE_SPEED: float = 14.0
const LANDING_SLIDE_DURATION: float = 1.25
const LANDING_SLIDE_DRAG: float = 6.0
const SLIDE_HEIGHT: float = 0.90
const STAND_HEIGHT: float = 1.80
const SLIDE_EYE: float = 0.76
const STAND_EYE: float = 1.62
const SLIDE_LEAN: float = 0.21
const SLIDE_ARM_SWITCH: float = 0.025
# Low-step traversal settings (world units in metres).
const AUTO_STEP_MIN: float = 0.12
const AUTO_STEP_MAX: float = 0.80
const AUTO_STEP_CLEARANCE: float = 0.06
const AUTO_STEP_INSET: float = 0.40
const AUTO_STEP_INPUT: float = 0.35
const CLIMB_REACH: float = 0.82
const WALL_REACH: float = 0.95
const WALL_TANGENT_INPUT: float = 0.20
const WALL_TANGENT_SPEED: float = 0.50
const INPUT_DEADZONE: float = 0.10

enum MoveState { FREE, WALL_RUN, WALL_CLIMB, MANTLE, STEP_UP, SLIDE }
const SPAWN := Vector3(0, 0.1, 8)
var body: CharacterBody3D
var player_collider: CollisionShape3D
var player_capsule: CapsuleShape3D
var stand_query: PhysicsShapeQueryParameters3D
var slide_requested: bool = false
var slide_queued: bool = false
var slide_elapsed: float = 0.0
var slide_speed: float = 0.0
var slide_duration: float = SLIDE_DURATION
var slide_drag: float = SLIDE_DRAG
var slide_dir := Vector3.ZERO
var slide_lean_input: float = 0.0
var slide_arm_index: int = 0
var slide_active: bool:
	get:
		return state == MoveState.SLIDE
var head: Node3D
var camera: Camera3D
var hud: Control
var stick := Vector2.ZERO
var jump_buffer: float = 0.0
var jump_followup: float = 0.0
var coyote: float = 0.0
var sprint: bool = false
var state: MoveState = MoveState.FREE
var wall_run: bool:
	get:
		return state == MoveState.WALL_RUN or state == MoveState.WALL_CLIMB
var wall_climb: bool:
	get:
		return state == MoveState.WALL_CLIMB
var mantle_active: bool:
	get:
		return state == MoveState.MANTLE
var step_active: bool:
	get:
		return state == MoveState.STEP_UP
var air_jump_ready: bool = true
var air_jump_climb_ready: bool = false
var step_end := Vector3.ZERO
var step_forward := Vector3.ZERO
var mantle_elapsed: float = 0.0
var mantle_look_start: float = 0.0
var mantle_look_assist: bool = false
var mantle_progress: float:
	get:
		return clampf(mantle_elapsed/MANTLE_DURATION,0.0,1.0)
var mantle_start := Vector3.ZERO
var mantle_lift := Vector3.ZERO
var mantle_end := Vector3.ZERO
var wall_point := Vector3.ZERO
var ray_query: PhysicsRayQueryParameters3D
var wall_id: int = 0
var last_wall_id: int = 0
var last_wall_normal := Vector3.ZERO
var reattach_delay: float = 0.0
var wall_decay_scale: float = 1.0/(exp(WALL_DECAY*(WALL_SLOW_END-WALL_SLOW_START))-1.0)
var wall_distance: float = 0.0
var wall_entry_speed: float = 0.0
var wall_run_speed: float = 0.0
var fatigue_side: int = 0
var fatigue_id: int = 0
var wall_normal := Vector3.ZERO
var wall_run_dir := Vector3.ZERO
var kick_lock: float = 0.0
var kick_steer_time: float = 0.0
var kick_steer_normal := Vector2.ZERO
var kick_steer_speed: float = 0.0
var kick_reverse_armed: bool = false
var wall_kick_grace: float = 0.0
var climb_look_elapsed: float = CLIMB_LOOK_TIME
var climb_look_start: float = 0.0
var climb_look_target: float = 0.0

func _ready() -> void:
	var test_space := Node3D.new()
	test_space.name = "MovementTest"
	test_space.set_script(preload("res://movement_test.gd"))
	add_child(test_space)
	body = CharacterBody3D.new()
	body.name = "Player"
	body.floor_snap_length = 0.2
	add_child(body)
	body.position = SPAWN
	player_collider = CollisionShape3D.new()
	player_capsule = CapsuleShape3D.new()
	player_capsule.radius = 0.35
	player_capsule.height = STAND_HEIGHT
	player_collider.shape = player_capsule
	player_collider.position.y = STAND_HEIGHT*0.5
	body.add_child(player_collider)
	# Reuse a standing-volume query, independent of the active capsule.
	var standing_shape := CapsuleShape3D.new()
	standing_shape.radius = player_capsule.radius
	standing_shape.height = STAND_HEIGHT
	stand_query = PhysicsShapeQueryParameters3D.new()
	stand_query.shape = standing_shape
	stand_query.collision_mask = body.collision_mask
	stand_query.exclude = [body.get_rid()]
	ray_query = PhysicsRayQueryParameters3D.create(Vector3.ZERO,Vector3.UP,body.collision_mask,[body.get_rid()])
	head = Node3D.new()
	head.position.y = STAND_EYE
	body.add_child(head)
	camera = Camera3D.new()
	camera.fov = 82.0
	camera.near = 0.06
	camera.far = 200.0
	head.add_child(camera)
	camera.current = true
	var avatar := Node3D.new()
	avatar.name = "FirstPersonAvatar"
	avatar.scale = Vector3.ONE*0.82
	avatar.position = Vector3(0,-0.025,-0.14)
	avatar.set_script(preload("res://avatar.gd"))
	avatar.set("game",self)
	camera.add_child(avatar)
	var layer := CanvasLayer.new()
	add_child(layer)
	hud = Control.new()
	hud.set_script(preload("res://hud.gd"))
	hud.set("game", self)
	layer.add_child(hud)
	hud.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)

func look(relative: Vector2, horizontal_fraction: float) -> void:
	# Climb entry owns pitch for the full short assist, even when a
	# look drag was already in progress. Yaw remains freely controllable.
	if relative.length_squared() > 0.0:
		mantle_look_assist = false
	body.rotate_y(-horizontal_fraction*TAU*1.25)
	if wall_climb and climb_look_elapsed < CLIMB_LOOK_TIME:
		return
	head.rotation.x = clampf(head.rotation.x-relative.y*0.0036,-1.43,1.43)

func jump() -> void:
	# Preserve a second distinct tap even if both arrive before physics.
	if jump_buffer > 0.0:
		jump_followup = JUMP_BUFFER_TIME
	else:
		jump_buffer = JUMP_BUFFER_TIME

func promote_jump_input(dt: float) -> void:
	# At most one launch per physics tick. A rapid follow-up is promoted
	# on the next tick, after the first move has updated floor contact.
	if jump_buffer <= 0.0 and jump_followup > 0.0:
		jump_buffer = jump_followup
		jump_followup = 0.0
	else:
		jump_followup = maxf(0.0,jump_followup-dt)

func cancel_jump_input() -> void:
	jump_buffer = 0.0
	jump_followup = 0.0

func slide() -> void:
	if not slide_active:
		slide_requested = true

func cancel_slide_input() -> void:
	slide_requested = false
	slide_queued = false

func set_slide_shape(low: bool) -> void:
	var height: float = SLIDE_HEIGHT if low else STAND_HEIGHT
	player_capsule.height = height
	player_collider.position.y = height*0.5

func can_stand() -> bool:
	# Query the full standing capsule above the floor; never expand into
	# a ceiling or a wall. The small lift avoids floor contact noise.
	var at := body.global_transform
	at.origin += Vector3.UP*(STAND_HEIGHT*0.5+0.025)
	stand_query.transform = at
	return get_world_3d().direct_space_state.intersect_shape(stand_query,1).is_empty()

func begin_slide(direction: Vector3, incoming: Vector3, from_landing: bool = false) -> void:
	var horizontal := Vector3(incoming.x,0.0,incoming.z)
	slide_dir = horizontal.normalized()
	if slide_dir.length_squared() < 0.01:
		slide_dir = direction.normalized()
	if slide_dir.length_squared() < 0.01:
		slide_dir = -body.global_transform.basis.z.normalized()
	clear_wall()
	state = MoveState.SLIDE
	slide_arm_index = 1 if slide_lean_input < -0.12 else 0
	slide_requested = false
	slide_queued = false
	slide_elapsed = 0.0
	slide_speed = maxf(LANDING_SLIDE_SPEED if from_landing else SLIDE_SPEED,horizontal.length())
	slide_duration = LANDING_SLIDE_DURATION if from_landing else SLIDE_DURATION
	slide_drag = LANDING_SLIDE_DRAG if from_landing else SLIDE_DRAG
	set_slide_shape(true)
	body.velocity = slide_dir*slide_speed
	body.velocity.y = -0.5
	coyote = 0.0
	air_jump_ready = true
	air_jump_climb_ready = false
	wall_id = 0
	last_wall_id = 0
	last_wall_normal = Vector3.ZERO
	kick_lock = 0.0
	reattach_delay = 0.0

func end_slide() -> void:
	set_slide_shape(false)
	state = MoveState.FREE

func advance_slide(dt: float, direction: Vector3) -> void:
	var grounded := body.is_on_floor()
	if jump_buffer > 0.0:
		if not grounded and air_jump_ready and can_stand():
			end_slide()
			perform_double_jump(direction)
			body.move_and_slide()
			update_camera(dt)
			return
		if grounded and can_stand():
			# Carry the slide's horizontal momentum into a boosted jump.
			var launch := slide_dir*slide_speed
			end_slide()
			body.velocity = Vector3(launch.x,SLIDE_JUMP,launch.z)
			jump_buffer = 0.0
			coyote = 0.0
			air_jump_ready = true
			reattach_delay = 0.12
			body.move_and_slide()
			update_camera(dt)
			return
		jump_buffer = maxf(0.0,jump_buffer-dt)
	slide_elapsed += dt
	slide_speed = maxf(0.0,slide_speed-slide_drag*dt)
	var ending: bool = slide_elapsed >= slide_duration or slide_speed < 3.0 or not grounded
	if ending and can_stand():
		end_slide()
		# Retain the current horizontal speed; regular air/ground control
		# resumes on the next tick.
		if not grounded:
			body.velocity.y -= GRAVITY*dt
		else:
			body.velocity.y = -0.5
		body.move_and_slide()
		update_camera(dt)
		return
	if ending:
		# Low ceiling: stay crouched and allow slow movement to an exit.
		if direction.length_squared() > INPUT_DEADZONE*INPUT_DEADZONE:
			slide_dir = direction.normalized()
			slide_speed = minf(WALK,direction.length()*WALK)
		else:
			slide_speed = 0.0
	elif direction.length_squared() > INPUT_DEADZONE*INPUT_DEADZONE:
		var steer := slide_dir.lerp(direction.normalized(),minf(1.0,2.2*dt))
		if steer.length_squared() > 0.01:
			slide_dir = steer.normalized()
	var vertical: float = -0.5 if grounded else body.velocity.y-GRAVITY*dt
	body.velocity = slide_dir*slide_speed
	body.velocity.y = vertical
	body.move_and_slide()
	# End early when blocked, but only if standing clearance exists.
	if body.is_on_wall() and Vector2(body.get_real_velocity().x,body.get_real_velocity().z).length() < 1.0:
		if can_stand():
			end_slide()
		else:
			slide_elapsed = slide_duration
			slide_speed = 0.0
	update_camera(dt)

func reset() -> void:
	cancel_slide_input()
	slide_elapsed = 0.0
	slide_speed = 0.0
	slide_duration = SLIDE_DURATION
	slide_drag = SLIDE_DRAG
	slide_dir = Vector3.ZERO
	slide_lean_input = 0.0
	slide_arm_index = 0
	set_slide_shape(false)
	head.position.y = STAND_EYE
	body.position = SPAWN
	body.velocity = Vector3.ZERO
	body.rotation = Vector3.ZERO
	head.rotation = Vector3.ZERO
	climb_look_elapsed = CLIMB_LOOK_TIME
	climb_look_start = 0.0
	climb_look_target = 0.0
	mantle_look_start = 0.0
	mantle_look_assist = false
	camera.rotation = Vector3.ZERO
	camera.position = Vector3.ZERO
	camera.fov = 82.0
	cancel_jump_input()
	coyote = 0.0
	state = MoveState.FREE
	wall_id = 0
	last_wall_id = 0
	last_wall_normal = Vector3.ZERO
	wall_normal = Vector3.ZERO
	wall_run_dir = Vector3.ZERO
	wall_point = Vector3.ZERO
	reset_wall_distance()
	clear_kick_steer()
	reattach_delay = 0.0
	kick_lock = 0.0
	wall_kick_grace = 0.0
	air_jump_ready = true
	air_jump_climb_ready = false
	step_end = Vector3.ZERO
	step_forward = Vector3.ZERO
	mantle_elapsed = 0.0
	stick = Vector2.ZERO
	sprint = false

func _input(event: InputEvent) -> void:
	if body == null:
		return
	if event is InputEventKey and event.pressed and not event.echo:
		if event.physical_keycode == KEY_SPACE:
			jump()
		elif event.physical_keycode == KEY_C:
			slide()
		elif event.physical_keycode == KEY_R:
			reset()

func cast_ray(from_pos: Vector3, to_pos: Vector3) -> Dictionary:
	ray_query.from = from_pos
	ray_query.to = to_pos
	return get_world_3d().direct_space_state.intersect_ray(ray_query)

func wall_hit(ray_dir: Vector3, reach: float) -> Dictionary:
	return wall_hit_from(body.global_position+Vector3.UP*0.72,ray_dir,reach)

func wall_hit_from(origin: Vector3, ray_dir: Vector3, reach: float) -> Dictionary:
	var hit := cast_ray(origin,origin+ray_dir*reach)
	if hit.is_empty():
		return {}
	var normal: Vector3 = hit["normal"]
	if absf(normal.y) > 0.2:
		return {}
	hit["normal"] = Vector3(normal.x,0.0,normal.z).normalized()
	return hit

func facing_wall(axis: Vector2, direction: Vector3, normal: Vector3) -> bool:
	var forward := -body.global_transform.basis.z.normalized()
	return axis.y < -0.65 and forward.dot(normal) < -0.83 and direction.normalized().dot(normal) < -0.66

func is_blocked_face(hit: Dictionary) -> bool:
	if reattach_delay <= 0.0:
		return false
	var id: int = hit["collider_id"]
	var normal: Vector3 = hit["normal"]
	return id == last_wall_id and normal.dot(last_wall_normal) > 0.85

func course_side(hit: Dictionary) -> int:
	var collider: Node = hit.get("collider") as Node
	if is_instance_valid(collider):
		return int(collider.get_meta("course_side",0))
	return 0

func reset_wall_distance() -> void:
	wall_distance = 0.0
	wall_entry_speed = 0.0
	wall_run_speed = 0.0
	fatigue_side = 0
	fatigue_id = 0

func wall_speed_at(distance: float, entry: float) -> float:
	if distance <= WALL_SLOW_START:
		return entry
	var floor_speed: float = minf(entry,WALL_MIN_SPEED)
	if distance >= WALL_SLOW_END:
		return floor_speed
	var loss: float = (exp(WALL_DECAY*(distance-WALL_SLOW_START))-1.0)*wall_decay_scale
	return lerpf(entry,floor_speed,loss)

func wall_drop_at(distance: float) -> float:
	return WALL_DROP_SLOPE*maxf(0.0,distance-WALL_DROP_START)

func choose_wall_tangent(normal: Vector3, direction: Vector3, incoming: Vector3) -> Vector3:
	var tangent := Vector3.UP.cross(normal).normalized()
	var input_dot: float = direction.dot(tangent)
	if absf(input_dot) >= WALL_TANGENT_INPUT:
		return tangent*signf(input_dot)
	var speed_dot: float = incoming.dot(tangent)
	if absf(speed_dot) >= WALL_TANGENT_SPEED:
		return tangent*signf(speed_dot)
	return -tangent if (-body.global_transform.basis.z).dot(tangent) < 0.0 else tangent

func begin_climb() -> void:
	# Trigger once on transition, never during continuous climbing.
	if wall_climb:
		return
	state = MoveState.WALL_CLIMB
	climb_look_start = head.rotation.x
	climb_look_target = maxf(climb_look_start,deg_to_rad(CLIMB_LOOK_UP_DEG))
	climb_look_elapsed = 0.0 if climb_look_target > climb_look_start else CLIMB_LOOK_TIME

func start_wall(hit: Dictionary, climb: bool, direction: Vector3, incoming: Vector3) -> void:
	clear_kick_steer()
	wall_id = hit["collider_id"]
	wall_normal = hit["normal"]
	wall_point = hit["position"]
	wall_run_dir = choose_wall_tangent(wall_normal,direction,incoming)
	last_wall_id = wall_id
	last_wall_normal = wall_normal
	var side: int = course_side(hit)
	if climb and side == 0:
		begin_climb()
	else:
		var same_side: bool = (side != 0 and side == fatigue_side) or (side == 0 and fatigue_side == 0 and wall_id == fatigue_id)
		var tangential_speed: float = absf(incoming.dot(wall_run_dir))
		if not same_side or wall_entry_speed <= 0.0:
			wall_distance = 0.0
			wall_entry_speed = clampf(maxf(DASH,tangential_speed),WALL_MIN_SPEED,AIR_MAX)
		fatigue_side = side
		fatigue_id = wall_id
		wall_run_speed = minf(wall_speed_at(wall_distance,wall_entry_speed),maxf(WALL_MIN_SPEED,tangential_speed)) if same_side else wall_entry_speed
		state = MoveState.WALL_RUN
		wall_kick_grace = WALL_KICK_GRACE
		climb_look_elapsed = CLIMB_LOOK_TIME
	air_jump_climb_ready = false
	kick_lock = 0.0
	coyote = 0.0
	body.velocity.y = CLIMB_SPEED if wall_climb else 0.0
	if state == MoveState.WALL_RUN:
		var travel: Vector3 = wall_run_dir*wall_run_speed-wall_normal*1.5
		body.velocity.x = travel.x
		body.velocity.z = travel.z

func clear_wall() -> void:
	state = MoveState.FREE
	climb_look_elapsed = CLIMB_LOOK_TIME
	mantle_look_assist = false

func try_auto_step(direction: Vector3, dt: float) -> bool:
	# Grounded movement only. The first ray rejects unobstructed travel.
	var magnitude_sq: float = direction.length_squared()
	if magnitude_sq < AUTO_STEP_INPUT*AUTO_STEP_INPUT:
		return false
	var magnitude: float = sqrt(magnitude_sq)
	var forward: Vector3 = direction/magnitude
	var feet := body.global_position
	var speed: float = magnitude*(DASH if sprint else WALK)
	var reach: float = maxf(CLIMB_REACH,0.40+speed*dt)
	var origin := feet+Vector3.UP*0.06
	var face := cast_ray(origin,origin+forward*reach)
	if face.is_empty():
		return false
	var normal: Vector3 = face["normal"]
	if absf(normal.y) > 0.2 or normal.dot(forward) > -0.45:
		return false
	var face_point: Vector3 = face["position"]
	var sample := Vector3(face_point.x,feet.y,face_point.z)+forward*AUTO_STEP_INSET
	var top := cast_ray(sample+Vector3.UP*(AUTO_STEP_MAX+0.12),sample+Vector3.UP*0.06)
	if top.is_empty() or int(top["collider_id"]) != int(face["collider_id"]):
		return false
	var top_normal: Vector3 = top["normal"]
	var top_point: Vector3 = top["position"]
	var height: float = top_point.y-feet.y
	if top_normal.y < 0.85 or height < AUTO_STEP_MIN or height > AUTO_STEP_MAX:
		return false
	# Validate both the vertical clearance and the full horizontal path.
	var lift := Vector3.UP*(height+AUTO_STEP_CLEARANCE)
	var raised := body.global_transform
	raised.origin += lift
	var across := Vector3(sample.x-feet.x,0.0,sample.z-feet.z)
	if body.test_move(body.global_transform,lift) or body.test_move(raised,across):
		return false
	# Raise the capsule and camera together without a jump or visual lag.
	body.move_and_collide(lift)
	var rise: float = body.global_position.y-feet.y
	if rise < height+AUTO_STEP_CLEARANCE-0.015:
		return false
	step_forward = forward
	step_end = raised.origin+across
	state = MoveState.STEP_UP
	body.velocity = direction*(DASH if sprint else WALK)
	coyote = 0.0
	air_jump_climb_ready = false
	return true

func finish_step(direction: Vector3, wants_sprint: bool) -> void:
	state = MoveState.FREE
	# Settle onto the top without adding an extra horizontal move.
	body.velocity = Vector3(0,-0.5,0)
	body.move_and_slide()
	body.apply_floor_snap()
	body.velocity = direction*(DASH if wants_sprint else WALK)
	if body.is_on_floor():
		air_jump_ready = true
		coyote = 0.10
	else:
		# If input was released over an edge, resume normal gravity.
		reattach_delay = maxf(reattach_delay,0.12)

func advance_step(dt: float, direction: Vector3, wants_sprint: bool) -> void:
	sprint = wants_sprint
	var along: float = direction.dot(step_forward)
	# Cancel assistance when the player stops or changes direction sharply.
	if along <= INPUT_DEADZONE or direction.normalized().dot(step_forward) < 0.70:
		finish_step(direction,wants_sprint)
		update_camera(dt)
		return
	var speed: float = along*(DASH if wants_sprint else WALK)
	var remaining: float = maxf(0.0,(step_end-body.global_position).dot(step_forward))
	var travel: float = minf(remaining,speed*dt)
	body.velocity = step_forward*speed
	var collided: bool = false
	if travel > 0.0001:
		collided = body.move_and_collide(step_forward*travel) != null
	if collided or remaining-travel <= 0.001:
		finish_step(direction,wants_sprint)
	update_camera(dt)

func try_front_climb(axis: Vector2, direction: Vector3) -> void:
	if not sprint or axis.y >= -0.65:
		return
	# One deliberate second jump allows an immediate frontal climb.
	# The side-wall cooldown remains in effect.
	if reattach_delay > 0.0 and not air_jump_climb_ready:
		return
	var forward := -body.global_transform.basis.z.normalized()
	var front := wall_hit(forward,CLIMB_REACH)
	if front.is_empty() or course_side(front) != 0 or (is_blocked_face(front) and not air_jump_climb_ready):
		return
	var normal: Vector3 = front["normal"]
	if facing_wall(axis,direction,normal):
		start_wall(front,true,direction,body.velocity)

func try_contact_wall(axis: Vector2, direction: Vector3, incoming: Vector3) -> void:
	# Reuse actual slide collisions, regardless of stick direction or sprint.
	if wall_run or body.is_on_floor():
		return
	if reattach_delay > 0.0 and not air_jump_climb_ready:
		return
	var collision_count: int = body.get_slide_collision_count()
	if collision_count == 0:
		return
	var best: Dictionary = {}
	var best_score: float = -INF
	for i in range(collision_count):
		var collision := body.get_slide_collision(i)
		for j in range(collision.get_collision_count()):
			var normal := collision.get_normal(j)
			if absf(normal.y) > 0.2:
				continue
			normal = Vector3(normal.x,0.0,normal.z).normalized()
			var hit := {"normal":normal,"collider_id":collision.get_collider_id(j),"position":collision.get_position(j),"collider":collision.get_collider(j)}
			var climb: bool = course_side(hit) == 0 and sprint and facing_wall(axis,direction,normal)
			var direct_air_climb: bool = climb and air_jump_climb_ready
			if not direct_air_climb and (reattach_delay > 0.0 or is_blocked_face(hit)):
				continue
			var score: float = -incoming.dot(normal)+(100.0 if climb else 0.0)
			if score > best_score:
				best_score = score
				best = hit
	if best.is_empty():
		return
	var best_normal: Vector3 = best["normal"]
	start_wall(best,sprint and facing_wall(axis,direction,best_normal),direction,incoming)

func try_mantle() -> bool:
	# Probe just inside the current wall face, looking downward for a roof.
	# Lift the whole capsule above the surface before moving forward.
	var feet := body.global_position
	for inset in [0.52,0.25]:
		var sample := Vector3(wall_point.x,feet.y,wall_point.z)-wall_normal*float(inset)
		var top := cast_ray(sample+Vector3.UP*1.45,sample+Vector3.UP*0.10)
		if top.is_empty():
			continue
		var top_normal: Vector3 = top["normal"]
		if top_normal.y < 0.85 or int(top["collider_id"]) != wall_id:
			continue
		var top_pos: Vector3 = top["position"]
		var lifted := Vector3(feet.x,top_pos.y+0.06,feet.z)
		var target := Vector3(sample.x,lifted.y,sample.z)
		var lifted_transform := body.global_transform
		lifted_transform.origin = lifted
		if body.test_move(body.global_transform,lifted-feet):
			continue
		if body.test_move(lifted_transform,target-lifted):
			continue
		mantle_start = feet
		mantle_lift = lifted
		mantle_end = target
		mantle_elapsed = 0.0
		mantle_look_start = head.rotation.x
		mantle_look_assist = true
		state = MoveState.MANTLE
		climb_look_elapsed = CLIMB_LOOK_TIME
		body.velocity = Vector3.ZERO
		coyote = 0.0
		return true
	return false

func update_wall(axis: Vector2, direction: Vector3, dt: float) -> void:
	if wall_climb and (not sprint or axis.y >= -0.65):
		clear_wall()
		return
	var hit := wall_hit(-wall_normal,WALL_REACH)
	if not wall_climb and fatigue_side != 0 and (hit.is_empty() or course_side(hit) != fatigue_side):
		# Probe diagonally toward the next segment at an angular corner.
		for offset in [0.65,-0.45,1.2]:
			var probe: Dictionary = wall_hit((-wall_normal+wall_run_dir*float(offset)).normalized(),WALL_REACH+0.25)
			if not probe.is_empty() and course_side(probe) == fatigue_side:
				hit = probe
				break
	if hit.is_empty():
		if wall_climb and try_mantle():
			return
		clear_wall()
		return
	var normal: Vector3 = hit["normal"]
	var next_id: int = int(hit["collider_id"])
	# Course walls are a chain of adjacent vertical segments. Preserve a
	# side-wall run across a gentle seam, but never across an unrelated wall.
	var collider: Node = hit["collider"] as Node
	var seam: bool = not wall_climb and is_instance_valid(collider) and fatigue_side != 0 and course_side(hit) == fatigue_side and normal.dot(wall_normal) >= 0.25
	if not seam and (normal.dot(wall_normal) < 0.85 or next_id != wall_id):
		clear_wall()
		return
	wall_id = next_id
	last_wall_id = next_id
	last_wall_normal = normal
	wall_point = hit["position"]
	wall_normal = normal
	if wall_climb or (fatigue_side == 0 and sprint and facing_wall(axis,direction,wall_normal)):
		begin_climb()
		# After entry, forward stick maintains climbing independently of
		# view yaw. Lateral movement stays relative to the wall face.
		if try_mantle():
			return
		body.velocity.y = CLIMB_SPEED
		var wall_right := Vector3.UP.cross(wall_normal).normalized()
		var travel := wall_right*axis.x*2.0-wall_normal*3.0
		body.velocity.x = travel.x
		body.velocity.z = travel.z
	else:
		var tangent := Vector3.UP.cross(wall_normal).normalized()
		var tangent_input: float = direction.dot(tangent)
		if absf(tangent_input) >= WALL_TANGENT_INPUT:
			wall_run_dir = tangent*signf(tangent_input)
		else:
			wall_run_dir = -tangent if wall_run_dir.dot(tangent) < 0.0 else tangent
		wall_run_speed = wall_speed_at(wall_distance,wall_entry_speed)
		var travel: Vector3 = wall_run_dir*wall_run_speed-wall_normal*1.5
		body.velocity.x = travel.x
		body.velocity.z = travel.z
		# Integrate the distance-domain height profile, including the
		# exact fraction of the tick after the drop threshold.
		var next_distance: float = wall_distance+wall_run_speed*dt
		body.velocity.y = -(wall_drop_at(next_distance)-wall_drop_at(wall_distance))/maxf(dt,0.0001)

func smooth_step(t: float) -> float:
	var x := clampf(t,0.0,1.0)
	return x*x*(3.0-2.0*x)

func advance_mantle(dt: float, axis: Vector2, wants_sprint: bool) -> void:
	mantle_elapsed = minf(MANTLE_DURATION,mantle_elapsed+dt)
	var t := mantle_elapsed/MANTLE_DURATION
	var target: Vector3
	if t < 0.58:
		target = mantle_start.lerp(mantle_lift,smooth_step(t/0.58))
	else:
		target = mantle_lift.lerp(mantle_end,smooth_step((t-0.58)/0.42))
	var motion := target-body.global_position
	if motion.length_squared() > 0.0000001:
		body.move_and_collide(motion)
	if body.global_position.distance_to(target) > 0.04:
		# A blocked path is never forced through collision geometry.
		clear_wall()
		body.velocity = Vector3.ZERO
		return
	# Return the view to level over the existing mantle, without changing yaw.
	# Manual look input cancels the assist immediately.
	if mantle_look_assist:
		head.rotation.x = lerpf(mantle_look_start,0.0,smooth_step(t))
	camera.rotation.x = -sin(t*PI)*0.13
	camera.position.y = -sin(t*PI)*0.10
	camera.rotation.z = lerpf(camera.rotation.z,0.0,1.0-exp(-10.0*dt))
	camera.fov = lerpf(camera.fov,82.0,1.0-exp(-8.0*dt))
	if t >= 1.0:
		state = MoveState.FREE
		body.velocity = Vector3(0,-0.5,0)
		body.move_and_slide()
		body.apply_floor_snap()
		body.velocity = Vector3.ZERO
		air_jump_ready = air_jump_ready or body.is_on_floor()
		air_jump_climb_ready = false
		kick_lock = 0.0
		if mantle_look_assist:
			head.rotation.x = 0.0
		mantle_look_assist = false
		camera.rotation.x = 0.0
		camera.rotation.z = 0.0
		camera.position.y = 0.0
		# No forced pause or camera-angle gate: resume the live input.
		var direction := body.global_transform.basis*Vector3(axis.x,0,axis.y)
		sprint = wants_sprint
		if axis.length() > INPUT_DEADZONE:
			body.velocity = direction*(DASH if wants_sprint else WALK)

func wall_kick(direction: Vector3) -> void:
	var tangent: Vector3 = Vector3.UP.cross(wall_normal).normalized()
	var along: float = direction.dot(tangent)
	if absf(along) < 0.15:
		along = wall_run_dir.dot(tangent)
	if absf(along) < 0.15:
		along = (-body.global_basis.z).dot(tangent)
	tangent *= 1.0 if along >= 0.0 else -1.0
	var incoming: Vector3 = Vector3(body.velocity.x,0,body.velocity.z)
	var forward_speed: float = clampf(maxf(KICK_FORWARD,absf(incoming.dot(tangent))+1.5),KICK_FORWARD,AIR_MAX)
	var launch: Vector3 = (tangent*forward_speed+wall_normal*KICK_SIDE).limit_length(AIR_MAX)
	body.velocity = Vector3(launch.x,KICK_UP,launch.z)
	# Protect the outward component, not the whole launch direction.
	# Forward input can still steer along the wall and retain momentum.
	kick_steer_normal = Vector2(wall_normal.x,wall_normal.z).normalized()
	kick_steer_speed = maxf(0.0,Vector2(launch.x,launch.z).dot(kick_steer_normal))*KICK_STEER_KEEP
	kick_steer_time = KICK_STEER_TIME
	kick_reverse_armed = Vector2(direction.x,direction.z).dot(kick_steer_normal) > -0.55
	clear_wall()
	wall_kick_grace = 0.0
	kick_lock = 0.11
	reattach_delay = 0.10
	# Wall kicks refresh the optional mid-air correction jump.
	air_jump_ready = true
	air_jump_climb_ready = false
	jump_buffer = 0.0
	coyote = 0.0

func try_near_wall_kick(direction: Vector3) -> bool:
	if reattach_delay > 0.0:
		return false
	var best: Dictionary = {}
	var nearest: float = 0.78
	var basis_now: Basis = body.global_basis
	var right: Vector3 = basis_now.x.normalized()
	var ahead: Vector3 = -basis_now.z.normalized()
	var diagonal_a: Vector3 = (right+ahead).normalized()
	var diagonal_b: Vector3 = (right-ahead).normalized()
	var origin: Vector3 = body.global_position+Vector3.UP*0.72
	var incoming: Vector3 = Vector3(body.velocity.x,0.0,body.velocity.z)
	for ray_dir in [right,-right,ahead,-ahead,diagonal_a,diagonal_b,-diagonal_b,-diagonal_a]:
		var hit: Dictionary = wall_hit_from(origin,ray_dir,0.78)
		if hit.is_empty() or is_blocked_face(hit):
			continue
		var point: Vector3 = hit["position"]
		var distance: float = point.distance_to(origin)
		var normal: Vector3 = hit["normal"]
		# A correction jump while already flying away from a wall must
		# not be consumed by an opportunistic near-wall kick.
		if incoming.dot(normal) > 0.8 and direction.dot(normal) >= -0.25:
			continue
		if distance <= nearest:
			nearest = distance
			best = hit
	if best.is_empty():
		return false
	start_wall(best,false,direction,body.velocity)
	wall_kick(direction)
	return true

func clear_kick_steer() -> void:
	kick_steer_time = 0.0
	kick_steer_speed = 0.0
	kick_steer_normal = Vector2.ZERO
	kick_reverse_armed = false

func preserve_kick_crossing(horizontal: Vector2, input_axis: Vector2) -> Vector2:
	if kick_steer_time <= 0.0:
		return horizontal
	var inward: float = -input_axis.dot(kick_steer_normal)
	# Holding the old wall input through a kick is not a new reversal.
	if inward < 0.55:
		kick_reverse_armed = true
	if kick_reverse_armed and inward >= KICK_REVERSE_INPUT and kick_steer_time <= KICK_STEER_TIME-KICK_REVERSE_DELAY:
		clear_kick_steer()
		return horizontal
	var across: float = clampf(maxf(horizontal.dot(kick_steer_normal),kick_steer_speed),0.0,AIR_MAX)
	var tangent: Vector2 = horizontal-kick_steer_normal*horizontal.dot(kick_steer_normal)
	# Preserve the outward floor even when the total speed reaches the cap.
	var tangent_cap: float = sqrt(maxf(0.0,AIR_MAX*AIR_MAX-across*across))
	return kick_steer_normal*across+tangent.limit_length(tangent_cap)

func air_steer(direction: Vector3, dt: float) -> void:
	var horizontal := Vector2(body.velocity.x,body.velocity.z)
	var input_axis := Vector2(direction.x,direction.z)
	var magnitude_sq: float = input_axis.length_squared()
	if magnitude_sq <= INPUT_DEADZONE*INPUT_DEADZONE:
		# Release preserves momentum and permits a deliberate new reversal.
		if kick_steer_time > 0.0:
			kick_reverse_armed = true
		return
	var magnitude: float = sqrt(magnitude_sq)
	var wish: Vector2 = input_axis/magnitude
	var speed: float = horizontal.length()
	var target_speed: float = maxf(DASH*magnitude,speed)
	var angular_boost: float = 0.0
	var stick_boost: float = smoothstep(0.35,0.9,magnitude)
	# Avoid inverse trig when the input cannot enter the boost band.
	if speed > 0.1 and stick_boost > 0.0:
		var alignment: float = clampf(horizontal.dot(wish)/speed,-1.0,1.0)
		if alignment <= 0.0:
			angular_boost = 1.0
		elif alignment < 0.8660254037844386:
			angular_boost = smoothstep(30.0,90.0,rad_to_deg(acos(alignment)))
	var accel: float = lerpf(AIR_ACCEL,AIR_TURN_ACCEL,angular_boost*stick_boost)
	# Preserve momentum with forward input, increase steering force
	# rather than maximum speed during large direction changes.
	horizontal = horizontal.move_toward(wish*minf(target_speed,AIR_MAX),accel*dt)
	horizontal = preserve_kick_crossing(horizontal,input_axis)
	body.velocity.x = horizontal.x
	body.velocity.z = horizontal.y

func perform_double_jump(direction: Vector3) -> void:
	clear_kick_steer()
	# Replace the entire launch velocity, including previous wall-kick momentum.
	var target := Vector3.ZERO
	if direction.length_squared() > INPUT_DEADZONE*INPUT_DEADZONE:
		target = direction*(DASH if sprint else WALK)
	body.velocity = Vector3(target.x,DOUBLE_JUMP,target.z)
	air_jump_ready = false
	wall_kick_grace = 0.0
	air_jump_climb_ready = true
	jump_buffer = 0.0
	coyote = 0.0
	kick_lock = 0.0
	reattach_delay = maxf(reattach_delay,0.12)

func update_camera(dt: float) -> void:
	if wall_climb and climb_look_elapsed < CLIMB_LOOK_TIME:
		climb_look_elapsed = minf(CLIMB_LOOK_TIME,climb_look_elapsed+dt)
		var t: float = smooth_step(climb_look_elapsed/CLIMB_LOOK_TIME)
		head.rotation.x = lerpf(climb_look_start,climb_look_target,t)
	var eye_goal: float = SLIDE_EYE if slide_active else STAND_EYE
	head.position.y = lerpf(head.position.y,eye_goal,1.0-exp(-18.0*dt))
	var fov_goal: float = 95.0 if slide_active else (92.0 if (sprint or state == MoveState.WALL_RUN) else 82.0)
	camera.fov = lerpf(camera.fov,fov_goal,1.0-exp(-8.0*dt))
	var tilt: float = -wall_normal.dot(body.global_transform.basis.x)*0.10 if state == MoveState.WALL_RUN else 0.0
	if slide_active:
		tilt = -SLIDE_LEAN*slide_lean_input
	camera.rotation.z = lerpf(camera.rotation.z,tilt,1.0-exp(-10.0*dt))
	if slide_active:
		# Use the displayed roll, not the requested roll, to switch arms.
		# A dead band keeps the last arm visible when moving straight.
		if camera.rotation.z < -SLIDE_ARM_SWITCH:
			slide_arm_index = 0
		elif camera.rotation.z > SLIDE_ARM_SWITCH:
			slide_arm_index = 1
	var settle: float = 1.0-exp(-12.0*dt)
	camera.rotation.x = lerpf(camera.rotation.x,0.0,settle)
	camera.position.y = lerpf(camera.position.y,0.0,settle)

func _physics_process(dt: float) -> void:
	if body == null:
		return
	if body.position.y < -10.0:
		reset()
		return
	promote_jump_input(dt)
	var axis := stick
	var keys := Vector2(float(Input.is_physical_key_pressed(KEY_D))-float(Input.is_physical_key_pressed(KEY_A)),float(Input.is_physical_key_pressed(KEY_S))-float(Input.is_physical_key_pressed(KEY_W)))
	var keyboard := keys.length_squared() > 0.0
	if keyboard:
		axis = keys.limit_length()
	slide_lean_input = clampf(axis.x,-1.0,1.0)
	var wants_sprint: bool = axis.length_squared() >= 0.93*0.93 and (not keyboard or Input.is_physical_key_pressed(KEY_SHIFT))
	# Slide cancels a side-wall run without adding a jump or queuing a slide.
	var ground_slide_press: bool = false
	if slide_requested:
		slide_requested = false
		if state == MoveState.WALL_RUN:
			var tangent: Vector3 = wall_run_dir*wall_run_speed
			var outward: Vector3 = wall_normal*2.0
			var vertical_speed: float = minf(body.velocity.y,0.0)
			clear_wall()
			wall_kick_grace = 0.0
			body.velocity = tangent+outward+Vector3.UP*vertical_speed
			reattach_delay = 0.16
			kick_lock = 0.18
			air_jump_climb_ready = false
			slide_queued = false
		elif not slide_active:
			if not body.is_on_floor() or wall_climb or mantle_active or step_active:
				slide_queued = true
			else:
				ground_slide_press = true
	if mantle_active:
		# Keep recent jump taps through the end of the mantle instead of
		# clearing them every tick. Old taps still expire normally.
		jump_buffer = maxf(0.0,jump_buffer-dt)
		advance_mantle(dt,axis,wants_sprint)
		return
	sprint = wants_sprint
	var direction := body.global_transform.basis*Vector3(axis.x,0,axis.y)
	if slide_active:
		advance_slide(dt,direction)
		return
	if state == MoveState.STEP_UP:
		if jump_buffer > 0.0:
			finish_step(direction,wants_sprint)
		else:
			advance_step(dt,direction,wants_sprint)
		return
	var grounded := body.is_on_floor()
	kick_lock = maxf(0.0,kick_lock-dt)
	reattach_delay = maxf(0.0,reattach_delay-dt)
	kick_steer_time = maxf(0.0,kick_steer_time-dt)
	wall_kick_grace = WALL_KICK_GRACE if state == MoveState.WALL_RUN else maxf(0.0,wall_kick_grace-dt)
	if grounded:
		body.velocity.y = 0.0
		coyote = 0.10
		air_jump_ready = true
		air_jump_climb_ready = false
		clear_wall()
		wall_id = 0
		last_wall_id = 0
		last_wall_normal = Vector3.ZERO
		kick_lock = 0.0
		reattach_delay = 0.0
		wall_kick_grace = 0.0
		clear_kick_steer()
		reset_wall_distance()
	else:
		coyote = maxf(0.0,coyote-dt)
	# Give an intentional ground jump priority over automatic wall attachment.
	var ground_jump: bool = jump_buffer > 0.0 and coyote > 0.0 and not wall_run
	if grounded and not ground_jump and (slide_queued or (ground_slide_press and sprint)):
		begin_slide(direction,body.velocity,slide_queued)
		advance_slide(dt,direction)
		return
	if ground_jump:
		body.velocity.y = JUMP
		coyote = 0.0
		jump_buffer = 0.0
	elif grounded and not wall_run:
		if try_auto_step(direction,dt):
			advance_step(dt,direction,wants_sprint)
			return
		try_front_climb(axis,direction)
	elif not wall_run and jump_buffer <= 0.0:
		# Process a requested second jump before automatic wall attachment.
		try_front_climb(axis,direction)
	if wall_run and jump_buffer <= 0.0:
		update_wall(axis,direction,dt)
		if mantle_active:
			jump_buffer = maxf(0.0,jump_buffer-dt)
			advance_mantle(dt,axis,wants_sprint)
			return
	var launched: bool = ground_jump
	var redirected: bool = false
	if jump_buffer > 0.0:
		if wall_run:
			wall_kick(direction)
			launched = true
		elif not grounded and wall_kick_grace > 0.0 and reattach_delay <= 0.0:
			wall_kick(direction)
			launched = true
		elif not grounded and try_near_wall_kick(direction):
			launched = true
		elif not grounded and air_jump_ready:
			perform_double_jump(direction)
			launched = true
			redirected = true
		else:
			jump_buffer = maxf(0.0,jump_buffer-dt)
	if not grounded and not wall_run and not launched:
		body.velocity.y -= GRAVITY*dt
	if not wall_run and not redirected:
		if grounded:
			var target := direction*(DASH if sprint else WALK)
			var h := Vector2(body.velocity.x,body.velocity.z).move_toward(Vector2(target.x,target.z),32.0*dt)
			body.velocity.x = h.x
			body.velocity.z = h.y
		elif kick_lock <= 0.0:
			air_steer(direction,dt)
	var incoming := body.velocity
	var before_move: Vector3 = body.global_position
	var was_wall_running: bool = state == MoveState.WALL_RUN
	body.move_and_slide()
	if was_wall_running:
		var displacement: Vector3 = body.global_position-before_move
		wall_distance += absf(displacement.dot(wall_run_dir))
	if body.is_on_floor():
		clear_wall()
		wall_kick_grace = 0.0
		clear_kick_steer()
		reset_wall_distance()
		air_jump_ready = true
		air_jump_climb_ready = false
		if slide_queued:
			begin_slide(direction,incoming,true)
	elif not wall_run and not launched:
		# Never let the collision handler overwrite a jump in its launch
		# tick. Deliberate double-jump-to-climb can attach next tick.
		try_contact_wall(axis,direction,incoming)
	update_camera(dt)
