extends Node3D
# Camera-space hands: no body, legs, physics shapes or imported assets.
# Fixed-length two-link arm rig with directional blending and wrist twist.
const RUN_PHASE_PER_METRE: float = 0.9
const UPPER_LENGTH: float = 0.32
const FOREARM_LENGTH: float = 0.34
const INWARD_SWING: float = 0.22
const FIGURE_EIGHT_SWING: float = 0.12
const SHOULDER_HALF_WIDTH: float = 0.39
const JUMP_HAND_HALF_WIDTH: float = 0.41
const JUMP_HAND_HEIGHT: float = 0.22
const JUMP_HAND_DEPTH: float = -0.46
var game: Node3D
var player: CharacterBody3D
var hands: Array[Node3D] = []
var upper_arms: Array[MeshInstance3D] = []
var upper_dirs: Array[Vector3] = []
var fore_dirs: Array[Vector3] = []
var wrist_twists: Array[float] = []
var meshes: Dictionary = {}
var materials: Dictionary = {}
var previous_position := Vector3.ZERO
var stride: float = 0.0
var moving_blend: float = 0.0
var was_idle: bool = false

func _ready() -> void:
	player = game.get("body") as CharacterBody3D
	previous_position = player.global_position
	visible = false
	var suit := Color("#34465a")
	var glove := Color("#24323f")
	var plate := Color("#60758a")
	var accent := Color("#31dacd")
	for side in [-1,1]:
		var x: float = float(side)
		var hand := Node3D.new()
		hand.position = Vector3(x*SHOULDER_HALF_WIDTH,-0.44,-0.58)
		add_child(hand)
		hands.append(hand)
		var upper := part(self,Vector3.ZERO,Vector3(0.13,1.0,0.14),suit)
		upper.visible = false
		upper.scale = Vector3(1.0,UPPER_LENGTH,1.0)
		upper_arms.append(upper)
		upper_dirs.append(Vector3(0,-1,0))
		fore_dirs.append(Vector3(0,-0.5,-0.8660254))
		wrist_twists.append(0.0)
		# Straight forearm from elbow to glove, rotating with the wrist.
		part(hand,Vector3(0,0,FOREARM_LENGTH*0.5),Vector3(0.105,0.11,FOREARM_LENGTH),suit)
		part(hand,Vector3(0,0,-0.035),Vector3(0.115,0.10,0.13),glove)
		part(hand,Vector3(0,0.044,-0.047),Vector3(0.10,0.026,0.09),plate)
		part(hand,Vector3(-x*0.055,-0.021,-0.005),Vector3(0.043,0.061,0.073),glove)
		part(hand,Vector3(0,0.035,0.065),Vector3(0.07,0.013,0.034),accent)

func part(parent: Node3D, at: Vector3, dimensions: Vector3, color: Color, angles: Vector3 = Vector3.ZERO) -> MeshInstance3D:
	if not meshes.has(dimensions):
		var shape := BoxMesh.new()
		shape.size = dimensions
		meshes[dimensions] = shape
	if not materials.has(color):
		var mat := StandardMaterial3D.new()
		mat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
		mat.albedo_color = color
		# Keep the first-person hands visible even close to a wall.
		mat.no_depth_test = true
		mat.render_priority = 1
		materials[color] = mat
	var visual := MeshInstance3D.new()
	visual.mesh = meshes[dimensions]
	visual.material_override = materials[color]
	visual.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	visual.position = at
	visual.rotation = angles
	parent.add_child(visual)
	return visual

func shoulder_position(side: float) -> Vector3:
	return Vector3(side*SHOULDER_HALF_WIDTH,-0.36,0.02)

# Solve a two-bone reach target with a down/outward elbow pole. Both
# segments retain their actual lengths even during state transitions.
func reach_directions(side: float, target: Vector3) -> Array[Vector3]:
	var shoulder := shoulder_position(side)
	var offset := target-shoulder
	var axis := offset.normalized()
	if axis.length_squared() < 0.01:
		axis = Vector3.FORWARD
	var distance: float = clampf(offset.length(),0.12,UPPER_LENGTH+FOREARM_LENGTH-0.015)
	var along: float = (UPPER_LENGTH*UPPER_LENGTH-FOREARM_LENGTH*FOREARM_LENGTH+distance*distance)/(2.0*distance)
	var bend: float = sqrt(maxf(0.0,UPPER_LENGTH*UPPER_LENGTH-along*along))
	var pole := Vector3(side*0.46,-1.0,0.0).slide(axis).normalized()
	if pole.length_squared() < 0.01:
		pole = Vector3.RIGHT.slide(axis).normalized()
	var elbow := shoulder+axis*along+pole*bend
	var wrist := shoulder+axis*distance
	var result: Array[Vector3] = [(elbow-shoulder).normalized(),(wrist-elbow).normalized()]
	return result

func apply_pose(i: int, side: float, upper_goal: Vector3, fore_goal: Vector3, twist: float, blend: float) -> void:
	upper_dirs[i] = upper_dirs[i].lerp(upper_goal,blend).normalized()
	fore_dirs[i] = fore_dirs[i].lerp(fore_goal,blend).normalized()
	wrist_twists[i] = lerp_angle(wrist_twists[i],twist,blend)
	var shoulder := shoulder_position(side)
	var elbow := shoulder+upper_dirs[i]*UPPER_LENGTH
	var wrist := elbow+fore_dirs[i]*FOREARM_LENGTH
	var upper := upper_arms[i]
	upper.position = (shoulder+elbow)*0.5
	upper.quaternion = Quaternion(Vector3.UP,upper_dirs[i])
	# The hand mesh extends backwards along local +Z, exactly to the elbow.
	var palm_up := Vector3.UP
	if absf(fore_dirs[i].dot(palm_up)) > 0.95:
		palm_up = Vector3.BACK
	hands[i].position = wrist
	hands[i].basis = Basis.looking_at(fore_dirs[i],palm_up)*Basis(Vector3.FORWARD,wrist_twists[i])

func _process(dt: float) -> void:
	if not is_instance_valid(player) or not is_instance_valid(game):
		return
	var displacement := player.global_position-previous_position
	previous_position = player.global_position
	if displacement.length_squared() > 2.5*2.5:
		displacement = Vector3.ZERO
		stride = 0.0
		moving_blend = 0.0
	var climbing: bool = game.get("wall_climb")
	var on_wall: bool = game.get("wall_run")
	var mantling: bool = game.get("mantle_active")
	var sliding: bool = game.get("slide_active")
	var on_step: bool = game.get("step_active")
	var airborne: bool = not on_wall and not player.is_on_floor() and not on_step
	var running: bool = not airborne and not mantling and not sliding
	var real_velocity := player.get_real_velocity()
	var idle: bool = player.is_on_floor() and not on_wall and not mantling and not on_step and not sliding and Vector2(real_velocity.x,real_velocity.z).length_squared() < 0.12*0.12
	if idle:
		if not was_idle:
			visible = false
			moving_blend = 0.0
			for i in range(2):
				upper_dirs[i] = Vector3.DOWN
				fore_dirs[i] = Vector3(0,-0.5,-0.8660254)
				wrist_twists[i] = 0.0
		was_idle = true
		return
	was_idle = false
	visible = true
	var travel: float = Vector2(displacement.x,displacement.z).length()
	if climbing:
		travel = maxf(0.0,displacement.y)*(10.5/5.8)
	if running:
		stride = fposmod(stride+travel*RUN_PHASE_PER_METRE,TAU)
	var speed: float = travel/maxf(dt,0.001)
	var target_blend: float = clampf(speed/3.0,0.0,1.0) if running else 0.0
	moving_blend = lerpf(moving_blend,target_blend,1.0-exp(-9.0*dt))
	var blend: float = 1.0-exp(-18.0*dt)
	var mantle_t: float = float(game.get("mantle_progress")) if mantling else 0.0
	var slide_arm: int = int(game.get("slide_arm_index")) if sliding else 0
	for i in range(2):
		var side: float = -1.0 if i == 0 else 1.0
		var show_arm: bool = not sliding or i == slide_arm
		hands[i].visible = show_arm
		upper_arms[i].visible = show_arm
		var target := Vector3(side*SHOULDER_HALF_WIDTH,-0.66,-0.28)
		var twist: float = side*0.10
		var upper_goal := Vector3.DOWN
		var fore_goal := Vector3.FORWARD
		if mantling:
			# Reach over the ledge and then press both palms down.
			if mantle_t < 0.25:
				var t: float = smoothstep(0.0,0.25,mantle_t)
				target = Vector3(side*0.35,lerpf(-0.12,0.16,t),lerpf(-0.58,-0.50,t))
				twist = side*lerpf(0.12,0.32,t)
			else:
				var t: float = smoothstep(0.25,0.90,mantle_t)
				target = Vector3(side*lerpf(0.35,0.42,t),lerpf(0.16,-0.52,t),lerpf(-0.50,-0.40,t))
				twist = side*lerpf(0.32,0.55,t)
		elif sliding:
			target = Vector3(side*0.20,-0.18,-0.61)
			twist = side*0.22
		elif airborne:
			target = Vector3(side*JUMP_HAND_HALF_WIDTH,JUMP_HAND_HEIGHT,JUMP_HAND_DEPTH)
			twist = side*0.12
		else:
			# Shoulder rotates in a natural forward/back arc, with the
			# elbow bending more on the forward drive and opening on return.
			var cycle: float = stride+float(i)*PI
			var swing: float = sin(cycle)
			var loop: float = sin(2.0*cycle)*FIGURE_EIGHT_SWING
			var shoulder_angle: float = lerpf(0.02,0.32+swing*0.94,moving_blend)
			var elbow_bend: float = lerpf(0.55,1.32+0.20*swing+0.08*cos(cycle),moving_blend)
			var forearm_angle: float = shoulder_angle+elbow_bend
			var upper_lateral: float = side*(0.035-0.13*swing+loop*0.40)*moving_blend
			var fore_lateral: float = side*(-0.14-INWARD_SWING*swing+loop)*moving_blend
			upper_goal = Vector3(upper_lateral,-cos(shoulder_angle),-sin(shoulder_angle)).normalized()
			fore_goal = Vector3(fore_lateral,-cos(forearm_angle),-sin(forearm_angle)).normalized()
			twist = side*(0.15+0.20*swing)*moving_blend
		if not running:
			var reach := reach_directions(side,target)
			upper_goal = reach[0]
			fore_goal = reach[1]
		apply_pose(i,side,upper_goal,fore_goal,twist,1.0 if mantling else blend)
