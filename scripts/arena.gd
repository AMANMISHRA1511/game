extends Node3D
var rng = RandomNumberGenerator.new()
var color = Color("#ff5c23")
var accents = []
var sparks = []
var elapsed = 0.0

func material(c: Color, metal=0.0, glow=0.0):
	var m = StandardMaterial3D.new()
	m.albedo_color=c
	m.metallic=metal
	m.roughness=.76
	if glow>0:
		m.emission_enabled=true
		m.emission=c
		m.emission_energy_multiplier=glow
	return m

func make(mesh: Mesh, p: Vector3, s: Vector3, mat: Material):
	var o = MeshInstance3D.new()
	o.mesh=mesh
	o.material_override=mat
	add_child(o)
	o.position=p
	o.scale=s
	return o

func cube(p: Vector3, s: Vector3, mat: Material):
	return make(BoxMesh.new(),p,s,mat)

func rock(p: Vector3, s: Vector3, mat: Material):
	var mesh=SphereMesh.new()
	mesh.radial_segments=7
	mesh.rings=4
	var o=make(mesh,p,s,mat)
	o.rotation=Vector3(rng.randf()*2,rng.randf()*6,rng.randf()*2)
	return o

func build(index: int):
	rng.seed=2088+index
	var palettes=["#ff5c23","#48c9ff","#e54cff","#e9b66a","#9a8cfb","#6ded8b","#f0a659","#d64953","#72ffe2","#ffdb7e"]
	color=Color(palettes[index%10])
	var dark=material(Color("#252b37").lerp(color,.09))
	var stone=material(Color("#474651").lerp(color,.10),.12)
	var lighter=material(Color("#686571").lerp(color,.18),.24)
	var glow=material(color,.05,2.5)
	var sky = WorldEnvironment.new()
	var env = Environment.new()
	env.background_mode=Environment.BG_COLOR
	env.background_color=Color("#101423").lerp(color,.12)
	env.ambient_light_source=Environment.AMBIENT_SOURCE_COLOR
	env.ambient_light_color=Color("#b8d3ef")
	env.ambient_light_energy=.65
	env.fog_enabled=true
	env.fog_light_color=Color("#181d32").lerp(color,.22)
	env.fog_density=.022
	env.tonemap_mode=Environment.TONE_MAPPER_FILMIC
	sky.environment=env
	add_child(sky)
	var sun=DirectionalLight3D.new()
	sun.rotation_degrees=Vector3(-42,-31,0)
	sun.light_color=Color("#ffdfba")
	sun.light_energy=1.65
	sun.shadow_enabled=true
	add_child(sun)
	var rim=DirectionalLight3D.new()
	rim.rotation_degrees=Vector3(-20,148,0)
	rim.light_color=color.lightened(.27)
	rim.light_energy=1.2
	add_child(rim)
	cube(Vector3(0,-.34,0),Vector3(15,.65,5.2),dark)
	cube(Vector3(0,-.09,0),Vector3(14.8,.17,4.9),stone)
	for x in range(-7,8):
		for z in range(-2,3):
			var tile=cube(Vector3(x*.98,.005,z*.94),Vector3(.955,.05,.915),material(Color("#353943").lightened(rng.randf_range(0,.10)).lerp(color,.06),.10))
			tile.rotation.y=rng.randf_range(-.015,.015)
	for side in [-1,1]:
		cube(Vector3(0,-.02,side*2.30),Vector3(14.9,.1,.13),glow)
		cube(Vector3(side*7.30,-.02,0),Vector3(.12,.1,4.65),glow)
	for i in range(18):
		var x=rng.randf_range(-20,20)
		var z=rng.randf_range(-22,-6)
		var h=rng.randf_range(3,12)
		rock(Vector3(x,h*.24-1,z),Vector3(rng.randf_range(4,8),h,rng.randf_range(3,6)),dark)
	for i in range(8):
		var x=-13+i*3.7
		var h=4.3+rng.randf()*2
		cube(Vector3(x,.18,-4.1),Vector3(1.35,.6,1.3),lighter)
		var pillar=cube(Vector3(x,h/2,-4.1),Vector3(.76,h,.8),stone)
		pillar.rotation.z=rng.randf_range(-.035,.035)
		cube(Vector3(x,h-.1,-4.1),Vector3(1.24,.31,1.18),lighter)
		cube(Vector3(x,h*.63,-3.67),Vector3(.12,h*.58,.09),glow)
		if i%2==0:
			var lamp=OmniLight3D.new()
			add_child(lamp)
			lamp.position=Vector3(x,1.2,-3.25)
			lamp.light_color=color
			lamp.light_energy=1.7
			lamp.omni_range=4.5
	cube(Vector3(0,-.62,-7),Vector3(46,.15,9),glow)
	for i in range(35):
		rock(Vector3(rng.randf_range(-21,21),rng.randf_range(-.4,.3),rng.randf_range(-10,-3)),Vector3(rng.randf_range(.4,2.3),rng.randf_range(.35,1.5),rng.randf_range(.5,2.4)),dark)
	for i in range(32):
		var p=make(SphereMesh.new(),Vector3(rng.randf_range(-10,10),rng.randf_range(.3,5),rng.randf_range(-5,-1)),Vector3.ONE*rng.randf_range(.025,.065),glow)
		sparks.append(p)

func _process(delta):
	elapsed += delta
	for i in range(sparks.size()):
		var s=sparks[i]
		s.position.y += delta*(.20+float(i%4)*.1)
		s.position.x += sin(elapsed+i)*delta*.07
		if s.position.y>5.5: s.position.y=.1
