extends SkeletonModifier3D
## Rest-space adjustments, evaluated after animation. Godot restores the unmodified
## pose before the next animation tick, including frames on which playback pauses.
var tweaks: Array[Dictionary] = []

func configure(skeleton: Skeleton3D, p: Dictionary) -> void:
	tweaks.clear()
	for bone in ["Head","EarL","EarR","Trunk0","Trunk1","Trunk2","Trunk3","Front","Back","EyeL","EyeR","Bow"]:
		var scale_factor := Vector3.ONE
		var offset := Vector3.ZERO
		var degrees := 0.0
		match bone:
			"Head": scale_factor *= p.headSize
			"EarL","EarR":
				scale_factor = Vector3(1,p.earLength,p.earWidth)*p.earSize
				degrees = p.earTilt
				offset.z = p.earForward
			"Trunk0": scale_factor = Vector3(p.trunkWidth,1,p.trunkWidth)*p.trunkLength
			"Trunk1","Trunk2","Trunk3": degrees = p.trunkCurl*.45
			"Front","Back":
				scale_factor = Vector3(p.footWidth,p.frontLength if bone=="Front" else p.backLength,p.footWidth)*p.legSize
				offset.z = p.footSpacing*(.5 if bone=="Front" else -.5)
			"EyeL","EyeR":
				scale_factor *= p.eyeSize
				offset = Vector3(0,p.eyeHeight,p.eyeForward)
			"Bow":
				scale_factor *= p.bowSize
				offset = Vector3(0,p.bowHeight,p.bowForward)
				degrees = p.bowTilt
		if scale_factor.is_equal_approx(Vector3.ONE) and offset == Vector3.ZERO and is_zero_approx(degrees): continue
		var id=skeleton.find_bone(bone)
		var parent=skeleton.get_bone_parent(id)
		var parent_rest=skeleton.get_bone_global_rest(parent).basis
		tweaks.append({"id":id,"scale":scale_factor,"offset":parent_rest.inverse()*offset,"turn":Quaternion(Vector3.RIGHT,deg_to_rad(degrees))})
	active = not tweaks.is_empty()

func _process_modification_with_delta(_delta: float) -> void:
	var skeleton = get_skeleton()
	for change in tweaks:
		var id: int = change.id
		skeleton.set_bone_pose_position(id,skeleton.get_bone_pose_position(id)+change.offset)
		skeleton.set_bone_pose_rotation(id,skeleton.get_bone_pose_rotation(id)*change.turn)
		skeleton.set_bone_pose_scale(id,skeleton.get_bone_pose_scale(id)*change.scale)
