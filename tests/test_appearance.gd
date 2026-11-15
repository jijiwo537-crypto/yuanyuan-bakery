extends SceneTree
const Profile=preload("res://scripts/hero_appearance.gd")
var failures:=0

func check(ok:bool,message:String):
	if not ok:
		failures+=1
		printerr("FAIL ",message)

func _initialize():
	call_deferred("run")

func run():
	var defaults=Profile.defaults()
	var old={}
	for key in Profile.LEGACY_FIELDS: old[key]=defaults[key]
	old.earSize=1.08
	var migrated=Profile.decode({"format":Profile.FORMAT,"version":1,"profile":old})
	check(migrated.size()==28 and migrated.bowSize==1 and migrated.earSize==1.08,"older exports acquire new defaults")
	var p=defaults.duplicate()
	p.trunkCurl=20; p.earSize=1.11; p.eyeForward=.05; p.bowTilt=-17; p.furLength=1.37; p.bowColor="#abdff0"
	check(Profile.decode({"format":Profile.FORMAT,"version":2,"profile":p})==p,"advanced settings round trip")
	check(Profile.decode({"format":Profile.FORMAT,"version":2,"profile":old}).is_empty(),"incomplete v2 profiles are declined")
	for file in ["yuanyuan","yuanyuan_mobile"]:
		var hero=load("res://assets/models/"+file+".glb").instantiate()
		root.add_child(hero)
		Profile.apply(hero,p)
		var bones=hero.find_children("*","Skeleton3D",true,false)[0]
		var modifier=bones.get_node("Tailoring")
		check(modifier.tweaks.size()>=8 and modifier.active,"adjustments on "+file)
		var mesh=hero.find_children("*","MeshInstance3D",true,false)[0]
		check(is_equal_approx(mesh.get_blend_shape_value(mesh.find_blend_shape_by_name(&"Nap")),.37),"fur length on "+file)
		Profile.apply(hero,defaults)
		check(not modifier.active and mesh.get_blend_shape_value(0)==0,"default restored on "+file)
		root.remove_child(hero);hero.free()
	print("APPEARANCE TEST: ",failures," failures")
	quit(1 if failures else 0)
