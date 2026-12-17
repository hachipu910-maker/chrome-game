extends Node3D
# Time attack prototype: no external assets, no changes to player movement.
const SAVE_PATH: String = "user://chrome_time_attack_circuit_01.cfg"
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

func material(tint: Color, glow: bool = false) -> StandardMaterial3D:
	var m := StandardMaterial3D.new()
	m.albedo_color = tint
	m.roughness = 0.86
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

# A tall lateral wall with a wide overhead cap prevents an easy roof shortcut.
# The floor remains open for the full gap. The player can approach from either
# deck and leave the wall with a kick or slide-button detach.
func wall_gap(x: float, y: float, takeoff_z: float, landing_z: float) -> void:
	var center_z: float = (takeoff_z+landing_z)*0.5
	var length: float = takeoff_z-landing_z
	var bottom: float = y-10.0
	var ceiling: float = y+7.4
	block(Vector3(x,(bottom+ceiling)*0.5,center_z),Vector3(0.65,ceiling-bottom,length-5.0),wall)
	# The cap extends well beyond both faces; its near edge is above jump reach.
	block(Vector3(0,ceiling+0.22,center_z),Vector3(18,0.44,length+4.0),deck)
	var inner: float = x-signf(x)*0.35
	block(Vector3(inner,y+1.15,center_z),Vector3(0.035,0.13,length-5.5),edge,false)

func slide_tunnel(x: float, z: float, y: float, width: float) -> void:
	block(Vector3(x,y+2.64,z),Vector3(width,3.0,4.2),wall)
	block(Vector3(x,y+1.20,z+2.11),Vector3(width,0.12,0.10),edge,false)

func climb_tower(x: float, z: float, top: float, width: float, length: float) -> void:
	block(Vector3(x,top*0.5,z),Vector3(width,top,length),wall)
	block(Vector3(x,top+0.014,z),Vector3(width-0.4,0.028,length-0.4),edge,false)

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
	# CIRCUIT 01: four connected sectors, three turns, different movement rhythms.
	# A: acceleration, hurdle choices, mandatory wall gap, high exit.
	section(Vector3.ZERO,0.0)
	platform(0,-8,0,10,40)
	gate(Vector3(0,0,4),3.2,4.5,"START")
	block(Vector3(0,0.32,-7),Vector3(6,0.64,1.1),wall)
	block(Vector3(1.7,0.85,-16),Vector3(4.5,1.7,1.1),wall)
	gate(Vector3(0,0,-22),3.5,2.6,"HURDLES")
	wall_gap(-4.8,0,-28,-54)
	platform(0,-60,0,10,12)
	gate(Vector3(0,0,-60),4.0,3.2,"WALL EXIT")
	# A genuine 6 m ascent; landing on the front face is intentional.
	climb_tower(0,-79,6.0,8,12)
	gate(Vector3(0,6,-79),3.2,2.6,"HIGH DECK")
	platform(0,-96,6,12,22)
	gate(Vector3(0,6,-94),4.4,2.6,"TURN RIGHT")
	# B: 90-degree turn, tunnel, alternate routes, long descending jump.
	section(Vector3(0,0,-100),-PI*0.5)
	platform(0,-14,6,6,26)
	slide_tunnel(0,-14,6,6)
	gate(Vector3(0,6,-14),2.3,1.08,"SLIDE")
	# Direct line: a narrow center island. Safer line: three wider offset pads.
	# Both reconverge before the next gate, so either route is valid.
	platform(0,-41,6,2.2,4.0)
	platform(5.2,-31,6,4.0,7.0)
	platform(7.8,-43,6,4.0,8.0)
	platform(5.0,-52,6,4.0,7.0)
	platform(0,-62,6,10,14)
	gate(Vector3(0,6,-63),4.0,2.8,"ROUTES REJOIN")
	platform(-3,-82,2,6,12)
	gate(Vector3(-3,2,-82),2.4,3.5,"LONG DROP")
	platform(0,-101,2,12,20)
	gate(Vector3(0,2,-101),4.4,2.8,"TURN RIGHT")
	# C: another turn, stacked towers, then a descending zigzag.
	section(Vector3(105,0,-100),PI)
	platform(0,-14,2,7,26)
	climb_tower(0,-39,8.0,7.5,12)
	gate(Vector3(0,8,-39),2.8,2.8,"TOWER ONE")
	climb_tower(2,-56,13.0,7.5,12)
	gate(Vector3(2,13,-56),2.8,2.8,"TOWER TWO")
	platform(-4,-72,10,4.5,8)
	gate(Vector3(-4,10,-72),1.8,3.2,"DIAGONAL DROP")
	platform(4,-85,8,4.5,8)
	gate(Vector3(4,8,-85),1.8,3.2,"REVERSE JUMP")
	platform(0,-105,7,12,20)
	gate(Vector3(0,7,-105),4.5,3.2,"TURN LEFT")
	# D: 90-degree turn, opposite wall gap, descent and a speed finish.
	section(Vector3(105,0,8),-PI*0.5)
	platform(0,-13,7,10,24)
	wall_gap(4.8,7,-25,-51)
	platform(0,-58,7,10,14)
	gate(Vector3(0,7,-58),4.0,3.0,"WALL EXIT")
	platform(2,-78,4,6,12)
	gate(Vector3(2,4,-78),2.5,3.5,"DROP")
	platform(0,-96,4,10,24)
	# Pick a fast central vault or the longer outside line.
	block(Vector3(0,5.15,-96),Vector3(4.2,2.3,4.0),wall)
	gate(Vector3(0,4,-105),4.0,3.0,"VAULT OR BYPASS")
	platform(-2,-120,4,3.0,6)
	gate(Vector3(-2,4,-120),1.1,2.6,"PRECISION")
	platform(0,-147,0,8,30)
	slide_tunnel(0,-143,0,8)
	gate(Vector3(0,0,-143),3.0,1.08,"FINAL SLIDE")
	block(Vector3(2.6,0.4,-151),Vector3(2.8,0.8,1.4),wall)
	gate(Vector3(0,0,-157),3.0,3.0,"FINISH")
	var cfg := ConfigFile.new()
	if cfg.load(SAVE_PATH) == OK:
		best_ms = int(cfg.get_value("circuit_01","best_ms",-1))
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
				cfg.set_value("circuit_01","best_ms",best_ms)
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
		detail_label.text = "CIRCUIT 01  |  CROSS START  |  BEST "+time_text(best_ms)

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
	return "%s %dm" % [heading,roundi(Vector2(delta.x,delta.z).length())]

func _process(_dt: float) -> void:
	update_hud()
