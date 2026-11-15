extends SkeletonModifier3D
## Fixed shape refinements for the main 圓圓, applied after animation:
## a slimmer head seen from the front, and the bow sitting snug on the head.
const HEAD_WIDTH = 0.86
## Bow nudge toward the crown, in model space (metres).
const BOW_SNUG = Vector3(-0.06,-0.07,-0.02)
var head_id = -1
var bow_id = -1
var bow_offset = Vector3.ZERO

func setup(skeleton: Skeleton3D) -> void:
	head_id = skeleton.find_bone("Head")
	bow_id = skeleton.find_bone("Bow")
	if bow_id >= 0:
		var parent_rest = skeleton.get_bone_global_rest(skeleton.get_bone_parent(bow_id)).basis
		bow_offset = parent_rest.inverse()*BOW_SNUG
	active = head_id >= 0

func _process_modification_with_delta(_delta: float) -> void:
	var skeleton = get_skeleton()
	if head_id >= 0: skeleton.set_bone_pose_scale(head_id,skeleton.get_bone_pose_scale(head_id)*Vector3(HEAD_WIDTH,1,1))
	if bow_id >= 0:
		skeleton.set_bone_pose_position(bow_id,skeleton.get_bone_pose_position(bow_id)+bow_offset)
		# Undo the head's narrowing on the bow so it keeps its shape.
		skeleton.set_bone_pose_scale(bow_id,skeleton.get_bone_pose_scale(bow_id)*Vector3(1.0/HEAD_WIDTH,1,1))
