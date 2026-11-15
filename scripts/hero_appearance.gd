extends RefCounted

const FORMAT = "yuanyuan-appearance"
const SCHEMA = preload("res://data/appearance.json")
const Modifier = preload("res://scripts/plush_pose.gd")
const LEGACY_FIELDS = ["bodyWidth","bodyHeight","bodyDepth","earSize","trunkLength","legSize","furColor"]
const COLOR_FIELDS = {"Rosewater plush":"furColor","Inner ear velvet":"furColor","Rose stitch":"furColor","Ivory ribbon linen":"bowColor","Cocoa embroidery":"eyeColor"}

static func defaults() -> Dictionary:
	var profile := {}
	for field in SCHEMA.data: profile[field.key] = field.default
	return profile

static func decode(value: Variant) -> Dictionary:
	if not value is Dictionary or value.get("format","") != FORMAT or value.get("version",0) not in [1,2]: return {}
	var fields = value.get("profile")
	if not fields is Dictionary: return {}
	var result = defaults()
	for field in SCHEMA.data:
		var key = field.key
		if value.version == 1 and not LEGACY_FIELDS.has(key): continue
		var v = fields.get(key)
		if field.kind == "color":
			if not v is String or v.length() != 7 or not v.begins_with("#") or not Color.html_is_valid(v): return {}
		elif typeof(v) not in [TYPE_INT,TYPE_FLOAT] or not is_finite(float(v)) or v < field.min or v > field.max: return {}
		result[key] = v
	return result

static func read_file(path: String) -> Dictionary:
	var file = FileAccess.open(path,FileAccess.READ)
	if not file or file.get_length() > 8192: return {}
	return decode(JSON.parse_string(file.get_as_text()))

static func apply(plush: Node3D, profile: Dictionary) -> void:
	var reference = defaults()
	plush.scale = Vector3(profile.bodyWidth,profile.bodyHeight,profile.bodyDepth)*0.88
	var skeleton: Skeleton3D = plush.find_children("*","Skeleton3D",true,false)[0]
	var modifier = skeleton.get_node_or_null("Tailoring")
	if not modifier:
		modifier = Modifier.new()
		modifier.name = "Tailoring"
		skeleton.add_child(modifier)
	modifier.configure(skeleton,profile)
	for instance in plush.find_children("*","MeshInstance3D",true,false):
		var nap=instance.find_blend_shape_by_name(&"Nap")
		if nap >= 0: instance.set_blend_shape_value(nap,profile.furLength-1.0)
		for i in instance.mesh.get_surface_count():
			var base = instance.mesh.surface_get_material(i)
			if not base is StandardMaterial3D or not COLOR_FIELDS.has(base.resource_name): continue
			var key=COLOR_FIELDS[base.resource_name]
			var tint=Color(profile[key]).srgb_to_linear()
			var dye=Color(reference[key]).srgb_to_linear()
			var pigment=(base.albedo_color.srgb_to_linear()*tint/dye).linear_to_srgb()
			var material=instance.get_active_material(i)
			if material is ShaderMaterial: material.set_shader_parameter("pigment",pigment)
