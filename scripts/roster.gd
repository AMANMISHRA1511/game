extends RefCounted
const ELEMENTS = ["Storm","Ember","Frost","Void","Solar","Terra"]
const COLORS = ["#54c8ff","#ff6439","#76f4e5","#c68cff","#ffd76a","#97d66e"]
const NAMES = [["Raiden Vale","Kairo Ash","Yuki Voss","Nyx Kade","Sol Ardent","Rook Atlas"],["Jin Tempest","Akio Blaze","Fuyumi Rei","Zev Noctis","Astra Dawn","Gaia Thorn"],["Volt Ronin","Crimson Ryu","Glacier Zen","Eclipse Ren","Helios Wren","Jade Titan"],["Cyclone Shiro","Pyre Kaen","Tundra Sora","Phantom Kai","Aurora Rex","Obsidian Taro"],["Tempest Sovereign","Phoenix Regent","Absolute Zero","Abyss Monarch","Celestial Apex","Mountain King"],["Skybreaker Ren","Ashen Akira","Crystal Suki","Specter Nao","Sunblade Haru","Ironwood Ken"],["Thunder Zenith","Inferno Oni","Arctic Sage","Nightfall Shin","Radiant Rei","Granite Shogun"]]
const HAIRS=["#c1d9ec","#3c2220","#e8edf3","#2c223e","#e6c285","#39372e"]
const SKINS=["#bd9176","#a86d50","#eac0a4","#ac8d83","#c58a56","#966749"]
const ARENAS=["Cinder Citadel","Frozen Spire","Neon District","Sky Sanctum","Moon Bastion","Jade Ravine","Dune Cathedral","Obsidian Vault","Aurora Bridge","Celestial Gate"]
static func all() -> Array:
	var a=[]
	for tier in range(NAMES.size()):
		for e in range(6):
			var id=tier*6+e
			a.append({"id":id,"name":NAMES[tier][e],"element":e,"power":ELEMENTS[e],"color":COLORS[e],"hair":HAIRS[e],"skin":SKINS[e],"tier":tier,"price":0 if id<3 else 800+tier*1500+e*200})
	return a
