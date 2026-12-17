extends RefCounted
# Hand-authored districts built from reusable low-poly parts.
# All traversable volumes are solid; decorative pieces are batched by game.gd.
var world
const CONCRETE := Color("#777169")
const DARK := Color("#373c45")
const STEEL := Color("#66717b")
const PANEL := Color("#485968")
const BLACK := Color("#151e29")
const WARM := Color("#c6a268")
const COOL := Color("#567d99")
const CYAN := Color("#36c6bb")
const RED := Color("#c05d69")
const RUST := Color("#925f48")
const OLIVE := Color("#666d57")

func box(at: Vector3, size: Vector3, color: Color, solid: bool = false) -> void:
	world.block(at,size,color,solid)

func sign_at(at: Vector3, yaw: float, words: String, color: Color, pixels: float = 0.012) -> void:
	world.city_sign(at,yaw,words,color,pixels)

func slab(x: float, z: float, width: float, depth: float, top: float, thick: float, color: Color = CONCRETE) -> void:
	box(Vector3(x,top-thick*0.5,z),Vector3(width,thick,depth),color,true)

func building(x: float, z: float, width: float, depth: float, height: float, base: float, style: int) -> void:
	var colors: Array[Color] = [CONCRETE,DARK,OLIVE,PANEL]
	var shell: Color = colors[style%colors.size()]
	box(Vector3(x,base+height*0.5,z),Vector3(width,height,depth),shell,true)
	var front: float = z+depth*0.5
	var rear: float = z-depth*0.5
	var floors: int = int(height/3.0)
	var cols: int = maxi(2,int(width/2.15))
	for floor_index in range(floors):
		var y: float = base+1.7+float(floor_index)*3.0
		for j in range(cols):
			var wx: float = x-width*0.5+width*(float(j)+0.5)/float(cols)
			# Grouped, not random, lighting; some floors are entirely dark.
			var lit: Color = BLACK
			if (floor_index+style)%4 != 2:
				lit = WARM if (j+floor_index*3+style)%7<2 else (COOL if (j*2+floor_index+style)%5==0 else BLACK)
			world.city_window(Vector3(wx,y,front),0.0,width/float(cols)-0.35,1.45,lit)
			if (j+floor_index+style)%4==0 and style%2==0:
				air_unit(Vector3(wx,y-0.96,front+0.20))
		# Asymmetric facade ribs and broad concrete floor seams.
		box(Vector3(x,y+0.99,front+0.03),Vector3(width-0.08,0.09,0.055),STEEL)
		if floor_index%2==0:
			box(Vector3(x,y,rear-0.035),Vector3(width*0.64,0.33,0.07),COOL if floor_index%4==0 else BLACK)
		for side in [-1,1]:
			var sx: float = x+float(side)*(width*0.5+0.035)
			var count: int = maxi(2,int(depth/2.6))
			for j in range(count):
				var wz: float = z-depth*0.5+depth*(float(j)+0.5)/float(count)
				var side_lit: Color = WARM if (floor_index+j+style+int(side))%9==0 else BLACK
				world.city_window(Vector3(sx-float(side)*0.035,y,wz),float(side)*PI*0.5,depth/float(count)-0.55,1.15,side_lit)
	# Exterior utilities follow the building edge, leaving large climbable faces.
	var pipe_x: float = x-width*0.5+0.30
	box(Vector3(pipe_x,base+height*0.5,front+0.17),Vector3(0.16,height-0.15,0.16),RUST)
	for level in range(floors):
		box(Vector3(pipe_x,base+1.0+float(level)*3.0,front+0.17),Vector3(0.29,0.12,0.25),STEEL)
	box(Vector3(x,base+height+0.045,z),Vector3(width-0.12,0.09,depth-0.12),PANEL)
	# Solid rooftop machinery has genuine parkour collision.
	if width>6.0 and depth>5.0:
		hvac(Vector3(x-width*0.26,base+height,z-depth*0.20),1.0)
		box(Vector3(x+width*0.27,base+height+1.0,z+depth*0.24),Vector3(0.14,2.0,0.14),STEEL)
		box(Vector3(x+width*0.27,base+height+2.0,z+depth*0.24),Vector3(1.0,0.08,0.12),RED)

func air_unit(at: Vector3) -> void:
	box(at,Vector3(0.82,0.47,0.35),STEEL)
	box(at+Vector3(0,0,0.185),Vector3(0.63,0.32,0.025),BLACK)
	for j in range(3):
		box(at+Vector3(0,-0.10+float(j)*0.10,0.205),Vector3(0.60,0.035,0.025),PANEL)

func hvac(at: Vector3, size: float) -> void:
	box(at+Vector3(0,size*0.5,0),Vector3(1.75,size,1.10),STEEL,true)
	box(at+Vector3(0,size*0.55,0.56),Vector3(1.45,size*0.64,0.04),BLACK)
	for j in range(4):
		box(at+Vector3(0,size*0.28+float(j)*size*0.17,0.59),Vector3(1.35,0.055,0.035),PANEL)

func crate(x: float, z: float, base: float, size: Vector3, color: Color) -> void:
	box(Vector3(x,base+size.y*0.5,z),size,color,true)
	for side in [-1,1]:
		box(Vector3(x+float(side)*(size.x*0.5-0.12),base+size.y*0.5,z+size.z*0.5+0.016),Vector3(0.12,size.y*0.88,0.03),STEEL)
	box(Vector3(x,base+size.y+0.018,z),Vector3(size.x*0.90,0.036,size.z*0.88),PANEL)

func stairs_z(x: float, z: float, width: float, count: int, rise: float, tread: float, base: float, direction: float) -> void:
	# Each tread stays below the existing 0.80 m automatic-step limit.
	for i in range(count):
		var h: float = float(i+1)*rise
		var zz: float = z+direction*float(i)*tread
		box(Vector3(x,base+h*0.5,zz),Vector3(width,h,tread),CONCRETE,true)
		box(Vector3(x,base+h+0.012,zz-direction*(tread*0.5-0.05)),Vector3(width-0.10,0.024,0.08),WARM)

func bridge(x: float, z: float, width: float, depth: float, top: float) -> void:
	slab(x,z,width,depth,top,0.55,PANEL)
	# Rails remain visual only to preserve jump routes over the sides.
	for side in [-1,1]:
		var zz: float = z+float(side)*(depth*0.5-0.10)
		box(Vector3(x,top+0.86,zz),Vector3(width,0.10,0.10),STEEL)
		for i in range(maxi(2,int(width/1.7))+1):
			var xx: float = x-width*0.5+width*float(i)/float(maxi(2,int(width/1.7)))
			box(Vector3(xx,top+0.43,zz),Vector3(0.10,0.86,0.10),STEEL)
		box(Vector3(x,top-0.25,zz),Vector3(width,0.055,0.04),WARM)
	box(Vector3(x,top-0.59,z),Vector3(width*0.73,0.065,0.12),CYAN if roundi(x+z)%2==0 else Color("#a3d4e9"))

func market_stall(x: float, z: float, color: Color) -> void:
	box(Vector3(x,0.55,z),Vector3(2.5,1.1,1.0),PANEL,true)
	box(Vector3(x,0.99,z),Vector3(2.65,0.13,1.2),STEEL)
	for side in [-1,1]:
		box(Vector3(x+float(side)*1.12,1.8,z-0.34),Vector3(0.09,1.6,0.09),STEEL)
	box(Vector3(x,2.58,z-0.05),Vector3(2.8,0.14,1.6),color,true)
	for i in range(3):
		box(Vector3(x-0.8+float(i)*0.8,1.18,z),Vector3(0.45,0.28,0.38),OLIVE if i%2==0 else RUST)

func road_line(x: float, z: float, width: float, depth: float, color: Color) -> void:
	box(Vector3(x,0.013,z),Vector3(width,0.026,depth),color)

func build(target) -> void:
	world = target
	east_industry()
	west_market()
	south_housing()
	north_towers()
	central_utilities()
	dense_infill()
	urban_canyons()
	vertical_links()
	street_details()
	central_round_details()
	# Ground markings at the edge indicate the district limit.
	for side in [-1,1]:
		road_line(float(side)*64.5,0,0.18,128,WARM)
		road_line(0,float(side)*64.5,128,0.18,WARM)

func east_industry() -> void:
	# 2.4 m loading terrace: walk up from the south, jump to the north.
	slab(34,6,18,18,2.4,2.4,PANEL)
	stairs_z(33,19.375,5.0,6,0.4,0.8,0,-1)
	building(32,2,9,8,8,2.4,1)
	building(49,1,10,12,14,0,3)
	# Both endpoints join the roof levels via a 10.4 m-high service deck.
	slab(43,1,8,4,10.4,0.7,STEEL)
	bridge(40.5,2,8.0,3.2,10.4)
	crate(39,10,2.4,Vector3(2.8,1.2,3.2),RUST)
	crate(42,12,2.4,Vector3(2.0,0.75,2.0),OLIVE)
	crate(31,11,2.4,Vector3(1.1,0.6,1.2),RUST)
	# A ground-level service lane with a real slide-under barrier.
	for x in [23.5,27.5]:
		box(Vector3(float(x),1.55,19),Vector3(0.35,3.1,0.50),STEEL,true)
	box(Vector3(25.5,1.20,19),Vector3(3.7,0.35,0.6),STEEL,true)
	box(Vector3(25.5,1.41,19),Vector3(3.5,0.06,0.62),WARM)
	sign_at(Vector3(25.5,1.53,19.34),0,"LOW CLEARANCE",WARM,0.009)
	sign_at(Vector3(32,9.45,6.09),0,"NARROW / FREIGHT",WARM)
	for i in range(8):
		road_line(21,15.0-float(i)*4.0,0.10,2.1,COOL)

func west_market() -> void:
	building(-43,9,10,15,12,0,0)
	building(-28,19,8,10,6,0,2)
	building(-43,-11,12,11,18,0,2)
	# Roof-to-roof choice: low roof, intermediate platform, tall wall.
	slab(-35,18,6,5,4.0,0.65,CONCRETE)
	slab(-37,13,6,4,8.0,0.65,PANEL)
	bridge(-43,-0.5,4.0,6.0,12.0)
	market_stall(-36,24,RED)
	market_stall(-42,24,OLIVE)
	market_stall(-48,23,WARM)
	crate(-34,29,0,Vector3(1.3,0.6,1.3),RUST)
	crate(-47,18,0,Vector3(2.0,0.8,1.3),OLIVE)
	# Hanging utility lines overhead, clear of the player at ground level.
	for i in range(4):
		var zz: float = 17.5+float(i)*2.2
		box(Vector3(-35.5,4.4,zz),Vector3(10.8,0.055,0.055),BLACK)
	sign_at(Vector3(-43,3.0,16.58),0,"NIGHT MARKET / 24H",WARM,0.016)
	sign_at(Vector3(-28,4.9,24.06),0,"REPAIR / 07",CYAN)

func south_housing() -> void:
	building(-15,38,12,12,9,0,2)
	building(1,45,10,11,12,0,0)
	building(17,37,11,12,6,0,3)
	slab(1,28,14,10,1.8,1.8,PANEL)
	stairs_z(0,20.4,4,3,0.6,1.04,0,1)
	crate(-4,27,1.8,Vector3(1.2,0.55,1.3),RUST)
	crate(5,30,1.8,Vector3(2.0,0.75,1.0),OLIVE)
	slab(8.5,36.5,5.0,5.0,3.8,0.55,CONCRETE)
	bridge(-7.0,43,6.0,2.8,9.0)
	# Visible building entrances and shop awnings make ground level legible.
	for x in [-15,17]:
		var zz: float = 44.05 if x==-15 else 43.05
		box(Vector3(float(x),1.15,zz),Vector3(1.5,2.3,0.07),BLACK)
		box(Vector3(float(x),2.65,zz+0.50),Vector3(3.0,0.16,1.1),RUST)
	sign_at(Vector3(1,10.8,50.56),0,"BLOCK / 12",WARM)
	for j in range(5):
		road_line(-10+float(j)*1.1,19,0.55,3.0,STEEL)

func north_towers() -> void:
	building(-39,-45,13,13,27,0,3)
	building(-19,-46,11,12,33,0,1)
	building(2,-47,13,13,24,0,0)
	building(25,-46,12,14,42,0,3)
	slab(-9,-35,7,8,3.0,3.0,CONCRETE)
	stairs_z(-9,-27.9,3.5,5,0.6,0.9,0,-1)
	slab(15,-39,8,7,6.0,6.0,PANEL)
	slab(15,-48,7,9,12.0,0.8,PANEL)
	bridge(-9,-46,10,3.4,24.0)
	bridge(13.5,-47,10,3.4,24.0)
	bridge(-29,-45,8.0,3.4,27.0)
	sign_at(Vector3(25,40.5,-38.94),0,"KAIRO SYSTEMS",COOL,0.019)
	sign_at(Vector3(2,22.7,-40.44),0,"TRANSIT / 04",WARM,0.015)
	# Ground plaza: uneven loading pads and short obstacles.
	for i in range(3):
		crate(31.0+float(i)*2.4,-32.0,0,Vector3(1.7,0.5+float(i)*0.35,1.5),RUST if i==1 else OLIVE)

func central_utilities() -> void:
	# Existing alley walls remain uncluttered at head height for wall runs.
	for z in [5.6,-4.0,-13.8]:
		box(Vector3(-2.64,4.35,float(z)),Vector3(0.15,5.2,0.15),RUST)
		box(Vector3(-2.64,5.35,float(z)-1.2),Vector3(0.15,0.15,2.4),RUST)
		# AC units on the wall, above normal standing height.
		box(Vector3(2.56,4.9,float(z)-0.55),Vector3(0.32,0.58,1.05),STEEL)
		box(Vector3(2.39,4.9,float(z)-0.55),Vector3(0.03,0.38,0.86),BLACK)
		for j in range(3):
			box(Vector3(2.37,4.76+float(j)*0.14,float(z)-0.55),Vector3(0.02,0.045,0.80),PANEL)
	for z in [3.8,-7.0,-15.0]:
		box(Vector3(0,6.85,float(z)),Vector3(5.35,0.065,0.065),BLACK)
	hvac(Vector3(-4.6,8.0,-8.0),0.9)
	hvac(Vector3(4.15,8.0,0.0),0.9)

# Compact mixed-height blocks occupy previously empty parcels. The original
# ground routes and overhead bridges are kept clear by the precomputed layout.
func dense_infill() -> void:
	compact_block(-59.6,-59.55,8.6,8.6,24,0)
	compact_block(-46,-58.45,11.6,9.6,52,1)
	compact_block(-32.4,-59,11.6,9.6,30,2)
	compact_block(-20.6,-59.55,8.6,8.6,67,3)
	compact_block(6.6,-59,6.6,6.6,18,1)
	compact_block(18.4,-59.55,8.6,8.6,33,2)
	compact_block(32,-58.45,6.6,6.6,12,3)
	compact_block(45.6,-59,11.6,9.6,45,0)
	compact_block(57.4,-59.55,8.6,8.6,36,1)
	compact_block(-59.6,-45,8.6,12.6,12,1)
	compact_block(45.6,-44.45,10.6,11.6,15,1)
	compact_block(57.4,-45,9.6,10.6,21,2)
	compact_block(-59.6,-31.45,8.6,8.6,34,2)
	compact_block(-46,-32,8.6,8.6,12,3)
	compact_block(45.6,-32.55,8.6,8.6,49,2)
	compact_block(57.4,-31.45,11.6,9.6,12,3)
	compact_block(-59.6,-19.55,8.6,8.6,27,3)
	compact_block(32,-18.45,10.6,11.6,15,2)
	compact_block(45.6,-19,10.6,11.6,45,3)
	compact_block(57.4,-19.55,9.6,10.6,24,0)
	compact_block(-59.6,-6,8.6,12.6,36,0)
	compact_block(-20.6,-6,10.6,11.6,12,3)
	compact_block(18.4,-6,9.6,10.6,48,2)
	compact_block(-59.6,7.55,8.6,8.6,57,1)
	compact_block(-20.6,7.55,8.6,8.6,18,0)
	compact_block(18.4,7.55,8.6,8.6,27,3)
	compact_block(-59.6,34,8.6,12.6,42,3)
	compact_block(-46,33.45,10.6,11.6,15,0)
	compact_block(32,33.45,10.6,11.6,12,2)
	compact_block(45.6,34.55,10.6,11.6,48,3)
	compact_block(57.4,34,9.6,10.6,24,0)
	compact_block(-59.6,47.55,8.6,8.6,18,0)
	compact_block(-46,47,10.6,11.6,39,1)
	compact_block(-32.4,46.45,10.6,11.6,18,2)
	compact_block(32,47,10.6,11.6,15,3)
	compact_block(45.6,46.45,8.6,8.6,27,0)
	compact_block(57.4,47.55,11.6,9.6,54,1)
	compact_block(-59.6,58.45,8.6,8.6,12,1)
	compact_block(-46,59.55,8.6,8.6,33,2)
	compact_block(-32.4,59,11.6,9.6,48,3)
	compact_block(-20.6,58.45,8.6,8.6,15,0)
	compact_block(-7,59.55,8.6,8.6,60,1)
	compact_block(6.6,59,7.6,7.6,12,2)
	compact_block(18.4,58.45,10.6,11.6,39,3)
	compact_block(32,59.55,8.6,8.6,18,0)
	compact_block(45.6,59,11.6,9.6,30,1)
	compact_block(57.4,58.45,8.6,8.6,12,2)

func compact_block(x: float, z: float, width: float, depth: float, height: float, style: int) -> void:
	var lower: float = height
	var top_w: float = width
	var top_d: float = depth
	var top_x: float = x
	var top_z: float = z
	# Tall buildings acquire actual stepped volumes, not lines on a box.
	# All old mid-level bridge landings stay below the setback.
	if height>=36.0:
		lower = height-9.0
		top_w = width*(0.74 if style%2==0 else 0.82)
		top_d = depth*0.72
		top_x = x+width*(0.06 if style%2==0 else -0.05)
		top_z = z-depth*0.07
	compact_tier(x,z,width,depth,0.0,lower,style)
	if lower<height:
		compact_tier(top_x,top_z,top_w,top_d,lower,height-lower,style)
		# Raised coping on the terrace is decorative, never a hidden collider.
		box(Vector3(x,lower+0.05,z+depth*0.5-0.12),Vector3(width,0.10,0.24),STEEL)
	articulate_block(x,z,width,depth,lower,style,false)
	street_front(x,z,width,depth,style)
	curved_services(x,z,width,depth,style)
	roof_annex(top_x,top_z,top_w,top_d,height,style)
	# Vary signs and light placement rather than outlining every tower.
	var front: float = z+depth*0.5
	var key: int = absi(roundi(x*3.0+z*7.0))
	var neon: Color = [CYAN,Color("#e6b45e"),Color("#ed498b"),Color("#b991ec")][style]
	if key%3==0:
		var sx: float = x-width*0.39
		box(Vector3(sx,lower*0.56,front+0.115),Vector3(0.24,lower*0.56,0.23),DARK)
		box(Vector3(sx,lower*0.56,front+0.25),Vector3(0.07,lower*0.52,0.055),neon)
		if key%6==0:
			world.city_lighting.register_fixture(Vector3(sx,3.7,front+0.7),Vector3(0,-0.9,0.45),neon,10.0)
	if style==0 or (style==2 and key%3==0):
		var names: Array[String] = ["KAIRO / 24","NIGHT SUPPLY","UNIT 07","REPAIR / DATA"]
		sign_at(Vector3(x,3.0,front+0.25),0.0,names[key%names.size()],neon,minf(0.009,width/650.0))
		box(Vector3(x,2.55,front+0.21),Vector3(width*0.62,0.045,0.06),neon)
	elif key%4==0:
		box(Vector3(x,2.9,front+0.10),Vector3(width*0.40,0.065,0.10),Color("#a3d4e9"))

func compact_tier(x: float, z: float, width: float, depth: float, base: float, height: float, style: int) -> void:
	var shells: Array[Color] = [CONCRETE,DARK,OLIVE,PANEL]
	var key: int = absi(roundi(x*7.0+z*3.0))
	var shell: Color = shells[style]
	if style==0 and key%3==0:
		shell = Color("#90675c")
	elif style==2 and key%3==1:
		shell = Color("#897e64")
	elif style==3 and key%3==2:
		shell = Color("#5a647c")
	var bevel: float = minf(0.68,minf(width,depth)*0.12) if style==3 or base>0.0 else 0.0
	if bevel>0.0:
		world.chamfered_building(Vector3(x,base+height*0.5,z),Vector3(width,height,depth),bevel,shell)
	else:
		box(Vector3(x,base+height*0.5,z),Vector3(width,height,depth),shell,true)
	var front: float = z+depth*0.5
	var rear: float = z-depth*0.5
	var levels: int = int(height/3.0)
	var facade_width: float = width-2.0*bevel
	var columns: int = maxi(2,int(facade_width/2.4))
	var service_side: float = -1.0 if style%2==0 else 1.0
	box(Vector3(x+service_side*(width*0.5-0.53),base+height*0.5,front+0.14),Vector3(0.85,height-0.1,0.28),BLACK)
	# Strong corner piers and projecting floor plates break the flat mass.
	for side in [-1,1]:
		box(Vector3(x+float(side)*(width*0.5-0.18-bevel),base+height*0.5,front+0.10),Vector3(0.36,height,0.36),STEEL)
	for level in range(levels):
		var y: float = base+1.6+float(level)*3.0
		if level%2==0:
			box(Vector3(x,y+1.05,front+0.08),Vector3(facade_width-0.08,0.20,0.28),STEEL)
			box(Vector3(x,y+0.90,front+0.018),Vector3(facade_width-0.14,0.075,0.035),Color("#34353a"))
		for col in range(columns):
			var wx: float = x+(float(col)+0.5)*facade_width/float(columns)-facade_width*0.5
			var lit: Color = BLACK
			if (level+style)%4!=2:
				lit = WARM if (level*3+col+style)%9<2 else (COOL if (level+col*2+style)%7==0 else BLACK)
			if (level+col+style)%5==0:
				# Runoff belongs below a sill, not spread across a random wall.
				box(Vector3(wx-0.12,y-0.92,front+0.009),Vector3(0.14,0.52,0.018),Color("#53534f"))
			world.city_window(Vector3(wx,y,front),0.0,facade_width/float(columns)-0.36,1.38,lit)
			world.city_window(Vector3(wx,y,rear),PI,facade_width/float(columns)-0.40,1.28,COOL if (level+col+style)%6==0 else BLACK)
		for side in [-1,1]:
			var sx: float = x+float(side)*width*0.5
			var yaw: float = float(side)*PI*0.5
			world.city_window(Vector3(sx,y,z-depth*0.23),yaw,depth*0.29,1.28,WARM if (level+style+int(side))%7==0 else BLACK)
			world.city_window(Vector3(sx,y,z+depth*0.23),yaw,depth*0.29,1.28,COOL if (level+style)%5==0 else BLACK)
	if bevel==0.0:
		box(Vector3(x,base+height+0.04,z),Vector3(width-0.10,0.08,depth-0.10),PANEL)
	var px: float = x+service_side*(width*0.5-0.38-bevel)
	world.city_pipe(Vector3(px,base+0.12,front+0.19),Vector3(px,base+height-0.15,front+0.19),0.085,RUST)
	# Vertical luminous service strips are attached to the wall itself.
	if style==3 and key%2==0:
		box(Vector3(x,base+height*0.58,front+0.17),Vector3(0.11,height*0.56,0.10),Color("#48b8f3"))

func urban_canyons() -> void:
	# Break long sight lines with tall, offset parcels in the former gaps.
	compact_block(-9,14,7,8,21,0)
	compact_block(8,13,6,7,30,1)
	compact_block(-11,23,5,6,12,2)
	compact_block(12,21,4,5,36,3)
	compact_block(-31,-7,6,7,15,0)
	compact_block(-31,-18,5,6,45,1)
	compact_block(-30,2,4,5,21,2)
	compact_block(1,-35,6,7,36,3)
	compact_block(49,18,7,8,15,0)
	compact_block(59,19,7,8,36,1)
	compact_block(-59,20,7,8,18,2)
	compact_block(-20,20,4,5,51,3)
	compact_block(-8,49,4,5,15,0)
	compact_block(10,48,4,5,30,1)
	compact_block(40,-8,4,5,24,2)
	# Central alley: stepped upper floors sit on the OUTER edges of the
	# original roofs. The original 5.45 m clear street remains walkable.
	box(Vector3(-5.00,14.0,-9.1),Vector3(2.40,12.0,12.0),CONCRETE,true)
	box(Vector3(-5.00,18.0,2.0),Vector3(2.40,20.0,9.0),DARK,true)
	box(Vector3(4.75,16.5,-10.5),Vector3(1.50,17.0,9.5),PANEL,true)
	box(Vector3(4.75,13.5,1.6),Vector3(1.50,11.0,10.0),OLIVE,true)
	# Continuous upper facade ribs and bands facing the alley.
	for floor_index in range(6):
		var y: float = 9.5+float(floor_index)*3.0
		for z in [-0.6,2.1,4.8]:
			box(Vector3(-3.78,y,float(z)),Vector3(0.04,1.30,1.55),WARM if (floor_index+int(z))%4==0 else BLACK)
	for floor_index in range(5):
		var y: float = 9.5+float(floor_index)*3.0
		for z in [-13.5,-10.5,-7.5]:
			box(Vector3(3.98,y,float(z)),Vector3(0.04,1.3,1.7),COOL if floor_index%3==0 else BLACK)
	# Roof-to-roof decks cover portions of the street, not its entire length.
	bridge(0,4.4,5.72,2.5,8.0)
	bridge(0,-6.0,5.72,3.4,8.0)
	# Visible services hanging beneath the two elevated links.
	for zz in [4.4,-6.0]:
		box(Vector3(0,7.22,float(zz)),Vector3(5.4,0.20,0.24),RUST)
		box(Vector3(0,7.15,float(zz)+0.60),Vector3(4.7,0.08,0.11),WARM)

# Mixed-use blocks are not identical towers. Each type gets purpose-built
# silhouettes, street fittings and climbable roof extensions.
func articulate_block(x: float, z: float, w: float, d: float, h: float, style: int, roof: bool = true) -> void:
	var front: float = z+d*0.5
	var side: float = -1.0 if style%2==0 else 1.0
	if style==0:
		# Retail / mixed-use: deep shopfronts, fascia, projecting floor plates.
		box(Vector3(x,1.3,front+0.06),Vector3(w*0.65,2.5,0.12),BLACK)
		for j in range(3):
			var xx: float = x+(float(j)-1.0)*w*0.21
			box(Vector3(xx,1.25,front+0.14),Vector3(w*0.18,1.95,0.10),COOL if j==1 else PANEL)
			box(Vector3(xx,1.25,front+0.205),Vector3(0.055,1.95,0.035),STEEL)
		box(Vector3(x,2.78,front+0.24),Vector3(w*0.78,0.26,0.45),RUST)
		box(Vector3(x,2.63,front+0.27),Vector3(w*0.70,0.08,0.25),Color("#f5d7a3"))
		for y in [6.0,12.0,18.0]:
			if float(y)<h-1.0:
				box(Vector3(x,float(y)-0.12,front-0.05),Vector3(w*0.88,0.24,0.65),CONCRETE,true)
				box(Vector3(x,float(y)-0.29,front+0.18),Vector3(w*0.82,0.09,0.16),BLACK)
	elif style==1:
		# Industrial services: a vertical vent core and steel shutters.
		box(Vector3(x,1.30,front+0.07),Vector3(w*0.53,2.55,0.14),STEEL)
		for j in range(8):
			box(Vector3(x,0.25+float(j)*0.29,front+0.15),Vector3(w*0.51,0.06,0.04),PANEL)
		var core_w: float = w*0.26
		box(Vector3(x+side*(w*0.5-core_w*0.5),h*0.5,z-d*0.30),Vector3(core_w,h,d*0.24),DARK)
		for j in range(int(h/6.0)):
			box(Vector3(x+side*w*0.31,3.0+float(j)*6.0,front+0.15),Vector3(w*0.22,1.05,0.28),STEEL)
			box(Vector3(x+side*w*0.31,3.0+float(j)*6.0,front+0.31),Vector3(w*0.18,0.76,0.05),BLACK)
	elif style==2:
		# Residential: partial balconies, window AC, irregular awnings.
		for j in range(int(h/6.0)):
			var y: float = 3.0+float(j)*6.0
			var xx: float = x+side*w*0.18*(1.0 if j%2==0 else -1.0)
			box(Vector3(xx,y-0.10,front-0.03),Vector3(w*0.44,0.20,0.76),CONCRETE,true)
			box(Vector3(xx,y+0.48,front+0.32),Vector3(w*0.42,0.06,0.07),STEEL)
			for k in range(3):
				box(Vector3(xx+(float(k)-1.0)*w*0.18,y+0.24,front+0.32),Vector3(0.055,0.48,0.055),STEEL)
			air_unit(Vector3(xx-side*w*0.20,y+0.76,front+0.18))
	else:
		# Office / corporate: tall vertical ribs, recessed mechanical floors.
		for j in range(3):
			box(Vector3(x+(float(j)-1.0)*w*0.30,h*0.5,front+0.08),Vector3(0.16,h-0.10,0.16),STEEL)
		for j in range(int(h/9.0)):
			box(Vector3(x,4.5+float(j)*9.0,front+0.09),Vector3(w*0.87,0.52,0.18),DARK)
	if roof:
		roof_annex(x,z,w,d,h,style)

func roof_annex(x: float, z: float, w: float, d: float, h: float, style: int) -> void:
	var side: float = -1.0 if style%2==0 else 1.0
	# Roof volumes remain inside their supporting footprint.
	var annex_h: float = 2.2 if h<21.0 else (7.0 if h>=45.0 else 3.8)
	var annex_w: float = w*(0.49 if style==1 else 0.38)
	var annex_d: float = d*0.44
	var ax: float = x+side*w*0.19
	var az: float = z-d*0.17
	box(Vector3(ax,h+annex_h*0.5,az),Vector3(annex_w,annex_h,annex_d),PANEL if style%2==0 else CONCRETE,true)
	box(Vector3(ax,h+annex_h+0.05,az),Vector3(annex_w,0.10,annex_d),STEEL)
	box(Vector3(ax,h+annex_h*0.60,az+annex_d*0.5+0.035),Vector3(annex_w*0.71,0.58,0.07),BLACK)
	if h>=45.0:
		box(Vector3(ax,h+annex_h+1.75,az),Vector3(annex_w*0.45,3.5,annex_d*0.53),DARK,true)
		box(Vector3(ax,h+annex_h+5.0,az),Vector3(0.15,3.0,0.15),STEEL)
		box(Vector3(ax,h+annex_h+6.5,az),Vector3(0.28,0.10,0.28),Color("#eaa68a"))

func vertical_links() -> void:
	# These bridge endpoints overlap the named solid building faces.
	# Heights are the lower roof or intermediate access deck, not random.
	bridge(-53.55,-58.8,4.0,2.6,24.0)
	bridge(11.9,-59.0,4.7,2.6,18.0)
	bridge(37.55,-58.9,5.0,2.7,12.0)
	bridge(-52.8,-31.7,5.5,2.5,12.0)
	bridge(38.8,-18.7,3.5,3.0,15.0)
	bridge(-53.25,33.7,4.5,2.7,15.0)
	bridge(38.8,34.0,3.5,2.8,12.0)
	bridge(-39.2,46.7,3.5,2.8,18.0)
	bridge(-13.8,59.0,5.5,2.5,15.0)
	bridge(12.1,58.8,3.2,2.6,12.0)

func lamp(at: Vector3, aim: Vector3, tint: Color, radius: float = 12.0) -> void:
	# Visible fixtures are small; the manager activates only nearby light nodes.
	box(at+Vector3(0,0.07,0),Vector3(0.62,0.14,0.34),DARK)
	box(at+Vector3(0,-0.045,0),Vector3(0.51,0.06,0.27),tint)
	world.city_lighting.register_fixture(at+Vector3(0,-0.12,0),aim,tint,radius)

func street_details() -> void:
	var warm_light := Color("#f5d7a3")
	var cold_light := Color("#a3d4e9")
	var rose_light := Color("#eaa68a")
	# Lights mounted under alley bridges and on the visible service walls.
	lamp(Vector3(0,7.35,4.4),Vector3(0.3,-1.0,0.2),warm_light,15.0)
	lamp(Vector3(0,7.35,-6.0),Vector3(-0.3,-1.0,0.1),cold_light,15.0)
	for zz in [0.0,-12.0]:
		lamp(Vector3(-2.50,3.35,float(zz)),Vector3(0.55,-0.8,0.1),warm_light,10.0)
		lamp(Vector3(2.50,3.55,float(zz)-1.5),Vector3(-0.65,-0.75,0.1),cold_light,10.0)
	# Market fixtures and separate industrial / residential lighting.
	for xx in [-36.0,-42.0,-48.0]:
		lamp(Vector3(float(xx),2.46,24.15 if xx!=-48.0 else 23.15),Vector3(0,-1,0.2),warm_light,8.0)
	lamp(Vector3(-43,3.8,16.8),Vector3(0,-0.85,0.55),rose_light,11.0)
	lamp(Vector3(-28,3.6,24.2),Vector3(0,-0.8,0.6),cold_light,10.0)
	lamp(Vector3(32,6.3,6.35),Vector3(0,-0.8,0.55),warm_light,12.0)
	lamp(Vector3(49,4.2,7.3),Vector3(0,-0.85,0.55),cold_light,12.0)
	lamp(Vector3(25.5,2.9,19.0),Vector3(0,-1,0.3),warm_light,9.0)
	lamp(Vector3(-15,3.2,44.4),Vector3(0,-0.85,0.55),warm_light,9.0)
	lamp(Vector3(17,3.2,43.4),Vector3(0,-0.85,0.55),cold_light,9.0)
	lamp(Vector3(1,4.2,50.8),Vector3(0,-0.85,0.55),warm_light,11.0)
	lamp(Vector3(2,4.2,-40.2),Vector3(0,-0.8,0.5),cold_light,13.0)
	lamp(Vector3(25,4.4,-38.7),Vector3(0,-0.8,0.5),warm_light,13.0)
	# A few of the new bridges have underside lights and real cast shadows.
	lamp(Vector3(-52.8,11.34,-31.7),Vector3(0,-1,0.2),cold_light,18.0)
	lamp(Vector3(38.8,14.34,-18.7),Vector3(0,-1,0.2),warm_light,20.0)
	lamp(Vector3(38.8,11.34,34.0),Vector3(0,-1,0.2),cold_light,16.0)
	# Ground level details selected to leave existing travel lanes open.
	for spec in [Vector3(-43,0,19.0),Vector3(-28,0,25.7),Vector3(49,0,8.2),Vector3(-15,0,45.4),Vector3(17,0,44.4)]:
		crate(spec.x-1.4,spec.z,0,Vector3(0.7,0.72,0.8),RUST)
		box(Vector3(spec.x+1.25,0.65,spec.z),Vector3(0.62,1.30,0.55),DARK,true)
		box(Vector3(spec.x+1.25,1.1,spec.z+0.29),Vector3(0.42,0.16,0.035),Color("#a3d4e9"))

# Street-facing architecture plus thin visual-only paving; no new trip hazards.
func street_front(x: float, z: float, w: float, d: float, style: int) -> void:
	var front: float = z+d*0.5
	var edge: float = minf(w*0.86,8.0)
	var key: int = absi(roundi(x*9.0+z*5.0))
	var paving: Color = Color("#66635b") if style==0 else Color("#4d4d46")
	box(Vector3(x,0.014,front+0.47),Vector3(edge,0.028,0.90),paving)
	box(Vector3(x,0.032,front+0.89),Vector3(edge,0.034,0.12),Color("#74675c"))
	for j in range(maxi(2,int(edge/0.95))):
		var xx: float = x-edge*0.5+float(j)*0.95
		box(Vector3(xx,0.031,front+0.47),Vector3(0.025,0.014,0.80),Color("#292a30"))
	if key%2==0:
		box(Vector3(x,0.018,front+1.15),Vector3(minf(edge*0.55,2.6),0.026,0.38),Color("#242d36"))
	# Low facade plinth, service cabinet, cable trunk and vent grilles.
	box(Vector3(x,0.34,front+0.052),Vector3(w-0.12,0.68,0.12),Color("#4d4d46"))
	var sx: float = x+w*0.38
	box(Vector3(sx,1.12,front+0.15),Vector3(0.42,0.66,0.30),STEEL)
	box(Vector3(sx,1.13,front+0.31),Vector3(0.29,0.41,0.025),DARK)
	box(Vector3(sx,1.37,front+0.33),Vector3(0.065,0.065,0.035),Color("#e6b45e"))
	box(Vector3(sx,2.38,front+0.12),Vector3(0.08,2.0,0.09),RUST)
	if key%3==0:
		box(Vector3(x-w*0.30,2.14,front+0.17),Vector3(0.8,0.48,0.31),DARK)
		for j in range(4):
			box(Vector3(x-w*0.30,1.96+float(j)*0.11,front+0.34),Vector3(0.68,0.045,0.05),STEEL)
	if key%5==0:
		# Small printed service placards, not floating 3D text.
		sign_at(Vector3(x+w*0.20,1.72,front+0.055),0.0,"NO ENTRY" if style==1 else "UNIT "+str(key%90+10),Color("#e6b45e"),0.0034)

func curved_services(x: float, z: float, w: float, d: float, style: int) -> void:
	var front: float = z+d*0.5
	var key: int = absi(roundi(x*13.0+z*7.0))
	# Low-poly round ducts, elbow sections, flange collars and service tanks.
	if key%3==0:
		var px: float = x-w*0.28
		var a := Vector3(px,3.8,front+0.23)
		var b := Vector3(px,4.45,front+0.23)
		var c := Vector3(px+0.22,4.67,front+0.23)
		var dd := Vector3(px+w*0.39,4.67,front+0.23)
		world.city_pipe(a,b,0.16,STEEL)
		world.city_pipe(b,c,0.16,STEEL)
		world.city_pipe(c,dd,0.16,STEEL)
		world.city_pipe(b-Vector3.UP*0.10,b+Vector3.UP*0.10,0.21,Color("#52616d"))
		world.city_pipe(dd-Vector3.RIGHT*0.12,dd+Vector3.RIGHT*0.02,0.21,Color("#52616d"))
	if style==0:
		# Arched/rounded horizontal canopy edge, instead of a square fascia.
		var tint := Color("#e856ac") if key%2==0 else Color("#31dacd")
		world.city_pipe(Vector3(x-w*0.36,2.79,front+0.46),Vector3(x+w*0.36,2.79,front+0.46),0.12,DARK)
		world.city_pipe(Vector3(x-w*0.34,2.76,front+0.56),Vector3(x+w*0.34,2.76,front+0.56),0.035,tint)
		if key%2==0:
			world.city_lighting.register_fixture(Vector3(x,2.55,front+0.54),Vector3(0,-0.75,0.65),tint,9.0)
	elif style==1 and key%2==0:
		var px: float = x+w*0.25
		world.city_pipe(Vector3(px,0.18,front+0.40),Vector3(px,2.40,front+0.40),0.29,RUST)
		world.city_pipe(Vector3(px,0.23,front+0.40),Vector3(px,0.40,front+0.40),0.34,STEEL)
		world.city_pipe(Vector3(px,2.20,front+0.40),Vector3(px,2.37,front+0.40),0.34,STEEL)

func central_round_details() -> void:
	for side in [-1,1]:
		var x: float = float(side)*2.51
		for zz in [5.2,-4.4,-13.2]:
			var z: float = float(zz)
			world.city_pipe(Vector3(x,2.8,z),Vector3(x,4.9,z),0.095,RUST)
			world.city_pipe(Vector3(x,4.9,z),Vector3(x,5.12,z-0.25),0.095,RUST)
			world.city_pipe(Vector3(x,5.12,z-0.25),Vector3(x,5.12,z-1.6),0.095,RUST)
			world.city_pipe(Vector3(x,3.7,z),Vector3(x,3.85,z),0.14,STEEL)
		var tint := Color("#48b8f3") if side==-1 else Color("#e856ac")
		world.city_pipe(Vector3(x,2.42,3.6),Vector3(x,2.42,0.7),0.045,tint)
		world.city_pipe(Vector3(x,2.42,-10.8),Vector3(x,2.42,-7.9),0.045,tint)
		world.city_lighting.register_fixture(Vector3(x,2.38,2.1),Vector3(-float(side),-0.7,0),tint,9.0)
	# A pair of large roof exhaust stacks, curved instead of box-shaped.
	for at in [Vector3(-4.7,8.0,-1.7),Vector3(4.4,8.0,4.9)]:
		world.city_pipe(at,at+Vector3.UP*2.2,0.34,Color("#718994"))
		world.city_pipe(at+Vector3.UP*1.96,at+Vector3.UP*2.16,0.46,DARK)
