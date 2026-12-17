extends RefCounted
# Hand-authored districts built from reusable low-poly parts.
# All traversable volumes are solid; decorative pieces are batched by game.gd.
var world
const CONCRETE := Color("#424b54")
const DARK := Color("#25303d")
const STEEL := Color("#59646b")
const PANEL := Color("#303d47")
const BLACK := Color("#151e29")
const WARM := Color("#c6a268")
const COOL := Color("#567d99")
const CYAN := Color("#36c6bb")
const RED := Color("#c05d69")
const RUST := Color("#755446")
const OLIVE := Color("#52605b")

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
			box(Vector3(wx,y,front+0.025),Vector3(width/float(cols)-0.35,1.45,0.05),BLACK)
			box(Vector3(wx,y,front+0.060),Vector3(width/float(cols)-0.58,1.22,0.035),lit)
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
				box(Vector3(sx,y,wz),Vector3(0.07,1.15,depth/float(count)-0.55),side_lit)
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
	compact_block(-59.6,-59.55,8.6,8.6,21,0)
	compact_block(-46,-58.45,11.6,9.6,36,1)
	compact_block(-32.4,-59,11.6,9.6,30,2)
	compact_block(-20.6,-59.55,8.6,8.6,42,3)
	compact_block(6.6,-59,6.6,6.6,24,1)
	compact_block(18.4,-59.55,8.6,8.6,27,2)
	compact_block(32,-58.45,6.6,6.6,21,3)
	compact_block(45.6,-59,11.6,9.6,21,0)
	compact_block(57.4,-59.55,8.6,8.6,36,1)
	compact_block(-59.6,-45,8.6,12.6,21,1)
	compact_block(45.6,-44.45,10.6,11.6,21,1)
	compact_block(57.4,-45,9.6,10.6,21,2)
	compact_block(-59.6,-31.45,8.6,8.6,27,2)
	compact_block(-46,-32,8.6,8.6,21,3)
	compact_block(45.6,-32.55,8.6,8.6,27,2)
	compact_block(57.4,-31.45,11.6,9.6,21,3)
	compact_block(-59.6,-19.55,8.6,8.6,24,3)
	compact_block(32,-18.45,10.6,11.6,21,2)
	compact_block(45.6,-19,10.6,11.6,24,3)
	compact_block(57.4,-19.55,9.6,10.6,27,0)
	compact_block(-59.6,-6,8.6,12.6,21,0)
	compact_block(-20.6,-6,10.6,11.6,21,3)
	compact_block(18.4,-6,9.6,10.6,30,2)
	compact_block(-59.6,7.55,8.6,8.6,42,1)
	compact_block(-20.6,7.55,8.6,8.6,27,0)
	compact_block(18.4,7.55,8.6,8.6,36,3)
	compact_block(-59.6,34,8.6,12.6,36,3)
	compact_block(-46,33.45,10.6,11.6,30,0)
	compact_block(32,33.45,10.6,11.6,21,2)
	compact_block(45.6,34.55,10.6,11.6,36,3)
	compact_block(57.4,34,9.6,10.6,30,0)
	compact_block(-59.6,47.55,8.6,8.6,21,0)
	compact_block(-46,47,10.6,11.6,36,1)
	compact_block(-32.4,46.45,10.6,11.6,30,2)
	compact_block(32,47,10.6,11.6,21,3)
	compact_block(45.6,46.45,8.6,8.6,21,0)
	compact_block(57.4,47.55,11.6,9.6,36,1)
	compact_block(-59.6,58.45,8.6,8.6,21,1)
	compact_block(-46,59.55,8.6,8.6,21,2)
	compact_block(-32.4,59,11.6,9.6,36,3)
	compact_block(-20.6,58.45,8.6,8.6,30,0)
	compact_block(-7,59.55,8.6,8.6,42,1)
	compact_block(6.6,59,7.6,7.6,21,2)
	compact_block(18.4,58.45,10.6,11.6,24,3)
	compact_block(32,59.55,8.6,8.6,27,0)
	compact_block(45.6,59,11.6,9.6,21,1)
	compact_block(57.4,58.45,8.6,8.6,21,2)

func compact_block(x: float, z: float, width: float, depth: float, height: float, style: int) -> void:
	var shells: Array[Color] = [CONCRETE,DARK,OLIVE,PANEL]
	box(Vector3(x,height*0.5,z),Vector3(width,height,depth),shells[style],true)
	var front: float = z+depth*0.5
	var rear: float = z-depth*0.5
	var levels: int = int(height/3.0)
	var columns: int = maxi(2,int(width/2.4))
	# Large dark facade recesses break up the building mass.
	var service_side: float = -1.0 if style%2==0 else 1.0
	box(Vector3(x+service_side*(width*0.5-0.53),height*0.5,front+0.028),Vector3(0.85,height-0.1,0.056),BLACK)
	for level in range(levels):
		var y: float = 1.6+float(level)*3.0
		box(Vector3(x,y+1.02,front+0.035),Vector3(width-0.1,0.11,0.07),STEEL)
		for col in range(columns):
			var wx: float = x+(float(col)+0.5)*width/float(columns)-width*0.5
			var lit: Color = BLACK
			if (level+style)%4!=2:
				lit = WARM if (level*3+col+style)%9<2 else (COOL if (level+col*2+style)%7==0 else BLACK)
			box(Vector3(wx,y,front+0.05),Vector3(width/float(columns)-0.58,1.28,0.05),lit)
			box(Vector3(wx,y,rear-0.035),Vector3(width/float(columns)-0.58,1.18,0.07),COOL if (level+col+style)%6==0 else BLACK)
		for side in [-1,1]:
			var sx: float = x+float(side)*(width*0.5+0.035)
			# Sparse strips preserve facade variation without excessive detail.
			box(Vector3(sx,y,z-depth*0.23),Vector3(0.07,1.18,depth*0.29),WARM if (level+style+int(side))%7==0 else BLACK)
			box(Vector3(sx,y,z+depth*0.23),Vector3(0.07,1.18,depth*0.29),COOL if (level+style)%5==0 else BLACK)
	# A roof plant or setback volume adds height variation and jump targets.
	var roof_x: float = x+service_side*width*0.21
	box(Vector3(x,height+0.04,z),Vector3(width-0.10,0.08,depth-0.10),PANEL)
	box(Vector3(roof_x,height+0.55,z-depth*0.17),Vector3(width*0.29,1.1,depth*0.31),STEEL,true)
	box(Vector3(roof_x,height+0.55,z-depth*0.17+depth*0.155+0.02),Vector3(width*0.22,0.65,0.04),BLACK)
	box(Vector3(x-service_side*width*0.35,height+0.9,z+depth*0.27),Vector3(0.12,1.8,0.12),STEEL)
	box(Vector3(x-service_side*width*0.35,height+1.82,z+depth*0.27),Vector3(0.3,0.08,0.3),RED)
	# Utility pipes stay near the outer edge rather than blocking the street.
	var px: float = x+service_side*(width*0.5-0.38)
	box(Vector3(px,height*0.5,front+0.12),Vector3(0.13,height-0.2,0.13),RUST)
	if style%2==0:
		box(Vector3(x,1.22,front+0.05),Vector3(1.6,2.44,0.10),BLACK)
		box(Vector3(x,2.65,front+0.28),Vector3(2.5,0.16,0.60),PANEL)

func urban_canyons() -> void:
	# Break long sight lines with tall, offset parcels in the former gaps.
	compact_block(-9,14,7,8,24,0)
	compact_block(8,13,6,7,30,1)
	compact_block(-11,23,5,6,21,2)
	compact_block(12,21,4,5,27,3)
	compact_block(-31,-7,6,7,18,0)
	compact_block(-31,-18,5,6,33,1)
	compact_block(-30,2,4,5,24,2)
	compact_block(1,-35,6,7,30,3)
	compact_block(49,18,7,8,21,0)
	compact_block(59,19,7,8,27,1)
	compact_block(-59,20,7,8,18,2)
	compact_block(-20,20,4,5,33,3)
	compact_block(-8,49,4,5,24,0)
	compact_block(10,48,4,5,30,1)
	compact_block(40,-8,4,5,21,2)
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
