extends SceneTree
## Brings a model edited in the 液化室 web page back into the game.
## Usage: godot --headless --path . -s res://tools/import_model.gd -- <edited.gltf> <res://assets/models/target.glb>
func _initialize() -> void: call_deferred("run")
func run() -> void:
	var args = OS.get_cmdline_user_args()
	var src: String = args[0]
	if not src.ends_with(".gltf"):
		var copy = src.get_basename().get_basename()+".gltf"
		DirAccess.copy_absolute(src,copy)
		src = copy
	var doc = GLTFDocument.new()
	var state = GLTFState.new()
	var err = doc.append_from_file(src,state)
	if err == OK:
		var scene = doc.generate_scene(state)
		var out = GLTFDocument.new()
		var out_state = GLTFState.new()
		err = out.append_from_scene(scene,out_state)
		if err == OK: err = out.write_to_filesystem(out_state,args[1])
	print("IMPORT MODEL: ",error_string(err)," -> ",args[1])
	quit(0 if err == OK else 1)
