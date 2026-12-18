extends Node3D
# Figure-eight ascent. Geometry only; no images or external assets.
const SAVE_PATH: String = "user://chrome_time_attack_figure8_mixed_01.cfg"
const LAPS: int = 3
const LAP_RISE: float = 28.0
const SAMPLE_STEP: float = 3.5
const RADIUS_X: float = 36.0
const RADIUS_Z: float = 20.0
const WALL_THICK: float = 0.65
const CORNER_STEP: float = PI/5.0
const CORNER_BEVEL: float = 0.18
const ANGULAR_POINTS: Array[Vector2] = [
	Vector2(0,0),Vector2(25,-20),Vector2(44,-13),Vector2(44,13),Vector2(25,20),
	Vector2(0,0),Vector2(-25,-20),Vector2(-44,-13),Vector2(-44,13),Vector2(-25,20)
]
var route: Array[Vector3] = []
var route_t: Array[float] = []
var route_s: Array[float] = []
var gates: Array[Vector3] = []
var gate_widths: Array[float] = []
var gate_heights: Array[float] = []
var gate_names: Array[String] = []
var gate_directions: Array[Vector3] = []
var section_origin := Vector3.ZERO
var section_yaw: float = 0.0
var section_basis := Basis.IDENTITY
var game: Node3D
var next_gate: int = 0
var started_ms: int = 0
var finish_ms: int = 0
var best_ms: int = -1
var running: bool = false
var finished: bool = false
var record: bool = false
var previous_position := Vector3(0,0.1,8)
var gate_materials: Array[StandardMaterial3D] = []
var timer_label: Label
var detail_label: Label
var deck: StandardMaterial3D
var edge: StandardMaterial3D
var wall: StandardMaterial3D
var wall_surface: SurfaceTool

func material(tint: Color, glow: bool = false) -> StandardMaterial3D:
	var m := StandardMaterial3D.new()
	m.albedo_color = tint
	m.roughness = 0.86
	m.cull_mode = BaseMaterial3D.CULL_DISABLED
	if glow:
		m.emission_enabled = true
		m.emission = tint
		m.emission_energy_multiplier = 0.8
	return m

func block(at: Vector3, dims: Vector3, mat: StandardMaterial3D, solid: bool = true) -> void:
	var mesh := BoxMesh.new()
	mesh.size = dims
	var visual := MeshInstance3D.new()
	visual.mesh = mesh
	visual.material_override = mat
	visual.position = section_origin+section_basis*at
	visual.rotation.y = section_yaw
	add_child(visual)
	if solid:
		var body := StaticBody3D.new()
		body.position = section_origin+section_basis*at
		body.rotation.y = section_yaw
		add_child(body)
		var shape := BoxShape3D.new()
		shape.size = dims
		var collider := CollisionShape3D.new()
		collider.shape = shape
		body.add_child(collider)

func platform(x: float, z: float, top: float, width: float, length: float) -> void:
	block(Vector3(x,top-0.5,z),Vector3(width,1.0,length),deck)
	for side in [-1.0,1.0]:
		block(Vector3(x+float(side)*(width*0.5-0.15),top+0.008,z),Vector3(0.15,0.016,length),edge,false)

func section(at: Vector3, yaw: float) -> void:
	section_origin = at
	section_yaw = yaw
	section_basis = Basis(Vector3.UP,yaw)

func gate(at: Vector3, half_width: float, height: float, title: String) -> void:
	gates.append(section_origin+section_basis*at)
	gate_widths.append(half_width)
	gate_heights.append(height)
	gate_names.append(title)
	gate_directions.append(section_basis*Vector3.FORWARD)
	make_gate(at,half_width,height)

func make_gate(at: Vector3, half_width: float, height: float) -> void:
	var m := material(Color("#526173"),true)
	gate_materials.append(m)
	for side in [-1.0,1.0]:
		block(at+Vector3(float(side)*(half_width+0.06),height*0.5,0),Vector3(0.10,height,0.14),m,false)
	block(at+Vector3(0,height,0),Vector3(half_width*2.0+0.2,0.10,0.14),m,false)
	block(at+Vector3(0,0.013,0),Vector3(half_width*2.0,0.026,0.24),m,false)

# The tangent at t=0 points toward -Z, matching the existing spawn.
func polygon_point(t: float) -> Vector2:
	var index: int = floori(t/CORNER_STEP)
	var ratio: float = t/CORNER_STEP-float(index)
	var a: Vector2 = ANGULAR_POINTS[posmod(index,10)]
	var b: Vector2 = ANGULAR_POINTS[posmod(index+1,10)]
	return a.lerp(b,ratio)

func angular_point(t: float) -> Vector2:
	var index: int = roundi(t/CORNER_STEP)
	var vertex_t: float = float(index)*CORNER_STEP
	var local_t: float = t-vertex_t
	if absf(local_t) >= CORNER_BEVEL:
		return polygon_point(t)
	var u: float = (local_t+CORNER_BEVEL)/(2.0*CORNER_BEVEL)
	var a: Vector2 = polygon_point(vertex_t-CORNER_BEVEL)
	var b: Vector2 = ANGULAR_POINTS[posmod(index,10)]
	var d: Vector2 = polygon_point(vertex_t+CORNER_BEVEL)
	return a.lerp(b,u).lerp(b.lerp(d,u),u)

func angular_weight(t: float) -> float:
	# Lap 1 curved; lap 2 one angular lobe and one curved lobe;
	# lap 3 angular on both lobes. Blend near crossings only.
	var lap_two_in: float = smoothstep(TAU,TAU+0.42,t)
	var lap_two_out: float = 1.0-smoothstep(3.0*PI-0.42,3.0*PI,t)
	var lap_three: float = smoothstep(2.0*TAU,2.0*TAU+0.42,t)
	return maxf(lap_two_in*lap_two_out,lap_three)

func center_at(t: float) -> Vector3:
	var curved := Vector2(RADIUS_X*sin(t),-RADIUS_Z*sin(2.0*t))
	var flat: Vector2 = curved.lerp(angular_point(t),angular_weight(t))
	var p := Vector3(flat.x,LAP_RISE*t/TAU,flat.y)
	return Basis(Vector3.UP,atan2(RADIUS_X,2.0*RADIUS_Z))*p

func tangent_at(t: float) -> Vector3:
	var d := center_at(t+0.002)-center_at(t-0.002)
	d.y = 0.0
	return d.normalized()

func half_width(t: float) -> float:
	var progress: float = clampf(t/(TAU*float(LAPS)),0.0,1.0)
	# Wider recovery sectors and tighter technical corners.
	return 3.7+0.65*sin(t*2.0-0.4)+0.55*progress

func sample_route() -> void:
	route.clear()
	route_t.clear()
	route_s.clear()
	var end_t: float = TAU*float(LAPS)
	var previous: Vector3 = center_at(0.0)
	var accumulated: float = 0.0
	var last_sample: float = 0.0
	route.append(previous)
	route_t.append(0.0)
	route_s.append(0.0)
	for i in range(1,LAPS*480+1):
		var t: float = end_t*float(i)/float(LAPS*480)
		var p: Vector3 = center_at(t)
		accumulated += previous.distance_to(p)
		previous = p
		if accumulated-last_sample >= SAMPLE_STEP or i == LAPS*480:
			route.append(p)
			route_t.append(t)
			route_s.append(accumulated)
			last_sample = accumulated

# Adjacent wall segments share exact endpoints, unlike overlapping box faces.
# Each collision is a convex prism. Mesh surfaces are emitted as triangles.
func wall_prism(a: Vector3,b: Vector3,outer_a: Vector3,outer_b: Vector3,side: int) -> void:
	var bottom: float = -4.4
	var top: float = 7.4
	var vertices := PackedVector3Array([
		a+Vector3.UP*bottom,b+Vector3.UP*bottom,outer_b+Vector3.UP*bottom,outer_a+Vector3.UP*bottom,
		a+Vector3.UP*top,b+Vector3.UP*top,outer_b+Vector3.UP*top,outer_a+Vector3.UP*top
	])
	var indices: Array[int] = [0,1,5,0,5,4, 1,2,6,1,6,5, 2,3,7,2,7,6, 3,0,4,3,4,7, 4,5,6,4,6,7, 3,2,1,3,1,0]
	for i in range(0,indices.size(),3):
		wall_surface.add_vertex(vertices[indices[i]])
		wall_surface.add_vertex(vertices[indices[i+1] if side > 0 else indices[i+2]])
		wall_surface.add_vertex(vertices[indices[i+2] if side > 0 else indices[i+1]])
	var body := StaticBody3D.new()
	body.position = (a+b+outer_a+outer_b)*0.25
	body.add_to_group("course_wall")
	body.set_meta("course_side",side)
	add_child(body)
	var shape := ConvexPolygonShape3D.new()
	var local_vertices := PackedVector3Array()
	for point in vertices:
		local_vertices.append(point-body.position)
	shape.points = local_vertices
	var collider := CollisionShape3D.new()
	collider.shape = shape
	body.add_child(collider)

func create_wall_segment(i: int, side: int) -> void:
	var pa: Vector3 = route[i]
	var pb: Vector3 = route[i+1]
	var ta: float = route_t[i]
	var tb: float = route_t[i+1]
	var na: Vector3 = tangent_at(ta).cross(Vector3.UP)*float(side)
	var nb: Vector3 = tangent_at(tb).cross(Vector3.UP)*float(side)
	var wa: float = half_width(ta)
	var wb: float = half_width(tb)
	wall_prism(pa+na*wa,pb+nb*wb,pa+na*(wa+WALL_THICK),pb+nb*(wb+WALL_THICK),side)

func route_section(i: int) -> void:
	var direction: Vector3 = tangent_at(route_t[i])
	section(route[i],atan2(-direction.x,-direction.z))

func build_figure8() -> void:
	sample_route()
	# Thin walls and occasional rest decks. Long unsupported intervals
	# cannot be cleared at normal running speed with a single double jump.
	wall_surface = SurfaceTool.new()
	wall_surface.begin(Mesh.PRIMITIVE_TRIANGLES)
	wall_surface.set_material(wall)
	for i in range(route.size()-1):
		create_wall_segment(i,-1)
		create_wall_segment(i,1)
	wall_surface.generate_normals()
	var wall_mesh := MeshInstance3D.new()
	wall_mesh.mesh = wall_surface.commit()
	add_child(wall_mesh)
	wall_surface = null
	section(Vector3.ZERO,0.0)
	platform(0,5,0,7.0,16.0)
	gate(Vector3(0,0,1.5),3.1,3.0,"START")
	var next_marker: float = 20.0
	var next_deck: float = 42.0
	var last: int = route.size()-1
	for i in range(1,last):
		if route_s[i] >= next_marker:
			route_section(i)
			var lap: int = mini(LAPS,1+int(route_t[i]/TAU))
			gate(Vector3(0,-3.7,0),half_width(route_t[i])-0.08,10.5,"LAP %d / %d" % [lap,LAPS])
			next_marker += 20.0
		if route_s[i] >= next_deck:
			route_section(i)
			platform(0,0,0,half_width(route_t[i])*2.0-0.25,9.0)
			# Recovery spacing varies between laps rather than repeating.
			var interval: float = 42.0 if route_t[i] < TAU else (48.0 if route_t[i] < TAU*2.0 else 54.0)
			next_deck += interval
	route_section(last)
	platform(0,-2,0,half_width(route_t[last])*2.0-0.2,14.0)
	gate(Vector3(0,0,-3),half_width(route_t[last])-0.25,3.4,"FINISH")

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
	deck = material(Color("#465365"))
	edge = material(Color("#a6bdcf"))
	wall = material(Color("#537587"))
	build_figure8()
	var cfg := ConfigFile.new()
	if cfg.load(SAVE_PATH) == OK:
		best_ms = int(cfg.get_value("figure8_mixed_01","best_ms",-1))
	make_hud()
	reset_run()

func make_hud() -> void:
	var layer := CanvasLayer.new()
	layer.layer = 2
	add_child(layer)
	var root := Control.new()
	root.mouse_filter = Control.MOUSE_FILTER_IGNORE
	layer.add_child(root)
	root.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	timer_label = Label.new()
	timer_label.mouse_filter = Control.MOUSE_FILTER_IGNORE
	root.add_child(timer_label)
	timer_label.set_anchors_and_offsets_preset(Control.PRESET_CENTER_TOP)
	timer_label.offset_left = -150
	timer_label.offset_right = 150
	timer_label.offset_top = 8
	timer_label.offset_bottom = 42
	timer_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	timer_label.add_theme_font_size_override("font_size",26)
	timer_label.add_theme_color_override("font_color",Color("#f3fafc"))
	detail_label = Label.new()
	detail_label.mouse_filter = Control.MOUSE_FILTER_IGNORE
	root.add_child(detail_label)
	detail_label.set_anchors_and_offsets_preset(Control.PRESET_CENTER_TOP)
	detail_label.offset_left = -170
	detail_label.offset_right = 170
	detail_label.offset_top = 44
	detail_label.offset_bottom = 76
	detail_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	detail_label.add_theme_font_size_override("font_size",14)
	detail_label.add_theme_color_override("font_color",Color("#a9e8df"))

func reset_run() -> void:
	next_gate = 0
	started_ms = 0
	finish_ms = 0
	running = false
	finished = false
	record = false
	previous_position = Vector3(0,0.1,8)
	if is_instance_valid(game):
		var player := game.get("body") as CharacterBody3D
		if is_instance_valid(player):
			previous_position = player.global_position
	update_gates()
	update_hud()

func update_gates() -> void:
	for i in range(gate_materials.size()):
		var tint := Color("#5c6c7c")
		if i < next_gate:
			tint = Color("#72a68d")
		elif i == next_gate:
			tint = Color("#f0cb78") if i == gates.size()-1 else Color("#62f2d7")
		gate_materials[i].albedo_color = tint
		gate_materials[i].emission = tint

func passed_gate(from: Vector3, to: Vector3, index: int) -> bool:
	var center: Vector3 = gates[index]
	var forward: Vector3 = gate_directions[index]
	var before: float = (from-center).dot(forward)
	var after: float = (to-center).dot(forward)
	if before >= 0.0 or after < 0.0:
		return false
	var fraction: float = -before/(after-before)
	var crossing: Vector3 = from.lerp(to,fraction)
	var sideways: Vector3 = forward.cross(Vector3.UP)
	var max_height: float = 0.20 if gate_heights[index] < 1.2 else gate_heights[index]+0.05
	return absf((crossing-center).dot(sideways)) <= gate_widths[index] and crossing.y >= center.y-0.16 and crossing.y <= center.y+max_height

func _physics_process(_dt: float) -> void:
	if not is_instance_valid(game):
		return
	var player := game.get("body") as CharacterBody3D
	if not is_instance_valid(player):
		return
	var current: Vector3 = player.global_position
	# A fall onto a previous lap cannot become an unnoticed shortcut.
	if running and next_gate < gates.size():
		var lower_gate: int = maxi(0,next_gate-1)
		if current.y < gates[lower_gate].y-8.0:
			game.call("reset")
			return
	if not finished and next_gate < gates.size() and passed_gate(previous_position,current,next_gate):
		var now: int = Time.get_ticks_msec()
		if next_gate == 0:
			started_ms = now
			running = true
		elif next_gate == gates.size()-1:
			finish_ms = maxi(1,now-started_ms)
			running = false
			finished = true
			if best_ms < 0 or finish_ms < best_ms:
				best_ms = finish_ms
				record = true
				var cfg := ConfigFile.new()
				cfg.set_value("figure8_mixed_01","best_ms",best_ms)
				cfg.save(SAVE_PATH)
		next_gate += 1
		update_gates()
	previous_position = current

func time_text(ms: int) -> String:
	if ms < 0:
		return "--.---"
	return "%.3f" % (float(ms)/1000.0)

func update_hud() -> void:
	if not is_instance_valid(timer_label):
		return
	var elapsed: int = finish_ms if finished else (Time.get_ticks_msec()-started_ms if running else 0)
	timer_label.text = time_text(elapsed)+" s"
	if finished:
		detail_label.text = ("NEW BEST" if record else "FINISH")+"  |  BEST "+time_text(best_ms)+"  |  RESET TO RETRY"
	elif running:
		detail_label.text = "%d/%d  %s  %s" % [next_gate-1,gates.size()-1,gate_names[next_gate],gate_hint()]
	else:
		detail_label.text = "FIGURE 8  |  CROSS START  |  BEST "+time_text(best_ms)

func gate_hint() -> String:
	if not is_instance_valid(game) or next_gate >= gates.size():
		return ""
	var player := game.get("body") as CharacterBody3D
	if not is_instance_valid(player):
		return ""
	var delta: Vector3 = gates[next_gate]-player.global_position
	var relative: Vector3 = player.global_transform.basis.inverse()*delta
	var angle: float = rad_to_deg(atan2(relative.x,-relative.z))
	var heading: String = "AHEAD"
	if absf(angle)>140.0:
		heading = "BACK"
	elif angle>30.0:
		heading = "RIGHT"
	elif angle< -30.0:
		heading = "LEFT"
	return "%s %dm  |  UP %dm" % [heading,roundi(Vector2(delta.x,delta.z).length()),roundi(delta.y)]

func _process(_dt: float) -> void:
	update_hud()
