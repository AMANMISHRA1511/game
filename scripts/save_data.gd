extends RefCounted
const PATH="user://stormbound_progress.json"
var state={"coins":1500,"credits":0,"xp":0,"unlocked":[0,1,2],"upgrades":{},"campaign":1,"wins":0,"last_login":"","auras":[]}
func load_data():
	if FileAccess.file_exists(PATH):
		var f=FileAccess.open(PATH,FileAccess.READ)
		var v=JSON.parse_string(f.get_as_text())
		if v is Dictionary:
			for k in state.keys():
				if v.has(k): state[k]=v[k]
	var date=Time.get_date_string_from_system()
	if state.last_login!=date:
		state.last_login=date
		state.coins+=250
	save()
func save():
	if "--test" in OS.get_cmdline_user_args(): return
	var f=FileAccess.open(PATH,FileAccess.WRITE)
	if f: f.store_string(JSON.stringify(state))
func upgrades(id: int) -> Array:
	var key=str(id)
	return state.upgrades.get(key,[0,0,0,0,0]).duplicate()
func unlock(id: int, cost: int) -> bool:
	if id in state.unlocked: return true
	if state.coins < cost: return false
	state.coins-=cost
	state.unlocked.append(id)
	save()
	return true
func improve(id: int, stat: int) -> bool:
	if not id in state.unlocked: return false
	var lv=upgrades(id)
	var cost=300+int(lv[stat])*220
	if lv[stat]>=10 or state.coins<cost: return false
	lv[stat]+=1
	state.coins-=cost
	state.upgrades[str(id)]=lv
	save()
	return true
func reward(level: int, boss: bool, first: bool, perfect: bool):
	state.coins+=200+level*12+(650 if boss else 0)+(250 if perfect else 0)
	state.credits+=15+(65 if boss else 0)
	state.xp+=100+level*5
	state.wins+=1
	if first and level==int(state.campaign) and level<100:
		state.campaign=level+1
	save()

func buy_aura(id: int) -> bool:
	if not id in state.unlocked or id in state.auras or state.credits<120: return false
	state.credits-=120
	state.auras.append(id)
	save()
	return true
