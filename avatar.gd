extends Node3D
# A body-space, headless first-person model. No physics bodies, skeleton,
# textures or animation assets; mirrored limbs share meshes/materials.
var game: Node3D
var player: CharacterBody3D
var arms: Array[Node3D] = []
var elbows: Array[Node3D] = []
var legs: Array[Node3D] = []
var knees: Array[Node3D] = []
var meshes: Dictionary = {}
var materials: Dictionary = {}
var previous_position := Vector3.ZERO
var stride: float = 0.0

func _ready() -> void:
	player = get_parent() as CharacterBody3D
	previous_position = player.global_position
	var suit := Color("#34465a")
	var plates := Color("#60758a")
	var glove := Color("#182733")
	var accent := Color("#31dacd")
	part(self,Vector3(0,1.16,0.035),Vector3(0.36,0.40,0.23),suit)
	part(self,Vector3(0,0.91,0.025),Vector3(0.31,0.14,0.23),glove)
	for side in [-1,1]:
		var x: float = float(side)
		var shoulder := joint(self,Vector3(x*0.235,1.34,-0.015))
		arms.append(shoulder)
		part(shoulder,Vector3(0,-0.125,0),Vector3(0.135,0.25,0.14),suit)
		var elbow := joint(shoulder,Vector3(0,-0.25,0))
		elbows.append(elbow)
		part(elbow,Vector3(0,-0.105,0),Vector3(0.115,0.21,0.125),plates)
		part(elbow,Vector3(0,-0.255,-0.01),Vector3(0.115,0.105,0.12),glove)
		part(elbow,Vector3(0,-0.22,-0.066),Vector3(0.075,0.035,0.012),accent)
		var hip := joint(self,Vector3(x*0.105,0.84,0))
		legs.append(hip)
		part(hip,Vector3(0,-0.19,0),Vector3(0.17,0.38,0.17),suit)
		var knee := joint(hip,Vector3(0,-0.38,0))
		knees.append(knee)
		part(knee,Vector3(0,-0.16,0),Vector3(0.145,0.32,0.15),plates)
		part(knee,Vector3(0,-0.39,-0.075),Vector3(0.16,0.14,0.27),glove)

func joint(parent: Node3D, at: Vector3) -> Node3D:
	var node := Node3D.new()
	node.position = at
	parent.add_child(node)
	return node

func part(parent: Node3D, at: Vector3, dimensions: Vector3, color: Color) -> void:
	if not meshes.has(dimensions):
		var shape := BoxMesh.new()
		shape.size = dimensions
		meshes[dimensions] = shape
	if not materials.has(color):
		var mat := StandardMaterial3D.new()
		mat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
		mat.albedo_color = color
		materials[color] = mat
	var visual := MeshInstance3D.new()
	visual.mesh = meshes[dimensions]
	visual.material_override = materials[color]
	visual.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	visual.position = at
	parent.add_child(visual)

func _process(dt: float) -> void:
	if not is_instance_valid(player) or not is_instance_valid(game):
		return
	var delta_pos := player.global_position-previous_position
	previous_position = player.global_position
	if delta_pos.length() > 2.5:
		delta_pos = Vector3.ZERO
		stride = 0.0
	var climbing: bool = game.get("wall_climb")
	var mantling: bool = game.get("mantle_active")
	var running_wall: bool = game.get("wall_run")
	var horizontal := Vector2(delta_pos.x,delta_pos.z).length()
	var on_ground := player.is_on_floor()
	var moving: bool = horizontal > 0.001
	# The gait is driven by real displacement, rather than stick input.
	# It stops cycling if the character is blocked.
	if climbing:
		stride = fposmod(stride+maxf(0.0,delta_pos.y)*5.5,TAU)
	elif on_ground or running_wall:
		stride = fposmod(stride+horizontal*5.0,TAU)
	var blend: float = 1.0-exp(-18.0*dt)
	for i in range(2):
		var phase: float = sin(stride+float(i)*PI)
		var arm_pitch: float = 0.16
		var elbow_pitch: float = 0.35
		var leg_pitch: float = 0.0
		var knee_pitch: float = 0.0
		if climbing:
			arm_pitch = 2.25+phase*0.25
			elbow_pitch = 0.20
			leg_pitch = 0.32-phase*0.20
			knee_pitch = -0.35
		elif mantling:
			arm_pitch = 1.9
			elbow_pitch = 0.45
			leg_pitch = 0.40
			knee_pitch = -0.45
		elif running_wall:
			arm_pitch = 0.65+phase*0.35
			leg_pitch = -phase*0.45
			knee_pitch = -0.18
		elif on_ground:
			if moving:
				arm_pitch += phase*0.35
				leg_pitch = -phase*0.42
				knee_pitch = -maxf(0.0,phase)*0.35
		else:
			arm_pitch = 0.55
			elbow_pitch = 0.65
			leg_pitch = 0.25
			knee_pitch = -0.35
		arms[i].rotation.x = lerpf(arms[i].rotation.x,arm_pitch,blend)
		elbows[i].rotation.x = lerpf(elbows[i].rotation.x,elbow_pitch,blend)
		legs[i].rotation.x = lerpf(legs[i].rotation.x,leg_pitch,blend)
		knees[i].rotation.x = lerpf(knees[i].rotation.x,knee_pitch,blend)
