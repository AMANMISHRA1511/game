extends Node3D
class Meter extends Control:
	var max_value:float=100.0
	var fill_color=Color.WHITE
	var value:float=0.0:
		set(v):
			value=v
			queue_redraw()
	func _draw():
		draw_rect(Rect2(Vector2.ZERO,size),Color("#151c27"))
		draw_rect(Rect2(Vector2(1,1),Vector2(maxf(0,(size.x-2)*clampf(value/max_value,0,1)),maxf(0,size.y-2))),fill_color)
		draw_rect(Rect2(Vector2(1,1),Vector2(maxf(0,(size.x-2)*clampf(value/max_value,0,1)),maxf(1,size.y*.24))),fill_color.lightened(.30))
		draw_rect(Rect2(Vector2.ZERO,size),Color("#647388"),false,1.0)
const Fighter = preload("res://scripts/fighter.gd")
const Arena = preload("res://scripts/arena.gd")
const Roster = preload("res://scripts/roster.gd")
const Save = preload("res://scripts/save_data.gd")
const Lan = preload("res://scripts/lan.gd")
# Reproducible gameplay capture using normal combat input handling.
var recording="--demo-capture" in OS.get_cmdline_user_args()
var demo_clock=0.0
var demo_actions=[[.65,0,"punch"],[1.48,1,"kick"],[2.35,0,"smash"],[3.40,1,"s1"],[4.55,0,"s2"],[5.90,0,"ultimate"]]
var demo_at=0
var roster=Roster.all()
var shop_page=0
var select_page=0
var save=Save.new()
var lan: Node
var arena: Node3D
var camera: Camera3D
var p: Array=[]
var ui: Control
var menu: Control
var hud: Control
var selected=[0,1]
var team_ids=[[],[]]
var team_index=[0,0]
var team_hp=[[],[]]
var team_mode=false
var mode="campaign"
var level=1
var arena_index=0
var tournament_round=1
var active=false
var paused=false
var timer=99.0
var countdown=0.0
var ai_delay=0.0
var ai_action=""
var remote=[{},{}]
var touch=[{},{}]
var health_bars=[]
var guard_bars=[]
var impact_pause=0.0
var charge_mesh:Mesh
var charge_nodes:Dictionary={}
var power_bars=[]
var fighter_labels=[]
var power_labels=[]
var time_label: Label
var banner: Label
var notice: Label
var shake=0.0
var cam_zoom=0.0
var menu_message=""
var theme_ui: Theme
var voices=[]
var sound_on=true
var show_touch=true
var performance_mode=false
var post_screen:ColorRect
var perf_clock=0.0
var perf_samples=0
var swipe={}
var finger_actions={}
var last_swipe=0
var attack_names={"punch":"PUNCH","kick":"KICK","smash":"HEAVY SMASH","s1":"POWER I","s2":"POWER II","ultimate":"ULTIMATE"}
var keysets=[{"left":KEY_A,"right":KEY_D,"punch":KEY_F,"kick":KEY_G,"block":KEY_S,"smash":KEY_H,"s1":KEY_Q,"s2":KEY_E,"ultimate":KEY_R,"jump":KEY_W,"tag":KEY_T},{"left":KEY_LEFT,"right":KEY_RIGHT,"punch":KEY_J,"kick":KEY_K,"block":KEY_DOWN,"smash":KEY_L,"s1":KEY_U,"s2":KEY_I,"ultimate":KEY_O,"jump":KEY_UP,"tag":KEY_P}]
var joymap={"punch":JOY_BUTTON_X,"kick":JOY_BUTTON_A,"block":JOY_BUTTON_LEFT_SHOULDER,"smash":JOY_BUTTON_Y,"s1":JOY_BUTTON_B,"s2":JOY_BUTTON_RIGHT_SHOULDER,"ultimate":JOY_BUTTON_RIGHT_STICK,"tag":JOY_BUTTON_LEFT_STICK}
func _ready():
	if not "--test" in OS.get_cmdline_user_args(): save.load_data()
	create_theme()
	camera=Camera3D.new()
	add_child(camera)
	camera.position=Vector3(0,3.0,8.6)
	camera.look_at(Vector3(0,1.3,0))
	camera.fov=39
	camera.current=true
	lan=Lan.new()
	add_child(lan)
	lan.command.connect(_remote)
	var graded=CanvasLayer.new()
	graded.layer=0
	add_child(graded)
	var screen=ColorRect.new()
	screen.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	screen.mouse_filter=Control.MOUSE_FILTER_IGNORE
	var grade=ShaderMaterial.new()
	grade.shader=preload("res://assets/shaders/cinematic.gdshader")
	screen.material=grade
	graded.add_child(screen)
	post_screen=screen
	var canvas=CanvasLayer.new()
	canvas.layer=1
	add_child(canvas)
	ui=Control.new()
	ui.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	ui.theme=theme_ui
	ui.mouse_filter=Control.MOUSE_FILTER_IGNORE
	canvas.add_child(ui)
	for i in range(6):
		var v=AudioStreamPlayer.new()
		add_child(v)
		v.volume_db=-13
		voices.append(v)
	setup_preview()
	main_menu()
	if recording:
		mode="training"
		show_touch=false
		start_fight()
		countdown=.18
		p[0].position.x=-.83
		p[1].position.x=.83
		p[0].power=100
		p[1].power=100
		camera.position=Vector3(0,1.79,5.40)
		camera.look_at(Vector3(0,1.27,0))
	if "--test" in OS.get_cmdline_user_args(): call_deferred("self_test")
	if "--lan-test" in OS.get_cmdline_user_args():
		print(lan.start());print("LAN_CODE="+lan.code)

func create_theme():
	theme_ui=Theme.new()
	theme_ui.default_font_size=18
	theme_ui.set_color("font_color","Label",Color("#ecf1f8"))
	for kind in ["normal","hover","pressed","disabled","focus"]:
		var sb=StyleBoxFlat.new()
		sb.bg_color=Color("#20283d") if kind=="normal" else Color("#354c68") if kind=="hover" else Color("#255e80") if kind=="pressed" else Color("#111927")
		sb.border_color=Color("#476277") if kind!="focus" else Color("#8ed9ff")
		sb.set_border_width_all(1)
		sb.set_corner_radius_all(7)
		sb.content_margin_left=12
		sb.content_margin_right=12
		sb.content_margin_top=8
		sb.content_margin_bottom=8
		theme_ui.set_stylebox(kind,"Button",sb)
	theme_ui.set_color("font_disabled_color","Button",Color("#667384"))
	theme_ui.set_color("font_color","Button",Color("#e7f1ff"))
func label(parent: Control, txt: String, size: int, pos: Vector2, dimensions: Vector2, color=Color("#eaf2ff"), align=HORIZONTAL_ALIGNMENT_LEFT) -> Label:
	var l=Label.new()
	l.text=txt
	l.add_theme_font_size_override("font_size",size)
	l.add_theme_color_override("font_color",color)
	l.horizontal_alignment=align
	l.vertical_alignment=VERTICAL_ALIGNMENT_CENTER
	l.position=pos
	l.size=dimensions
	l.mouse_filter=Control.MOUSE_FILTER_IGNORE
	parent.add_child(l)
	return l
func panel(parent: Control, pos: Vector2, dim: Vector2, opacity=.93) -> Panel:
	var n=Panel.new()
	var s=StyleBoxFlat.new()
	s.bg_color=Color(.035,.055,.09,opacity)
	s.border_color=Color("#47596f")
	s.set_border_width_all(1)
	s.set_corner_radius_all(10)
	n.add_theme_stylebox_override("panel",s)
	n.position=pos
	n.size=dim
	n.mouse_filter=Control.MOUSE_FILTER_IGNORE
	parent.add_child(n)
	return n
func button(parent: Control, txt: String, pos: Vector2, dim: Vector2, cb: Callable, disabled=false) -> Button:
	var b=Button.new()
	b.text=txt
	b.position=pos
	b.size=dim
	b.disabled=disabled
	b.pressed.connect(cb)
	parent.add_child(b)
	return b
func clear_menu():
	if is_instance_valid(menu): menu.queue_free()
	menu=Control.new()
	menu.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	menu.mouse_filter=Control.MOUSE_FILTER_IGNORE
	ui.add_child(menu)
func hide_hud():
	if is_instance_valid(hud): hud.queue_free()
	hud=null
func header(title: String, sub: String):
	panel(menu,Vector2(28,23),Vector2(1224,95))
	label(menu,title,34,Vector2(49,28),Vector2(820,47))
	label(menu,sub,16,Vector2(51,78),Vector2(900,27),Color("#a5bdcf"))
	label(menu,"COINS  "+str(int(save.state.coins))+"   •   CREDITS  "+str(int(save.state.credits))+"   •   XP  "+str(int(save.state.xp)),17,Vector2(700,35),Vector2(530,35),Color("#ffd58a"),HORIZONTAL_ALIGNMENT_RIGHT)
func make_arena(idx: int):
	if is_instance_valid(arena): arena.queue_free()
	arena=Arena.new()
	add_child(arena)
	arena.build(idx)
func make_fighter(id: int, who: int, scale_hp=1.0, upgraded=true):
	var f=Fighter.new()
	add_child(f)
	f.build(roster[id],save.upgrades(id) if upgraded else [0,0,0,0,0],scale_hp)
	f.facing=1.0 if who==0 else -1.0
	f.rig.rotation.y=f.facing*PI*.31
	f.position=Vector3(-2.05 if who==0 else 2.05,0,0)
	if id in save.state.auras: f.add_aura()
	return f
func clear_fighters():
	for f in p:
		if is_instance_valid(f): f.queue_free()
	p.clear()
func setup_preview():
	active=false
	paused=false
	hide_hud()
	clear_fighters()
	make_arena(arena_index)
	p=[make_fighter(selected[0],0),make_fighter(selected[1],1)]
func main_menu():
	active=false
	hide_hud()
	clear_menu()
	panel(menu,Vector2(25,25),Vector2(520,670),.94)
	label(menu,"STORMBOUND",48,Vector2(50,43),Vector2(470,61),Color("#ffcf83"))
	label(menu,"A R E N A",31,Vector2(52,108),Vector2(465,45),Color("#c9e8ff"))
	label(menu,"42 fighters  /  100 battles  /  10 realms",18,Vector2(53,165),Vector2(460,36),Color("#a5bdcf"))
	var items=[["CAMPAIGN  •  Level "+str(int(save.state.campaign)),Callable(self,"levels_menu")],["LOCAL DUEL",func():selection_menu("duel")],["TAG TEAM 3 VS 3",func():selection_menu("tag")],["TOURNAMENT",func():selection_menu("tournament")],["TRAINING",func():selection_menu("training")],["FIGHTERS & UPGRADES",Callable(self,"shop_menu")],["PHONE CONTROLLERS",Callable(self,"phone_menu")]]
	for i in range(items.size()):
		button(menu,items[i][0],Vector2(51,216+i*52),Vector2(462,44),items[i][1])
	label(menu,"COINS "+str(int(save.state.coins))+"   CREDITS "+str(int(save.state.credits))+"   XP "+str(int(save.state.xp)),16,Vector2(52,593),Vector2(460,30),Color("#ffd58a"))
	button(menu,"Full screen",Vector2(51,633),Vector2(143,42),toggle_fullscreen)
	button(menu,"Settings",Vector2(210,633),Vector2(143,42),settings_menu)
	button(menu,"Quit",Vector2(369,633),Vector2(144,42),func():get_tree().quit())
	panel(menu,Vector2(930,627),Vector2(323,64),.80)
	label(menu,Roster.ARENAS[arena_index],21,Vector2(946,635),Vector2(290,44),Color("#d3e7ff"),HORIZONTAL_ALIGNMENT_CENTER)
func toggle_fullscreen():
	var m=DisplayServer.window_get_mode()
	DisplayServer.window_set_mode(DisplayServer.WINDOW_MODE_WINDOWED if m==DisplayServer.WINDOW_MODE_FULLSCREEN else DisplayServer.WINDOW_MODE_FULLSCREEN)
func settings_menu():
	clear_menu()
	header("Settings","Performance and controls")
	panel(menu,Vector2(28,138),Vector2(1224,510))
	button(menu,"Sound: "+("ON" if sound_on else "OFF"),Vector2(55,168),Vector2(300,52),func():sound_on=not sound_on;settings_menu())
	button(menu,"Touch overlay: "+("ON" if show_touch else "OFF"),Vector2(55,234),Vector2(300,52),func():show_touch=not show_touch;settings_menu())
	button(menu,"Toggle fullscreen",Vector2(55,300),Vector2(300,52),toggle_fullscreen)
	button(menu,"Adaptive quality: "+("ON" if performance_mode else "OFF"),Vector2(385,168),Vector2(340,52),func():performance_mode=not performance_mode;apply_quality();settings_menu())
	label(menu,"Keyboard 1: A/D move • W jump • S block • F/G attacks • H smash • Q/E/R powers • T tag",17,Vector2(55,390),Vector2(1160,55))
	label(menu,"Keyboard 2: Arrows • J/K attacks • L smash • U/I/O powers • P tag",17,Vector2(55,447),Vector2(1160,42))
	label(menu,"Gamepads: Left stick move • X/A attacks • Y smash • LB block • B/RB powers • stick click ultimate/tag",16,Vector2(55,505),Vector2(1160,42))
	button(menu,"Back",Vector2(55,581),Vector2(220,47),main_menu)
func phone_menu():
	clear_menu()
	header("Phone controllers","Connect the PC and both phones to the same trusted Wi-Fi network.")
	panel(menu,Vector2(28,138),Vector2(1224,510))
	var help=label(menu,lan.addresses() if lan.active else "Start controller sharing to get a local address and pairing code.",23,Vector2(60,180),Vector2(1120,160),Color("#b7e6ff"))
	help.autowrap_mode=TextServer.AUTOWRAP_WORD_SMART
	button(menu,"Start sharing",Vector2(60,365),Vector2(295,58),func():help.text=lan.start())
	button(menu,"Stop sharing",Vector2(380,365),Vector2(295,58),func():lan.stop();remote=[{},{}];phone_menu())
	label(menu,"Allow the firewall on your private network only. Enter the code in each phone's browser.",18,Vector2(60,455),Vector2(1100,65),Color("#b9c9d8"))
	button(menu,"Back",Vector2(60,565),Vector2(220,50),main_menu)
func levels_menu():
	clear_menu()
	header("Campaign","Five chapters • 100 fights • boss encounter every fifth level")
	panel(menu,Vector2(28,137),Vector2(1224,515))
	for n in range(1,101):
		var x=(n-1)%10
		var y=(n-1)/10
		var text=str(n)+" ◆" if n%5==0 else str(n)
		button(menu,text,Vector2(55+x*117,151+int(y)*43),Vector2(108,39),func():level=n;selection_menu("campaign"),n>int(save.state.campaign))
	button(menu,"Back",Vector2(55,601),Vector2(200,41),main_menu)
	label(menu,"Unlocked: "+str(int(save.state.campaign))+" / 100     ◆ Boss",19,Vector2(286,601),Vector2(600,42),Color("#ffd58a"))
func selection_menu(m: String):
	mode=m
	clear_menu()
	header("Choose fighters",m.capitalize()+("  •  level "+str(level) if m=="campaign" else ""))
	panel(menu,Vector2(28,137),Vector2(1224,515))
	var unlocked=save.state.unlocked
	var player_count=2 if mode in ["duel","tag","training"] else 1
	for player in range(player_count):
		var x=50+player*594
		label(menu,"PLAYER "+str(player+1)+"   /   "+roster[selected[player]].name,23,Vector2(x,156),Vector2(558,34),Color(roster[selected[player]].color))
		for i in range(mini(30,maxi(0,unlocked.size()-select_page*30))):
			var id=int(unlocked[i+select_page*30])
			var name=roster[id].name
			button(menu,name,Vector2(x+(i%3)*185,199+int(i/3)*34),Vector2(180,31),func():selected[player]=id;selection_menu(mode))
	if unlocked.size()>30:
		button(menu,"Roster page "+str(select_page+1),Vector2(540,595),Vector2(230,44),func():select_page=(select_page+1)%ceili(unlocked.size()/30.0);selection_menu(mode))
	label(menu,"Realm: "+Roster.ARENAS[arena_index],20,Vector2(50,553),Vector2(700,35),Color("#ffd58a"))
	button(menu,"Change arena",Vector2(50,595),Vector2(240,44),func():arena_index=(arena_index+1)%10;selection_menu(mode),mode=="campaign")
	button(menu,"Back",Vector2(306,595),Vector2(180,44),main_menu)
	button(menu,"START BATTLE  ▶",Vector2(906,580),Vector2(318,60),func():tournament_round=1;start_fight())
func shop_menu():
	clear_menu()
	header("Fighter collection","Unlock a fighter with coins. Select an owned character to improve abilities.")
	panel(menu,Vector2(28,137),Vector2(1224,515))
	for slot in range(mini(30,roster.size()-shop_page*30)):
		var i=slot+shop_page*30
		var d=roster[i]
		var owned=i in save.state.unlocked
		var text=d.name+"\n"+("OWNED  •  "+d.power if owned else str(d.price)+" coins")
		var b=button(menu,text,Vector2(48+(slot%6)*198,153+int(slot/6)*76),Vector2(190,70),func():
			if i in save.state.unlocked: upgrade_menu(i)
			elif save.unlock(i,d.price): menu_message=d.name+" unlocked";shop_menu()
			else: menu_message="Not enough coins";shop_menu())
		b.add_theme_color_override("font_color",Color(d.color) if owned else Color("#b6c6d4"))
	button(menu,"Page "+str(shop_page+1)+" / "+str(ceili(roster.size()/30.0)),Vector2(1000,600),Vector2(220,44),func():shop_page=(shop_page+1)%ceili(roster.size()/30.0);shop_menu())
	label(menu,menu_message,20,Vector2(270,600),Vector2(700,45),Color("#ffd58a"))
	button(menu,"Back",Vector2(48,600),Vector2(200,44),main_menu)
func upgrade_menu(id: int):
	clear_menu()
	var d=roster[id]
	header(d.name,d.power+" element • Rank "+str(d.tier+1))
	panel(menu,Vector2(28,137),Vector2(1224,515))
	var upgrades=save.upgrades(id)
	var names=["Attack","Health","Defense","Speed","Smash power"]
	for i in range(5):
		label(menu,names[i]+"   LV "+str(int(upgrades[i]))+" / 10",23,Vector2(55,158+i*86),Vector2(350,62),Color(d.color))
		var bar=make_bar(menu,Vector2(405,182+i*86),Vector2(470,14),Color(d.color),10)
		bar.value=upgrades[i]
		var cost=300+int(upgrades[i])*220
		button(menu,"Upgrade  •  "+str(cost)+" coins",Vector2(907,166+i*86),Vector2(310,55),func():save.improve(id,i);upgrade_menu(id),upgrades[i]>=10 or save.state.coins<cost)
	button(menu,"Back",Vector2(55,600),Vector2(230,42),shop_menu)
	button(menu,"Aura owned" if id in save.state.auras else "Unlock radiant aura  •  120 credits",Vector2(650,600),Vector2(566,42),func():save.buy_aura(id);upgrade_menu(id),id in save.state.auras or save.state.credits<120)
func make_bar(parent,pos,dim,c,maximum=100.0):
	var b=Meter.new()
	b.position=pos
	b.size=dim
	b.max_value=maximum
	b.fill_color=c
	b.mouse_filter=Control.MOUSE_FILTER_IGNORE
	parent.add_child(b)
	return b
func setup_hud():
	hide_hud()
	hud=Control.new()
	hud.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	hud.mouse_filter=Control.MOUSE_FILTER_IGNORE
	ui.add_child(hud)
	health_bars.clear()
	guard_bars.clear()
	power_bars.clear()
	fighter_labels.clear()
	power_labels.clear()
	panel(hud,Vector2(20,12),Vector2(1240,84),.58)
	for i in range(2):
		var x=43 if i==0 else 762
		fighter_labels.append(label(hud,"",23,Vector2(x,14),Vector2(475,34),Color("#e9f3ff")))
		health_bars.append(make_bar(hud,Vector2(x,48),Vector2(475,20),Color("#f0bd52")))
		guard_bars.append(make_bar(hud,Vector2(x,69),Vector2(475,4),Color("#a6e3d1")))
		power_bars.append(make_bar(hud,Vector2(x,76),Vector2(475,8),Color(p[i].data.color)))
		power_labels.append(label(hud,"",14,Vector2(x,88),Vector2(475,20),Color(p[i].data.color)))
	time_label=label(hud,"99",37,Vector2(550,18),Vector2(180,60),Color("#ffe3a9"),HORIZONTAL_ALIGNMENT_CENTER)
	banner=label(hud,"",43,Vector2(225,111),Vector2(830,72),Color("#fff2ce"),HORIZONTAL_ALIGNMENT_CENTER)
	banner.add_theme_color_override("font_outline_color",Color("#131724"))
	banner.add_theme_constant_override("outline_size",9)
	notice=label(hud,"",23,Vector2(160,186),Vector2(960,39),Color("#d7f5ff"),HORIZONTAL_ALIGNMENT_CENTER)
	notice.add_theme_constant_override("outline_size",6)
	label(hud,mode.to_upper()+"  •  "+Roster.ARENAS[arena_index]+("  /  Fight "+str(level) if mode=="campaign" else ""),14,Vector2(235,102),Vector2(810,27),Color("#c9d5e5"),HORIZONTAL_ALIGNMENT_CENTER)
	button(hud,"II",Vector2(610,68),Vector2(60,28),pause_game)
	if show_touch:
		touch_controls(0,Vector2(20,560))
		if mode in ["duel","tag"]: touch_controls(1,Vector2(655,560))
	else:
		panel(hud,Vector2(20,677),Vector2(1240,32),.48)
		label(hud,"A/D MOVE   F/G STRIKE   S GUARD   H SMASH   Q/E/R POWERS",14,Vector2(25,677),Vector2(1230,32),Color("#c8daed"),HORIZONTAL_ALIGNMENT_CENTER)
func touch_controls(who: int, origin: Vector2):
	var actions=[["◀","left"],["▶","right"],["JUMP","jump"],["BLOCK","block"],["PUNCH","punch"],["KICK","kick"],["SMASH","smash"],["I","s1"],["II","s2"],["ULT","ultimate"],["TAG","tag"]]
	for i in range(actions.size()):
		var act=actions[i][1]
		var b=button(hud,actions[i][0],origin+Vector2((i%6)*99,int(i/6)*58),Vector2(94,53),func():pass)
		b.modulate=Color(1,1,1,.88)
		b.button_down.connect(func():touch[who][act]=true;attempt(who,act))
		b.button_up.connect(func():touch[who].erase(act))
func start_fight():
	charge_nodes.clear()
	impact_pause=0.0
	clear_menu()
	clear_fighters()
	remote=[{},{}]
	touch=[{},{}]
	team_mode=mode=="tag"
	team_index=[0,0]
	team_hp=[[],[]]
	team_ids=[[],[]]
	for i in range(2):
		team_ids[i].append(selected[i])
		for v in save.state.unlocked:
			if not int(v) in team_ids[i] and team_ids[i].size()<3:team_ids[i].append(int(v))
		team_hp[i]=[-1.0,-1.0,-1.0]
	var enemy=selected[1]
	var factor=1.0
	if mode=="campaign":
		arena_index=int((level-1)/10)%10
		enemy=(level*7)%roster.size()
		factor=.70+level*.023+(0.34 if level%5==0 else 0.0)
	elif mode=="tournament":
		enemy=(tournament_round*5+4)%roster.size()
		factor=.82+tournament_round*.23
	make_arena(arena_index)
	p=[make_fighter(selected[0],0),make_fighter(enemy,1,factor,mode in ["duel","tag","training"])]
	active=true
	paused=false
	countdown=2.7
	timer=99.0
	ai_delay=.3
	ai_action=""
	shake=0
	cam_zoom=0
	setup_hud()
func _remote(who: int, action: String, pressed: bool):
	if pressed:
		var was=remote[who].has(action) and int(remote[who][action])>Time.get_ticks_msec()
		remote[who][action]=Time.get_ticks_msec()+500
		if not was: attempt(who,action)
	else: remote[who].erase(action)
func held(who: int, action: String) -> bool:
	var keyboard=Input.is_physical_key_pressed(keysets[who][action])
	var joy=false
	if action=="left":joy=Input.get_joy_axis(who,JOY_AXIS_LEFT_X)<-.35 or Input.is_joy_button_pressed(who,JOY_BUTTON_DPAD_LEFT)
	elif action=="right":joy=Input.get_joy_axis(who,JOY_AXIS_LEFT_X)>.35 or Input.is_joy_button_pressed(who,JOY_BUTTON_DPAD_RIGHT)
	elif joymap.has(action):joy=Input.is_joy_button_pressed(who,joymap[action])
	return keyboard or joy or touch[who].has(action) or (remote[who].has(action) and int(remote[who][action])>Time.get_ticks_msec())
func _unhandled_input(event):
	if event is InputEventKey and event.pressed and not event.echo:
		if event.physical_keycode==KEY_ESCAPE:
			if active: pause_game()
			elif paused: resume_game()
			else: setup_preview();main_menu()
		elif event.physical_keycode==KEY_F11:toggle_fullscreen()
		else:
			for i in range(2):
				for a in keysets[i]:
					if keysets[i][a]==event.physical_keycode:attempt(i,a)
	if event is InputEventJoypadButton and event.pressed and event.device<2:
		for a in joymap:
			if joymap[a]==event.button_index:attempt(event.device,a)
	if event is InputEventScreenTouch:
		if event.pressed:swipe[event.index]=event.position
		elif swipe.has(event.index):
			var diff=event.position-swipe[event.index]
			swipe.erase(event.index)
			if diff.length()>65:
				var who=1 if mode in ["duel","tag"] and event.position.x>640 else 0
				attempt(who,"smash" if absf(diff.y)<absf(diff.x) else "s1" if diff.y<0 else "kick")
func attempt(who:int, act:String):
	if not active or paused or countdown>0 or p.size()!=2: return
	if who==1 and not mode in ["duel","tag","training"]:return
	if act=="jump" and p[who].jumping<=0:p[who].jumping=.65
	if act=="tag":tag(who,false)
	if attack_names.has(act):p[who].begin_attack(act)
func tag(who:int, forced:bool):
	if not team_mode: return false
	var old=p[who]
	if charge_nodes.has(old.get_instance_id()):
		charge_nodes[old.get_instance_id()].queue_free()
		charge_nodes.erase(old.get_instance_id())
	if not forced and (old.attack!="" or old.stun>0):return false
	team_hp[who][team_index[who]]=old.hp
	var next=-1
	for j in range(1,4):
		var k=(team_index[who]+j)%3
		if k!=team_index[who] and team_hp[who][k]!=0:next=k;break
	if next<0:return false
	var f=make_fighter(team_ids[who][next],who)
	f.position=old.position
	f.power=old.power*.45
	if team_hp[who][next]>=0:f.hp=team_hp[who][next]
	team_index[who]=next
	old.queue_free()
	p[who]=f
	return true
func ai(delta):
	if mode=="training":return
	var f=p[1]
	var other=p[0]
	var distance=absf(f.position.x-other.position.x)
	ai_delay-=delta
	if ai_delay<=0:
		var difficulty=clampf(float(level)/100.0 if mode=="campaign" else tournament_round*.15,.03,1.0)
		ai_delay=randf_range(.24,.72)/(1.0+difficulty*.55)
		ai_action=""
		f.set_guard(false)
		if f.stun>0 or f.attack!="":return
		if other.attack!="" and distance<2.8 and randf()<.18+difficulty*.4:
			f.set_guard(true)
			ai_action="block"
		elif f.power>=100 and distance<4.2 and randf()<.86:f.begin_attack("ultimate")
		elif f.power>=66 and distance<3.3 and randf()<.65:f.begin_attack("s2")
		elif f.power>=33 and distance<2.7 and randf()<.60:f.begin_attack("s1")
		elif distance<1.85:
			var r=randf()
			f.begin_attack("smash" if r>.77 else "kick" if r>.39 else "punch")
		elif distance>1.7:ai_action="approach"
	if ai_action=="approach" and f.attack=="" and f.stun<=0:
		var direction=signf(other.position.x-f.position.x)
		f.position.x+=direction*delta*(2.5+level*.014)
		f.walk=direction*f.facing
	elif ai_action=="block":f.set_guard(true)
func apply_quality():
	get_viewport().scaling_3d_scale=.80 if performance_mode else 1.0
	if is_instance_valid(post_screen):post_screen.visible=not performance_mode
	perf_clock=0.0
	perf_samples=0

func show_charge(f):
	var charging=f.attack in ["s1","s2","ultimate"] and f.attack_time<f.duration*.42
	var id=f.get_instance_id()
	if not charging:
		if charge_nodes.has(id):
			charge_nodes[id].queue_free()
			charge_nodes.erase(id)
		return
	if not charge_nodes.has(id):
		var node=Node3D.new()
		f.add_child(node)
		charge_nodes[id]=node
		var color=Color(f.data.color)
		var glow=StandardMaterial3D.new()
		glow.shading_mode=BaseMaterial3D.SHADING_MODE_UNSHADED
		glow.albedo_color=color.lightened(.50)
		glow.emission_enabled=true
		glow.emission=color
		glow.emission_energy_multiplier=2.4
		if charge_mesh==null:
			var m=SphereMesh.new()
			m.radius=.035
			m.height=.070
			m.radial_segments=8
			m.rings=5
			charge_mesh=m
		for j in range(15):
			var spark=MeshInstance3D.new()
			spark.mesh=charge_mesh
			spark.material_override=glow
			spark.cast_shadow=GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
			node.add_child(spark)
	var root=charge_nodes[id]
	var t=f.attack_time/maxf(.01,f.duration*.42)
	for j in range(root.get_child_count()):
		var n=root.get_child(j)
		var angle=f.clock*9.5+j*TAU/15
		var r=(.64+.17*sin(j*3.7))*(1.1-t*.40)
		n.position=Vector3(cos(angle)*r,1.1+sin(angle*1.7+j)*.64,sin(angle)*r*.65)
		n.scale=Vector3(.8,1.4+.8*sin(angle),.8)*(1.0+t*.55)

func _process(delta):
	if performance_mode and active:
		perf_clock+=delta
		if perf_clock>2.5:
			perf_clock=0.0
			var fps=Engine.get_frames_per_second()
			if fps<51:
				get_viewport().scaling_3d_scale=maxf(.60,get_viewport().scaling_3d_scale-.10)
			elif fps>=59 and get_viewport().scaling_3d_scale<.80:
				get_viewport().scaling_3d_scale=minf(.80,get_viewport().scaling_3d_scale+.05)
	if p.size()!=2:return
	if recording and active:
		demo_clock+=delta
		if countdown<=0:
			for who in range(2):
				touch[who].erase("left")
				touch[who].erase("right")
			if absf(p[0].position.x-p[1].position.x)>1.47 and p[0].attack=="" and p[1].attack=="":
				touch[0]["right"]=true
				touch[1]["left"]=true
			if demo_at<demo_actions.size() and demo_clock>=demo_actions[demo_at][0]:
				var who=demo_actions[demo_at][1]
				var act=demo_actions[demo_at][2]
				if act in ["s1","s2","ultimate"]:p[who].power=100.0
				attempt(who,act)
				print("DEMO ",demo_clock," ",who," ",act," actual=",p[who].attack)
				demo_at+=1
	if impact_pause>0.0 and active and not paused:
		impact_pause=maxf(0.0,impact_pause-delta)
		update_hud()
		return
	for f in p:
		if not paused:f.animate(delta);show_charge(f)
	if not active:
		camera.position.x=lerpf(camera.position.x,0.0,delta*3)
		camera.look_at(Vector3(0,1.3,0))
		return
	if paused:return
	if countdown>0:
		countdown-=delta
		banner.text=str(ceili(countdown)) if countdown>.35 else "FIGHT!"
		if countdown<=0:banner.text=""
		update_hud()
		return
	timer-=delta if mode!="training" else 0.0
	var human_count=2 if mode in ["duel","tag","training"] else 1
	for i in range(2):
		var f=p[i]
		var other=p[1-i]
		f.facing=signf(other.position.x-f.position.x)
		if f.facing==0:f.facing=1 if i==0 else -1
		f.walk=0
		f.power=minf(100.0,f.power+delta*(18 if mode=="training" else 2.9))
		if i<human_count:
			f.set_guard(held(i,"block"))
			if f.attack=="" and f.stun<=0 and not f.blocking:
				var direction=float(held(i,"right"))-float(held(i,"left"))
				f.position.x+=direction*delta*3.25*f.speed_boost
				f.walk=direction*f.facing
				for a in ["ultimate","s2","s1","smash","kick","punch"]:
					if held(i,a):
						f.begin_attack(a)
						break
	if human_count==1:ai(delta)
	for i in range(2):
		var f=p[i]
		var other=p[1-i]
		f.position.x=clampf(f.position.x,-6.45,6.45)
		if absf(f.position.x-other.position.x)<1.18:
			f.position.x=clampf(other.position.x-f.facing*1.18,-6.45,6.45)
		if f.attack!="":
			var kind=f.attack
			var reach={"punch":1.72,"kick":2.0,"smash":2.1,"s1":2.75,"s2":3.6,"ultimate":5.2}[kind]
			if kind in ["punch","kick","smash"] and f.attack_time<f.duration*.37 and absf(f.position.x-other.position.x)>1.2:
				f.position.x+=f.facing*delta*1.7
			if f.attack_time>=f.duration*.40 and not f.hit_done:
				f.hit_done=true
				if absf(f.position.x-other.position.x)<=reach and (other.jumping<=0 or kind in ["kick","s1","s2","ultimate"]):
					var base={"punch":8.0,"kick":12.0,"smash":19.0,"s1":26.0,"s2":42.0,"ultimate":68.0}[kind]
					var damage=base*f.attack_boost*(f.smash_boost if kind in ["smash","s1","s2","ultimate"] else 1.0)
					var blocked=other.blocking
					var actual=other.receive(damage,kind!="punch")
					impact_pause=.034 if kind in ["punch","kick"] else .068
					if other.last_defense=="PARRY":
						f.stun=.32
						f.stun_duration=.32
					f.combo+=1
					f.combo_timer=1.8
					if kind in ["punch","kick","smash"]:f.power=minf(100.0,f.power+10+actual*.25)
					other.position.x+=f.facing*(.18 if blocked else .36 if kind in ["punch","kick"] else .66)
					impact(other.position+Vector3(0,1.72,0),Color(f.data.color),kind,blocked)
					if kind in ["s1","s2","ultimate"]: elemental_fx(f.position+Vector3(0,1.35,0),other.position+Vector3(0,1.35,0),f.data.element,Color(f.data.color),kind)
					notice.text=(other.last_defense+"  " if other.last_defense!="" else attack_names[kind]+"  ")+str(roundi(actual))+" DMG"+("  •  "+str(f.combo)+" HIT COMBO" if f.combo>1 else "")
					if kind=="ultimate":banner.text=f.data.power.to_upper()+" CATACLYSM";cam_zoom=1.0
				else:
					notice.text="MISS"
			if f.attack_time>=f.duration:
				f.attack=""
				if f.buffered_attack!="" and f.buffer_time>0:
					var queued=f.buffered_attack
					f.buffered_attack=""
					f.begin_attack(queued)
				if banner.text!="":banner.text=""
	if mode=="training":
		for f in p:
			if f.hp<=0:f.hp=f.max_hp
	else:
		for i in range(2):
			if p[i].hp<=0:
				if not tag(i,true):
					finish(1-i)
					return
		if timer<=0:
			finish(0 if p[0].hp/p[0].max_hp>p[1].hp/p[1].max_hp else 1)
			return
	shake=move_toward(shake,0,delta*2.4)
	cam_zoom=move_toward(cam_zoom,0,delta*.8)
	var cx=(p[0].position.x+p[1].position.x)*.5
	var dist=absf(p[0].position.x-p[1].position.x)
	camera.position.x=lerpf(camera.position.x,cx,delta*4)+sin(Time.get_ticks_msec()*.04)*shake*.055
	camera.position.z=lerpf(camera.position.z,4.70+dist*.22-cam_zoom*.38,delta*4)
	camera.position.y=lerpf(camera.position.y,1.60+cam_zoom*.22,delta*4)
	camera.look_at(Vector3(cx,1.30,0))
	update_hud()
func update_hud():
	if not is_instance_valid(hud):return
	for i in range(2):
		var f=p[i]
		fighter_labels[i].text=f.data.name+("  •  "+str(team_index[i]+1)+"/3" if team_mode else "")
		health_bars[i].value=100.0*f.hp/f.max_hp
		power_bars[i].value=f.power
		guard_bars[i].value=f.guard
		power_labels[i].text="GUARD "+str(roundi(f.guard))+"  /  POWER "+str(int(f.power))+"%  /  "+("ULTIMATE READY" if f.power>=100 else "II READY" if f.power>=66 else "I READY" if f.power>=33 else "CHARGING")
	time_label.text="∞" if mode=="training" else str(maxi(0,ceili(timer)))
func pause_game():
	if not active:return
	paused=true
	active=false
	clear_menu()
	panel(menu,Vector2(410,176),Vector2(460,365))
	label(menu,"PAUSED",39,Vector2(435,190),Vector2(410,64),Color("#f9d690"),HORIZONTAL_ALIGNMENT_CENTER)
	button(menu,"Resume",Vector2(445,270),Vector2(390,59),resume_game)
	button(menu,"Restart fight",Vector2(445,340),Vector2(390,59),start_fight)
	button(menu,"Main menu",Vector2(445,410),Vector2(390,59),func():setup_preview();main_menu())
func resume_game():
	paused=false
	active=true
	clear_menu()
func finish(winner:int):
	active=false
	paused=false
	var reward=""
	if winner==0 and mode=="campaign":
		var before=int(save.state.coins)
		save.reward(level,level%5==0,true,p[0].hp>=p[0].max_hp-.1)
		reward="+"+str(int(save.state.coins)-before)+" coins  •  credits and XP earned"
	elif winner==0 and mode=="tournament":
		save.reward(tournament_round*5,tournament_round==5,false,false)
		reward="Tournament round cleared"
		if tournament_round==5:
			save.state.coins+=5000
			save.state.credits+=300
			save.save()
			reward="CHAMPION  •  5,000 bonus coins + 300 credits"
	update_hud()
	banner.text="K.O."
	clear_menu()
	panel(menu,Vector2(315,260),Vector2(650,310),.96)
	label(menu,"VICTORY" if winner==0 else "PLAYER 2 WINS" if mode in ["duel","tag"] else "DEFEAT",45,Vector2(335,272),Vector2(610,68),Color("#f9d690"),HORIZONTAL_ALIGNMENT_CENTER)
	label(menu,p[winner].data.name+" wins!",24,Vector2(335,345),Vector2(610,48),Color("#dcecff"),HORIZONTAL_ALIGNMENT_CENTER)
	label(menu,reward,17,Vector2(335,407),Vector2(610,43),Color("#f9d690"),HORIZONTAL_ALIGNMENT_CENTER)
	button(menu,"Retry",Vector2(335,486),Vector2(180,56),start_fight)
	button(menu,"Main menu",Vector2(745,486),Vector2(200,56),func():setup_preview();main_menu())
	if winner==0 and ((mode=="campaign" and level<100) or (mode=="tournament" and tournament_round<5)):
		button(menu,"NEXT",Vector2(533,486),Vector2(194,56),func():
			if mode=="campaign":level+=1
			else:tournament_round+=1
			start_fight())
func light_flash(pos:Vector3,c:Color,intensity:float):
	var lamp=OmniLight3D.new()
	add_child(lamp)
	lamp.position=pos+Vector3(0,.12,.3)
	lamp.light_color=c
	lamp.light_energy=intensity
	lamp.omni_range=3.6
	var tw=create_tween()
	tw.tween_property(lamp,"light_energy",0.0,.27)
	tw.tween_callback(lamp.queue_free)

func burst_disc(pos:Vector3,c:Color,radius:float,rings:bool):
	var sh=Shader.new()
	sh.code="""shader_type spatial;
render_mode unshaded, blend_add, depth_draw_never, cull_disabled;
uniform vec4 tint:source_color=vec4(1.);
uniform bool shock=false;
uniform float fade=1.;
void fragment(){
vec2 p=UV*2.-1.;
float d=length(p);
float core=exp(-d*d*18.);
float edge=exp(-pow((d-.60)*18.,2.))* .78 + exp(-pow((d-.60)*5.,2.))*.10;
float pulse=shock?edge:core;
ALBEDO=tint.rgb*1.35;
ALPHA=pulse*fade*max(0.,1.-pow(d,8.));
}
"""
	var m=ShaderMaterial.new()
	m.shader=sh
	m.set_shader_parameter("tint",c)
	m.set_shader_parameter("shock",rings)
	var quad=MeshInstance3D.new()
	var mesh=QuadMesh.new()
	mesh.size=Vector2.ONE*radius*2
	quad.mesh=mesh
	quad.material_override=m
	quad.cast_shadow=GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	add_child(quad)
	quad.position=pos
	quad.look_at(camera.position)
	if rings:quad.scale=Vector3.ONE*.15
	var tw=create_tween().set_parallel(true)
	tw.tween_property(quad,"scale",Vector3.ONE*(1.4 if rings else 1.1),.37)
	tw.tween_method(func(v):m.set_shader_parameter("fade",v),1.0,0.0,.40)
	tw.chain().tween_callback(quad.queue_free)

func impact(pos:Vector3,c:Color,kind:String,blocked:bool):
	shake=.10 if blocked else .72 if kind in ["s2","ultimate"] else .27
	var scale_fx=2.3 if kind=="ultimate" else 1.1 if kind in ["s1","s2","smash"] else .45
	var m=StandardMaterial3D.new()
	m.albedo_color=c.lightened(.45)
	m.emission_enabled=true
	m.emission=c
	m.emission_energy_multiplier=1.5
	m.shading_mode=BaseMaterial3D.SHADING_MODE_UNSHADED
	var mesh=BoxMesh.new()
	mesh.size=Vector3(.022,.022,.21)
	for i in range(9 if scale_fx<1 else 23):
		var spark=MeshInstance3D.new()
		spark.mesh=mesh
		spark.material_override=m
		spark.cast_shadow=GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		add_child(spark)
		spark.position=pos
		var dir=Vector3(randf_range(-1,1),randf_range(-.2,1),randf_range(-1,1)).normalized()
		spark.look_at(pos+dir)
		var t=create_tween().set_parallel(true)
		t.tween_property(spark,"position",pos+dir*scale_fx*randf_range(.6,1.9),.30+randf()*.2)
		t.tween_property(spark,"scale",Vector3.ZERO,.42)
		t.chain().tween_callback(spark.queue_free)
	burst_disc(pos,c,scale_fx,true)
	burst_disc(pos,c.lightened(.45),scale_fx*.62,false)
	light_flash(pos,c,.7+scale_fx*1.1)
	play_hit(scale_fx)
func play_hit(force:float):
	if not sound_on:return
	var stream=AudioStreamWAV.new()
	stream.mix_rate=22050
	stream.format=AudioStreamWAV.FORMAT_16_BITS
	var arr=PackedByteArray()
	var frames=int(22050*.23)
	arr.resize(frames*2)
	for i in range(frames):
		var t=float(i)/22050.0
		var amp=exp(-t*24.0)
		var v=clampi(int((sin(t*TAU*(72.0/force))*0.72+randf_range(-.28,.28))*amp*18000),-32768,32767)
		arr.encode_s16(i*2,v)
	stream.data=arr
	for a in voices:
		if not a.playing:a.stream=stream;a.play();break
func self_test():
	assert(roster.size()==42)
	assert(Roster.ARENAS.size()==10)
	assert(save.unlock(3,800))
	assert(save.improve(0,0))
	mode="campaign"
	level=1
	start_fight()
	countdown=0
	p[0].position.x=-.7
	p[1].position.x=.7
	var before=p[1].hp
	assert(p[0].begin_attack("punch"))
	for i in range(24):
		_process(.02)
	assert(p[1].hp<before)
	p[0].power=100
	p[0].attack=""
	p[0].stun=0
	p[0].blocking=false
	assert(p[0].begin_attack("ultimate"))
	p[1].stun=0
	p[1].attack=""
	p[1].guard=100
	p[1].set_guard(false)
	p[1].set_guard(true)
	assert(p[1].receive(20.0,false)<3.0 and p[1].last_defense=="PARRY")
	p[1].guard_age=.4
	p[1].guard=1.0
	p[1].receive(20.0,true)
	assert(p[1].last_defense=="GUARD BREAK" and p[1].guard_lock>0)
	p[0].attack=""
	p[0].stun=0
	assert(p[0].begin_attack("punch"))
	p[0].attack_time=p[0].duration*.7
	assert(not p[0].begin_attack("kick") and p[0].buffered_attack=="kick")
	mode="tag"
	start_fight()
	countdown=0
	assert(tag(0,false))
	assert(team_index[0]==1)
	mode="training"
	start_fight()
	assert(p.size()==2)
	levels_menu()
	shop_menu()
	upgrade_menu(0)
	assert(lan.start().length()>0)
	lan.stop()
	print("PASS roster, unlock, upgrades, combat damage, special attack, parry, guard break, combo buffer, tag, menus and LAN start")
	get_tree().quit()

func bolt_segment(core:SurfaceTool,glow:SurfaceTool,a:Vector3,b:Vector3,width:float):
	var normal=(b-a).cross(Vector3(0,0,1)).normalized()
	for pair in [[core,width],[glow,width*4.8]]:
		var v=normal*float(pair[1])
		for point in [a-v,b+v,a+v,a-v,b-v,b+v]:pair[0].add_vertex(point)

# A textured flowing, tapered slab of hot plasma, plus two crossing planes
# and a ground-level shockwave. It is spawned by the normal hit resolver.
func flame_stream(origin:Vector3,target:Vector3,color:Color,boost:float):
	var sh=Shader.new()
	sh.code="""shader_type spatial;
render_mode unshaded,blend_add,depth_draw_never,cull_disabled;
uniform vec4 fire:source_color;
uniform float fade=1.0;
float h(vec2 p){return fract(sin(dot(p,vec2(113.4,237.1)))*43758.5453);}
float n(vec2 p){vec2 i=floor(p),f=fract(p);f=f*f*(3.-2.*f);return mix(mix(h(i),h(i+vec2(1,0)),f.x),mix(h(i+vec2(0,1)),h(i+vec2(1,1)),f.x),f.y);}
void fragment(){
 vec2 uv=UV;
 float wind=n(vec2(uv.x*12.-TIME*17.,uv.y*7.))*.38+n(vec2(uv.x*29.-TIME*25.,uv.y*18.))*.17;
 float band=1.-abs(uv.y*2.-1.+sin(uv.x*19.-TIME*13.)*.11);
 float end=sin(uv.x*3.14159265);
 float flame=smoothstep(.40,.79,band+wind-.28)*pow(max(0.,end),.42);
 vec3 c=mix(fire.rgb,vec3(1.,.83,.38),smoothstep(.35,.91,flame));
 ALBEDO=c*1.5;
 ALPHA=flame*fade*.82;
}
"""
	var m=ShaderMaterial.new()
	m.shader=sh
	m.set_shader_parameter("fire",color)
	var d=target-origin
	for j in range(2):
		var q=QuadMesh.new()
		q.size=Vector2(d.length()+.48,.75*boost)
		var obj=MeshInstance3D.new()
		obj.mesh=q
		obj.material_override=m
		obj.cast_shadow=GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		add_child(obj)
		obj.position=(origin+target)*.5
		obj.rotation=Vector3(PI*.35*j,0,atan2(d.y,d.x))
		var tw=create_tween()
		tw.tween_method(func(v):m.set_shader_parameter("fade",v),1.0,0.0,.45)
		tw.tween_callback(obj.queue_free)

func ground_shock(center:Vector3,color:Color,boost:float):
	var ring=TorusMesh.new()
	ring.inner_radius=.55
	ring.outer_radius=.58
	ring.rings=36
	ring.ring_segments=6
	var obj=MeshInstance3D.new()
	obj.mesh=ring
	var mat=StandardMaterial3D.new()
	mat.shading_mode=BaseMaterial3D.SHADING_MODE_UNSHADED
	mat.transparency=BaseMaterial3D.TRANSPARENCY_ALPHA
	mat.blend_mode=BaseMaterial3D.BLEND_MODE_ADD
	mat.albedo_color=Color(color.r,color.g,color.b,.72)
	mat.emission_enabled=true
	mat.emission=color
	mat.emission_energy_multiplier=2.2
	obj.material_override=mat
	obj.cast_shadow=GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	add_child(obj)
	obj.position=Vector3(center.x,.075,center.z)
	obj.scale=Vector3(.3,.5,.3)
	var tw=create_tween().set_parallel(true)
	tw.tween_property(obj,"scale",Vector3(2.7*boost,.48,2.7*boost),.61)
	tw.tween_property(mat,"albedo_color",Color(color.r,color.g,color.b,0),.61)
	tw.chain().tween_callback(obj.queue_free)


func elemental_fx(origin:Vector3,target:Vector3,element:int,c:Color,kind:String):
	var boost=1.9 if kind=="ultimate" else 1.3 if kind=="s2" else 1.0
	ground_shock(target,c,boost)
	if kind in ["s2","ultimate"]:ground_shock(origin,c,boost*.8)
	var material=StandardMaterial3D.new()
	material.albedo_color=c.lightened(.72)
	material.emission_enabled=true
	material.emission=c
	material.emission_energy_multiplier=2.8
	material.shading_mode=BaseMaterial3D.SHADING_MODE_UNSHADED
	material.cull_mode=BaseMaterial3D.CULL_DISABLED
	if element==0:
		var core=SurfaceTool.new()
		var glow=SurfaceTool.new()
		core.begin(Mesh.PRIMITIVE_TRIANGLES)
		glow.begin(Mesh.PRIMITIVE_TRIANGLES)
		for j in range(8 if kind=="ultimate" else 4):
			var start=origin+Vector3(0,randf_range(-.14,.14),randf_range(-.12,.12))
			var end=target+Vector3(0,randf_range(-.24,.24),0)
			var points=[start]
			for i in range(1,13):
				var t=float(i)/13.0
				points.append(start.lerp(end,t)+Vector3(0,randf_range(-.26,.26)*boost,randf_range(-.14,.14))*sin(t*PI))
			points.append(end)
			for i in range(1,points.size()):
				bolt_segment(core,glow,points[i-1],points[i],.013*boost)
				if i%3==0 and i<points.size()-1:
					var root:Vector3=points[i]
					for k in range(1,4):
						var branch=root+Vector3(randf_range(-.10,.10),(.11 if j%2==0 else -.13)*boost,randf_range(-.09,.09))
						bolt_segment(core,glow,root,branch,.004*boost)
						root=branch
		var aura_mat=StandardMaterial3D.new()
		aura_mat.shading_mode=BaseMaterial3D.SHADING_MODE_UNSHADED
		aura_mat.transparency=BaseMaterial3D.TRANSPARENCY_ALPHA
		aura_mat.blend_mode=BaseMaterial3D.BLEND_MODE_ADD
		aura_mat.cull_mode=BaseMaterial3D.CULL_DISABLED
		aura_mat.albedo_color=Color(c.r,c.g,c.b,.42)
		var core_mat=material
		core_mat.albedo_color=c.lightened(.81)
		for pair in [[glow,aura_mat],[core,core_mat]]:
			var obj=MeshInstance3D.new()
			obj.mesh=pair[0].commit()
			obj.material_override=pair[1]
			obj.cast_shadow=GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
			add_child(obj)
			var tw=create_tween()
			tw.tween_interval(.31)
			tw.tween_callback(obj.queue_free)
		burst_disc(origin,c,.60*boost,false)
		burst_disc(target,c,.72*boost,true)
	else:
		if element in [1,3,4]:flame_stream(origin,target,c,boost)
		for i in range(12 if boost<1.5 else 23):
			var at=origin.lerp(target,float(i)/12.0)+Vector3(randf_range(-.32,.32),randf_range(-.42,.42),randf_range(-.16,.16))
			if element in [2,5]:
				var fx=MeshInstance3D.new()
				var crystal=PrismMesh.new()
				crystal.size=Vector3(.075,.31,.075)*boost
				fx.mesh=crystal
				fx.material_override=material
				fx.cast_shadow=GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
				add_child(fx)
				fx.position=at
				fx.rotation=Vector3(randf()*PI,randf()*PI,randf()*PI)
				var tw=create_tween().set_parallel(true)
				tw.tween_property(fx,"position",at+Vector3(randf_range(-.5,.5),.75,0)*boost,.45)
				tw.tween_property(fx,"scale",Vector3.ZERO,.45)
				tw.chain().tween_callback(fx.queue_free)
			else:
				burst_disc(at,c,randf_range(.18,.36)*boost,false)
	light_flash(target,c,2.4*boost)

func _input(event):
	if not active or paused or not show_touch: return
	if event is InputEventScreenTouch:
		var i=event.index
		if event.pressed:
			var mouse_pos=event.position
			var who=1 if mode in ["duel","tag"] and mouse_pos.x>=655 else 0
			var anchor=Vector2(655 if who==1 else 20,560)
			var q=mouse_pos-anchor
			if q.x>=0 and q.x<594 and q.y>=0 and q.y<116:
				var idx=int(q.x/99)+int(q.y/58)*6
				var acts=["left","right","jump","block","punch","kick","smash","s1","s2","ultimate","tag"]
				if idx<acts.size():
					finger_actions[i]=[who,acts[idx]]
					touch[who][acts[idx]]=true
					attempt(who,acts[idx])
					get_viewport().set_input_as_handled()
		elif finger_actions.has(i):
			var saved=finger_actions[i]
			touch[saved[0]].erase(saved[1])
			finger_actions.erase(i)
			get_viewport().set_input_as_handled()
