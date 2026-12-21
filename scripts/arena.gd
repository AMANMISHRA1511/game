extends Node3D
var rng = RandomNumberGenerator.new()
var color = Color("#ff5c23")
var sparks = []
var elapsed = 0.0
var rock_material: ShaderMaterial
var lava_material: ShaderMaterial
var rockmesh: Mesh
var blockmesh: BoxMesh
var columnmesh: CylinderMesh

func material(c: Color, metal=0.0, glow=0.0):
	var m=StandardMaterial3D.new()
	m.albedo_color=c
	m.metallic=metal
	m.roughness=.82
	if glow>0:
		m.emission_enabled=true
		m.emission=c
		m.emission_energy_multiplier=glow
	return m

func stone_shader(c: Color, tiled: bool) -> ShaderMaterial:
	var sh=Shader.new()
	sh.code="""shader_type spatial;
uniform vec4 base_color : source_color = vec4(.25,.25,.28,1.);
uniform bool tiled=false;
varying vec3 wp;
float hash(vec3 p){return fract(sin(dot(p,vec3(127.1,311.7,74.7)))*43758.5453);}
float snoise(vec3 x){vec3 i=floor(x), f=fract(x); f=f*f*(3.-2.*f);return mix(mix(mix(hash(i),hash(i+vec3(1,0,0)),f.x),mix(hash(i+vec3(0,1,0)),hash(i+vec3(1,1,0)),f.x),f.y),mix(mix(hash(i+vec3(0,0,1)),hash(i+vec3(1,0,1)),f.x),mix(hash(i+vec3(0,1,1)),hash(i+vec3(1,1,1)),f.x),f.y),f.z);}
void vertex(){wp=(MODEL_MATRIX*vec4(VERTEX,1.0)).xyz;}
void fragment(){
float n=snoise(wp*5.)*.55+snoise(wp*17.)*.3+snoise(wp*47.)*.15;
float grain=snoise(wp*88.);
vec3 col=base_color.rgb*(.48+n*1.02+grain*.20);
float veins=pow(1.-abs(sin(wp.x*6.+wp.z*5.+snoise(wp*3.)*5.)),18.);
col*=1.-veins*.31;
float vein2=pow(1.-abs(sin(wp.x*9.0-wp.z*4.0+snoise(wp*5.0)*6.0)),32.0);
col*=1.-vein2*.20;
if(tiled){
vec2 p=wp.xz*.91;
p+=vec2(snoise(wp*9.0)-.5,snoise(wp*9.3)-.5)*.032;
p.x+=mod(floor(p.y),2.)*.5;
vec2 q=abs(fract(p)-.5);
float gap=smoothstep(.465,.495,max(q.x,q.y));
float edge=smoothstep(.40,.47,max(q.x,q.y))*(1.-gap);
col*=.76+hash(vec3(floor(p),0.))*.55;
col=mix(col,col*.20,gap);
col+=edge*.008;
}
ALBEDO=col;
ROUGHNESS=.87; METALLIC=.0; SPECULAR=.26;
}
"""
	var m=ShaderMaterial.new()
	m.shader=sh
	m.set_shader_parameter("base_color",c)
	m.set_shader_parameter("tiled",tiled)
	return m

func lava_shader(c: Color) -> ShaderMaterial:
	var sh=Shader.new()
	sh.code="""shader_type spatial;
render_mode cull_disabled;
uniform vec4 hot : source_color=vec4(1.,.15,.01,1.);
varying vec3 wp;
float h(vec2 p){return fract(sin(dot(p,vec2(127.1,311.7)))*43758.5453);}
float n(vec2 x){vec2 i=floor(x),f=fract(x);f=f*f*(3.-2.*f);return mix(mix(h(i),h(i+vec2(1,0)),f.x),mix(h(i+vec2(0,1)),h(i+vec2(1,1)),f.x),f.y);}
void vertex(){wp=(MODEL_MATRIX*vec4(VERTEX,1.)).xyz;}
void fragment(){
vec2 p=vec2(wp.x,wp.z+wp.y*.65)*2.0;
p+=vec2(TIME*.13, -TIME*.35);
float field=n(p*.7)+.32*n(p*2.4)+.15*n(p*6.);
float vein=smoothstep(.16,.02,abs(field-.60));
float fissure=smoothstep(.40,.72,field);
vec3 molten=mix(hot.rgb*.4,vec3(1.,.66,.10),fissure);
ALBEDO=mix(vec3(.045,.018,.012),molten,vein*.92+fissure*.08);
EMISSION=molten*vein*(1.0+.35*sin(TIME*2.+p.y));
ROUGHNESS=.76;
}
"""
	var m=ShaderMaterial.new()
	m.shader=sh
	m.set_shader_parameter("hot",c)
	return m

func make(mesh: Mesh,p: Vector3,s: Vector3,mat: Material):
	var o=MeshInstance3D.new()
	o.mesh=mesh
	o.material_override=mat
	add_child(o)
	o.position=p
	o.scale=s
	return o
func cube(p: Vector3,s: Vector3,mat: Material):
	return make(blockmesh,p,s,mat)
func fractured_rock() -> ArrayMesh:
	var st=SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	var levels=16
	var sides=24
	var grid=[]
	for j in range(levels+1):
		var t=float(j)/levels
		var radius=sin(t*PI)*.49+.035
		for i in range(sides):
			var a=TAU*float(i)/sides
			var d=radius*(1.0+.23*sin(a*3.0+j*.72)+.15*sin(a*7.0-j*.51)+.1*cos(j*3.0+a*5.0))
			grid.append(Vector3(cos(a)*d+(t-.5)*.12,t-.5+sin(a*4.0+j)*.022,sin(a)*d))
	for j in range(levels):
		for i in range(sides):
			var next=(i+1)%sides
			var a=grid[j*sides+i]
			var b=grid[j*sides+next]
			var c=grid[(j+1)*sides+next]
			var d=grid[(j+1)*sides+i]
			for triangle in [[a,c,b],[a,d,c]]:
				var norm=(triangle[1]-triangle[0]).cross(triangle[2]-triangle[0]).normalized()
				if norm.dot((triangle[0]+triangle[1]+triangle[2])/3.0)<0:norm=-norm
				for v in triangle:
					st.set_normal((norm*.42+Vector3(v.x,v.y*.74,v.z).normalized()*.58).normalized())
					st.add_vertex(v)
	return st.commit()
func rock(p: Vector3,s: Vector3,mat: Material):
	var o=make(rockmesh,p,s,mat)
	o.rotation=Vector3(rng.randf_range(-.25,.25),rng.randf()*TAU,rng.randf_range(-.5,.5))
	return o
func col(p:Vector3,s:Vector3,mat:Material):
	return make(columnmesh,p,s,mat)

func build(index: int):
	rng.seed=2088+index
	var palettes=["#ff5722","#48c9ff","#ab56fa","#e9b66a","#9a8cfb","#6ded8b","#f0a659","#d64953","#72ffe2","#ffdb7e"]
	color=Color(palettes[index%10])
	blockmesh=BoxMesh.new()
	rockmesh=fractured_rock()
	columnmesh=CylinderMesh.new()
	columnmesh.height=1
	columnmesh.radial_segments=12
	columnmesh.top_radius=.47
	columnmesh.bottom_radius=.54
	var dark=stone_shader(Color("#21232b").lerp(color,.014),false)
	var stone=stone_shader(Color("#45464a").lerp(color,.025),false)
	var floor=stone_shader(Color("#3a3b41").lerp(color,.01),true)
	var brass=material(Color("#75624b"),.66)
	var glow=material(color,0.0,.70)
	lava_material=lava_shader(color)
	var envnode=WorldEnvironment.new()
	var env=Environment.new()
	env.background_mode=Environment.BG_COLOR
	env.background_color=Color("#171b29").lerp(color,.10)
	env.ambient_light_source=Environment.AMBIENT_SOURCE_COLOR
	env.ambient_light_color=Color("#b4c4df")
	env.ambient_light_energy=.23
	env.fog_enabled=true
	env.fog_light_color=Color("#20222c").lerp(color,.09)
	env.fog_density=.047
	env.tonemap_mode=Environment.TONE_MAPPER_FILMIC
	envnode.environment=env
	add_child(envnode)
	var key=DirectionalLight3D.new()
	key.rotation_degrees=Vector3(-48,-26,0)
	key.light_color=Color("#dfeaff")
	key.light_energy=1.06
	key.shadow_enabled=true
	add_child(key)
	var rim=DirectionalLight3D.new()
	rim.rotation_degrees=Vector3(-31,152,0)
	rim.light_color=color.lightened(.22)
	rim.light_energy=1.10
	add_child(rim)
	# Broad blue frontal bounce and low warm lava light sculpt anatomy.
	var fill=DirectionalLight3D.new()
	fill.rotation_degrees=Vector3(-17,23,0)
	fill.light_color=Color("#9bb7ec")
	fill.light_energy=.20
	add_child(fill)
	for sign in [-1,1]:
		var lava_light=OmniLight3D.new()
		lava_light.position=Vector3(sign*4.0,.48,-1.8)
		lava_light.light_color=color
		lava_light.light_energy=.37
		lava_light.omni_range=7.0
		add_child(lava_light)
	# Vast cracked basalt fighting platform, layered edges rather than a floating grid.
	cube(Vector3(0,-.48,0),Vector3(22,.92,6.2),dark)
	cube(Vector3(0,-.09,0),Vector3(18,.17,5.7),floor)
	cube(Vector3(0,-.34,2.94),Vector3(18,.18,.20),stone)
	cube(Vector3(0,-.18,2.86),Vector3(18,.055,.035),brass)
	for i in range(11):
		var x=-9+i*1.8
		cube(Vector3(x,-.35,2.94),Vector3(1.68,.31,.31),dark)
	# Circular etched fighting seal at the center.
	var ring=TorusMesh.new()
	ring.inner_radius=1.58
	ring.outer_radius=1.61
	ring.rings=36
	ring.ring_segments=8
	var seal=make(ring,Vector3(0,.008,0),Vector3(1,.25,1),dark)
	for x in [-6.0,-3.0,0.0,3.0,6.0]:
		cube(Vector3(x,-.20,-3.12),Vector3(2.70,.40,.45),stone)
		cube(Vector3(x,-.04,-3.27),Vector3(2.80,.13,.55),dark)
	# Molten fissures behind the main architecture, framed by ruined columns.
	cube(Vector3(0,-.72,-7.0),Vector3(48,.10,11),lava_material)
	for side in [-1,1]:
		rock(Vector3(side*10.6,2.1,-9),Vector3(7.3,7.7,4.3),dark)
		rock(Vector3(side*15,3.3,-13),Vector3(12.0,13,8),stone)
		var flow=cube(Vector3(side*8.9,1.4,-6.8),Vector3(1.75,4.1,.08),lava_material)
		flow.rotation.z=side*.13
	for i in range(4):
		var x=[-9.2,-5.3,5.3,9.2][i]
		var height=4.6+rng.randf_range(.1,1.4)
		cube(Vector3(x,.19,-4.75),Vector3(1.68,.45,1.43),dark)
		cube(Vector3(x,.48,-4.75),Vector3(1.34,.19,1.18),stone)
		col(Vector3(x,height/2+.55,-4.75),Vector3(.83,height,.84),stone)
		for y in [.58,1.54,height+.29,height+.52]:
			col(Vector3(x,y,-4.75),Vector3(1.04,.15,1.05),dark)
		cube(Vector3(x,height+.72,-4.75),Vector3(1.31,.24,1.28),stone)
		# inset vertical decorative metal stripe and a broken capital.
		cube(Vector3(x,height*.57,-4.26),Vector3(.17,height*.58,.055),brass)
		if i%2==0:
			var lamp=OmniLight3D.new()
			add_child(lamp)
			lamp.position=Vector3(x,.80,-3.9)
			lamp.light_color=color
			lamp.light_energy=.55
			lamp.omni_range=4.1
			var bowl=col(Vector3(x,.52,-4.0),Vector3(.47,.19,.47),brass)
			rock(Vector3(x,.69,-4.0),Vector3(.33,.19,.33),glow)
	# Dark layered crags and distant broken structures.
	for i in range(38):
		var x=rng.randf_range(-24,24)
		var z=rng.randf_range(-26,-9)
		var h=rng.randf_range(4,12)
		rock(Vector3(x,h*.23-1,z),Vector3(rng.randf_range(3,8),h,rng.randf_range(3,7)),dark if i%3 else stone)
	for i in range(26):
		rock(Vector3(rng.randf_range(-19,19),rng.randf_range(-.5,.25),rng.randf_range(-10,-3.55)),Vector3(rng.randf_range(.4,1.9),rng.randf_range(.35,1.3),rng.randf_range(.5,2)),dark)
	for side in [-1,1]:
		for j in range(7):
			var x=side*(6.3+j*.67)
			var z=-6.0-j*.65
			rock(Vector3(x,2.4+j*.14,z),Vector3(2.7,7.4+j*.4,3.4),stone if j%3==0 else dark)
		for j in range(3):
			var flow=cube(Vector3(side*(3.75+j*.40),1.2+j*.68,-6.2-j*.19),Vector3(.55+j*.20,3.9+j*.86,.10),lava_material)
			flow.rotation.z=side*.08
			var lamp=OmniLight3D.new()
			lamp.position=Vector3(side*3.6,.3+j*.9,-5.5)
			lamp.light_color=color
			lamp.omni_range=3.6
			lamp.light_energy=.65
			add_child(lamp)
	# Original ruin chain arcs suspended between the center pillars.
	var chainmat=material(Color("#514642"),.69)
	var torus=TorusMesh.new()
	torus.inner_radius=.13
	torus.outer_radius=.17
	torus.rings=12
	torus.ring_segments=8
	for i in range(22):
		var t=float(i)/21.0
		var link=make(torus,Vector3(-4.3+8.6*t,4.6-sin(t*PI)*1.1,-5.2),Vector3(1.55,1,.78),chainmat)
		link.rotation=Vector3(PI*.5 if i%2==0 else PI*.18,0,.28*(1-2*t))
	var sparkmesh=SphereMesh.new()
	sparkmesh.radial_segments=6
	sparkmesh.rings=4
	for i in range(48):
		var p=make(sparkmesh,Vector3(rng.randf_range(-10,10),rng.randf_range(.3,5),rng.randf_range(-7,-2.5)),Vector3.ONE*rng.randf_range(.025,.065),glow)
		p.cast_shadow=GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		sparks.append(p)
func _process(delta):
	elapsed+=delta
	for i in range(sparks.size()):
		var s=sparks[i]
		s.position.y+=delta*(.25+float(i%4)*.1)
		s.position.x+=sin(elapsed+i)*delta*.09
		if s.position.y>5.5:s.position.y=.15
