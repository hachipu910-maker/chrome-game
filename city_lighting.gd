extends Node3D
# A fixed pool avoids a light/shadow allocation per street fixture.
const POOL_SIZE: int = 4
const REFRESH: float = 0.20
var fixtures: Array[Dictionary] = []
var lights: Array[SpotLight3D] = []
var active_ids: Array[int] = [-1,-1,-1,-1]
var elapsed: float = REFRESH

func _ready() -> void:
	for i in range(POOL_SIZE):
		var light := SpotLight3D.new()
		light.visible = false
		light.spot_angle = 47.0
		light.spot_attenuation = 1.35
		light.light_energy = 2.1
		light.light_specular = 0.15
		light.shadow_enabled = false
		add_child(light)
		lights.append(light)

func register_fixture(at: Vector3, direction: Vector3, tint: Color, radius: float) -> void:
	fixtures.append({"position":at,"direction":direction.normalized(),"tint":tint,"radius":radius})

func _process(dt: float) -> void:
	elapsed += dt
	if elapsed < REFRESH:
		return
	elapsed = 0.0
	var camera := get_viewport().get_camera_3d()
	if camera == null:
		return
	var pos := camera.global_position
	var ranked: Array[Dictionary] = []
	for i in range(fixtures.size()):
		var f: Dictionary = fixtures[i]
		var at: Vector3 = f["position"]
		var radius: float = f["radius"]
		var distance: float = pos.distance_to(at)
		if distance < radius+14.0:
			# Slight preference for previously active fixtures prevents churn.
			var score: float = distance-(1.2 if active_ids.has(i) else 0.0)
			ranked.append({"id":i,"score":score})
	ranked.sort_custom(func(a: Dictionary,b: Dictionary) -> bool: return float(a["score"]) < float(b["score"]))
	# Only slot zero can cast a shadow. Avoid resetting its shadow atlas
	# allocation every refresh when the same fixture remains nearest.
	for slot in range(POOL_SIZE):
		var light := lights[slot]
		if slot >= ranked.size():
			light.shadow_enabled = false
			light.visible = false
			active_ids[slot] = -1
			continue
		var id: int = int(ranked[slot]["id"])
		var f: Dictionary = fixtures[id]
		var at: Vector3 = f["position"]
		var direction: Vector3 = f["direction"]
		var radius: float = f["radius"]
		if active_ids[slot] != id:
			light.shadow_enabled = false
			light.global_position = at
			var up := Vector3.FORWARD if absf(direction.dot(Vector3.UP)) > 0.95 else Vector3.UP
			light.look_at(at+direction,up)
			light.light_color = f["tint"]
			light.spot_range = radius
			active_ids[slot] = id
		light.visible = true
		# Real geometry shadow only for the closest relevant spotlight.
		var should_shadow: bool = slot==0 and pos.distance_to(at)<radius+5.0
		if light.shadow_enabled != should_shadow:
			light.shadow_enabled = should_shadow
