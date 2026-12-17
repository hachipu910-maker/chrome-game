extends Node3D

const WALK: float = 5.0
const DASH: float = 10.5
const JUMP: float = 8.7
const JUMP_BUFFER_TIME: float = 0.22
const GRAVITY: float = 20.0
const WALL_LIMIT: float = 1.4
const CLIMB_SPEED: float = 5.8
const CLIMB_LOOK_UP_DEG: float = 60.0
const CLIMB_LOOK_TIME: float = 0.18
const KICK_SIDE: float = 9.5
const KICK_UP: float = 9.5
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
var materials: Dictionary = {}
var city_surface_texture: Texture2D
const CITY_SURFACE_SHADER = preload("res://city_surface.gdshader")
var city_lighting: Node3D
var decoration_batches: Dictionary = {}
var window_frame_batches: Dictionary = {}
var pipe_batches: Dictionary = {}
var ground_obstacles: Array[Rect2] = []
const CITY_ROADS = preload("res://city_roads.gd")
var sign_materials: Dictionary = {}
const CITY_ART = preload("res://city_art.gd")
var wall_id: int = 0
var last_wall_id: int = 0
var last_wall_normal := Vector3.ZERO
var reattach_delay: float = 0.0
var wall_time: float = 0.0
var wall_normal := Vector3.ZERO
var wall_run_dir := Vector3.ZERO
var kick_lock: float = 0.0
var climb_look_elapsed: float = CLIMB_LOOK_TIME
var climb_look_start: float = 0.0
var climb_look_target: float = 0.0

func _ready() -> void:
	setup_city_atmosphere()
	city_lighting = preload("res://city_lighting.gd").new()
	add_child(city_lighting)
	build_world()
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
	camera.far = 175.0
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

func setup_city_atmosphere() -> void:
	# Cool ambient fill and depth fog; local pools use real spot lights.
	var sky_environment := Environment.new()
	var sky_material := PanoramaSkyMaterial.new()
	sky_material.panorama = CITY_ART.night_panorama()
	var sky := Sky.new()
	sky.radiance_size = Sky.RADIANCE_SIZE_64
	sky.sky_material = sky_material
	sky_environment.sky = sky
	sky_environment.background_mode = Environment.BG_SKY
	sky_environment.ambient_light_source = Environment.AMBIENT_SOURCE_COLOR
	sky_environment.ambient_light_color = Color("#b8bfdc")
	sky_environment.ambient_light_energy = 0.74
	sky_environment.fog_enabled = true
	sky_environment.fog_light_color = Color("#343040")
	sky_environment.fog_density = 0.0075
	sky_environment.fog_sky_affect = 0.12
	var world_environment := WorldEnvironment.new()
	world_environment.environment = sky_environment
	add_child(world_environment)

func make_city_surface_texture() -> Texture2D:
	# One shared periodic texture: R concrete, G metal, B asphalt.
	# Generate once, not per building or frame.
	var image := Image.create(256,256,false,Image.FORMAT_RGB8)
	var rng := RandomNumberGenerator.new()
	rng.seed = 71207
	for y in range(256):
		for x in range(256):
			var u: float = float(x)*TAU/256.0
			var v: float = float(y)*TAU/256.0
			var grain: float = rng.randf()-0.5
			var mottling: float = sin(u*3.0+sin(v*2.0))*sin(v*4.0+cos(u*2.0))
			var streak: float = sin(u*15.0+sin(v))*0.5+sin(u*7.0+v*0.4)*0.25
			# Multiscale aggregate, isolated pits, oxidized streaks and hairline cracks.
			var aggregate: float = sin(u*43.0+sin(v*19.0))*cos(v*37.0+sin(u*13.0))
			var pit: float = 0.16 if grain < -0.44 and aggregate > 0.25 else 0.0
			var crack: float = 0.17 if absf(sin(u*3.0+v*2.0+0.45*sin(v*8.0)))<0.025 and mottling>0.1 else 0.0
			var runoff: float = pow(maxf(0.0,sin(u*12.0+0.28*sin(v*2.0))),9.0)*(0.5+0.5*cos(v*2.0))
			var concrete: float = clampf(0.70+0.055*mottling-0.045*runoff+grain*0.17+aggregate*0.045-pit*0.45-crack*0.35,0.30,1.0)
			var metal: float = clampf(0.75+0.025*sin(v*44.0)+0.055*mottling-0.07*runoff+grain*0.12-pit*0.35,0.30,1.0)
			var asphalt: float = clampf(0.53+0.12*mottling+grain*0.48+aggregate*0.13-crack,0.10,1.0)
			image.set_pixel(x,y,Color(concrete,metal,asphalt,1.0))
	image.generate_mipmaps()
	return ImageTexture.create_from_image(image)

func city_material(color: Color) -> Material:
	if not materials.has(color):
		if city_surface_texture == null:
			city_surface_texture = make_city_surface_texture()
		var mat := ShaderMaterial.new()
		mat.shader = CITY_SURFACE_SHADER
		mat.set_shader_parameter("base_color",color)
		mat.set_shader_parameter("surface_map",city_surface_texture)
		var kind: float = 0.0
		var glow: float = 0.0
		var hex: String = color.to_html(false)
		# Explicit palette roles rather than treating every dark color as concrete.
		if hex in ["151d2a","303139","292a30","3c383c","45434a","202832","2d323b"]:
			kind = 2.0
		elif hex in ["45556d","59646b","64798d","303d47","755446","596f85","303b48","34404e","52605b","66717b","925f48","718994","52616d"]:
			kind = 1.0
		elif hex in ["4d4d46","66635b","57534c","74675c","53534f","615a55"]:
			kind = 4.0
		elif hex == "242d36":
			kind = 5.0
		elif hex in ["111827","151e29","192436"]:
			kind = 3.0
		elif hex in ["31dacd","ed498b","36c6bb","f5d7a3","a3d4e9","eaa68a","b991ec","e6b45e","48b8f3","e856ac"]:
			kind = 3.0
			glow = 1.0
		elif hex in ["eab66c","4d7698","c6a268","567d99","c05d69"]:
			kind = 3.0
			glow = 0.63
		mat.set_shader_parameter("surface_kind",kind)
		mat.set_shader_parameter("glow_strength",glow)
		materials[color] = mat
	return materials[color] as Material

func block(at: Vector3, dimensions: Vector3, color: Color, solid: bool = true) -> void:
	if not solid:
		# Store static decorative geometry as transforms, not individual nodes.
		var cell := Vector2i(floori(at.x/32.0),floori(at.z/32.0))
		if not decoration_batches.has(cell):
			decoration_batches[cell] = {}
		var palette: Dictionary = decoration_batches[cell]
		if not palette.has(color):
			palette[color] = []
		var transforms: Array = palette[color]
		transforms.append(Transform3D(Basis.IDENTITY.scaled(dimensions),at))
		return
	# Record actual ground-level obstacles for the street network.
	if dimensions.x < 130.0 and dimensions.z < 130.0 and at.y-dimensions.y*0.5 <= 0.06 and at.y+dimensions.y*0.5 > 0.10:
		ground_obstacles.append(Rect2(Vector2(at.x-dimensions.x*0.5,at.z-dimensions.z*0.5),Vector2(dimensions.x,dimensions.z)))
	var mesh := BoxMesh.new()
	mesh.size = dimensions
	mesh.material = city_material(color)
	var obstacle := StaticBody3D.new()
	add_child(obstacle)
	obstacle.position = at
	var visual := MeshInstance3D.new()
	visual.mesh = mesh
	# Only solid architecture casts dynamic shadows; fine decoration does not.
	visual.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_ON
	obstacle.add_child(visual)
	var shape := BoxShape3D.new()
	shape.size = dimensions
	var collision := CollisionShape3D.new()
	collision.shape = shape
	obstacle.add_child(collision)

func flush_city_decorations() -> void:
	# Group by 32 m cells and palette so distant batches can be culled.
	var unit := BoxMesh.new()
	unit.size = Vector3.ONE
	for cell in decoration_batches:
		var palette: Dictionary = decoration_batches[cell]
		for color in palette:
			var transforms: Array = palette[color]
			var batch := MultiMesh.new()
			batch.transform_format = MultiMesh.TRANSFORM_3D
			batch.mesh = unit
			batch.instance_count = transforms.size()
			for i in range(transforms.size()):
				batch.set_instance_transform(i,transforms[i])
			var display := MultiMeshInstance3D.new()
			display.multimesh = batch
			display.material_override = city_material(color)
			display.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
			add_child(display)
	decoration_batches.clear()

# Cardinal wall-mounted fittings: local +Z faces out from the wall.
func wall_piece(at: Vector3, facing: float, offset: Vector3, dimensions: Vector3, color: Color) -> void:
	var rotated := Basis(Vector3.UP,facing)*offset
	var size := dimensions
	if absf(sin(facing))>0.5:
		size = Vector3(dimensions.z,dimensions.y,dimensions.x)
	block(at+rotated,size,color,false)

func city_window(at: Vector3, facing: float, width: float, height: float, tint: Color) -> void:
	# Glass is recessed behind projecting metal jambs, mullion and sill.
	# The whole six-piece frame is one shared mesh instance.
	wall_piece(at,facing,Vector3(0,0,0.032),Vector3(width*0.90,height*0.87,0.055),tint)
	var cell := Vector2i(floori(at.x/16.0),floori(at.z/16.0))
	if not window_frame_batches.has(cell):
		window_frame_batches[cell] = []
	var transforms: Array = window_frame_batches[cell]
	transforms.append(Transform3D(Basis(Vector3.UP,facing).scaled_local(Vector3(width,height,1.0)),at))

func window_frame_mesh() -> ArrayMesh:
	var unit := BoxMesh.new()
	unit.size = Vector3.ONE
	var surface := SurfaceTool.new()
	surface.begin(Mesh.PRIMITIVE_TRIANGLES)
	# Normalized in the window plane; the Z depth stays constant in metres.
	for side in [-1,1]:
		surface.append_from(unit,0,Transform3D(Basis.IDENTITY.scaled(Vector3(0.075,1.0,0.14)),Vector3(float(side)*0.4625,0,0.075)))
		surface.append_from(unit,0,Transform3D(Basis.IDENTITY.scaled(Vector3(0.85,0.075,0.14)),Vector3(0,float(side)*0.4625,0.075)))
	surface.append_from(unit,0,Transform3D(Basis.IDENTITY.scaled(Vector3(0.040,0.85,0.09)),Vector3(0,0,0.085)))
	surface.append_from(unit,0,Transform3D(Basis.IDENTITY.scaled(Vector3(1.08,0.075,0.23)),Vector3(0,-0.52,0.10)))
	return surface.commit()

func flush_window_frames() -> void:
	var mesh := window_frame_mesh()
	var frame_material := city_material(Color("#66717b"))
	for cell in window_frame_batches:
		var transforms: Array = window_frame_batches[cell]
		var batch := MultiMesh.new()
		batch.transform_format = MultiMesh.TRANSFORM_3D
		batch.mesh = mesh
		batch.instance_count = transforms.size()
		for i in range(transforms.size()):
			batch.set_instance_transform(i,transforms[i])
		var display := MultiMeshInstance3D.new()
		display.multimesh = batch
		display.material_override = frame_material
		display.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		# Only nearby fine geometry is needed; dark panes remain at distance.
		display.visibility_range_end = 65.0
		display.visibility_range_end_margin = 6.0
		add_child(display)
	window_frame_batches.clear()

# Shared faceted cylinders keep the low-poly silhouette without box-only art.
func city_pipe(a: Vector3, b: Vector3, radius: float, color: Color) -> void:
	var delta := b-a
	if delta.length_squared()<0.0001:
		return
	var at := (a+b)*0.5
	var cell := Vector2i(floori(at.x/24.0),floori(at.z/24.0))
	if not pipe_batches.has(cell):
		pipe_batches[cell] = {}
	var palette: Dictionary = pipe_batches[cell]
	if not palette.has(color):
		palette[color] = []
	var transforms: Array = palette[color]
	var rotation := Basis(Quaternion(Vector3.UP,delta.normalized()))
	transforms.append(Transform3D(rotation.scaled_local(Vector3(radius*2.0,delta.length(),radius*2.0)),at))

func flush_city_pipes() -> void:
	var mesh := CylinderMesh.new()
	mesh.top_radius = 0.5
	mesh.bottom_radius = 0.5
	mesh.height = 1.0
	mesh.radial_segments = 10
	mesh.rings = 1
	for cell in pipe_batches:
		var palette: Dictionary = pipe_batches[cell]
		for color in palette:
			var transforms: Array = palette[color]
			var batch := MultiMesh.new()
			batch.transform_format = MultiMesh.TRANSFORM_3D
			batch.mesh = mesh
			batch.instance_count = transforms.size()
			for i in range(transforms.size()):
				batch.set_instance_transform(i,transforms[i])
			var display := MultiMeshInstance3D.new()
			display.multimesh = batch
			display.material_override = city_material(color)
			display.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
			add_child(display)
	pipe_batches.clear()

func city_triangle(surface: SurfaceTool, a: Vector3, b: Vector3, c: Vector3, n: Vector3) -> void:
	# Godot uses clockwise front faces.
	surface.set_normal(n)
	surface.add_vertex(a)
	surface.set_normal(n)
	surface.add_vertex(c if (b-a).cross(c-a).dot(n)>0.0 else b)
	surface.set_normal(n)
	surface.add_vertex(b if (b-a).cross(c-a).dot(n)>0.0 else c)

func chamfered_building(at: Vector3, size: Vector3, cut: float, color: Color) -> void:
	var x: float = size.x*0.5
	var z: float = size.z*0.5
	var y: float = size.y*0.5
	var c: float = minf(cut,minf(x,z)*0.35)
	var outline: Array[Vector2] = [Vector2(-x+c,-z),Vector2(x-c,-z),Vector2(x,-z+c),Vector2(x,z-c),Vector2(x-c,z),Vector2(-x+c,z),Vector2(-x,z-c),Vector2(-x,-z+c)]
	var surface := SurfaceTool.new()
	surface.begin(Mesh.PRIMITIVE_TRIANGLES)
	for i in range(8):
		var a2: Vector2 = outline[i]
		var b2: Vector2 = outline[(i+1)%8]
		var a := Vector3(a2.x,-y,a2.y)
		var b := Vector3(b2.x,-y,b2.y)
		var aa := a+Vector3.UP*size.y
		var bb := b+Vector3.UP*size.y
		var n := Vector3(b2.y-a2.y,0,a2.x-b2.x).normalized()
		city_triangle(surface,a,b,bb,n)
		city_triangle(surface,a,bb,aa,n)
		city_triangle(surface,Vector3(0,y,0),aa,bb,Vector3.UP)
		city_triangle(surface,Vector3(0,-y,0),a,b,Vector3.DOWN)
	var mesh := surface.commit()
	mesh.surface_set_material(0,city_material(color))
	var obstacle := StaticBody3D.new()
	add_child(obstacle)
	obstacle.position = at
	var display := MeshInstance3D.new()
	display.mesh = mesh
	obstacle.add_child(display)
	var collider := CollisionShape3D.new()
	collider.shape = mesh.create_convex_shape()
	obstacle.add_child(collider)
	# Conservative rectangular road clearance; the actual collider is octagonal.
	if at.y-y<=0.06:
		ground_obstacles.append(Rect2(Vector2(at.x-x,at.z-z),Vector2(size.x,size.z)))

func city_sign(at: Vector3, facing: float, words: String, color: Color, pixels: float = 0.015) -> void:
	# Replace every floating world label with a single printed texture on
	# a real panel. Lettering, icon, border and wear are inseparable.
	var w: float = clampf(float(words.length())*30.0*pixels+0.30,0.75,4.6)
	var height: float = clampf(48.0*pixels+0.23,0.48,1.0)
	var frame := Color("#303d47")
	wall_piece(at,facing,Vector3(0,0,-0.13),Vector3(w*0.86,height*0.80,0.36),frame)
	wall_piece(at,facing,Vector3(0,0,0.025),Vector3(w,height,0.12),frame)
	var key: String = words+"|"+color.to_html(false)
	if not sign_materials.has(key):
		var mat := StandardMaterial3D.new()
		var art: Texture2D = CITY_ART.sign_texture(words,color)
		mat.albedo_texture = art
		mat.roughness = 0.88
		mat.emission_enabled = true
		mat.emission = Color.WHITE
		mat.emission_texture = art
		mat.emission_energy_multiplier = 0.27
		sign_materials[key] = mat
	var quad := QuadMesh.new()
	quad.size = Vector2(w-0.065,height-0.065)
	var display := MeshInstance3D.new()
	display.mesh = quad
	display.material_override = sign_materials[key] as Material
	display.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	display.position = at+Basis(Vector3.UP,facing)*Vector3(0,0,0.088)
	display.rotation.y = facing
	add_child(display)

func amber_city_marker(index: int) -> Color:
	return Color("#eab66c") if index%3==0 else Color("#4d7698")

func build_world() -> void:
	var floor_color := Color("#303139")
	var wall_color := Color("#4b4a48")
	var platform_color := Color("#5a6063")
	var cyan := Color("#31dacd")
	var pink := Color("#ed498b")
	block(Vector3(0,-0.5,0), Vector3(132,1,132),floor_color)
	# Two long, clearly marked walls for running along either side.
	for side in [-1,1]:
		var thickness: float = 3.5 if side == -1 else 2.8
		var x: float = float(side)*(2.725+thickness*0.5)
		block(Vector3(x,4.0,-5),Vector3(thickness,8.0,25),wall_color)
		block(Vector3(x,8.035,-5),Vector3(thickness,0.07,25),Color("#303b48"),false)
		block(Vector3(float(side)*2.78,8.079,-5),Vector3(0.08,0.018,25),cyan if side == -1 else pink,false)
		for z in [4,-2,-8,-14]:
			block(Vector3(float(side)*2.718,1.45,float(z)),Vector3(0.014,0.12,2.0),cyan if side == -1 else pink,false)
	# Front-facing climb wall with a reachable roof.
	block(Vector3(0,2.7,-20.0),Vector3(5.0,5.4,5.0),platform_color)
	block(Vector3(0,5.43,-20.0),Vector3(5.0,0.06,5.0),Color("#34404e"),false)
	block(Vector3(0,5.47,-17.57),Vector3(4.9,0.02,0.10),cyan,false)
	for h in [1.0,2.0,3.0,4.0,5.0]:
		block(Vector3(0,float(h),-17.49),Vector3(4.8,0.06,0.015),cyan,false)
	# A taller practice tower proves climbing is not capped by height.
	block(Vector3(-10,9.0,-11.5),Vector3(6.5,18.0,8.0),platform_color)
	block(Vector3(-10,18.03,-11.5),Vector3(6.5,0.06,8.0),Color("#34404e"),false)
	block(Vector3(-10,18.075,-7.57),Vector3(6.4,0.03,0.10),pink,false)
	for h in range(2,18,2):
		block(Vector3(-10,float(h),-7.49),Vector3(4.8,0.06,0.015),cyan,false)
	# A separate staircase and rooftop course.
	for i in range(5):
		var h: float = 0.65 + float(i)*0.7
		var z: float = 5.0-float(i)*4.0
		block(Vector3(9,h*0.5,z),Vector3(4,h,3.6),platform_color)
		block(Vector3(9,h+0.025,z+1.7),Vector3(4,0.05,0.15),cyan,false)
	block(Vector3(9,2.15,-16),Vector3(5,4.3,4.5),platform_color)
	block(Vector3(9,4.33,-16),Vector3(5,0.06,4.5),Color("#596f85"),false)
	# Larger solid urban blocks, with distinct heights rather than a repeating stair pattern.
	var skyline_heights: Array[float] = [22.0,34.0,18.0,28.0,39.0,24.0]
	for i in range(6):
		var x: float = -24.0+float(i)*9.0
		var h: float = skyline_heights[i]
		block(Vector3(x,h*0.5,-26.0),Vector3(7.0,h,6.0),Color("#26374d"))
		block(Vector3(x,h+0.04,-26.0),Vector3(7.0,0.08,6.0),Color("#34404e"),false)
		block(Vector3(x,h+0.09,-23.08),Vector3(2.8,0.02,0.10),amber_city_marker(i),false)
	for i in range(12):
		block(Vector3(0,0.012,12.0-float(i)*2.6),Vector3(0.12,0.024,1.3),Color("#64798d"),false)
	dress_city()
	var expansion = preload("res://city_expansion.gd").new()
	expansion.build(self)
	CITY_ROADS.build(self,ground_obstacles)
	CITY_ART.street_core(self)
	flush_city_decorations()
	flush_window_frames()
	flush_city_pipes()

func dress_city() -> void:
	var ink := Color("#111827")
	var panel := Color("#202e42")
	var steel := Color("#45556d")
	var cyan := Color("#31dacd")
	var pink := Color("#ed498b")
	var amber := Color("#eab66c")
	var blue := Color("#4d7698")
	var dim_window := Color("#192436")
	# Roadside strips, paving seams and painted warning lines.
	for side in [-1,1]:
		var sign_side: float = float(side)
		var tint: Color = cyan if side == -1 else pink
		block(Vector3(sign_side*2.20,0.010,-5.0),Vector3(0.085,0.02,24.7),tint,false)
		block(Vector3(sign_side*1.96,0.008,-5.0),Vector3(0.035,0.016,24.7),steel,false)
		for j in range(12):
			var z: float = 6.0-float(j)*2.0
			block(Vector3(sign_side*2.46,0.012,z),Vector3(0.42,0.024,0.09),amber if j%4==0 else panel,false)
		# Inner wall faces are flush with the existing collision surface.
		var face: float = sign_side*2.725
		var inward: float = -sign_side
		for j in range(5):
			var z: float = 4.5-float(j)*5.0
			block(Vector3(face+inward*0.012,3.8,z),Vector3(0.024,7.4,0.10),steel,false)
			for level in range(1,3):
				var y: float = float(level)*2.8
				block(Vector3(face+inward*0.010,y,z-2.1),Vector3(0.02,0.07,4.0),steel,false)
				for k in range(3):
					var wz: float = z-0.65-float(k)*1.28
					var lit: Color = amber if (j+k+level)%7==0 else (blue if (j*2+k+level)%3==0 else dim_window)
					city_window(Vector3(face,y+0.56,wz),inward*PI*0.5,0.95,1.12,lit)
		# Long shop signs and vertical signal strips above the alley.
		for j in range(2):
			var z: float = 2.2-float(j)*11.0
			var words: String = ("KAIRO // 24H" if j == 0 else "NIGHT MARKET") if side == -1 else ("CHROME WORKS" if j == 0 else "DATA EXCHANGE")
			city_sign(Vector3(face+inward*0.070,1.85,z),inward*PI*0.5,words,tint,0.010)
		# Thin rooftop markings; nothing changes traversal collision.
		for j in range(10):
			block(Vector3(sign_side*3.0,8.065,6.0-float(j)*2.45),Vector3(0.32,0.012,0.12),amber,false)
	# Front climbing building and tall tower: horizontal floors and window
	# bays provide optical flow and height references during vertical runs.
	for spec in [Vector4(0.0,-17.5,5.4,5.0),Vector4(-10.0,-7.5,18.0,6.5)]:
		var x: float = spec.x
		var z: float = spec.y
		var height: float = spec.z
		var width: float = spec.w
		var levels: int = int(height/2.7)
		for level in range(levels):
			var y: float = 1.15+float(level)*2.7
			for column in range(4):
				var wx: float = x-width*0.5+width*(float(column)+0.5)/4.0
				var lit: Color = blue if (level+column)%3==0 else (amber if (level*2+column)%7==0 else dim_window)
				city_window(Vector3(wx,y,z),0.0,width/4.0-0.22,1.35,lit)
			block(Vector3(x,y+0.83,z+0.036),Vector3(width-0.12,0.055,0.023),steel,false)
		block(Vector3(x,height-0.34,z+0.045),Vector3(width-0.2,0.18,0.035),pink if height>10.0 else cyan,false)
	city_sign(Vector3(0,4.62,-17.43),0.0,"SECTOR 07",cyan,0.013)
	city_sign(Vector3(-10,17.18,-7.43),0.0,"KAIRO // TOWER",pink,0.013)
	# Existing skyline blocks gain warm office windows, cold data floors
	# and simple rooftop identifiers.
	var skyline_heights: Array[float] = [22.0,34.0,18.0,28.0,39.0,24.0]
	for i in range(6):
		var x: float = -24.0+float(i)*9.0
		var height: float = skyline_heights[i]
		# Two contrasting facade modules, with a solid unlit service core.
		var core_x: float = x+(2.65 if i%2==0 else -2.65)
		block(Vector3(core_x,height*0.5,-22.984),Vector3(1.0,height-0.12,0.032),panel,false)
		for level in range(int(height/3.0)):
			var y: float = 1.5+float(level)*3.0
			var cols: int = 3 if i%2==0 else 4
			for k in range(cols):
				var wx: float = x-1.95+float(k)*1.32 if i%2==0 else x-1.35+float(k)*1.14
				var lit: Color = amber if (i+level+k)%9==0 else (blue if (level+k*2+i)%5==0 else dim_window)
				city_window(Vector3(wx,y,-23.0),0.0,1.0,1.42,lit)
			block(Vector3(x,y+1.0,-22.965),Vector3(6.8,0.08,0.022),steel,false)
		# Large, restrained service signage, rather than neon on every roof.
		if i%3==1:
			city_sign(Vector3(x,height-1.35,-22.92),0.0,"KAIRO / "+str(i+10),amber,0.018)
	# Distant silhouettes sit outside the playable floor, with no colliders.
	# They make the test district read as part of a larger city.
	var distant := Color("#111b30")
	var distant_alt := Color("#1a263c")
	for i in range(12):
		var x: float = -79.0+float(i)*14.0
		var height: float = 30.0+float((i*7)%6)*6.0
		var z: float = -78.0-float(i%3)*4.0
		block(Vector3(x,height*0.5,z),Vector3(6.7,height,5.0),distant if i%2==0 else distant_alt,false)
		block(Vector3(x,height+0.06,z),Vector3(4.4,0.12,0.12),pink if i%3==0 else blue,false)
		for level in range(3):
			block(Vector3(x,height-2.0-float(level)*2.1,z+2.51),Vector3(4.5,0.11,0.025),blue,false)
	for side in [-1,1]:
		for i in range(6):
			var x: float = float(side)*(77.0+float(i%2)*7.0)
			var z: float = -59.0+float(i)*22.0
			var height: float = 26.0+float((i*3+int(side==1))%5)*5.0+float(i%3)*4.0
			block(Vector3(x,height*0.5,z),Vector3(5.0,height,8.0),distant_alt,false)
			block(Vector3(x-float(side)*2.51,height-0.5,z),Vector3(0.04,0.15,5.0),blue,false)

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
	wall_time = 0.0
	reattach_delay = 0.0
	kick_lock = 0.0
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
	var origin := body.global_position + Vector3.UP * 0.72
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
	var id: int = hit["collider_id"]
	var normal: Vector3 = hit["normal"]
	return id == last_wall_id and normal.dot(last_wall_normal) > 0.85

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
	wall_id = hit["collider_id"]
	wall_normal = hit["normal"]
	wall_point = hit["position"]
	wall_run_dir = choose_wall_tangent(wall_normal,direction,incoming)
	last_wall_id = wall_id
	last_wall_normal = wall_normal
	if climb:
		begin_climb()
	else:
		state = MoveState.WALL_RUN
		climb_look_elapsed = CLIMB_LOOK_TIME
	air_jump_climb_ready = false
	wall_time = WALL_LIMIT
	kick_lock = 0.0
	coyote = 0.0
	body.velocity.y = CLIMB_SPEED if climb else clampf(body.velocity.y,0.2,3.0)
	if not climb:
		var travel := wall_run_dir*DASH-wall_normal*1.5
		body.velocity.x = travel.x
		body.velocity.z = travel.z

func clear_wall() -> void:
	state = MoveState.FREE
	climb_look_elapsed = CLIMB_LOOK_TIME
	mantle_look_assist = false

func try_auto_step(direction: Vector3, dt: float) -> bool:
	# Grounded movement only. The first ray rejects unobstructed travel.
	if direction.length_squared() < AUTO_STEP_INPUT*AUTO_STEP_INPUT:
		return false
	var forward := direction.normalized()
	var feet := body.global_position
	var speed: float = direction.length()*(DASH if sprint else WALK)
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
	if front.is_empty() or (is_blocked_face(front) and not air_jump_climb_ready):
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
	var best: Dictionary = {}
	var best_score: float = -INF
	for i in range(body.get_slide_collision_count()):
		var collision := body.get_slide_collision(i)
		for j in range(collision.get_collision_count()):
			var normal := collision.get_normal(j)
			if absf(normal.y) > 0.2:
				continue
			normal = Vector3(normal.x,0.0,normal.z).normalized()
			var hit := {"normal":normal,"collider_id":collision.get_collider_id(j),"position":collision.get_position(j)}
			var climb: bool = sprint and facing_wall(axis,direction,normal)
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
	if hit.is_empty():
		if wall_climb and try_mantle():
			return
		clear_wall()
		return
	var normal: Vector3 = hit["normal"]
	if int(hit["collider_id"]) != wall_id or normal.dot(wall_normal) < 0.85:
		clear_wall()
		return
	wall_point = hit["position"]
	wall_normal = normal
	if wall_climb or (sprint and facing_wall(axis,direction,wall_normal)):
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
		wall_time -= dt
		if wall_time <= 0.0:
			clear_wall()
			return
		var tangent := Vector3.UP.cross(wall_normal).normalized()
		var tangent_input: float = direction.dot(tangent)
		if absf(tangent_input) >= WALL_TANGENT_INPUT:
			wall_run_dir = tangent*signf(tangent_input)
		else:
			wall_run_dir = -tangent if wall_run_dir.dot(tangent) < 0.0 else tangent
		var travel := wall_run_dir*DASH-wall_normal*1.5
		body.velocity.x = travel.x
		body.velocity.z = travel.z
		body.velocity.y = maxf(-1.8,body.velocity.y-3.0*dt)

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
		air_jump_ready = body.is_on_floor()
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
	var tangent := direction.slide(wall_normal)
	if not wall_climb and tangent.length_squared() < 0.04:
		tangent = wall_run_dir
	var launch := tangent.normalized()*7.5+wall_normal*KICK_SIDE
	if wall_climb:
		launch = tangent.limit_length()*4.0+wall_normal*7.5
	body.velocity = Vector3(launch.x,KICK_UP,launch.z)
	clear_wall()
	kick_lock = 0.65
	reattach_delay = 0.12
	jump_buffer = 0.0
	coyote = 0.0

func perform_double_jump(direction: Vector3) -> void:
	# Replace the entire launch velocity, including previous wall-kick momentum.
	var target := Vector3.ZERO
	if direction.length_squared() > INPUT_DEADZONE*INPUT_DEADZONE:
		target = direction*(DASH if sprint else WALK)
	body.velocity = Vector3(target.x,DOUBLE_JUMP,target.z)
	air_jump_ready = false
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
	camera.rotation.x = lerpf(camera.rotation.x,0.0,1.0-exp(-12.0*dt))
	camera.position.y = lerpf(camera.position.y,0.0,1.0-exp(-12.0*dt))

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
	var wants_sprint: bool = axis.length() >= 0.93 and (not keyboard or Input.is_physical_key_pressed(KEY_SHIFT))
	# An air press is retained until the next landing, including wall
	# traversal; a ground press is a one-shot request.
	var ground_slide_press: bool = false
	if slide_requested:
		slide_requested = false
		if not slide_active:
			if not body.is_on_floor() or wall_run or mantle_active or step_active:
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
		advance_step(dt,direction,wants_sprint)
		return
	var grounded := body.is_on_floor()
	kick_lock = maxf(0.0,kick_lock-dt)
	reattach_delay = maxf(0.0,reattach_delay-dt)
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
	elif not wall_run and not (jump_buffer > 0.0 and air_jump_ready):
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
		elif not grounded and air_jump_ready:
			perform_double_jump(direction)
			launched = true
			redirected = true
		else:
			jump_buffer = maxf(0.0,jump_buffer-dt)
	if not grounded and not wall_run and not launched:
		body.velocity.y -= GRAVITY*dt
	if not wall_run and kick_lock <= 0.0 and not redirected:
		var target := direction*(DASH if sprint else WALK)
		var h := Vector2(body.velocity.x,body.velocity.z).move_toward(Vector2(target.x,target.z),(32.0 if grounded else 13.0)*dt)
		body.velocity.x = h.x
		body.velocity.z = h.y
	var incoming := body.velocity
	body.move_and_slide()
	if body.is_on_floor():
		clear_wall()
		air_jump_ready = true
		air_jump_climb_ready = false
		if slide_queued:
			begin_slide(direction,incoming,true)
	elif not wall_run:
		# Actual frontal collision on the second-jump frame may climb;
		# other faces still obey the reattachment delay.
		try_contact_wall(axis,direction,incoming)
	update_camera(dt)
