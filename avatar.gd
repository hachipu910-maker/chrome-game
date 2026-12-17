extends Node3D
# Camera-space hands: no body, legs, physics shapes or imported assets.
# Shoulder/elbow-driven running arcs; stable air pose; synchronized mantle press.
const RUN_PHASE_PER_METRE: float = 0.9
const UPPER_LENGTH: float = 0.32
const FOREARM_LENGTH: float = 0.34
const INWARD_SWING: float = 0.22
const FIGURE_EIGHT_SWING: float = 0.12
var game: Node3D
var player: CharacterBody3D
var hands: Array[Node3D] = []
var upper_arms: Array[MeshInstance3D] = []
var meshes: Dictionary = {}
var materials: Dictionary = {}
var previous_position := Vector3.ZERO
var stride: float = 0.0
var moving_blend: float = 0.0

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
		hand.position = Vector3(x*0.27,-0.44,-0.58)
		add_child(hand)
		hands.append(hand)
		var upper := part(self,Vector3.ZERO,Vector3(0.13,1.0,0.14),suit)
		upper.visible = false
		upper_arms.append(upper)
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
	return Vector3(side*0.29,-0.36,0.02)

func update_upper_arm(i: int, side: float, active: bool) -> void:
	var upper := upper_arms[i]
	upper.visible = active
	if not active:
		return
	var shoulder := shoulder_position(side)
	var elbow := hands[i].position+hands[i].basis.z*FOREARM_LENGTH
	var axis := elbow-shoulder
	var length: float = axis.length()
	if length < 0.001:
		upper.visible = false
		return
	upper.position = (shoulder+elbow)*0.5
	upper.quaternion = Quaternion(Vector3.UP,axis/length)
	upper.scale = Vector3(1.0,length,1.0)

func _process(dt: float) -> void:
	if not is_instance_valid(player) or not is_instance_valid(game):
		return
	var displacement := player.global_position-previous_position
	previous_position = player.global_position
	if displacement.length() > 2.5:
		displacement = Vector3.ZERO
		stride = 0.0
		moving_blend = 0.0
	var climbing: bool = game.get("wall_climb")
	var on_wall: bool = game.get("wall_run")
	var mantling: bool = game.get("mantle_active")
	var sliding: bool = game.get("slide_active")
	var on_step: bool = game.get("step_active")
	var airborne: bool = not on_wall and not player.is_on_floor() and not on_step
	var horizontal: float = Vector2(displacement.x,displacement.z).length()
	var running: bool = not airborne and not mantling and not sliding
	# Grounded idle hides the entire viewmodel, even while looking around.
	# Use physics velocity rather than a render-frame displacement, so
	# the hands do not flicker on frames between physics ticks.
	var real_velocity := player.get_real_velocity()
	var ground_speed: float = Vector2(real_velocity.x,real_velocity.z).length()
	var idle: bool = player.is_on_floor() and not on_wall and not mantling and not on_step and not sliding and ground_speed < 0.12
	visible = not idle
	if idle:
		moving_blend = 0.0
		for i in range(2):
			var side: float = -1.0 if i == 0 else 1.0
			hands[i].position = Vector3(side*0.27,-0.80,-0.58)
			hands[i].rotation = Vector3.ZERO
			upper_arms[i].visible = false
		return
	# All running states share the same swing; vertical displacement
	# drives its cadence on a climb, scaled to normal dash speed.
	var travel: float = horizontal
	if climbing:
		travel = maxf(0.0,displacement.y)* (10.5/5.8)
	if running:
		stride = fposmod(stride+travel*RUN_PHASE_PER_METRE,TAU)
	var speed: float = travel/maxf(dt,0.001)
	var target_blend: float = clampf(speed/3.0,0.0,1.0) if running else 0.0
	moving_blend = lerpf(moving_blend,target_blend,1.0-exp(-9.0*dt))
	var blend: float = 1.0-exp(-14.0*dt)
	var mantle_t: float = 0.0
	if mantling:
		mantle_t = float(game.get("mantle_progress"))
	for i in range(2):
		var side: float = -1.0 if i == 0 else 1.0
		hands[i].visible = not sliding or i == 1
		var goal := Vector3(side*0.27,-0.44,-0.58)
		var pitch: float = -0.10
		var yaw: float = 0.0
		var roll: float = side*0.08
		if mantling:
			# Reach over the edge, then press both hands down together
			# as the body lifts. The animation follows the actual mantle.
			if mantle_t < 0.25:
				var t: float = smoothstep(0.0,0.25,mantle_t)
				goal = Vector3(side*0.27,lerpf(-0.12,0.17,t),lerpf(-0.77,-0.69,t))
				pitch = lerpf(0.24,0.45,t)
			else:
				var t: float = smoothstep(0.25,0.90,mantle_t)
				goal = Vector3(side*lerpf(0.27,0.32,t),lerpf(0.17,-0.52,t),lerpf(-0.69,-0.49,t))
				pitch = lerpf(0.45,-0.60,t)
			roll = side*0.04
		elif sliding:
			# Right arm reaches forward, left arm stays out of view.
			goal = Vector3(side*0.23,-0.23,-0.72)
			pitch = 0.12
			yaw = side*0.14
			roll = side*0.13
		elif airborne:
			# Free jumping and falling keep both hands extended.
			goal = Vector3(side*0.27,-0.12,-0.77)
			pitch = 0.24
			roll = side*0.04
		else:
			# Shoulder flexion plus a small inward sweep: the forward fist
			# approaches the chest centre, the returning elbow opens out.
			# A second harmonic separates the outgoing/returning paths.
			var cycle: float = stride+float(i)*PI
			var swing: float = sin(cycle)
			var loop: float = sin(2.0*cycle)*FIGURE_EIGHT_SWING
			var shoulder_angle: float = 0.35+swing*1.05
			var forearm_angle: float = shoulder_angle+1.25-swing*0.15
			var upper_lateral: float = side*(0.04-0.14*swing+loop*0.5)
			var fore_lateral: float = side*(-0.17-INWARD_SWING*swing+loop)
			# Normalization preserves segment lengths around the shoulder.
			var upper_dir := Vector3(upper_lateral,-cos(shoulder_angle),-sin(shoulder_angle)).normalized()
			var fore_dir := Vector3(fore_lateral,-cos(forearm_angle),-sin(forearm_angle)).normalized()
			var shoulder := shoulder_position(side)
			var elbow := shoulder+upper_dir*UPPER_LENGTH
			var wrist := elbow+fore_dir*FOREARM_LENGTH
			goal = goal.lerp(wrist,moving_blend)
			pitch = lerpf(-0.10,asin(clampf(fore_dir.y,-1.0,1.0)),moving_blend)
			yaw = lerpf(0.0,atan2(-fore_dir.x,-fore_dir.z),moving_blend)
			roll = lerpf(side*0.08,side*(0.06+swing*0.08),moving_blend)
		if mantling:
			hands[i].position = goal
			hands[i].rotation.x = pitch
			hands[i].rotation.y = yaw
			hands[i].rotation.z = roll
		else:
			hands[i].position = hands[i].position.lerp(goal,blend)
			hands[i].rotation.x = lerpf(hands[i].rotation.x,pitch,blend)
			hands[i].rotation.y = lerp_angle(hands[i].rotation.y,yaw,blend)
			hands[i].rotation.z = lerpf(hands[i].rotation.z,roll,blend)
		update_upper_arm(i,side,running and moving_blend > 0.08)
