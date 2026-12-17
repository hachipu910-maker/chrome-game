extends Node3D
# Time attack prototype: no external assets, no changes to player movement.
const GATES: Array[Vector3] = [
	Vector3(0,0,4), Vector3(-2,2.6,-20), Vector3(-1.5,2.6,-44),
	Vector3(4,3.4,-56), Vector3(0,3.4,-70), Vector3(0,9.4,-90),
	Vector3(3,9.4,-105), Vector3(-3,11.5,-120)
]
const GATE_WIDTHS: Array[float] = [3.2,1.6,1.65,1.25,1.8,1.7,1.1,1.7]
const GATE_HEIGHTS: Array[float] = [4.5,2.6,2.6,2.5,1.08,2.6,2.4,2.6]
const GATE_NAMES: Array[String] = ["START","DOUBLE JUMP","WALL RUN","SIDE JUMP","SLIDE","WALL CLIMB","PRECISION JUMP","FINISH"]
const SAVE_PATH: String = "user://chrome_time_attack_hard_01.cfg"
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
	visual.position = at
	add_child(visual)
	if solid:
		var body := StaticBody3D.new()
		body.position = at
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

func make_gate(at: Vector3, half_width: float, height: float) -> void:
	var m := material(Color("#526173"),true)
	gate_materials.append(m)
	for side in [-1.0,1.0]:
		block(at+Vector3(float(side)*(half_width+0.06),height*0.5,0),Vector3(0.10,height,0.14),m,false)
	block(at+Vector3(0,height,0),Vector3(half_width*2.0+0.2,0.10,0.14),m,false)
	block(at+Vector3(0,0.013,0),Vector3(half_width*2.0,0.026,0.24),m,false)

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
	# HARD 01: six linked technical obstacles, no intermediate respawn.
	# Start ends at z=-6. First landing begins at z=-16 and is 2.6 m higher.
	platform(0,3,0,10,18)
	platform(-2,-20,2.6,5.5,8)
	# 16 m void from z=-24 to -40. Wall overlaps both decks and can be kicked off.
	platform(-1.5,-44,2.6,5.0,8)
	block(Vector3(-4.65,3.7,-32),Vector3(0.55,6.0,20),wall)
	block(Vector3(-4.35,3.8,-32),Vector3(0.04,0.13,18.5),edge,false)
	# Offset narrow landing; requires a directional change.
	platform(4,-56,3.4,3.5,5)
	# Slide gate is inside a 1.14 m high tunnel across the full deck.
	platform(0,-70,3.4,6.0,15)
	block(Vector3(0,6.04,-70),Vector3(6.0,3.0,4.2),wall)
	block(Vector3(0,4.60,-67.89),Vector3(6.0,0.12,0.10),edge,false)
	# Six-metre climb: thick collider has a real roof for the mantle probes.
	block(Vector3(0,4.7,-90),Vector3(6.5,9.4,14.0),wall)
	block(Vector3(0,9.414,-90),Vector3(6.1,0.028,13.6),edge,false)
	# Precision landing, then diagonal raised final jump.
	platform(3,-105,9.4,3.0,6)
	platform(-3,-120,11.5,4.5,8)
	for i in range(GATES.size()):
		make_gate(GATES[i],GATE_WIDTHS[i],GATE_HEIGHTS[i])
	var cfg := ConfigFile.new()
	if cfg.load(SAVE_PATH) == OK:
		best_ms = int(cfg.get_value("course_01","best_ms",-1))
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
			tint = Color("#f0cb78") if i == GATES.size()-1 else Color("#62f2d7")
		gate_materials[i].albedo_color = tint
		gate_materials[i].emission = tint

func passed_gate(from: Vector3, to: Vector3, index: int) -> bool:
	var gate: Vector3 = GATES[index]
	if from.z <= gate.z or to.z > gate.z:
		return false
	var fraction: float = (from.z-gate.z)/(from.z-to.z)
	var crossing: Vector3 = from.lerp(to,fraction)
	var max_height: float = 0.20 if index == 4 else GATE_HEIGHTS[index]+0.05
	return absf(crossing.x-gate.x) <= GATE_WIDTHS[index] and crossing.y >= gate.y-0.16 and crossing.y <= gate.y+max_height

func _physics_process(_dt: float) -> void:
	if not is_instance_valid(game):
		return
	var player := game.get("body") as CharacterBody3D
	if not is_instance_valid(player):
		return
	var current: Vector3 = player.global_position
	if not finished and next_gate < GATES.size() and passed_gate(previous_position,current,next_gate):
		var now: int = Time.get_ticks_msec()
		if next_gate == 0:
			started_ms = now
			running = true
		elif next_gate == GATES.size()-1:
			finish_ms = maxi(1,now-started_ms)
			running = false
			finished = true
			if best_ms < 0 or finish_ms < best_ms:
				best_ms = finish_ms
				record = true
				var cfg := ConfigFile.new()
				cfg.set_value("course_01","best_ms",best_ms)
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
		detail_label.text = "%d/%d  %s  |  BEST %s" % [next_gate-1,GATES.size()-1,GATE_NAMES[next_gate],time_text(best_ms)]
	else:
		detail_label.text = "HARD 01  |  CROSS START  |  BEST "+time_text(best_ms)

func _process(_dt: float) -> void:
	update_hud()
