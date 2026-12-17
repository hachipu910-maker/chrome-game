extends Node3D
# Asset-based city. The original procedural geometry is not loaded.
# Source models retain their authored UVs and PBR materials.
const QUAT := "res://assets/quaternius/"
const KENNEY := "res://assets/kenney_roads/"
var scenes: Dictionary = {}
var imported_materials: Dictionary = {}
var lighting: Node3D
var floor_material: StandardMaterial3D
var steel: StandardMaterial3D
var trim_materials: Dictionary = {}

func _ready() -> void:
	setup_environment()
	lighting = preload("res://city_lighting.gd").new()
	add_child(lighting)
	setup_materials()
	make_ground()
	build_streets()
	build_blocks()
	print("AssetCity ready: ",scenes.size()," distinct external model resources")

func setup_environment() -> void:
	var env := Environment.new()
	var sky_mat := ProceduralSkyMaterial.new()
	sky_mat.sky_top_color = Color("#101725")
	sky_mat.sky_horizon_color = Color("#534050")
	sky_mat.ground_bottom_color = Color("#1b1e29")
	sky_mat.ground_horizon_color = Color("#534050")
	sky_mat.sun_angle_max = 0.0
	var sky := Sky.new()
	sky.radiance_size = Sky.RADIANCE_SIZE_64
	sky.sky_material = sky_mat
	env.sky = sky
	env.background_mode = Environment.BG_SKY
	env.ambient_light_source = Environment.AMBIENT_SOURCE_COLOR
	env.ambient_light_color = Color("#b1b8d2")
	env.ambient_light_energy = 0.60
	env.reflected_light_source = Environment.REFLECTION_SOURCE_SKY
	env.fog_enabled = true
	env.fog_light_color = Color("#3c3548")
	env.fog_density = 0.009
	var environment := WorldEnvironment.new()
	environment.environment = env
	add_child(environment)
	var fill := DirectionalLight3D.new()
	fill.rotation_degrees = Vector3(-54,-34,0)
	fill.light_color = Color("#a4b6ed")
	fill.light_energy = 0.32
	fill.shadow_enabled = false
	add_child(fill)

func setup_materials() -> void:
	floor_material = StandardMaterial3D.new()
	floor_material.albedo_color = Color("#777985")
	var asphalt_path: String = QUAT+"asphalt_base.webp"
	if ResourceLoader.exists(asphalt_path):
		floor_material.albedo_texture = load(asphalt_path) as Texture2D
		floor_material.albedo_color = Color("#bbc0ca")
	floor_material.uv1_scale = Vector3(30.0,31.0,1.0)
	floor_material.roughness = 0.91
	steel = StandardMaterial3D.new()
	steel.albedo_color = Color("#343b47")
	steel.roughness = 0.77

func make_ground() -> void:
	var ground := StaticBody3D.new()
	ground.name = "Ground"
	add_child(ground)
	var shape := BoxShape3D.new()
	shape.size = Vector3(70,1,72)
	var collider := CollisionShape3D.new()
	collider.shape = shape
	collider.position.y = -0.5
	ground.add_child(collider)
	var plane := PlaneMesh.new()
	plane.size = Vector2(70,72)
	var visual := MeshInstance3D.new()
	visual.mesh = plane
	visual.material_override = floor_material
	visual.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	ground.add_child(visual)

func load_scene(path: String) -> PackedScene:
	if scenes.has(path):
		return scenes[path] as PackedScene
	var packed: PackedScene
	if ResourceLoader.exists(path,"PackedScene"):
		packed = load(path) as PackedScene
	if packed==null and FileAccess.file_exists(path):
		# Runtime import fallback for Xogot before editor import completes.
		var document := GLTFDocument.new()
		var state := GLTFState.new()
		var err: Error = document.append_from_file(path,state)
		if err==OK:
			var node := document.generate_scene(state)
			if node!=null:
				var temporary := PackedScene.new()
				if temporary.pack(node)==OK:
					packed = temporary
				node.free()
	if packed==null:
		push_error("Missing or failed GLB import: "+path)
		return null
	scenes[path] = packed
	return packed

func model(path: String, parent: Node3D, at: Vector3, size_scale: Vector3, yaw: float = 0.0) -> Node3D:
	var packed: PackedScene = load_scene(path)
	if packed==null:
		return null
	var instance := packed.instantiate() as Node3D
	if instance==null:
		return null
	parent.add_child(instance)
	instance.position = at
	instance.rotation.y = yaw
	instance.scale = size_scale
	return instance

func collision_box(parent: Node3D, center: Vector3, dims: Vector3) -> void:
	var solid := StaticBody3D.new()
	solid.position = center
	parent.add_child(solid)
	var shape := BoxShape3D.new()
	shape.size = dims
	var collider := CollisionShape3D.new()
	collider.shape = shape
	solid.add_child(collider)

func structural_box(parent: Node3D, at: Vector3, dims: Vector3, material: Material, solid: bool = false) -> void:
	var mesh := BoxMesh.new()
	mesh.size = dims
	var visual := MeshInstance3D.new()
	visual.mesh = mesh
	visual.material_override = material
	visual.position = at
	parent.add_child(visual)
	if solid:
		collision_box(parent,at,dims)

func neon(tint: Color) -> StandardMaterial3D:
	if not trim_materials.has(tint):
		var m := StandardMaterial3D.new()
		m.albedo_color = tint
		m.emission_enabled = true
		m.emission = tint
		m.emission_energy_multiplier = 1.7
		m.roughness = 0.5
		trim_materials[tint] = m
	return trim_materials[tint] as StandardMaterial3D

func road_tile(x: float, z: float, crossroads: bool, yaw: float) -> void:
	var path: String = KENNEY+("road-crossroad.glb" if crossroads else "road-straight.glb")
	var tile := model(path,self,Vector3(x,0.008,z),Vector3(6,0.18,6),yaw)
	if tile!=null:
		for mesh in tile.find_children("*","MeshInstance3D",true,false):
			mesh.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF

func build_streets() -> void:
	# North-south main road and crossing, assembled from actual Kenney tiles.
	# The straight mesh runs along its local X axis.
	for i in range(11):
		var z: float = -28.0+float(i)*6.0
		road_tile(0,z,is_equal_approx(z,8.0),PI*0.5)
	for i in range(-5,6):
		if i!=0:
			road_tile(float(i)*6.0,8.0,false,0.0)

func building(kind: int, x: float, z: float, yaw: float, factor: float, tint: Color) -> void:
	var names: Array[String] = ["b_small.glb","b_medium.glb","b_large.glb"]
	# Measured core bounds from source GLB geometry; omit trim projections.
	var centers: Array[Vector3] = [Vector3(-1,0,-6),Vector3(0,0,-5.96),Vector3(1,0,-8)]
	var bounds: Array[Vector3] = [Vector3(12,16.8,12),Vector3(14,24.8,12),Vector3(20,27.8,16)]
	var holder := Node3D.new()
	holder.position = Vector3(x,0,z)
	holder.rotation.y = yaw
	add_child(holder)
	var center: Vector3 = centers[kind]
	var dims: Vector3 = bounds[kind]*factor
	var visual: Node3D = model(QUAT+names[kind],holder,-center*factor,Vector3.ONE*factor)
	if visual==null:
		holder.queue_free()
		return
	# Simplified core box supports continuous wall running and mantle.
	# Small facade details do not create hundreds of extra colliders.
	collision_box(holder,Vector3(0,dims.y*0.5,0),dims)
	# External AC model, preserved materials and geometry.
	if kind!=2:
		model(QUAT+"prop_ac.glb",holder,Vector3(-dims.x*0.25,3.35,dims.z*0.5+0.06),Vector3.ONE)
	# A restrained signless neon fixture mounted below the existing facade.
	var front: float = dims.z*0.5
	var y: float = 3.05
	structural_box(holder,Vector3(0,y,front+0.10),Vector3(minf(dims.x*0.48,4.0),0.13,0.16),steel)
	structural_box(holder,Vector3(0,y-0.035,front+0.195),Vector3(minf(dims.x*0.46,3.8),0.045,0.035),neon(tint))
	var origin: Vector3 = holder.to_global(Vector3(0,y-0.12,front+0.28))
	var direction: Vector3 = holder.global_basis*Vector3(0,-0.9,0.6)
	lighting.register_fixture(origin,direction,tint,11.0)

func skywalk(x: float, z: float, top: float, width: float) -> void:
	# Minimal custom support/collision geometry; the walking surface is an
	# imported Kenney road model. No previous procedural city parts reused.
	structural_box(self,Vector3(x,top-0.20,z),Vector3(width,0.40,2.25),steel,true)
	var surface := model(KENNEY+"road-straight.glb",self,Vector3(x,top+0.006,z),Vector3(width,0.15,2.25))
	if surface!=null:
		structural_box(self,Vector3(x,top-0.44,z+0.70),Vector3(width*0.82,0.06,0.065),neon(Color("#48c7e9")))
	lighting.register_fixture(Vector3(x,top-0.52,z),Vector3(0,-1,0.2),Color("#70bfe5"),18.0)

func build_blocks() -> void:
	var cyan := Color("#48c7e9")
	var pink := Color("#e85caa")
	var amber := Color("#f4b774")
	var violet := Color("#a89bed")
	# Inner street faces are close, yet widths are based on actual assets.
	building(0,-11.7,-23,PI*0.5,1.0,amber)
	building(1,10.8,-23,-PI*0.5,1.1,cyan)
	building(1,-10.6,-6.5,PI*0.5,1.0,pink)
	building(2,12.0,-6.5,-PI*0.5,0.90,violet)
	building(2,-11.4,22,PI*0.5,0.90,cyan)
	building(0,12.7,21,-PI*0.5,1.10,amber)
	# A second layer forms narrow service alleys and a varied roof skyline.
	building(1,-26,-24,PI*0.5,0.95,cyan)
	building(2,-26,-5,PI*0.5,0.70,amber)
	building(0,-27,22,PI*0.5,0.95,pink)
	building(0,27,-23,-PI*0.5,0.95,violet)
	building(1,27,-6,-PI*0.5,0.85,amber)
	building(1,27,22,-PI*0.5,1.0,cyan)
	# Connect one lower roof to a taller wall and one mid-level facade.
	# The endpoints enter the solid core faces by about 0.15 m.
	skywalk(0.10,-23.0,16.8,11.8)
	skywalk(0.10,-6.5,24.8,9.8)
