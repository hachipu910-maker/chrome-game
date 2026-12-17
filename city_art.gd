extends RefCounted
# Original lightweight raster art. No network access or third-party assets.
const GLYPHS = {
	"A":[14,17,17,31,17,17,17],"B":[30,17,17,30,17,17,30],"C":[14,17,16,16,16,17,14],
	"D":[30,17,17,17,17,17,30],"E":[31,16,16,30,16,16,31],"F":[31,16,16,30,16,16,16],
	"G":[14,17,16,23,17,17,15],"H":[17,17,17,31,17,17,17],"I":[31,4,4,4,4,4,31],
	"J":[7,2,2,2,18,18,12],"K":[17,18,20,24,20,18,17],"L":[16,16,16,16,16,16,31],
	"M":[17,27,21,21,17,17,17],"N":[17,25,21,19,17,17,17],"O":[14,17,17,17,17,17,14],
	"P":[30,17,17,30,16,16,16],"Q":[14,17,17,17,21,18,13],"R":[30,17,17,30,20,18,17],
	"S":[15,16,16,14,1,1,30],"T":[31,4,4,4,4,4,4],"U":[17,17,17,17,17,17,14],
	"V":[17,17,17,17,17,10,4],"W":[17,17,17,21,21,21,10],"X":[17,17,10,4,10,17,17],
	"Y":[17,17,10,4,4,4,4],"Z":[31,1,2,4,8,16,31],
	"0":[14,17,19,21,25,17,14],"1":[4,12,4,4,4,4,14],"2":[14,17,1,2,4,8,31],
	"3":[30,1,1,14,1,1,30],"4":[2,6,10,18,31,2,2],"5":[31,16,16,30,1,1,30],
	"6":[14,16,16,30,17,17,14],"7":[31,1,2,4,8,8,8],"8":[14,17,17,14,17,17,14],
	"9":[14,17,17,15,1,1,14],"/":[1,1,2,4,8,16,16],"-":[0,0,0,31,0,0,0]
}

static func night_panorama() -> Texture2D:
	# Sample clouds on a sphere, not a flat plane; longitude wraps seamlessly.
	var image := Image.create(512,256,false,Image.FORMAT_RGB8)
	var clouds := FastNoiseLite.new()
	clouds.seed = 7182
	clouds.frequency = 0.76
	clouds.fractal_octaves = 3
	var zenith := Color("#111a2a")
	var horizon := Color("#494052")
	var cloud_tint := Color("#5a4b55")
	for y in range(256):
		var latitude: float = PI*(0.5-(float(y)+0.5)/256.0)
		var elevation: float = sin(latitude)
		var ring: float = cos(latitude)
		for x in range(512):
			var azimuth: float = TAU*(float(x)+0.5)/512.0
			var ray := Vector3(cos(azimuth)*ring,elevation,sin(azimuth)*ring)
			var upper: float = maxf(elevation,0.0)
			var color: Color = horizon.lerp(zenith,smoothstep(0.0,0.85,upper))
			var glow: float = pow(maxf(0.0,0.5+0.5*cos(azimuth+0.7)),3.0)*exp(-upper*5.0)
			color = color.lerp(Color("#71515a"),glow*0.38)
			var low: float = clouds.get_noise_3d(ray.x*5.0,ray.y*12.0,ray.z*5.0)
			var detail: float = clouds.get_noise_3d(ray.x*15.0+11.0,ray.y*20.0,ray.z*15.0)
			var cover: float = smoothstep(-0.12,0.42,low+detail*0.24)*smoothstep(0.01,0.12,upper)
			color = color.lerp(cloud_tint.lerp(Color("#283044"),upper),cover*0.67)
			if elevation<0.0:
				color = color.lerp(Color("#292937"),smoothstep(0.0,0.48,-elevation))
			image.set_pixel(x,y,color)
	return ImageTexture.create_from_image(image)

static func text_pixels(image: Image, words: String, at: Vector2i, scale_px: int, ink: Color) -> void:
	var x: int = at.x
	for i in range(words.length()):
		var ch: String = words.substr(i,1)
		if GLYPHS.has(ch):
			var rows: Array = GLYPHS[ch]
			for y in range(7):
				for col in range(5):
					if int(rows[y]) & (1 << (4-col)):
						image.fill_rect(Rect2i(x+col*scale_px,at.y+y*scale_px,scale_px,scale_px),ink)
		x += 6*scale_px

static func sign_texture(words: String, accent: Color) -> Texture2D:
	var image := Image.create(256,64,false,Image.FORMAT_RGB8)
	var key: int = absi(words.hash())
	var background: Color = Color("#24303b")
	if key%3==0:
		background = Color("#423238")
	elif key%3==1:
		background = Color("#454238")
	image.fill(background)
	var ink: Color = accent.lerp(Color("#e7d8bc"),0.27)
	image.fill_rect(Rect2i(0,0,256,4),accent.darkened(0.35))
	image.fill_rect(Rect2i(0,60,256,4),Color("#14191f"))
	image.fill_rect(Rect2i(5,9,28,45),accent.darkened(0.24))
	# Graphic icon and serial bars, all on the same printed surface.
	for j in range(4):
		image.fill_rect(Rect2i(9+j*5,16+j*3,4,22-j*4),background)
	var scale_px: int = maxi(1,mini(5,int(210.0/float(maxi(1,words.length())*6))))
	text_pixels(image,words.to_upper(),Vector2i(40,30-int(7*scale_px*0.5)),scale_px,ink)
	for j in range(7):
		image.fill_rect(Rect2i(40+j*4,52,2+(j%2),3),ink.darkened(0.27))
	var rng := RandomNumberGenerator.new()
	rng.seed = key
	for j in range(75):
		var px: int = rng.randi_range(2,252)
		var py: int = rng.randi_range(4,59)
		image.set_pixel(px,py,image.get_pixel(px,py).lerp(background,0.38))
	image.generate_mipmaps()
	return ImageTexture.create_from_image(image)

static func ground_box(world, x: float, z: float, width: float, depth: float, color: Color, layer: float = 0.020) -> void:
	world.block(Vector3(x,layer,z),Vector3(width,0.012,depth),color,false)

static func street_core(world) -> void:
	# The first-person street gets a deliberate surface hierarchy.
	var pavement := Color("#57534c")
	var curb := Color("#74675c")
	var repair := Color("#3c383c")
	var damp := Color("#242d36")
	var dark := Color("#292a30")
	var worn_paint := Color("#a59b75")
	for side in [-1,1]:
		var x: float = float(side)
		ground_box(world,x*2.36,-5.0,0.60,24.5,pavement)
		ground_box(world,x*2.05,-5.0,0.09,24.5,curb,0.037)
		for j in range(12):
			var z: float = 6.0-float(j)*2.0
			ground_box(world,x*2.36,z,0.58,0.035,dark,0.032)
		for z in [5.6,-1.7,-11.8]:
			ground_box(world,x*1.83,float(z),0.36,0.78,dark,0.031)
			for j in range(5):
				ground_box(world,x*1.83,float(z)-0.27+float(j)*0.135,0.28,0.035,curb,0.042)
	for spec in [Vector4(-0.75,2.8,1.3,2.4),Vector4(0.85,-4.0,1.6,1.1),Vector4(-0.8,-13.1,1.6,2.1),Vector4(5.5,12.0,1.5,3.1),Vector4(-8.0,9.0,2.2,2.7),Vector4(22.0,22.0,2.4,1.8),Vector4(-38.0,27.0,2.4,1.7)]:
		ground_box(world,spec.x,spec.y,spec.z,spec.w,repair)
		ground_box(world,spec.x+0.18,spec.y-0.10,spec.z*0.68,spec.w*0.55,damp,0.036)
	for z in [10.4,11.1,11.8]:
		ground_box(world,0,float(z),2.7,0.15,worn_paint,0.042)
	# Actual round, low-poly manhole covers; no invisible collision.
	var disk := CylinderMesh.new()
	disk.top_radius = 0.33
	disk.bottom_radius = 0.33
	disk.height = 0.025
	disk.radial_segments = 12
	for at in [Vector3(-0.85,0.026,6.5),Vector3(0.93,0.026,-9.0),Vector3(-7.0,0.026,12.0),Vector3(22.0,0.026,18.0),Vector3(-39.0,0.026,27.0)]:
		var cover := MeshInstance3D.new()
		cover.mesh = disk
		cover.material_override = world.city_material(Color("#66717b"))
		cover.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		cover.position = at
		world.add_child(cover)
		for j in range(3):
			ground_box(world,at.x,at.z+(float(j)-1.0)*0.13,0.35,0.032,dark,0.046)
