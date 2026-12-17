extends Node3D
# Camera-space hands: no body, legs, physics shapes or imported assets.
# A small displacement-driven gait keeps both hands in the lower view.
const RUN_PHASE_PER_METRE: float = 0.9
const CLIMB_PHASE_PER_METRE: float = 1.25
var game: Node3D
var player: CharacterBody3D
var hands: Array[Node3D] = []
var meshes: Dictionary = {}
var materials: Dictionary = {}
var previous_position := Vector3.ZERO
var stride: float = 0.0
var moving_blend: float = 0.0

func _ready() -> void:
	player = game.get("body") as CharacterBody3D
	previous_position = player.global_position
	var suit := Color("#34465a")
	var glove := Color("#24323f")
	var plate := Color("#60758a")
	var accent := Color("#31dacd")
	for side in [-1,1]:
		var x: float = float(side)
		var hand := Node3D.new()
		hand.position = Vector3(x*0.27,-0.25,-0.58)
		add_child(hand)
		hands.append(hand)
		# The short forearm leads into a clenched, angular glove.
		part(hand,Vector3(0,-0.042,0.13),Vector3(0.105,0.11,0.25),suit,Vector3(-0.22,0,0))
		part(hand,Vector3(0,0,-0.035),Vector3(0.115,0.10,0.13),glove)
		part(hand,Vector3(0,0.044,-0.047),Vector3(0.10,0.026,0.09),plate)
		part(hand,Vector3(-x*0.055,-0.021,-0.005),Vector3(0.043,0.061,0.073),glove)
		part(hand,Vector3(0,0.035,0.065),Vector3(0.07,0.013,0.034),accent)

func part(parent: Node3D, at: Vector3, dimensions: Vector3, color: Color, angles: Vector3 = Vector3.ZERO) -> void:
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
	var mantling: bool = game.get("mantle_active")
	var running_wall: bool = game.get("wall_run")
	var grounded := player.is_on_floor()
	var horizontal: float = Vector2(displacement.x,displacement.z).length()
	var travelling: float = horizontal
	if climbing:
		travelling = maxf(0.0,displacement.y)
		stride = fposmod(stride+travelling*CLIMB_PHASE_PER_METRE,TAU)
	elif not mantling:
		stride = fposmod(stride+horizontal*RUN_PHASE_PER_METRE,TAU)
	var motion_speed: float = travelling/maxf(dt,0.001)
	var target_blend: float = clampf(motion_speed/3.0,0.0,1.0)
	moving_blend = lerpf(moving_blend,target_blend,1.0-exp(-7.0*dt))
	var blend: float = 1.0-exp(-10.0*dt)
	for i in range(2):
		var side: float = -1.0 if i == 0 else 1.0
		var phase: float = sin(stride+float(i)*PI)*moving_blend
		var goal := Vector3(side*0.27,-0.25,-0.58)
		var pitch: float = -0.10
		var roll: float = side*0.08
		if climbing:
			goal.y = -0.05+phase*0.10
			goal.z = -0.66-phase*0.055
			pitch = 0.18+phase*0.12
		elif mantling:
			goal.y = -0.07
			goal.z = -0.65
			pitch = 0.28
		elif running_wall:
			goal.y += phase*0.035
			goal.z -= phase*0.055
			pitch += phase*0.10
		elif grounded or horizontal > 0.001:
			# At full dash this is about 1.5 cycles/s, not 8.4.
			goal.y += phase*0.028
			goal.z -= phase*0.045
			pitch += phase*0.11
		else:
			goal.y += 0.025
			pitch = 0.05
		hands[i].position = hands[i].position.lerp(goal,blend)
		hands[i].rotation.x = lerpf(hands[i].rotation.x,pitch,blend)
		hands[i].rotation.z = lerpf(hands[i].rotation.z,roll,blend)
