extends RefCounted
# Source poses are canonical global quaternions. Correct the canonical limb
# directions to each mesh's bind pose, then solve into its actual parent space.
static var library:Dictionary={}
var skeleton:Skeleton3D
var bindings:Array=[]
func _init(s:Skeleton3D):
	skeleton=s
	if library.is_empty():
		library=JSON.parse_string(FileAccess.get_file_as_string("res://assets/animations/combat_motion.json"))
	var names=library.get("bones",[])
	for n in range(names.size()):
		var name:String=names[n]
		var id=skeleton.find_bone(name)
		if id<0:continue
		var rest=skeleton.get_bone_global_rest(id)
		var correction=Quaternion.IDENTITY
		if library.directions.has(name):
			var children=skeleton.get_bone_children(id)
			if not children.is_empty():
				var direction=skeleton.get_bone_global_rest(children[0]).origin-rest.origin
				var d=library.directions[name]
				var src=Vector3(d[0],d[1],d[2])
				if direction.length_squared()>.00001:correction=Quaternion(direction.normalized(),src.normalized())
		bindings.append({"id":id,"idx":n,"rest":correction*rest.basis.orthonormalized().get_rotation_quaternion(),"name":name})
	bindings.sort_custom(func(a,b):return a.id<b.id)
func quat(v:Array)->Quaternion:
	return Quaternion(v[0],v[1],v[2],v[3]).normalized()
func apply(key:String,t:float,weight:float,legs_only=false,align_hit=false):
	if weight<.001 or not library.get("clips",{}).has(key):return
	var clip=library.clips[key]
	if align_hit:
		t=lerpf(0.0,float(clip.peak),t/.40) if t<.40 else lerpf(float(clip.peak),1.0,(t-.40)/.60)
	var frames=clip.frames
	var sample=clampf(t,0.0,1.0)*(frames.size()-1)
	var lo=floori(sample)
	var hi=mini(lo+1,frames.size()-1)
	var blend=sample-lo
	for b in bindings:
		var name:String=b.name
		if legs_only and not (name.contains("Leg") or name.contains("Foot")):continue
		var bone:int=b.id
		var rotation=quat(frames[lo][b.idx]).slerp(quat(frames[hi][b.idx]),blend)*b.rest
		var parent=skeleton.get_bone_parent(bone)
		if parent>=0:rotation=skeleton.get_bone_global_pose(parent).basis.orthonormalized().get_rotation_quaternion().inverse()*rotation
		var w=weight * (.65 if name.contains("Hand") or name.contains("Shoulder") else 1.0)
		skeleton.set_bone_pose_rotation(bone,skeleton.get_bone_pose_rotation(bone).slerp(rotation.normalized(),w))
