extends Node3D
# Temporary movement test space. No race course, gates, or timer.

var meshes: Dictionary = {}
var shapes: Dictionary = {}
var materials: Dictionary = {}

func add_block(at: Vector3, dims: Vector3, tint: Color, side: int = 0) -> void:
	var solid := StaticBody3D.new()
	solid.position = at
	if side != 0:
		solid.add_to_group("course_wall")
		solid.set_meta("course_side",side)
	add_child(solid)
	if not meshes.has(dims):
		var mesh := BoxMesh.new()
		mesh.size = dims
		meshes[dims] = mesh
		var shape := BoxShape3D.new()
		shape.size = dims
		shapes[dims] = shape
	if not materials.has(tint):
		var mat := StandardMaterial3D.new()
		mat.albedo_color = tint
		mat.roughness = 0.9
		materials[tint] = mat
	var visual := MeshInstance3D.new()
	visual.mesh = meshes[dims]
	visual.material_override = materials[tint]
	solid.add_child(visual)
	var collision := CollisionShape3D.new()
	collision.shape = shapes[dims]
	solid.add_child(collision)

func _ready() -> void:
	var env := Environment.new()
	env.background_mode = Environment.BG_COLOR
	env.background_color = Color("#18232f")
	env.ambient_light_source = Environment.AMBIENT_SOURCE_COLOR
	env.ambient_light_color = Color("#c5d6e9")
	env.ambient_light_energy = 0.75
	var world := WorldEnvironment.new()
	world.environment = env
	add_child(world)
	var sun := DirectionalLight3D.new()
	sun.rotation_degrees = Vector3(-55,-30,0)
	sun.light_energy = 0.85
	sun.shadow_enabled = true
	add_child(sun)
	# Flat ground and two independent walls for repeated kick/strafe tests.
	add_block(Vector3(0,-0.5,-24),Vector3(40,1,100),Color("#465365"))
	add_block(Vector3(-4.4,6,-22),Vector3(0.8,12,66),Color("#537587"),-1)
	add_block(Vector3(4.4,6,-22),Vector3(0.8,12,66),Color("#537587"),1)
