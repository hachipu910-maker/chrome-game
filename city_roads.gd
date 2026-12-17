extends RefCounted
# Road surface raster derived from actual ground collider footprints.
# No collision changes, no external dependencies, no pathfinding per frame.
const SIZE: int = 132
const HALF: float = 66.0

static func index_of(p: Vector2i) -> int:
	return p.y*SIZE+p.x

static func world_pos(p: Vector2i) -> Vector2:
	return Vector2(float(p.x)+0.5-HALF,float(p.y)+0.5-HALF)

static func point_id(p: Vector2) -> Vector2i:
	return Vector2i(clampi(floori(p.x+HALF),0,SIZE-1),clampi(floori(p.y+HALF),0,SIZE-1))

static func mask_for(obstacles: Array[Rect2], margin: float) -> PackedByteArray:
	var mask := PackedByteArray()
	mask.resize(SIZE*SIZE)
	for raw in obstacles:
		var rect: Rect2 = raw.grow(margin)
		var a: Vector2i = point_id(rect.position)
		var b: Vector2i = point_id(rect.end)
		for z in range(a.y,b.y+1):
			for x in range(a.x,b.x+1):
				var id := Vector2i(x,z)
				if rect.has_point(world_pos(id)):
					mask[index_of(id)] = 1
	return mask

static func nearest_open(grid: AStarGrid2D, at: Vector2) -> Vector2i:
	var start: Vector2i = point_id(at)
	var best := Vector2i(-1,-1)
	var distance: float = INF
	for z in range(maxi(1,start.y-10),mini(SIZE-1,start.y+11)):
		for x in range(maxi(1,start.x-10),mini(SIZE-1,start.x+11)):
			var p := Vector2i(x,z)
			if grid.is_point_solid(p):
				continue
			var score: float = Vector2(p-start).length_squared()
			if score<distance:
				best = p
				distance = score
	return best

static func paint_path(path: Array[Vector2i], road: PackedByteArray, blocked: PackedByteArray, radius: int) -> void:
	for p in path:
		for dz in range(-radius,radius+1):
			for dx in range(-radius,radius+1):
				if dx*dx+dz*dz>radius*radius+1:
					continue
				var q := p+Vector2i(dx,dz)
				if q.x<1 or q.y<1 or q.x>=SIZE-1 or q.y>=SIZE-1:
					continue
				var idx: int = index_of(q)
				if blocked[idx]==0:
					road[idx] = 1

static func build(world, obstacles: Array[Rect2]) -> void:
	var blocked: PackedByteArray = mask_for(obstacles,0.45)
	var center_blocked: PackedByteArray = mask_for(obstacles,0.95)
	var road := PackedByteArray()
	road.resize(SIZE*SIZE)
	var grid := AStarGrid2D.new()
	grid.region = Rect2i(0,0,SIZE,SIZE)
	grid.diagonal_mode = AStarGrid2D.DIAGONAL_MODE_ONLY_IF_NO_OBSTACLES
	grid.update()
	for z in range(SIZE):
		for x in range(SIZE):
			if center_blocked[z*SIZE+x]!=0 or x==0 or z==0 or x==SIZE-1 or z==SIZE-1:
				grid.set_point_solid(Vector2i(x,z))
	var anchors: Array[Vector2] = [Vector2(0,10),Vector2(-18,15),Vector2(-41,25),Vector2(-50,-22),Vector2(-12,-33),Vector2(20,-36),Vector2(43,-25),Vector2(24,19),Vector2(38,25),Vector2(0,35),Vector2(-25,44),Vector2(25,51)]
	var ids: Array[Vector2i] = []
	for at in anchors:
		ids.append(nearest_open(grid,at))
	var links: Array[Vector2i] = [Vector2i(0,1),Vector2i(1,2),Vector2i(2,3),Vector2i(3,4),Vector2i(4,5),Vector2i(5,6),Vector2i(6,8),Vector2i(8,7),Vector2i(7,0),Vector2i(0,9),Vector2i(9,10),Vector2i(10,2),Vector2i(9,11),Vector2i(11,8),Vector2i(1,4)]
	var paths: Array = []
	for link in links:
		var a: Vector2i = ids[link.x]
		var b: Vector2i = ids[link.y]
		if a.x<0 or b.x<0:
			continue
		var path: Array[Vector2i] = grid.get_id_path(a,b)
		if path.is_empty():
			continue
		paint_path(path,road,blocked,2)
		paths.append(path)
	# Merge cells into row strips: no coplanar overlapping asphalt surfaces.
	# Existing small road repairs and drain geometry stay above this road layer.
	var asphalt := Color("#202832")
	var curb := Color("#66717b")
	for z in range(1,SIZE-1):
		var x: int = 1
		while x<SIZE-1:
			if road[z*SIZE+x]==0:
				x+=1
				continue
			var start: int = x
			while x<SIZE-1 and road[z*SIZE+x]!=0:
				x+=1
			var count: int = x-start
			world.block(Vector3(float(start)+float(count)*0.5-HALF,0.004,float(z)+0.5-HALF),Vector3(float(count),0.008,1.0),asphalt,false)
			# Boundary edges are separate marks, never placed on solid buildings.
			for edge in [start,x-1]:
				var q := Vector2i(int(edge),z)
				var outside_x: int = q.x-1 if int(edge)==start else q.x+1
				if blocked[z*SIZE+outside_x]==0 and road[z*SIZE+outside_x]==0:
					var at: Vector2 = world_pos(q)
					var shift: float = -0.44 if int(edge)==start else 0.44
					world.block(Vector3(at.x+shift,0.012,at.y),Vector3(0.10,0.009,1.0),curb,false)
	var marked: Dictionary = {}
	for path in paths:
		for i in range(2,path.size()-2,5):
			var q: Vector2i = path[i]
			if marked.has(q):
				continue
			var before: Vector2i = path[i]-path[i-1]
			var after: Vector2i = path[i+1]-path[i]
			if before!=after or absi(before.x)+absi(before.y)!=1:
				continue
			# Only mark a center line where there is road on both sides.
			var normal := Vector2i(-before.y,before.x)
			if road[index_of(q+normal)]==0 or road[index_of(q-normal)]==0:
				continue
			var at: Vector2 = world_pos(q)
			var dim := Vector3(0.11,0.009,0.72) if before.x==0 else Vector3(0.72,0.009,0.11)
			world.block(Vector3(at.x,0.018,at.y),dim,Color("#a59b75"),false)
			marked[q] = true
	print("City road links built: ",paths.size(),"/",links.size())
