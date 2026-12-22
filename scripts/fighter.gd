extends Node3D

var data: Dictionary
var max_hp = 100.0
var hp = 100.0
var power = 0.0
var attack_boost = 1.0
var defense_boost = 1.0
var smash_boost = 1.0
var speed_boost = 1.0
var facing = 1.0
var blocking = false
var guard=100.0
var guard_age=0.0
var guard_lock=0.0
var last_defense=""
var stun_duration=.2
var buffered_attack=""
var buffer_time=0.0
var death_time=0.0
const Motion=preload("res://scripts/motion.gd")
var motion
var attack = ""
var attack_time = 0.0
var duration = 0.0
var hit_done = false
var stun = 0.0
var combo = 0
var combo_timer = 0.0
var jumping = 0.0
var walk = 0.0
var clock = 0.0
var rig: Node3D
var torso: Node3D
var head: Node3D
var arms: Array = []
var elbows: Array = []
var legs: Array = []
var knees: Array = []
var aura: MeshInstance3D
var accent: StandardMaterial3D
var armor: StandardMaterial3D
var steel: StandardMaterial3D
var skin: StandardMaterial3D
var fabric: StandardMaterial3D
var imported_skeleton: Skeleton3D
var imported_model: Node3D
var bone_map={}
var arm_bones=[]
var elbow_bones=[]
var leg_bones=[]
var knee_bones=[]
var hand_bones=[]
var foot_bones=[]
var spine_bones=[]
var head_bone=-1
var energy_mats:Array[ShaderMaterial]=[]
const CHAMPION_SHADER=preload("res://assets/shaders/champion.gdshader")
const HAIR_SHADER=preload("res://assets/shaders/hair.gdshader")

func mat(c: Color, metal: float = 0.0, emit: float = 0.0) -> StandardMaterial3D:
	var m = StandardMaterial3D.new()
	m.albedo_color = c
	m.metallic = metal
	m.roughness = 0.48 if metal > 0 else 0.82
	m.cull_mode=BaseMaterial3D.CULL_DISABLED
	if emit > 0:
		m.emission_enabled = true
		m.emission = c
		m.emission_energy_multiplier = emit
	return m

func pivot(parent: Node3D, p: Vector3) -> Node3D:
	var n = Node3D.new()
	parent.add_child(n)
	n.position = p
	return n

func geo(parent: Node3D, mesh: Mesh, p: Vector3, s: Vector3, m: Material) -> MeshInstance3D:
	var g = MeshInstance3D.new()
	g.mesh = mesh
	g.material_override = m
	parent.add_child(g)
	g.position = p
	g.scale = s
	return g

func orb(parent, p: Vector3, s: Vector3, m: Material) -> MeshInstance3D:
	var mesh = SphereMesh.new()
	mesh.radial_segments = 24
	mesh.rings = 14
	return geo(parent, mesh, p, s, m)

func box(parent, p: Vector3, s: Vector3, m: Material) -> MeshInstance3D:
	return geo(parent, BoxMesh.new(), p, s, m)

func spike(parent, p: Vector3, s: Vector3, m: Material, angle: Vector3) -> MeshInstance3D:
	var cone = CylinderMesh.new()
	cone.top_radius = 0.0
	cone.bottom_radius = 0.5
	cone.height = 1.0
	cone.radial_segments = 8
	var g = geo(parent, cone, p, s, m)
	g.rotation = angle
	return g


# Contoured, smoothly shaded armor and anatomical meshes. Each profile ring is
# [height, half-width, half-depth, depth offset]; the joint hierarchy stays live.
func loft(parent: Node3D, points: Array, m: Material, pos=Vector3.ZERO, sides=24) -> MeshInstance3D:
	var st=SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	for j in range(points.size()-1):
		for i in range(sides):
			var a=TAU*float(i)/sides
			var b=TAU*float(i+1)/sides
			for q in [[j,a],[j+1,b],[j+1,a],[j,a],[j,b],[j+1,b]]:
				var k=int(q[0])
				var ang=float(q[1])
				var r=points[k]
				var pre=points[maxi(0,k-1)]
				var post=points[mini(points.size()-1,k+1)]
				var dy=maxf(.001,post[0]-pre[0])
				var n=Vector3(cos(ang)/maxf(.015,r[1]),-(cos(ang)*cos(ang)*(post[1]-pre[1])/maxf(.015,r[1])+sin(ang)*sin(ang)*(post[2]-pre[2])/maxf(.015,r[2]))/dy,sin(ang)/maxf(.015,r[2])).normalized()
				st.set_normal(n)
				st.set_uv(Vector2(ang/TAU,float(k)/maxi(1,points.size()-1)))
				st.add_vertex(Vector3(cos(ang)*r[1],r[0],sin(ang)*r[2]+r[3]))
	return geo(parent,st.commit(),pos,Vector3.ONE,m)

func plate(parent: Node3D,p: Vector3, w: float,h: float,depth: float, m: Material, angle=0.0) -> MeshInstance3D:
	var g=loft(parent,[[-h*.5,.008,.01,0],[-h*.44,w*.33,depth*.34,0],[-h*.28,w*.48,depth*.50,0],[h*.27,w*.50,depth*.5,0],[h*.43,w*.34,depth*.36,0],[h*.5,.008,.01,0]],m,p,12)
	g.rotation.z=angle
	return g

func band(parent: Node3D,p: Vector3, w: float, d: float, h: float, m: Material):
	return loft(parent,[[-h*.5,w*.46,d*.46,0],[-h*.32,w*.50,d*.50,0],[h*.32,w*.50,d*.50,0],[h*.5,w*.46,d*.46,0]],m,p,20)

func build(d: Dictionary, upgrades: Array, enemy_scale: float = 1.0):
	data = d
	max_hp = (100.0 + upgrades[1] * 12.0 + d.tier * 5.0) * enemy_scale
	hp = max_hp
	attack_boost = (1.0 + upgrades[0] * 0.10 + d.tier * 0.035) * sqrt(enemy_scale)
	defense_boost = 1.0 + upgrades[2] * 0.09
	smash_boost = 1.0 + upgrades[4] * 0.13
	speed_boost = 1.0 + upgrades[3] * 0.045
	if rig != null: rig.queue_free()
	imported_skeleton=null
	imported_model=null
	energy_mats.clear()
	arm_bones.clear();elbow_bones.clear();leg_bones.clear();knee_bones.clear();hand_bones.clear();foot_bones.clear();spine_bones.clear()
	head_bone=-1
	arms.clear()
	elbows.clear()
	legs.clear()
	knees.clear()
	rig = pivot(self, Vector3.ZERO)
	var c = Color(d.color)
	accent = mat(c.lightened(.17), .16, .60)
	armor = mat(Color("#222933").lerp(c,.24), .67)
	steel = mat(Color("#8f9aa6").lerp(c,.08) if d.element==0 else Color("#a99171").lerp(c,.08), .79)
	skin = mat(Color(d.skin).darkened(.10), .0)
	fabric = mat(Color("#171b22").lerp(c,.035), .0)
	var leather=mat(Color("#2b2526"),.05)
	var hairmat = mat(Color(d.hair).darkened(.10), .12)
	var darkmetal=mat(Color("#171c22"),.65)
	torso = pivot(rig,Vector3(0,1.10,0))
	# Athletic pelvis and tapered, muscular thorax.
	loft(torso,[[-.08,.24,.14,0],[.02,.34,.21,0],[.19,.35,.23,0],[.30,.30,.19,0],[.42,.30,.18,0],[.60,.40,.21,0],[.77,.49,.23,-.01],[.92,.51,.19,-.02],[1.01,.33,.17,0],[1.06,.17,.13,0]],fabric)
	loft(torso,[[.24,.26,.17,0],[.36,.28,.18,.01],[.52,.33,.22,.02],[.65,.41,.24,.01],[.79,.49,.23,.01],[.89,.46,.19,0],[.99,.27,.13,0]],armor)
	for side in [-1,1]:
		# Sculpted slant-cut breastplate and overlapping abdominal defenses.
		plate(torso,Vector3(side*.232,.77,.196),.49,.40,.18,steel,side*-.28)
		plate(torso,Vector3(side*.230,.76,.250),.42,.34,.13,armor,side*-.28)
		for i in range(4):
			var y=.59-i*.115
			plate(torso,Vector3(side*(.14+i*.005),y,.182),.30,.135,.13,darkmetal,side*.12)
			plate(torso,Vector3(side*.15,y+.014,.24),.20,.085,.045,steel,side*.12)
		plate(torso,Vector3(side*.35,.46,.06),.16,.47,.20,armor,side*.13)
		plate(torso,Vector3(side*.395,.44,.12),.035,.36,.055,accent,side*.15)
		plate(torso,Vector3(side*.39,.86,-.07),.32,.14,.24,steel,side*-.27)
		# Leather hip tassets, stacked armor sections.
		for i in range(3):
			plate(torso,Vector3(side*.31,.07-i*.12,.135),.31,.18,.15,armor,side*.12)
			plate(torso,Vector3(side*.31,.07-i*.12+.043,.216),.245,.03,.04,steel,side*.12)
		# Lower coat back panels.
		plate(torso,Vector3(side*.22,-.25,-.17),.32,.73,.09,fabric,side*.17)
	band(torso,Vector3(0,.13,0),.72,.50,.13,leather)
	plate(torso,Vector3(0,.13,.27),.22,.19,.09,steel)
	plate(torso,Vector3(0,.13,.324),.095,.13,.03,accent)
	loft(torso,[[.95,.15,.135,0],[1.06,.14,.13,0],[1.14,.12,.105,0]],skin)
	band(torso,Vector3(0,1.03,0),.33,.31,.10,armor)
	# A fitted angular combat mask and small human-scale cranium.
	head=pivot(torso,Vector3(0,1.11,0))
	loft(head,[[.00,.06,.08,.026],[.04,.107,.116,.028],[.12,.16,.145,.015],[.21,.185,.159,0],[.31,.189,.164,-.014],[.39,.166,.15,-.021],[.45,.108,.10,-.021],[.48,.012,.016,-.024]],skin,Vector3.ZERO,32)
	# Closed lower-face armored respirator and cheek guards.
	loft(head,[[.02,.09,.115,.035],[.065,.138,.145,.04],[.14,.175,.151,.025],[.21,.179,.147,.012],[.235,.135,.102,.009]],darkmetal)
	for side in [-1,1]:
		plate(head,Vector3(side*.115,.105,.171),.13,.18,.067,armor,side*.28)
		plate(head,Vector3(side*.135,.115,.202),.024,.12,.036,steel,side*.24)
		# Recessed narrow eye / visor aperture, with metal brow above.
		plate(head,Vector3(side*.087,.263,.145),.15,.073,.053,darkmetal,side*-.18)
		plate(head,Vector3(side*.087,.265,.177),.122,.028,.022,accent,side*-.18)
		plate(head,Vector3(side*.09,.305,.163),.165,.051,.044,steel,side*-.20)
		plate(head,Vector3(side*.181,.234,-.008),.063,.17,.12,armor,side*.04)
	# Sculpted helmet/hair crest: swept layers rather than identical spikes.
	loft(head,[[.27,.19,.165,-.025],[.34,.195,.18,-.03],[.43,.179,.17,-.045],[.49,.135,.134,-.06],[.53,.065,.08,-.07],[.55,.009,.014,-.08]],hairmat,Vector3.ZERO,28)
	for i in range(5):
		var x=(i-2)*.063
		var h=.15+.03*float((i+d.id)%3)
		var lock=loft(head,[[0,.046,.06,0],[.09,.046,.045,-.04],[h,.021,.03,-.09],[h+.045,.003,.004,-.12]],hairmat,Vector3(x,.43,-.035),12)
		lock.rotation.z=(i-2)*-.12
	plate(head,Vector3(0,.36,.151),.082,.20,.042,armor)
	if d.tier>=2:
		for side in [-1,1]:
			var horn=loft(head,[[0,.052,.054,0],[.15,.041,.039,-.02],[.28,.005,.005,-.06]],steel,Vector3(side*.15,.38,-.03),12)
			horn.rotation.z=side*-.21
	for side in [-1,1]:
		var arm=pivot(torso,Vector3(side*.47,.88,0))
		arms.append(arm)
		# Contoured deltoid and biceps/triceps.
		loft(arm,[[-.56,.111,.105,0],[-.48,.12,.13,0],[-.32,.168,.16,.018],[-.17,.185,.165,0],[-.065,.185,.16,-.003],[.07,.112,.101,0],[.11,.016,.024,0]],skin)
		loft(arm,[[-.23,.172,.165,.0],[-.14,.229,.205,-.01],[.015,.247,.218,-.008],[.10,.171,.16,-.01],[.13,.038,.04,-.015]],armor)
		for i in range(3):
			plate(arm,Vector3(side*.08,-.045-i*.077,.181),.32-i*.018,.105,.10,steel,side*.12)
		plate(arm,Vector3(side*.19,-.06,.105),.065,.19,.065,accent,side*.15)
		band(arm,Vector3(0,-.48,0),.26,.25,.07,leather)
		var elbow=pivot(arm,Vector3(0,-.54,0))
		elbows.append(elbow)
		loft(elbow,[[-.43,.079,.081,0],[-.35,.105,.102,0],[-.22,.137,.134,0],[-.07,.145,.135,0],[.03,.102,.104,0]],skin)
		loft(elbow,[[-.37,.10,.106,0],[-.27,.153,.143,0],[-.12,.17,.158,-.01],[-.045,.128,.125,0]],armor)
		plate(elbow,Vector3(0,-.19,.148),.24,.31,.105,steel)
		plate(elbow,Vector3(0,-.19,.215),.085,.245,.034,accent)
		band(elbow,Vector3(0,-.37,0),.24,.24,.070,leather)
		loft(elbow,[[-.53,.087,.097,.025],[-.49,.119,.125,.025],[-.42,.121,.115,.016],[-.38,.084,.09,0]],fabric)
		for i in range(4):
			plate(elbow,Vector3(-.078+i*.050,-.47,.125),.046,.10,.036,steel)
		# Strong tapered leg silhouette with articulated kneeguards.
		var leg=pivot(rig,Vector3(side*.205,1.17,0))
		legs.append(leg)
		loft(leg,[[-.59,.12,.12,.0],[-.50,.142,.14,0],[-.34,.182,.182,.01],[-.15,.213,.195,0],[.015,.18,.18,0],[.08,.13,.14,0]],fabric)
		plate(leg,Vector3(0,-.26,.166),.34,.48,.12,armor)
		plate(leg,Vector3(0,-.255,.23),.275,.35,.062,steel)
		plate(leg,Vector3(0,-.265,.274),.045,.23,.022,accent)
		var knee=pivot(leg,Vector3(0,-.56,0))
		knees.append(knee)
		loft(knee,[[-.52,.10,.11,-.02],[-.41,.122,.125,-.015],[-.29,.158,.158,-.01],[-.14,.15,.145,0],[.005,.124,.12,0]],armor)
		plate(knee,Vector3(0,.015,.13),.29,.23,.12,steel)
		plate(knee,Vector3(0,-.29,.135),.24,.41,.13,steel)
		plate(knee,Vector3(0,-.30,.208),.14,.31,.064,armor)
		plate(knee,Vector3(0,-.25,.249),.041,.25,.028,accent)
		loft(knee,[[-.64,.152,.255,.12],[-.60,.164,.26,.12],[-.53,.145,.248,.10],[-.48,.113,.13,.02],[-.44,.108,.115,0]],fabric)
		plate(knee,Vector3(0,-.575,.285),.24,.115,.12,steel)

	# Replace the fallback articulated armor with a real skinned GLB if available.
	load_hero_asset(d.id)

func find_bone(tokens:Array, side:String="") -> int:
	if imported_skeleton==null:return -1
	for i in range(imported_skeleton.get_bone_count()):
		var name=imported_skeleton.get_bone_name(i).to_lower().replace(" ","").replace("_","").replace(":","")
		if side!="" and not name.contains(side):continue
		for token in tokens:
			if name.ends_with(token):return i
	return -1

func model_bounds(n:Node3D) -> AABB:
	var valid=false
	var bounds=AABB()
	for m in n.find_children("*","MeshInstance3D",true,false):
		var transform=n.global_transform.affine_inverse()*m.global_transform
		var aabb=transform*m.get_aabb()
		if valid:bounds=bounds.merge(aabb)
		else:bounds=aabb;valid=true
	return bounds

func load_hero_asset(id: int):
	var path="res://assets/characters/hero_%d.glb"%id
	if not ResourceLoader.exists(path):path="res://assets/characters/hero_%d.glb"%(id%6)
	if not ResourceLoader.exists(path):return
	var scene=load(path)
	if not scene is PackedScene:return
	var instance=scene.instantiate()
	if not instance is Node3D:instance.queue_free();return
	rig.add_child(instance)
	var list=instance.find_children("*","Skeleton3D",true,false)
	if list.is_empty():instance.queue_free();return
	imported_skeleton=list[0]
	imported_model=instance
	for player in imported_model.find_children("*","AnimationPlayer",true,false):player.stop()
	# Bone mapping handles Mixamo naming conventions and separators.
	var lhs=find_bone(["leftarm","leftupperarm"],"left")
	var rhs=find_bone(["rightarm","rightupperarm"],"right")
	if lhs<0 or rhs<0:
		imported_model.queue_free()
		imported_model=null
		imported_skeleton=null
		return
	var left_is_negative=imported_skeleton.get_bone_global_rest(lhs).origin.x<imported_skeleton.get_bone_global_rest(rhs).origin.x
	var sides=["left","right"] if left_is_negative else ["right","left"]
	for side in sides:
		arm_bones.append(find_bone([side+"arm",side+"upperarm"],side))
		elbow_bones.append(find_bone([side+"forearm",side+"lowerarm"],side))
		hand_bones.append(find_bone([side+"hand"],side))
		leg_bones.append(find_bone([side+"upleg",side+"thigh",side+"upperleg"],side))
		knee_bones.append(find_bone([side+"leg",side+"calf",side+"lowerleg",side+"shin"],side))
		foot_bones.append(find_bone([side+"foot"],side))
	for name in ["spine","spine1","spine2"]:
		var k=find_bone([name])
		if k>=0:spine_bones.append(k)
	head_bone=find_bone(["head"])
	# Render the new main champions with material-specific surface detail.
	if id%6<2:
		for mesh in instance.find_children("*","MeshInstance3D",true,false):
			for j in range(mesh.mesh.get_surface_count()):
				var base=mesh.mesh.surface_get_material(j)
				if not base is StandardMaterial3D:continue
				var name=base.resource_name.to_lower()
				var kind=5
				if name.contains("skin") or name.contains("lip"):kind=0
				elif name.contains("fabric"):kind=1
				elif name.contains("leather"):kind=2
				elif name.contains("armor") or name.contains("trim") or name.contains("steel"):kind=3
				elif name.contains("hair"):kind=4
				if kind==5:continue
				if name=="hair0":
					var hairmat=ShaderMaterial.new()
					hairmat.shader=HAIR_SHADER
					hairmat.set_shader_parameter("strands",preload("res://assets/textures/hair_storm.webp") if id%6==0 else preload("res://assets/textures/hair_ember.webp"))
					hairmat.set_shader_parameter("silver",id%6==0)
					mesh.set_surface_override_material(j,hairmat)
					continue
				var shader_mat=ShaderMaterial.new()
				shader_mat.shader=CHAMPION_SHADER
				var color=base.albedo_color
				if id>=6 and kind in [1,3,4]:color=color.lerp(Color(data.color).darkened(.42),.12+floor(id/6.0)*.05)
				shader_mat.set_shader_parameter("tint",color)
				shader_mat.set_shader_parameter("element_color",Color(data.color))
				shader_mat.set_shader_parameter("surface_kind",kind)
				shader_mat.set_shader_parameter("metalness",base.metallic*.88)
				shader_mat.set_shader_parameter("base_roughness",base.roughness)
				if kind==0:shader_mat.set_shader_parameter("skin_albedo",preload("res://assets/textures/skin_storm.webp") if id%6==0 else preload("res://assets/textures/skin_ember.webp"))
				if kind in [1,2,3]:
					var names=["burlap","leather","iron"]
					shader_mat.set_shader_parameter("detail_albedo",load("res://assets/textures/"+names[kind-1]+"_color.webp"))
					shader_mat.set_shader_parameter("detail_normal",load("res://assets/textures/"+names[kind-1]+"_normal.webp"))
				mesh.set_surface_override_material(j,shader_mat)
				if kind==0:energy_mats.append(shader_mat)
	elif id>=6:
		for mesh in instance.find_children("*","MeshInstance3D",true,false):
			for j in range(mesh.mesh.get_surface_count()):
				var base=mesh.mesh.surface_get_material(j)
				if not base is StandardMaterial3D:continue
				var altered=base.duplicate()
				if base.resource_name.to_lower().contains("armor") or base.resource_name.to_lower().contains("fabric"):
					altered.albedo_color=base.albedo_color.lerp(Color(data.color).darkened(.40),.30)
					mesh.set_surface_override_material(j,altered)
	motion=Motion.new(imported_skeleton)
	var bounds=model_bounds(instance)
	if bounds.size.y>.01:
		var factor=2.57/bounds.size.y
		instance.scale=Vector3.ONE*factor
		instance.position.y=-bounds.position.y*factor
		instance.position.x=-(bounds.position.x+bounds.size.x*.5)*factor
		instance.position.z=-(bounds.position.z+bounds.size.z*.5)*factor
	for node in rig.find_children("*","MeshInstance3D",true,false):
		if not instance.is_ancestor_of(node):
			node.hide()
			node.queue_free()
	print("Imported hero ",id," bones=",imported_skeleton.get_bone_count()," arm=",arm_bones," elbow=",elbow_bones," leg=",leg_bones," knee=",knee_bones)

func aim_bone(index:int, child:int, target:Vector3):
	if index<0 or child<0 or imported_skeleton==null:return
	var pose=imported_skeleton.get_bone_global_pose(index)
	var child_pose=imported_skeleton.get_bone_global_pose(child)
	var from=pose.basis.inverse()*(child_pose.origin-pose.origin)
	var to=pose.basis.inverse()*target
	if from.length_squared()<.00001 or to.length_squared()<.00001:return
	var correction=Quaternion(from.normalized(),to.normalized())
	imported_skeleton.set_bone_pose_rotation(index,imported_skeleton.get_bone_pose_rotation(index)*correction)

func update_imported_pose():
	if not is_instance_valid(imported_skeleton):return
	imported_skeleton.reset_bone_poses()
	var space=imported_skeleton.global_transform.basis.inverse()
	for k in spine_bones:
		var rest=imported_skeleton.get_bone_global_rest(k).basis
		var weighted=Basis.from_euler(torso.rotation*.35)
		imported_skeleton.set_bone_pose_rotation(k,imported_skeleton.get_bone_pose_rotation(k)*(rest.inverse()*weighted*rest).get_rotation_quaternion())
	if head_bone>=0:
		var rest=imported_skeleton.get_bone_global_rest(head_bone).basis
		imported_skeleton.set_bone_pose_rotation(head_bone,imported_skeleton.get_bone_pose_rotation(head_bone)*(rest.inverse()*Basis.from_euler(head.rotation)*rest).get_rotation_quaternion())
	for i in range(2):
		aim_bone(arm_bones[i],elbow_bones[i],space*(arms[i].global_transform.basis*Vector3.DOWN))
		aim_bone(elbow_bones[i],hand_bones[i],space*(elbows[i].global_transform.basis*Vector3.DOWN))
		aim_bone(leg_bones[i],knee_bones[i],space*(legs[i].global_transform.basis*Vector3.DOWN))
		aim_bone(knee_bones[i],foot_bones[i],space*(knees[i].global_transform.basis*Vector3.DOWN))

func set_guard(pressed:bool):
	var ready=pressed and guard_lock<=0.0 and stun<=0.0 and attack=="" and hp>0
	if ready and not blocking:guard_age=0.0
	blocking=ready

func begin_attack(kind: String) -> bool:
	if hp <= 0 or stun > 0 or blocking: return false
	if attack != "":
		if kind in ["punch","kick","smash"] and attack_time>duration*.50:
			buffered_attack=kind
			buffer_time=.38
		return false
	var cost = {"s1":33.0,"s2":66.0,"ultimate":100.0}.get(kind,0.0)
	if power + 0.001 < cost: return false
	power = max(0.0,power-cost)
	attack = kind
	attack_time = 0.0
	hit_done = false
	duration = {"punch":0.38,"kick":0.54,"smash":0.78,"s1":0.88,"s2":1.12,"ultimate":1.62}.get(kind,0.4)
	return true

func receive(damage: float, heavy: bool) -> float:
	if hp <= 0: return 0.0
	last_defense=""
	var multiplier=1.0
	if blocking:
		if guard_age<.15:
			last_defense="PARRY"
			multiplier=.07
			power=minf(100.0,power+8.0)
		else:
			guard=maxf(0,guard-damage*.88-6.0)
			if guard<=0:
				last_defense="GUARD BREAK"
				guard_lock=1.25
				blocking=false
				multiplier=.65
			else:
				last_defense="BLOCK"
				multiplier=.24
	var actual = damage / defense_boost * multiplier
	hp = max(0.0,hp-actual)
	power = min(100.0,power+actual*.55)
	if not blocking:
		stun = .68 if last_defense=="GUARD BREAK" else .43 if heavy else .19
		stun_duration=stun
		attack = ""
		buffered_attack=""
	return actual

func animate(delta: float):
	clock += delta
	guard_lock=maxf(0.0,guard_lock-delta)
	if blocking:guard_age+=delta
	elif guard_lock<=0:guard=minf(100.0,guard+delta*24.0)
	buffer_time=maxf(0.0,buffer_time-delta)
	if buffer_time<=0:buffered_attack=""
	if hp<=0:death_time+=delta
	else:death_time=0.0
	for energy_mat in energy_mats:
		energy_mat.set_shader_parameter("energy_level",1.0 if attack in ["s1","s2","ultimate"] else power/175.0)
	if is_instance_valid(aura): aura.scale=Vector3.ONE*(1.0+sin(clock*3)*.10)
	stun=maxf(0.0,stun-delta)
	combo_timer=maxf(0.0,combo_timer-delta)
	if combo_timer<=0:combo=0
	if attack!="":attack_time+=delta
	jumping=maxf(0.0,jumping-delta)
	var breath=sin(clock*3.2)
	var gait=sin(clock*13)*walk
	var t=clampf(attack_time/maxf(duration,.01),0,1)
	var peak=sin(t*PI)
	var wind=sin(clampf(t/.24,0,1)*PI)*float(t<.24)
	var strike=sin(clampf((t-.21)/.44,0,1)*PI)
	var recover=smoothstep(.63,1.0,t)
	var root_y=-.080+breath*.008
	rig.position.y=root_y+(sin(jumping*PI/.65)*.67 if jumping>0 else 0.0)
	if hp>0:
		rig.rotation.y=lerp_angle(rig.rotation.y,facing*PI*.31,minf(1.0,delta*13))
		rig.rotation.z=lerpf(rig.rotation.z,0.0,minf(delta*7,1))
	torso.rotation=Vector3(.065+breath*.018,-.17,.0)
	head.rotation=Vector3(.04,.09,0)
	for i in range(2):
		var side=-1 if i==0 else 1
		arms[i].rotation=Vector3(-.84+gait*.25*side,-side*.20,side*.16)
		elbows[i].rotation=Vector3(-1.62,0,side*.13)
		legs[i].rotation=Vector3(-.36+gait*.42*side+(0.23 if i==0 else -.15),0,side*.15)
		knees[i].rotation=Vector3(.46+maxf(0,-gait*.55*side),0,0)
	if blocking:
		for i in range(2):
			arms[i].rotation.x=-1.24
			arms[i].rotation.z=(-1 if i==0 else 1)*.10
			elbows[i].rotation.x=-1.54
		torso.rotation.x=.26
		rig.position.y-=.07
	if attack!="":
		match attack:
			"punch":
				var hand=combo%2
				var side=-1 if hand==0 else 1
				arms[hand].rotation.x=-.84+wind*.86-strike*.94
				elbows[hand].rotation.x=lerpf(-1.62,-.10,strike)
				torso.rotation.y=-side*(strike*.63-wind*.44)
				torso.rotation.x=.11+strike*.30
				head.rotation.y=side*strike*.27
				legs[1-hand].rotation.x-=strike*.16
			"kick":
				legs[1].rotation.x=-.10-wind*.85-strike*1.73
				knees[1].rotation.x=.20+wind*1.16
				torso.rotation.x=-strike*.32+.11
				torso.rotation.y=strike*.42
				arms[0].rotation.x=-.6-strike*.35
				rig.position.y+=strike*.06
			"smash":
				var lift=sin(clampf(t/.46,0,1)*PI*.5)*(1-recover)
				for i in range(2):
					arms[i].rotation.x=-.65-lift*2.12+strike*.68
					elbows[i].rotation.x=-1.1+strike*.88
				torso.rotation.x=.10-lift*.24+strike*.64
				rig.position.y-=strike*.16
				for k in knees:k.rotation.x+=strike*.33
			_:
				var charge=sin(clampf(t/.37,0,1)*PI*.5)*(1-smoothstep(.41,.76,t))
				for i in range(2):
					var side=-1 if i==0 else 1
					arms[i].rotation.x=-.64+charge*.24-strike*1.15
					arms[i].rotation.z=side*(.12+charge*.92)
					elbows[i].rotation.x=-1.1+strike*.95
				torso.rotation.x=.10-charge*.24+strike*.33
				rig.position.y-=charge*.08
	if stun>0:
		torso.rotation.x=-.20-sin(stun*9)*.12
		head.rotation.x=-.18
	if hp<=0 and motion==null:rig.rotation.z=lerpf(rig.rotation.z,-facing*1.45,minf(delta*5,1))
	update_imported_pose()
	if motion!=null:
		if hp<=0:
			motion.apply("death",minf(1.0,death_time/1.4),minf(1.0,death_time*9.0))
		elif stun>0.0:
			var ht=1.0-stun/maxf(.01,stun_duration)
			motion.apply("hit",ht,sin(ht*PI)*.78)
		elif attack in ["punch","s1","s2","ultimate"]:
			var envelope=smoothstep(0.0,.18,t)*(1.0-smoothstep(.76,1.0,t))
			motion.apply("punch" if attack=="punch" else "cast",t,envelope*(.94 if attack=="punch" else .82),false,true)
		elif absf(walk)>.15 and attack=="" and not blocking:
			motion.apply("jog",fposmod(clock*1.5,1.0),.64,true)

func add_aura():
	var ring=TorusMesh.new()
	ring.inner_radius=.66
	ring.outer_radius=.72
	aura=geo(rig,ring,Vector3(0,.06,0),Vector3.ONE,accent)
