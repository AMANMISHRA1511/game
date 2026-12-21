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

func mat(c: Color, metal: float = 0.0, emit: float = 0.0) -> StandardMaterial3D:
	var m = StandardMaterial3D.new()
	m.albedo_color = c
	m.metallic = metal
	m.roughness = 0.37 if metal > 0 else 0.68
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

func build(d: Dictionary, upgrades: Array, enemy_scale: float = 1.0):
	data = d
	max_hp = (100.0 + upgrades[1] * 12.0 + d.tier * 5.0) * enemy_scale
	hp = max_hp
	attack_boost = (1.0 + upgrades[0] * 0.10 + d.tier * 0.035) * sqrt(enemy_scale)
	defense_boost = 1.0 + upgrades[2] * 0.09
	smash_boost = 1.0 + upgrades[4] * 0.13
	speed_boost = 1.0 + upgrades[3] * 0.045
	if rig != null: rig.queue_free()
	arms.clear()
	elbows.clear()
	legs.clear()
	knees.clear()
	rig = pivot(self, Vector3.ZERO)
	var c = Color(d.color)
	accent = mat(c, 0.25, 1.1)
	armor = mat(c.darkened(0.69), 0.52)
	steel = mat(Color("#8795a8").lerp(c, 0.25), 0.82)
	skin = mat(Color(d.skin), 0.01)
	fabric = mat(Color("#171d2b"), 0.05)
	var hairmat = mat(Color(d.hair), 0.18)
	torso = pivot(rig, Vector3(0, 1.11, 0))
	orb(torso, Vector3(0,0.08,0), Vector3(0.9,0.55,0.52), fabric)
	orb(torso, Vector3(0,0.43,0), Vector3(0.79,0.90,0.51), skin)
	orb(torso, Vector3(0,0.76,0), Vector3(1.20,0.68,0.57), armor)
	for side in [-1,1]:
		orb(torso, Vector3(side*0.27,0.70,0.25),Vector3(0.55,0.32,0.27),skin)
		var plate = box(torso, Vector3(side*0.29,0.88,0.20), Vector3(0.53,0.15,0.25), steel)
		plate.rotation.z = side * -0.18
		for i in range(3):
			orb(torso,Vector3(side*0.12,0.43-i*0.12,0.25),Vector3(0.24,0.16,0.12),armor)
		box(torso,Vector3(side*0.27,0.24,0.24),Vector3(0.06,0.50,0.065),accent).rotation.z=side*0.17
	box(torso, Vector3(0,0.06,0.18), Vector3(0.77,0.14,0.48), steel)
	box(torso, Vector3(0,0.06,0.43), Vector3(0.18,0.17,0.08), accent)
	orb(torso,Vector3(0,1.02,0),Vector3(.29,.30,.29),skin)
	head = pivot(torso,Vector3(0,1.13,0))
	orb(head,Vector3(0,0.23,0),Vector3(.52,.62,.50),skin)
	orb(head,Vector3(0,0.10,0.11),Vector3(.39,.24,.32),skin)
	orb(head,Vector3(0,0.23,.25),Vector3(.10,.15,.15),skin)
	for side in [-1,1]:
		orb(head,Vector3(side*.265,.22,0),Vector3(.105,.18,.14),skin)
		orb(head,Vector3(side*.116,.29,.223),Vector3(.18,.067,.06),fabric)
		orb(head,Vector3(side*.116,.29,.251),Vector3(.075,.035,.020),accent)
		box(head,Vector3(side*.11,.345,.24),Vector3(.19,.052,.07),hairmat).rotation.z=-side*.22
	orb(head,Vector3(0,.43,-.04),Vector3(.55,.40,.56),hairmat)
	for i in range(7):
		var a = float(i)*TAU/7
		var h = .28 + float((i+d.id)%3)*.10
		spike(head,Vector3(cos(a)*.18,.61+ h*.20,sin(a)*.19),Vector3(.24,h+.20,.24),hairmat,Vector3(sin(a)*.75,0,-cos(a)*.75))
	if d.tier>=2:
		for side in [-1,1]:
			spike(head,Vector3(side*.24,.56,0),Vector3(.14,.39,.18),steel,Vector3(0,0,-side*.28))
	for side in [-1,1]:
		var arm = pivot(torso,Vector3(side*.56,.87,0))
		arms.append(arm)
		orb(arm,Vector3(0,-.10,0),Vector3(.47,.43,.44),skin)
		orb(arm,Vector3(side*.045,-.04,-.025),Vector3(.52,.30,.49),armor)
		box(arm,Vector3(side*.13,0,.14),Vector3(.18,.10,.35),steel)
		orb(arm,Vector3(0,-.37,.025),Vector3(.35,.49,.36),skin)
		var elbow = pivot(arm,Vector3(0,-.62,0))
		elbows.append(elbow)
		orb(elbow,Vector3(0,-.16,0),Vector3(.30,.43,.31),skin)
		orb(elbow,Vector3(0,-.31,.02),Vector3(.31,.25,.32),armor)
		box(elbow,Vector3(0,-.30,.16),Vector3(.16,.24,.065),accent)
		orb(elbow,Vector3(0,-.47,.02),Vector3(.31,.27,.34),fabric)
		var leg = pivot(rig,Vector3(side*.22,1.16,0))
		legs.append(leg)
		orb(leg,Vector3(0,-.27,0),Vector3(.43,.64,.43),fabric)
		orb(leg,Vector3(0,-.22,.16),Vector3(.31,.41,.18),armor)
		var knee = pivot(leg,Vector3(0,-.56,0))
		knees.append(knee)
		orb(knee,Vector3(0,0,.14),Vector3(.34,.29,.23),steel)
		orb(knee,Vector3(0,-.28,0),Vector3(.35,.52,.35),armor)
		box(knee,Vector3(0,-.25,.18),Vector3(.10,.34,.055),accent)
		orb(knee,Vector3(0,-.48,.14),Vector3(.36,.22,.53),fabric)
	if d.element in [2,4,5]:
		for side in [-1,1]:
			var coat = box(torso,Vector3(side*.34,-.18,-.17),Vector3(.24,.71,.10),armor)
			coat.rotation.z=side*.13

func begin_attack(kind: String) -> bool:
	if hp <= 0 or stun > 0 or attack != "" or blocking: return false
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
	var actual = damage / defense_boost * (0.24 if blocking else 1.0)
	hp = max(0.0,hp-actual)
	power = min(100.0,power+actual*.55)
	if not blocking:
		stun = .43 if heavy else .19
		attack = ""
	return actual

func animate(delta: float):
	clock += delta
	if is_instance_valid(aura):
		aura.scale=Vector3.ONE*(1.0+sin(clock*3)*.10)
	stun = max(0.0,stun-delta)
	combo_timer = max(0.0,combo_timer-delta)
	if combo_timer <= 0: combo = 0
	if attack != "": attack_time += delta
	jumping = max(0.0,jumping-delta)
	var bob = sin(clock*4)*.035
	var gait = sin(clock*11)*walk
	var t = clampf(attack_time/maxf(duration,.01),0,1)
	var swing = sin(t*PI)
	rig.position.y = bob+sin(jumping*PI/.65)*.72 if jumping>0 else bob
	rig.rotation.y = lerp_angle(rig.rotation.y,facing*PI*.39, minf(1.0,delta*15))
	torso.rotation = Vector3(.04,0,-.03*facing)
	head.rotation = Vector3.ZERO
	for i in range(2):
		var s = -1 if i==0 else 1
		arms[i].rotation=Vector3(-.64+gait*.23*s,0,s*.21)
		elbows[i].rotation=Vector3(-1.10,0,0)
		legs[i].rotation=Vector3(gait*.43*s,0,s*.07)
		knees[i].rotation=Vector3(maxf(0,-gait*.48*s),0,0)
	if blocking:
		for i in range(2):
			arms[i].rotation.x=-1.30
			elbows[i].rotation.x=-1.70
		torso.rotation.x=.19
	if attack != "":
		match attack:
			"punch":
				var hand = combo%2
				arms[hand].rotation.x=-.5-swing*1.1
				elbows[hand].rotation.x=-1.15*(1-swing)
				torso.rotation.y=(1 if hand==0 else -1)*swing*.37
			"kick":
				legs[1].rotation.x=-swing*1.62
				knees[1].rotation.x=.18
				torso.rotation.x=swing*.23
			"smash":
				for i in range(2):
					arms[i].rotation.x=-2.5+swing*1.0
					elbows[i].rotation.x=-.45
				torso.rotation.x=-.20+swing*.44
			_:
				for i in range(2):
					arms[i].rotation.x=-.5-swing*1.35
					arms[i].rotation.z=(-1 if i==0 else 1)*(.25+(1-swing)*.65)
					elbows[i].rotation.x=-.65*(1-swing)
				torso.rotation.x=-swing*.16
	if stun>0: torso.rotation.x=-.27
	if hp<=0: rig.rotation.z=lerpf(rig.rotation.z,-facing*1.45,minf(delta*5,1))

func add_aura():
	var ring=TorusMesh.new()
	ring.inner_radius=.66
	ring.outer_radius=.72
	aura=geo(rig,ring,Vector3(0,.06,0),Vector3.ONE,accent)
