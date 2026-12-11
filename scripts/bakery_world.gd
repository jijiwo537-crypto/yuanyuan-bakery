class_name BakeryWorld
extends Node3D

signal tapped(kind: String, index: int)
signal ground_tapped(point: Vector3)
signal landed
signal arrived(action: String, index: int)
var camera: Camera3D
var people: Array[Node3D] = []
var customer_root: Node3D
var manager: Node3D
var helper: Node3D
var cake_root: Node3D
var prize_root: Node3D
var display_root: Node3D
var steam: Array[Node3D] = []
var sparkles: Array[Node3D] = []
var t = 0.0
var orbit = 0.0
var target_orbit = 0.0
var zoom = 15.8
var atmosphere: ShaderMaterial
var plush: Node3D
var painted_materials := {}
const InkCamera = preload("res://scripts/ink_camera.gd")
const Appearance = preload("res://scripts/hero_appearance.gd")
var is_baking = false
var reduced_motion = false
var reveal_power = 0.0
var font = preload("res://assets/fonts/NotoSansTC-Regular.otf")
var mats: Dictionary = {}
var last_guests: Array = []
var last_equipped = "!"
var last_stock = -1
var room_extra: Node3D
var door: Node3D
var departing: Array[Node3D] = []
var animator: AnimationPlayer
var current_animation = ""
var carry_root: Node3D
var last_cargo: Array = [-1]
var navigation = AStarGrid2D.new()
## The room's fixed obstacles (data/navgrid.json); furniture is stamped on top.
var nav_base := PackedByteArray()
## Metres from each cell to the nearest obstacle.
var nav_dist := PackedFloat32Array()
var nav_component := PackedInt32Array()
## Everyone keeps this far from walls and furniture: a real "air wall" the
## width of a plush body, so nobody brushes through chairs or table edges.
const WALK_R = 0.30
## Where each kind of order is made. `stand` is where Yuanyuan works, `face`
## what she turns to, `glow` where the finished dish appears.
const STATIONS = {
	"oven": {"stand":Vector3(3.05,0.12,0.3),"face":Vector3(3.05,0.9,-1.0),"glow":Vector3(3.0,1.5,-0.95),"label":"烤箱"},
	"bar": {"stand":Vector3(4.05,0.12,-3.55),"face":Vector3(5.4,1.2,-3.6),"glow":Vector3(4.95,1.45,-3.6),"label":"飲料吧"},
	"prep": {"stand":Vector3(1.95,0.12,-3.2),"face":Vector3(0.6,1.2,-3.2),"glow":Vector3(1.05,1.45,-3.2),"label":"裝飾檯"},
	"display": {"stand":Vector3(-1.4,0.12,0.25),"face":Vector3(-1.4,1.2,-0.8),"glow":Vector3(-1.4,1.55,-0.75),"label":"展示櫃"},
}
var active_station = ""
var station_halo: MeshInstance3D
var station_mat: ShaderMaterial
var station_tick = 0.0
const PROP_RADIUS = {"gacha":0.42,"pedestal":0.52,"plant":0.3}
const FLOOR_LAMPS = [Vector3(6.35,0.12,3.1),Vector3(6.35,0.12,5.7),Vector3(-6.45,0.12,6.0)]
## Window-side flower pots that arrive with the last two expansions.
const POTS = [[4,Vector3(-0.75,0.24,5.5)],[4,Vector3(3.1,0.24,5.5)],[5,Vector3(-4.7,0.24,5.5)]]
var layout: Dictionary = {}
var dining_level = -1
var table_nodes: Array = []
var prop_nodes := {}
var synced_once = false
var walker_cache: Array = []
var walker_frame = -1
var path: Array[Vector3] = []
var manager_blocked = 0.0
var destination_action = ""
var destination_index = 0
var path_marker: Node3D
var is_cooking = false
var chairs: Array = []
var tables: Array = []
var fx: WorldFX
var door_open_request = false
var counter_items: Array = []
var oven_node: Node3D
var sign_node: Node3D
var state_ref: BakeryState
var diners: Array = []
var dirty_plates: Array = []
signal plate_left(chair_index: int)
var shake = 0.0
var closed = true
var sun: DirectionalLight3D
var env: Environment
var window_material: ShaderMaterial
var lamp_materials: Array = []
var outdoor: Outdoor
var ambience: Ambience
var shafts: LightShafts
var river: River
var lake: Lake
var step_timer = 0.0
var nav_origin = Vector2.ZERO
var nav_cell = 0.15
var nav_size = Vector2i.ZERO
const GLASS_LAYER = 2
const ENTRANCE = Vector3(-6.55,0.12,3.75)
const OUTSIDE = Vector3(-7.7,0.12,3.75)
signal guest_arrived(slot: int)
## When the next guest may come through the door, on the world clock `t`
## (game time, so it follows pauses and time scale like everything else).
var next_arrival_time := 0.0
var arrival_timer_armed := false
const ARRIVAL_GAP := 1.75

## The doorway lane, from just outside the door to a step inside the shop.
## Guests spawn outside it and leave past it, so the lane is the only place
## arrivals and departures can meet.
func in_door_passage(pos: Vector3) -> bool:
	return pos.x > -7.95 and pos.x < -5.55 and absf(pos.z-ENTRANCE.z) < 0.9



## The doorway is one lane wide. Several guests may use it at once as long as
## they all go the same way, one after another; people going the other way
## wait until it is clear. Departures go first, so an arrival never traps
## someone leaving against the door. (Before, arrivals and departures met in
## the lane, pushed each other to a standstill and stayed there.)
var door_users: Array = []
var door_way = ""
var door_waiting_exit = 0.0

func reserve_door(actor: GuestActor) -> bool:
	door_users = door_users.filter(func(u): return is_instance_valid(u) and not u.is_queued_for_deletion())
	if door_users.has(actor): return true
	if actor.state == "exit": door_waiting_exit = t
	if door_users.is_empty():
		# Arrivals hold back while someone has just been waiting to leave.
		if actor.state == "enter" and t-door_waiting_exit < 0.3: return false
		door_way = actor.state
	elif door_way != actor.state or door_users.size() >= 3: return false
	else:
		# Keep a body's length behind the last one in.
		var last: GuestActor = door_users.back()
		if last.position.distance_to(actor.position) < 0.85: return false
		if actor.state == "enter" and t-door_waiting_exit < 0.3: return false
	door_users.append(actor)
	actor.set_meta("door_since",t)
	return true

func release_door(actor: GuestActor) -> void:
	door_users.erase(actor)

func holds_door(actor: Node) -> bool:
	return door_users.has(actor)

## Safety net: someone holding the lane far longer than a crossing takes
## lets it go.
func check_door() -> void:
	for u in door_users.duplicate():
		if not is_instance_valid(u) or t-float(u.get_meta("door_since",t)) > 8.0: door_users.erase(u)

func play_animation(clip: String) -> void:
	if not is_instance_valid(animator) or current_animation == clip: return
	if animator.has_animation(clip):
		animator.play(clip,0.18,1.3 if clip == "walk" else 1.0)
		current_animation = clip

## Walkable grid. The fixed room comes from data/navgrid.json (tools/bake_nav.gd);
## tables, chairs and props are stamped in from the current floor plan, then a
## distance field keeps every walker a body's width away from all of it.
func build_navigation() -> void:
	var data = JSON.parse_string(FileAccess.get_file_as_string("res://data/navgrid.json"))
	nav_origin = Vector2(data.origin[0],data.origin[1])
	nav_cell = data.cell
	nav_size = Vector2i(int(data.width),int(data.height))
	var mask: String = data.solid
	navigation.region = Rect2i(Vector2i.ZERO,nav_size)
	navigation.cell_size = Vector2(nav_cell,nav_cell)
	navigation.offset = nav_origin+Vector2(nav_cell,nav_cell)*0.5
	navigation.diagonal_mode = AStarGrid2D.DIAGONAL_MODE_ONLY_IF_NO_OBSTACLES
	navigation.update()
	nav_base.resize(nav_size.x*nav_size.y)
	for y in range(nav_size.y):
		for x in range(nav_size.x):
			var p = navigation.get_point_position(Vector2i(x,y))
			var blocked = mask[y*nav_size.x+x] == "1"
			if absf(p.x) > 6.7 or p.y > 6.0 or p.y < -5.3: blocked = true
			nav_base[y*nav_size.x+x] = 1 if blocked else 0
	path_marker = Node3D.new()
	add_child(path_marker)

func stamp(raw: PackedByteArray, center: Vector3, radius: float) -> void:
	var r = int(ceil(radius/nav_cell))+1
	var cx = int(floor((center.x-nav_origin.x)/nav_cell))
	var cy = int(floor((center.z-nav_origin.y)/nav_cell))
	for dy in range(-r,r+1):
		for dx in range(-r,r+1):
			var x = cx+dx
			var y = cy+dy
			if x < 0 or y < 0 or x >= nav_size.x or y >= nav_size.y: continue
			var p = Vector2(nav_origin.x+(x+0.5)*nav_cell,nav_origin.y+(y+0.5)*nav_cell)
			if p.distance_to(Vector2(center.x,center.z)) <= radius: raw[y*nav_size.x+x] = 1

## Call after the furniture changes (start-up, a new table).
func rebuild_navigation() -> void:
	var raw = nav_base.duplicate()
	for t in tables: stamp(raw,t,0.70)
	for c in chairs: stamp(raw,c.home,0.28)
	for name in prop_nodes:
		if prop_nodes[name].visible: stamp(raw,prop_nodes[name].position,float(PROP_RADIUS.get(name,0.3)))
	for p in FLOOR_LAMPS: stamp(raw,p,0.2)
	# Two-pass chamfer distance transform (in cells).
	var w = nav_size.x
	var h = nav_size.y
	var d = PackedFloat32Array()
	d.resize(w*h)
	for i in range(w*h): d[i] = 0.0 if raw[i] == 1 else 1e6
	for y in range(h):
		for x in range(w):
			var i = y*w+x
			var v = d[i]
			if x > 0: v = minf(v,d[i-1]+1.0)
			if y > 0:
				v = minf(v,d[i-w]+1.0)
				if x > 0: v = minf(v,d[i-w-1]+1.4142)
				if x < w-1: v = minf(v,d[i-w+1]+1.4142)
			d[i] = v
	for y in range(h-1,-1,-1):
		for x in range(w-1,-1,-1):
			var i = y*w+x
			var v = d[i]
			if x < w-1: v = minf(v,d[i+1]+1.0)
			if y < h-1:
				v = minf(v,d[i+w]+1.0)
				if x < w-1: v = minf(v,d[i+w+1]+1.4142)
				if x > 0: v = minf(v,d[i+w-1]+1.4142)
			d[i] = v
	nav_dist = d
	for y in range(h):
		for x in range(w):
			var metres = d[y*w+x]*nav_cell
			nav_dist[y*w+x] = metres
			var cell = Vector2i(x,y)
			navigation.set_point_solid(cell,metres < WALK_R)
			# Hugging furniture costs more, so paths run down the middle of aisles.
			var near = clampf((0.85-metres)/0.45,0.0,1.0)
			navigation.set_point_weight_scale(cell,1.0+near*near*5.0)
	index_navigation_components()
	for chair in chairs: chair.approach = approach_for(chair)

func index_navigation_components() -> void:
	var w = nav_size.x
	var h = nav_size.y
	nav_component.resize(w*h)
	nav_component.fill(-1)
	var group = 0
	for y in range(h):
		for x in range(w):
			var origin = Vector2i(x,y)
			var index = y*w+x
			if nav_component[index] >= 0 or not cell_free(origin): continue
			var queue: Array[Vector2i] = [origin]
			nav_component[index] = group
			var front = 0
			while front < queue.size():
				var cell = queue[front]
				front += 1
				for offset in [Vector2i(1,0),Vector2i(-1,0),Vector2i(0,1),Vector2i(0,-1)]:
					var next = cell+offset
					if not cell_free(next): continue
					var at = next.y*w+next.x
					if nav_component[at] >= 0: continue
					nav_component[at] = group
					queue.append(next)
			group += 1

## A free spot beside the chair to step up from: behind it first, then the sides.
func approach_for(chair: Dictionary) -> Vector3:
	var entrance_cell = nearest_cell(ENTRANCE)
	var entrance_group = nav_component[entrance_cell.y*nav_size.x+entrance_cell.x]
	for deg in [0.0,50.0,-50.0,90.0,-90.0,130.0,-130.0,180.0]:
		var p: Vector3 = chair.home+chair.out.rotated(Vector3.UP,deg_to_rad(deg))*0.92
		if walkable(p):
			var cell = cell_of(p)
			if nav_component[cell.y*nav_size.x+cell.x] == entrance_group: return Vector3(p.x,0.12,p.z)
	var cell = nearest_cell(chair.home+chair.out*0.92)
	if nav_component[cell.y*nav_size.x+cell.x] != entrance_group:
		var best = INF
		for y in range(nav_size.y):
			for x in range(nav_size.x):
				if nav_component[y*nav_size.x+x] != entrance_group: continue
				var p = navigation.get_point_position(Vector2i(x,y))
				var distance = p.distance_squared_to(Vector2(chair.home.x,chair.home.z))
				if distance < best:
					best = distance
					cell = Vector2i(x,y)
	var q = navigation.get_point_position(cell)
	return Vector3(q.x,0.12,q.y)

func cell_of(pos: Vector3) -> Vector2i:
	return Vector2i(int(floor((pos.x-nav_origin.x)/nav_cell)),int(floor((pos.z-nav_origin.y)/nav_cell)))

func nearest_cell(pos: Vector3) -> Vector2i:
	var c = Vector2i(clampi(int(floor((pos.x-nav_origin.x)/nav_cell)),0,nav_size.x-1),clampi(int(floor((pos.z-nav_origin.y)/nav_cell)),0,nav_size.y-1))
	if not navigation.is_point_solid(c): return c
	var p = Vector2(pos.x,pos.z)
	for r in range(1,40):
		var best = Vector2i(-1,-1)
		var distance = INF
		for dy in range(-r,r+1):
			for dx in range(-r,r+1):
				if absi(dx) != r and absi(dy) != r: continue
				var cell = c+Vector2i(dx,dy)
				if cell.x < 0 or cell.y < 0 or cell.x >= nav_size.x or cell.y >= nav_size.y: continue
				if navigation.is_point_solid(cell): continue
				var d = navigation.get_point_position(cell).distance_squared_to(p)
				if d < distance: distance = d; best = cell
		if best.x >= 0: return best
	return c

func walkable(pos: Vector3) -> bool:
	var c = cell_of(pos)
	if c.x < 0 or c.y < 0 or c.x >= nav_size.x or c.y >= nav_size.y: return false
	return not navigation.is_point_solid(c)

## True when the straight line between two points stays on walkable floor.
func clear_line(a: Vector3, b: Vector3) -> bool:
	if not walkable(a) or not walkable(b): return false
	var cell = cell_of(a)
	var finish = cell_of(b)
	var dx = b.x-a.x
	var dz = b.z-a.z
	# signf, not signi: signi would truncate a step shorter than a metre to 0
	# and the walk along the line would never move.
	var sx = int(signf(dx))
	var sz = int(signf(dz))
	var tx_step = nav_cell/absf(dx) if sx != 0 else INF
	var tz_step = nav_cell/absf(dz) if sz != 0 else INF
	var bx = nav_origin.x+(cell.x+(1 if sx > 0 else 0))*nav_cell
	var bz = nav_origin.y+(cell.y+(1 if sz > 0 else 0))*nav_cell
	var tx = (bx-a.x)/dx if sx != 0 else INF
	var tz = (bz-a.z)/dz if sz != 0 else INF
	for i in range(nav_size.x+nav_size.y+2):
		if cell == finish: return true
		if absf(tx-tz) < 0.00001:
			if not cell_free(cell+Vector2i(sx,0)) or not cell_free(cell+Vector2i(0,sz)): return false
			cell += Vector2i(sx,sz)
			tx += tx_step
			tz += tz_step
		elif tx < tz:
			cell.x += sx
			tx += tx_step
		else:
			cell.y += sz
			tz += tz_step
		if not cell_free(cell): return false
	return false

func cell_free(cell: Vector2i) -> bool:
	return cell.x >= 0 and cell.y >= 0 and cell.x < nav_size.x and cell.y < nav_size.y and not navigation.is_point_solid(cell)

## Grid path pulled taut into a few straight legs, still clear of everything.
func route_between(from: Vector3, to: Vector3) -> Array[Vector3]:
	var start = nearest_cell(from)
	var goal = nearest_cell(to)
	if nav_component.size() == nav_size.x*nav_size.y:
		var group = nav_component[start.y*nav_size.x+start.x]
		if group >= 0 and nav_component[goal.y*nav_size.x+goal.x] != group:
			var best = INF
			for y in range(nav_size.y):
				for x in range(nav_size.x):
					if nav_component[y*nav_size.x+x] != group: continue
					var p = navigation.get_point_position(Vector2i(x,y))
					var distance = p.distance_squared_to(Vector2(to.x,to.z))
					if distance < best:
						best = distance
						goal = Vector2i(x,y)
	var cells = navigation.get_id_path(start,goal)
	var points: Array[Vector3] = []
	for id in cells:
		var q = navigation.get_point_position(id)
		points.append(Vector3(q.x,0.12,q.y))
	if points.size() <= 2: return points
	# Pull the grid path taut: from each corner, jump to the farthest point
	# still in a straight clear line. Visibility along a path is close to
	# monotonic, so the farthest point is found by doubling the step and
	# then halving back, a handful of line checks per corner instead of up
	# to forty (a guest's route used to take ~15 ms to plan, a dropped frame).
	var out: Array[Vector3] = [points[0]]
	var anchor = 0
	var last = points.size()-1
	while anchor < last:
		var good = anchor+1
		var step = 2
		var bad = -1
		while true:
			var probe = mini(last,anchor+step)
			if probe <= good: break
			if clear_line(points[anchor],points[probe]):
				good = probe
				if probe == last: break
				step *= 2
			else:
				bad = probe
				break
		if bad > 0:
			while bad-good > 1:
				var mid = (good+bad)/2
				if clear_line(points[anchor],points[mid]): good = mid
				else: bad = mid
		out.append(points[good])
		anchor = good
	return out

func walk_to(pos: Vector3, action: String = "", index: int = 0) -> void:
	destination_action = action
	destination_index = index
	is_cooking = false
	path = route_between(manager.position,pos)
	# Start from where she stands, not from the centre of her grid cell.
	if path.size() > 1 and clear_line(manager.position,path[1]): path.pop_front()
	if path.is_empty(): path.append(manager.position)
	if is_instance_valid(fx): fx.mark_destination(path.back())
	play_animation("walk")

## Lights up the station in use: a warm pool on the worktop, with steam and
## sparkles while Yuanyuan works there. Pass "" to switch it off.
func set_station(name: String) -> void:
	active_station = name if STATIONS.has(name) else ""
	if station_halo == null:
		station_halo = MeshInstance3D.new()
		var plane = PlaneMesh.new()
		plane.size = Vector2(1.7,1.7)
		station_halo.mesh = plane
		station_mat = ShaderMaterial.new()
		station_mat.shader = preload("res://shaders/light_pool.gdshader")
		station_mat.set_shader_parameter("tint",Color(1.0,0.82,0.5))
		station_halo.material_override = station_mat
		station_halo.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		add_child(station_halo)
	station_halo.visible = active_station != ""
	if active_station != "": station_halo.position = STATIONS[active_station].glow-Vector3(0,0.14,0)

func step_station(delta: float) -> void:
	if active_station == "": return
	station_mat.set_shader_parameter("level",1.1+0.5*sin(t*7.0))
	station_tick -= delta
	if station_tick <= 0.0 and is_instance_valid(fx):
		station_tick = 0.35
		var at: Vector3 = STATIONS[active_station].glow
		fx.sparkle(at+Vector3(randf_range(-0.3,0.3),0.0,randf_range(-0.3,0.3)),2,Color(1.0,0.9,0.6))

var pipi_heart_tick = 0.0
var pipi_love = 0.0

## Big hearts rise over Yuanyuan while she carries a dish to 皮皮 and for
## five seconds after she hands it over.
func step_pipi_love(delta: float) -> void:
	if pipi_love <= 0.0: return
	var walking_to_pipi = not path.is_empty() and destination_action == "deliver"
	if not walking_to_pipi: pipi_love -= delta
	pipi_heart_tick -= delta
	if pipi_heart_tick <= 0.0 and is_instance_valid(fx):
		pipi_heart_tick = 0.3
		fx.hearts(manager.position+Vector3(randf_range(-0.2,0.2),1.8,0),1,2.0)

func step_manager(delta: float) -> void:
	step_pipi_love(delta)
	step_station(delta)
	if path.is_empty():
		play_animation("bake" if is_cooking else "idle")
		if is_cooking and active_station != "":
			var to: Vector3 = STATIONS[active_station].face-manager.position
			manager.rotation.y = lerp_angle(manager.rotation.y,atan2(to.x,to.z),1-exp(-delta*9))
		return
	var goal = path[0]
	var direction = goal-manager.position
	if direction.length() < 0.06:
		manager.position = goal
		path.pop_front()
		if path.is_empty():
			if is_instance_valid(fx): fx.clear_destination()
			play_animation("idle")
			arrived.emit(destination_action,destination_index)
		return
	var pace = 3.05
	# Hurrying a finished dish to 皮皮, her own plush: 20% quicker.
	if destination_action == "deliver" and state_ref and destination_index < state_ref.data.guests.size():
		var g = int(state_ref.data.guests[destination_index])
		if g >= 0 and str(state_ref.catalog.characters[g].kind) == "pipi":
			pace *= 1.2
			# Little hearts float up over her head on the way.
			# Keeps going 5 s after the hand-over (pipi_love counts down).
			pipi_love = 5.0
	var next = manager.position.move_toward(goal,delta*pace)
	if not walkable(next) and walkable(manager.position):
		manager_blocked += delta
		if manager_blocked > 0.5:
			var destination: Vector3 = path.back()
			path = route_between(manager.position,destination)
			manager_blocked = 0.0
		return
	manager_blocked = 0.0
	manager.position = next
	manager.rotation.y = lerp_angle(manager.rotation.y,atan2(direction.x,direction.z),1-exp(-delta*11))
	play_animation("walk")

func story_material(base: StandardMaterial3D) -> ShaderMaterial:
	var id = base.get_instance_id()
	if painted_materials.has(id): return painted_materials[id]
	var m := ShaderMaterial.new()
	m.shader = preload("res://shaders/storybook.gdshader")
	m.set_shader_parameter("pigment",base.albedo_color)
	m.set_shader_parameter("painted_vertices",base.vertex_color_use_as_albedo or base.resource_name == "Painted garden")
	m.set_shader_parameter("glaze",0.75 if base.metallic > 0.15 or base.roughness < 0.46 else 0.04)
	m.set_shader_parameter("nap",1.0 if "plush" in base.resource_name else 0.0)
	if base.emission_enabled: m.set_shader_parameter("lamp",minf(base.emission_energy_multiplier,1.0))
	painted_materials[id] = m
	return m

func paint_model(root: Node3D) -> void:
	for instance in root.find_children("*","MeshInstance3D",true,false):
		for i in instance.mesh.get_surface_count():
			var original = instance.mesh.surface_get_material(i)
			if original is StandardMaterial3D and original.transparency == BaseMaterial3D.TRANSPARENCY_DISABLED:
				instance.set_surface_override_material(i,story_material(original))

func material(hex: String, roughness: float = 0.8) -> StandardMaterial3D:
	if mats.has(hex): return mats[hex]
	var m = StandardMaterial3D.new()
	m.albedo_color = Color(hex)
	m.roughness = roughness
	m.metallic_specular = 0.28
	mats[hex] = m
	return m

func part(parent: Node3D, mesh: Mesh, pos: Vector3, color: String) -> MeshInstance3D:
	var n = MeshInstance3D.new()
	n.mesh = mesh
	n.material_override = story_material(material(color))
	n.position = pos
	parent.add_child(n)
	return n

func box(parent: Node3D, pos: Vector3, size: Vector3, color: String) -> MeshInstance3D:
	var m = BoxMesh.new()
	m.size = size
	return part(parent, m, pos, color)

func ball(parent: Node3D, pos: Vector3, size: Vector3, color: String) -> MeshInstance3D:
	var m = SphereMesh.new()
	m.radius = 0.5
	m.height = 1.0
	m.radial_segments = 16
	m.rings = 8
	var n = part(parent,m,pos,color)
	n.scale = size
	return n

func cylinder(parent: Node3D, pos: Vector3, radius: float, height: float, color: String, top: float = -1.0) -> MeshInstance3D:
	var m = CylinderMesh.new()
	m.top_radius = radius if top < 0.0 else top
	m.bottom_radius = radius
	m.height = height
	m.radial_segments = 24
	return part(parent,m,pos,color)

func ring(parent: Node3D, pos: Vector3, radius: float, color: String) -> MeshInstance3D:
	var m = TorusMesh.new()
	m.inner_radius = radius - 0.035
	m.outer_radius = radius + 0.035
	m.rings = 24
	m.ring_segments = 8
	return part(parent,m,pos,color)

## Merge stationary detail into spatial chunks. The riverbank and lake
## contain hundreds of tiny meshes; one submission per material and cell is
## much cheaper than one submission for every pebble and dock plank. The
## camera is a fixed high angle that always sees the whole waterside, so small
## cells bought no culling, only extra draws (each again in two shadow
## splits): 40 m cells cut ~105 meshes and ~300 draw calls a frame with the
## exact same geometry and materials.
const BATCH_CELL = 40.0
func batch_static_meshes(root_node: Node3D) -> void:
	var batches := {}
	var originals: Array[MeshInstance3D] = []
	for node in root_node.find_children("*","MeshInstance3D",true,false):
		var mi := node as MeshInstance3D
		if mi.mesh == null or mi.mesh.get_surface_count() != 1: continue
		var ancestor: Node = mi
		var animated = false
		while ancestor != root_node:
			if ancestor.has_meta("sway") or ancestor.has_meta("spin"):
				animated = true
				break
			ancestor = ancestor.get_parent()
		if animated: continue
		# See-through parts (glass domes, jugs) keep their own draw.
		if mi.transparency > 0.0 or mi.material_overlay != null: continue
		var mat = mi.get_active_material(0)
		if mat == null: continue
		var pos = mi.global_position
		var cell = Vector2i(floori(pos.x/BATCH_CELL),floori(pos.z/BATCH_CELL))
		var key = "%s:%s:%s:%s:%s" % [mat.get_instance_id(),mi.mesh.get_class(),mi.cast_shadow,mi.layers,cell]
		if not batches.has(key):
			var tool = SurfaceTool.new()
			tool.begin(Mesh.PRIMITIVE_TRIANGLES)
			batches[key] = {"tool":tool,"material":mat,"shadow":mi.cast_shadow,"layers":mi.layers}
		var item: Dictionary = batches[key]
		item.tool.append_from(mi.mesh,0,root_node.global_transform.affine_inverse()*mi.global_transform)
		originals.append(mi)
	for mi in originals:
		# A part that carries others (a lily pad with its flower) stays as
		# their anchor, just without a mesh of its own.
		if mi.get_child_count() > 0:
			mi.mesh = null
			continue
		mi.get_parent().remove_child(mi)
		mi.free()
	for item in batches.values():
		var merged = MeshInstance3D.new()
		merged.mesh = item.tool.commit()
		merged.material_override = item.material
		merged.cast_shadow = item.shadow
		merged.layers = item.layers
		root_node.add_child(merged)

## Swaying reeds were one node (and one draw, twice more for shadows) each,
## about four hundred in all. They become one instanced mesh for the stalks
## and one for the cattail heads per waterside, swayed from `step_reeds`
## exactly as before: each stalk tilts about its own middle.
class ReedField extends RefCounted:
	var stalks: MultiMesh
	var heads: MultiMesh
	var items: Array = []   # [base Transform3D, phase, head offset or -1]
	var amount = 0.07
	var speed = 1.2

func reed_field(root_node: Node3D, amount: float, speed: float) -> ReedField:
	var field = ReedField.new()
	field.amount = amount
	field.speed = speed
	var reeds: Array = []
	for child in root_node.get_children():
		if child is MeshInstance3D and child.has_meta("sway") and child.mesh is CylinderMesh: reeds.append(child)
	if reeds.is_empty(): return field
	var stalk_mesh: CylinderMesh = reeds[0].mesh.duplicate()
	stalk_mesh.height = 1.0
	var head_mesh: CylinderMesh = null
	var head_mat: Material = null
	for r in reeds:
		var head: MeshInstance3D = null
		for c in r.get_children():
			if c is MeshInstance3D: head = c
		if head and head_mesh == null:
			head_mesh = head.mesh
			head_mat = head.material_override
		var h = float(r.mesh.height)
		field.items.append([r.transform,float(r.get_meta("sway")),h,head.position if head else Vector3.INF])
	for pair in [["stalks",stalk_mesh,reeds[0].material_override],["heads",head_mesh,head_mat]]:
		if pair[1] == null: continue
		var mm = MultiMesh.new()
		mm.transform_format = MultiMesh.TRANSFORM_3D
		mm.mesh = pair[1]
		mm.instance_count = field.items.size() if pair[0] == "stalks" else field.items.filter(func(it): return it[3] != Vector3.INF).size()
		var inst = MultiMeshInstance3D.new()
		inst.multimesh = mm
		inst.material_override = pair[2]
		root_node.add_child(inst)
		if pair[0] == "stalks": field.stalks = mm
		else: field.heads = mm
	for r in reeds:
		root_node.remove_child(r)
		r.free()
	return field

func step_reeds(field: ReedField, time: float) -> void:
	if field == null or field.stalks == null: return
	var hi = 0
	for i in range(field.items.size()):
		var it: Array = field.items[i]
		var base: Transform3D = it[0]
		var rot: Vector3 = base.basis.get_euler()
		rot.z = sin(time*field.speed+float(it[1]))*field.amount
		var xf = Transform3D(Basis.from_euler(rot),base.origin)
		field.stalks.set_instance_transform(i,xf*Transform3D(Basis.IDENTITY.scaled(Vector3(1,float(it[2]),1)),Vector3.ZERO))
		if it[3] != Vector3.INF and field.heads:
			field.heads.set_instance_transform(hi,xf.translated_local(it[3]))
			hi += 1

func hit(parent: Node3D, pos: Vector3, size: Vector3, kind: String, index: int = 0) -> void:
	var body = StaticBody3D.new()
	var collider = CollisionShape3D.new()
	var shape = BoxShape3D.new()
	shape.size = size
	collider.shape = shape
	body.position = pos
	body.set_meta("kind",kind)
	body.set_meta("index",index)
	body.add_child(collider)
	parent.add_child(body)

func _ready() -> void:
	var env_node = WorldEnvironment.new()
	var e = Environment.new()
	e.background_mode = Environment.BG_COLOR
	e.background_color = Color("8d8d75")
	e.ambient_light_source = Environment.AMBIENT_SOURCE_COLOR
	e.ambient_light_color = Color("dbe5e3")
	e.ambient_light_energy = 0.48
	var sky_material = ProceduralSkyMaterial.new()
	sky_material.sky_top_color = Color("94bac2")
	sky_material.sky_horizon_color = Color("fae2b7")
	sky_material.ground_bottom_color = Color("594e3c")
	sky_material.ground_horizon_color = Color("d5bc8b")
	var sky = Sky.new()
	sky.sky_material = sky_material
	e.sky = sky
	e.reflected_light_source = Environment.REFLECTION_SOURCE_SKY
	e.tonemap_mode = Environment.TONE_MAPPER_ACES
	e.tonemap_exposure = 1.06
	e.glow_enabled = true
	e.glow_intensity = 1.0
	e.glow_bloom = 0.035
	e.glow_hdr_threshold = 1.16
	env_node.environment = e
	env = e
	add_child(env_node)
	sun = DirectionalLight3D.new()
	sun.rotation_degrees = Vector3(-20.1,-108.3,0)
	sun.light_color = Color("fff3df")
	sun.light_energy = 1.78
	sun.light_angular_distance = 0.0
	sun.shadow_blur = 1.48
	sun.directional_shadow_mode = DirectionalLight3D.SHADOW_PARALLEL_2_SPLITS
	sun.directional_shadow_split_1 = 0.68
	sun.directional_shadow_blend_splits = true
	sun.shadow_enabled = true
	sun.directional_shadow_max_distance = 33
	sun.shadow_bias = 0.06
	add_child(sun)
	if OS.has_feature("web"):
		# Browsers keep the sun's shadows and the glow, in their lighter form:
		# one orthogonal shadow map sized to the shop instead of two splits.
		# The game drops them itself on a device that cannot keep up
		# (main.gd, web quality).
		sun.directional_shadow_mode = DirectionalLight3D.SHADOW_ORTHOGONAL
		sun.directional_shadow_max_distance = 20
		# Wider, multi-tap filtering (project: soft quality 3 on web) hides the
		# shadow map's texels: soft edges instead of stair steps.
		sun.shadow_blur = 2.2
	var fill = DirectionalLight3D.new()
	fill.rotation_degrees = Vector3(-30,140,0)
	fill.light_color = Color("dce9ed")
	fill.light_energy = 0.19
	add_child(fill)
	camera = Camera3D.new()
	camera.projection = Camera3D.PROJECTION_PERSPECTIVE
	camera.keep_aspect = Camera3D.KEEP_HEIGHT
	camera.size = zoom
	camera.far = 70
	add_child(camera)
	build_room()
	update_camera()
	crowd_solver = CrowdSolver.new()
	crowd_solver.world = self
	crowd_solver.process_priority = 100
	add_child(crowd_solver)

func build_room() -> void:
	# The shop shell has its chairs cut out (tools/split_chairs.gd); each chair
	# is placed back as its own node so guests can pull it out.
	var room = load("res://assets/models/bakery_shell.scn").instantiate()
	add_child(room)
	paint_model(room)
	load_layout()
	for mesh in room.find_children("*","MeshInstance3D",true,false):
		for i in mesh.mesh.get_surface_count():
			var m = mesh.mesh.surface_get_material(i)
			if m is StandardMaterial3D and "Bottle green glass" in m.resource_name:
				# Display-case glass lives on its own render layer, so the pendant
				# lamps can skip it entirely (no bright ring on the glass) while
				# still lighting the desserts underneath.
				mesh.layers = GLASS_LAYER
				mesh.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
			if m is StandardMaterial3D and "Morning blue" in m.resource_name:
				mesh.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
				if window_material == null:
					window_material = ShaderMaterial.new()
					window_material.shader = preload("res://shaders/glass_window.gdshader")
				mesh.set_surface_override_material(i,window_material)
			if m is StandardMaterial3D and "Warm lamp" in m.resource_name:
				var lamp = story_material(m)
				if not lamp_materials.has(lamp):
					lamp.set_meta("base_lamp",float(lamp.get_shader_parameter("lamp")))
					lamp_materials.append(lamp)
	var garden = preload("res://assets/models/conservatory.glb").instantiate()
	add_child(garden)
	paint_model(garden)
	manager = Node3D.new()
	manager.name = "StoreManager"
	manager.position = Vector3(0,0.12,0.65)
	add_child(manager)
	plush = load("res://assets/models/yuanyuan_mobile.glb").instantiate()
	plush.scale = Vector3.ONE*0.88
	# Smoothed silhouette (tools/refine_yuanyuan.gd) and a slimmer head.
	use_refined_mesh(plush,"res://assets/models/yuanyuan_refined.res")
	manager.add_child(plush)
	var skel: Skeleton3D = plush.find_children("*","Skeleton3D",true,false)[0]
	var refine = preload("res://scripts/plush_refine.gd").new()
	refine.name = "Refine"
	skel.add_child(refine)
	refine.setup(skel)
	paint_model(plush)
	var profile = Appearance.read_file("user://appearance.json")
	Appearance.apply(plush,Appearance.defaults() if profile.is_empty() else profile)
	add_contact_shadow(manager,Vector2(1.05,0.92))
	animator = plush.find_child("AnimationPlayer",true,false)
	if animator:
		for clip in animator.get_animation_list():
			animator.get_animation(clip).loop_mode = Animation.LOOP_LINEAR
		play_animation("idle")
	hit(manager,Vector3(0,0.8,0),Vector3(1.2,1.7,1.2),"manager")
	helper = load("res://assets/models/guest_cat.glb").instantiate()
	helper.position = Vector3(-4.6,0.12,-2.5)
	helper.scale = Vector3.ONE*0.9
	add_child(helper)
	paint_model(helper)
	helper.visible = false
	hit(self,Vector3(3.1,0.85,-1.0),Vector3(1.8,1.8,1.5),"bake")
	hit(self,Vector3(-1.5,1.2,-0.8),Vector3(4.7,1.7,1.3),"bake")
	hit(self,prop_nodes.gacha.position+Vector3(0,0.8,0),Vector3(0.9,1.6,0.9),"gacha")
	hit(self,sign_node.position+Vector3(0,0.65,0),Vector3(0.8,1.2,0.8),"upgrade")
	hit(self,Vector3(0,0.02,0),Vector3(14.6,0.08,12.2),"floor")
	customer_root = Node3D.new()
	add_child(customer_root)
	cake_root = Node3D.new()
	add_child(cake_root)
	display_root = Node3D.new()
	display_root.position = prop_nodes.pedestal.position+Vector3(0,1.0,0)
	add_child(display_root)
	room_extra = Node3D.new()
	add_child(room_extra)
	for entry in POTS:
		var pot = cylinder(room_extra,entry[1],0.16,0.3,"b38b63")
		flower(pot,Vector3(0,0.42,0),0.21)
		pot.set_meta("unlock",entry[0])
	for i in range(6):
		var puff = ball(self,Vector3.ZERO,Vector3.ONE*0.11,"e1d7bd")
		steam.append(puff)
	for i in range(18):
		var dot = ball(self,Vector3.ZERO,Vector3.ONE*0.025,"ffe2a5")
		var glow = StandardMaterial3D.new()
		glow.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
		glow.albedo_color = Color("ffdc9b")
		glow.emission_enabled = true
		glow.emission = Color("ffdc9b")
		glow.emission_energy_multiplier = 2.5
		dot.material_override = glow
		dot.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		sparkles.append(dot)
	carry_root = Node3D.new()
	carry_root.position = Vector3(0,0.48,0.83)
	manager.add_child(carry_root)
	var tray = cylinder(carry_root,Vector3.ZERO,0.38,0.055,"b49258")
	carry_root.visible = false
	door = load("res://assets/models/door.glb").instantiate()
	door.position = Vector3(-7.17,0.12,4.6)
	add_child(door)
	paint_model(door)
	build_sunlight()
	build_navigation()
	build_dining(0)
	fx = WorldFX.new()
	add_child(fx)
	build_upgrade_props()
	build_work_tools()
	shafts = LightShafts.new()
	add_child(shafts)
	river = River.new()
	add_child(river)
	river.build(self)
	lake = Lake.new()
	add_child(lake)
	lake.build(self)
	ambience = Ambience.new()
	add_child(ambience)
	ambience.build(self)
	outdoor = Outdoor.new()
	add_child(outdoor)
	outdoor.build(self)

## Invite remaining diners to finish before the clock expires.
func prepare_closing() -> void:
	closed = true
	var departure_index = 0
	for person in people:
		if not is_instance_valid(person) or person.get_meta("leaving",false): continue
		if person.state == "eating": continue
		send_guest_home(person)
		person.delay = departure_index*1.2
		departure_index += 1

## Closing time: everyone finishes up and heads home; nobody new comes in.
func close_shop() -> void:
	closed = true
	for p in people+diners:
		if not is_instance_valid(p) or p.get_meta("leaving",false): continue
		if p.state == "eating" and not p.chair.is_empty():
			if is_instance_valid(p.meal): p.meal.queue_free()
			leave_plate(p.chair)
		walk_home(p)
	diners.clear()
	people.clear()
	last_guests = []

func open_shop() -> void:
	closed = false
	closing_in = INF
	next_arrival_time = 0.0
	arrival_timer_armed = false
	# Anything left on the tables overnight has been tidied away.
	for chair in dirty_plates.duplicate(): clean_plate(chair.index)
	last_guests = []

# ------------------------------------------------------------ upgrade shop
## Seats and the decor (income) are fixed now, so only tools and the helper
## are upgradeable in the after-hours shop.
const SHOP_KINDS = ["whisk","oven","piping","minis"]
var minis: Array = []
var mini_ghost: Node3D

func sync_minis(count: int) -> void:
	while minis.size() < count:
		var m = MiniHelper.new()
		add_child(m)
		m.setup(self,minis.size())
		if is_instance_valid(fx): fx.sparkle(m.position+Vector3(0,0.6,0),30)
		minis.append(m)
var shop_targets := {}
var shop_mode = false
var glow_mat: ShaderMaterial
var hull_mat: ShaderMaterial
var ghost_pot: Node3D
var ghost_table: Node3D
var ghost_flower: Node3D
var decor_root: Node3D

func build_upgrade_props() -> void:
	glow_mat = ShaderMaterial.new()
	glow_mat.shader = preload("res://shaders/upgrade_glow.gdshader")
	hull_mat = ShaderMaterial.new()
	hull_mat.shader = preload("res://shaders/upgrade_hull.gdshader")
	glow_mat.next_pass = hull_mat
	# Whisk standing in a mixing bowl.
	var whisk = Node3D.new()
	# On the display counter (its top is y = 1.33 and ends at x = 1.26).
	whisk.position = Vector3(0.98,1.33,-0.42)
	add_child(whisk)
	# A bowl opens upward: narrow foot, wide rim, batter just below the rim.
	var bowl = cylinder(whisk,Vector3(0,0.09,0),0.12,0.18,"cfe8f3",0.2)
	bowl.mesh.radial_segments = 28
	cylinder(whisk,Vector3(0,0.012,0),0.13,0.024,"b9d9e8")
	cylinder(whisk,Vector3(0,0.172,0),0.185,0.02,"fff3d6")
	var handle = cylinder(whisk,Vector3(0.05,0.42,0),0.025,0.32,"c9a27a")
	handle.rotation.z = -0.25
	for i in range(4):
		var loop = ring(whisk,Vector3(0.0,0.22,0),0.09,"e8edf0")
		loop.rotation = Vector3(PI/2,i*PI/4,0)
		loop.scale = Vector3(0.8,1,1.5)
		loop.rotation.z = -0.25
	shop_targets["whisk"] = whisk
	# Piping bag resting on the counter.
	var bag = Node3D.new()
	bag.position = Vector3(-1.45,1.33,-0.45)
	add_child(bag)
	var cone = cylinder(bag,Vector3(0,0.12,0),0.11,0.42,"f590a0",0.0)
	cone.rotation.z = PI/2
	cone.rotation.y = 0.4
	var tip = cylinder(bag,Vector3(-0.2,0.12,0.08),0.035,0.08,"e8edf0",0.0)
	tip.rotation.z = PI/2
	tip.rotation.y = 0.4
	ball(bag,Vector3(0.2,0.12,-0.08),Vector3(0.18,0.16,0.18),"fff8ee")
	shop_targets["piping"] = bag
	# A vase whose bouquet grows with each decor level.
	decor_root = Node3D.new()
	decor_root.position = Vector3(-3.5,1.33,-0.45)
	add_child(decor_root)
	shop_targets["decor"] = decor_root
	shop_targets["oven"] = oven_node
	mini_ghost = Node3D.new()
	mini_ghost.position = Vector3(-4.6,0.12,-2.5)
	add_child(mini_ghost)
	var gm = load("res://assets/models/yuanyuan_mobile.glb").instantiate()
	use_refined_mesh(gm,"res://assets/models/yuanyuan_mini_refined.res")
	gm.scale = Vector3.ONE*0.46
	mini_ghost.add_child(gm)
	paint_model(gm)
	shop_targets["minis"] = mini_ghost
	ghost_pot = Node3D.new()
	add_child(ghost_pot)
	ghost_flower = Node3D.new()
	ghost_pot.add_child(ghost_flower)
	var pot = cylinder(ghost_flower,Vector3(0,0.24,0),0.16,0.3,"b38b63")
	flower(pot,Vector3(0,0.42,0),0.21)
	ghost_table = Node3D.new()
	ghost_pot.add_child(ghost_table)
	ghost_table.add_child(load("res://assets/models/table.scn").instantiate())
	for side in [-1.0,1.0]:
		var seat: Node3D = load("res://assets/models/chair.scn").instantiate()
		seat.position = Vector3(side,0,0)
		seat.rotation.y = atan2(-side,0.0)
		ghost_table.add_child(seat)
	paint_model(ghost_table)
	shop_targets["expansion"] = ghost_pot
	for i in range(SHOP_KINDS.size()):
		var target: Node3D = shop_targets[SHOP_KINDS[i]]
		if target == null: continue
		var size = Vector3(0.8,0.9,0.8) if SHOP_KINDS[i] in ["whisk","piping","decor","minis"] else Vector3(1.4,1.6,1.3)
		if SHOP_KINDS[i] == "expansion": size = Vector3(2.6,1.5,1.6)
		var body = StaticBody3D.new()
		var shape = CollisionShape3D.new()
		var box_shape = BoxShape3D.new()
		box_shape.size = size
		shape.shape = box_shape
		body.position = Vector3(0,size.y*0.5,0) if SHOP_KINDS[i] != "oven" else Vector3(0,0.8,0)
		body.set_meta("kind","shop")
		body.set_meta("index",i)
		body.add_child(shape)
		body.collision_layer = 0
		target.add_child(body)
		target.set_meta("shop_body",body)

func refresh_upgrade_props(state: BakeryState) -> void:
	for child in decor_root.get_children():
		if not child is StaticBody3D: child.queue_free()
	# Decor is no longer an upgrade: the vase always holds the full bouquet
	# (the old level-5 look); income is unaffected.
	var stems = 6
	var vase = cylinder(decor_root,Vector3(0,0.13,0),0.1,0.26,"9fd3ea",0.07)
	vase.mesh.radial_segments = 24
	for i in range(stems):
		var a = i*2.4
		flower(decor_root,Vector3(cos(a)*0.06*min(i,1),0.42+0.07*(i%3),sin(a)*0.06*min(i,1)),0.11+0.015*i)
	var lvl = int(state.data.expansion)
	ghost_pot.visible = shop_mode and lvl < 5
	# The next expansion is previewed where it will stand: a table and two
	# chairs for the first three, then flower pots by the windows.
	var next_table: Dictionary = {}
	for t in layout.tables:
		if int(t.unlock) == lvl+1: next_table = t
	ghost_table.visible = not next_table.is_empty()
	ghost_flower.visible = next_table.is_empty()
	if not next_table.is_empty(): ghost_pot.position = Vector3(next_table.x,0,next_table.z)
	else:
		for entry in POTS:
			if int(entry[0]) == lvl+1: ghost_pot.position = Vector3(entry[1].x,0,entry[1].z); break
	helper.visible = false
	mini_ghost.visible = shop_mode and int(state.data.minis) < 1
	mini_ghost.position = Vector3(-4.2+int(state.data.minis)*0.6,0.12,-2.6)
	set_ghost(mini_ghost,true)
	sync_minis(int(state.data.minis))
	set_ghost(ghost_pot,true)
	# Tools gain a gold sheen at higher levels.
	for kind in ["whisk","piping"]:
		var lv = int(state.data[kind])
		for m in shop_targets[kind].find_children("*","MeshInstance3D",true,false):
			if lv >= 3 and m.mesh is CylinderMesh and m.mesh.height > 0.3: m.material_override = story_material(material("f2c35a",0.3))
	update_glow(state)

func set_ghost(root: Node3D, ghost: bool) -> void:
	for m in root.find_children("*","MeshInstance3D",true,false):
		m.transparency = 0.55 if ghost else 0.0

func shop_cost_ok(state: BakeryState, kind: String) -> bool:
	var maxed = int(state.data.minis) >= 1 if kind == "minis" else int(state.data[kind]) >= 5
	return not maxed and state.data.coins >= state.upgrade_cost(kind)

func set_shop_mode(on: bool, state: BakeryState) -> void:
	shop_mode = on
	for kind in shop_targets:
		var target = shop_targets[kind]
		if target and target.has_meta("shop_body"):
			target.get_meta("shop_body").collision_layer = 1 if on else 0
	refresh_upgrade_props(state)

func update_glow(state: BakeryState) -> void:
	for kind in shop_targets:
		var target: Node3D = shop_targets[kind]
		if target == null: continue
		var lit = shop_mode and shop_cost_ok(state,kind)
		for m in target.find_children("*","MeshInstance3D",true,false):
			m.material_overlay = glow_mat if lit else null

## The big moment: a pillar of light, gold rings, sparkles, and the object
## springs up and settles.
func upgrade_fx(kind: String) -> void:
	var target: Node3D = shop_targets.get(kind)
	if target == null: return
	var at = target.global_position
	var pillar = MeshInstance3D.new()
	var cyl = CylinderMesh.new()
	cyl.top_radius = 0.55
	cyl.bottom_radius = 0.45
	cyl.height = 5.0
	cyl.cap_top = false
	cyl.cap_bottom = false
	pillar.mesh = cyl
	var pm = ShaderMaterial.new()
	pm.shader = preload("res://shaders/light_pillar.gdshader")
	pillar.material_override = pm
	pillar.position = at+Vector3(0,2.5,0)
	pillar.scale = Vector3(0.1,1,0.1)
	pillar.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	add_child(pillar)
	var tw = pillar.create_tween()
	tw.tween_property(pillar,"scale",Vector3(1.2,1,1.2),0.25).set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)
	tw.tween_method(func(v): pm.set_shader_parameter("life",v),1.0,0.0,0.9)
	tw.tween_callback(pillar.queue_free)
	for k in range(3):
		var r = ring(self,at+Vector3(0,0.15+k*0.3,0),0.5,"ffd76a")
		r.material_override = glow_mat
		r.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		var rt = r.create_tween().set_parallel(true)
		rt.tween_property(r,"scale",Vector3.ONE*(2.4+k*0.6),0.7).set_delay(k*0.1).set_trans(Tween.TRANS_CUBIC).set_ease(Tween.EASE_OUT)
		rt.tween_property(r,"position:y",r.position.y+0.8,0.7).set_delay(k*0.1)
		rt.chain().tween_callback(r.queue_free)
	if is_instance_valid(fx):
		fx.sparkle(at+Vector3(0,0.6,0),40,Color(1,0.86,0.45))
		fx.hearts(at+Vector3(0,0.8,0),4)
	var base = target.scale
	var bt = target.create_tween()
	bt.tween_property(target,"scale",base*Vector3(1.25,0.75,1.25),0.1)
	bt.tween_property(target,"scale",base*Vector3(0.85,1.3,0.85),0.12)
	bt.tween_property(target,"scale",base,0.5).set_trans(Tween.TRANS_ELASTIC).set_ease(Tween.EASE_OUT)
	shake = 0.12

## More of a pastry kitchen than just an oven: equipment on the empty counters.
func build_work_tools() -> void:
	var tools = Node3D.new()
	add_child(tools)
	# The imported counter includes a bare jade register block. Encase it in
	# warm porcelain and brass so it reads as a deliberate service terminal.
	box(tools,Vector3(0.35,1.46,-0.78),Vector3(0.70,0.30,0.54),"f8eedc")
	box(tools,Vector3(0.35,1.625,-0.78),Vector3(0.72,0.035,0.56),"b9945e")
	box(tools,Vector3(0.35,1.65,-0.78),Vector3(0.66,0.018,0.50),"fff8e8")
	# Stand mixer.
	var mixer = Node3D.new(); mixer.position = Vector3(-1.0,1.3,-4.82); tools.add_child(mixer)
	box(mixer,Vector3(0,0.04,0),Vector3(0.34,0.08,0.24),"9fd3c4")
	box(mixer,Vector3(0.12,0.24,0),Vector3(0.1,0.36,0.16),"9fd3c4")
	var head = ball(mixer,Vector3(0.02,0.44,0),Vector3(0.38,0.16,0.18),"9fd3c4")
	cylinder(mixer,Vector3(-0.05,0.17,0),0.12,0.18,"d9dee2",0.08)
	cylinder(mixer,Vector3(-0.05,0.3,0),0.012,0.12,"c9ced3")
	# Espresso machine with cups for the drinks.
	var espresso = Node3D.new(); espresso.position = Vector3(0.6,1.3,-4.84); tools.add_child(espresso)
	box(espresso,Vector3(0,0.22,0),Vector3(0.46,0.44,0.3),"f3e6cc")
	box(espresso,Vector3(0,0.46,0),Vector3(0.48,0.04,0.32),"b08a4a")
	box(espresso,Vector3(0,0.2,0.16),Vector3(0.3,0.04,0.06),"7d6a5a")
	for x in [-0.1,0.1]:
		cylinder(espresso,Vector3(x,0.1,0.2),0.04,0.06,"fffaf2")
	for x in [-0.16,0.0,0.16]: cylinder(espresso,Vector3(x,0.52,-0.04),0.035,0.05,"fffaf2")
	# Scale with ingredient jars.
	var pantry = Node3D.new(); pantry.position = Vector3(2.0,1.3,-4.84); tools.add_child(pantry)
	cylinder(pantry,Vector3(-0.3,0.03,0.04),0.13,0.05,"e6e1d8")
	cylinder(pantry,Vector3(-0.3,0.07,0.04),0.1,0.03,"c9ced3")
	var jar_colors = [["fbf7ee","d9b07a"],["f7f0e6","f2c35a"],["f6eee8","8a5a44"]]
	for i in range(3):
		var jar = cylinder(pantry,Vector3(0.0+i*0.17,0.12,0),0.07,0.24,"e8f2f2")
		jar.transparency = 0.25
		cylinder(pantry,Vector3(0.0+i*0.17,0.09,0),0.062,0.15,jar_colors[i][0])
		cylinder(pantry,Vector3(0.0+i*0.17,0.25,0),0.072,0.03,jar_colors[i][1])
	# Cooling rack with cookies.
	var rack = Node3D.new(); rack.position = Vector3(3.05,1.3,-4.78); tools.add_child(rack)
	box(rack,Vector3(0,0.05,0),Vector3(0.5,0.015,0.34),"c9ced3")
	for x in [-0.22,0.22]:
		for z in [-0.14,0.14]: cylinder(rack,Vector3(x,0.025,z),0.008,0.05,"c9ced3")
	for i in range(6):
		cylinder(rack,Vector3(-0.15+(i%3)*0.15,0.07,-0.07+(i/3)*0.14),0.055,0.02,"e3b77a")
	# Cake stand under a glass dome on the island.
	var stand = Node3D.new(); stand.position = Vector3(-0.6,1.36,-2.9); tools.add_child(stand)
	cylinder(stand,Vector3(0,0.08,0),0.05,0.16,"fffaf2",0.04)
	cylinder(stand,Vector3(0,0.17,0),0.22,0.02,"fffaf2")
	dessert(stand,Vector3(0,0.18,0),1,0.42)
	var dome = ball(stand,Vector3(0,0.3,0),Vector3(0.44,0.4,0.44),"eaf6fb")
	dome.transparency = 0.7
	# Blender for the drinks.
	var blender = Node3D.new(); blender.position = Vector3(5.75,1.35,-3.0); tools.add_child(blender)
	box(blender,Vector3(0,0.06,0),Vector3(0.2,0.12,0.2),"f590a0")
	# The tools never move: draw each material's parts in one go.
	tools.set_meta("batch",true)
	var jug = cylinder(blender,Vector3(0,0.25,0),0.09,0.26,"eaf6fb",0.07)
	jug.transparency = 0.4
	cylinder(blender,Vector3(0,0.2,0),0.075,0.12,"f5b4c3",0.065)
	cylinder(blender,Vector3(0,0.39,0),0.1,0.03,"4a3a33")
	batch_static_meshes(tools)

## Kinds currently visible inside the shop (walking in, seated, eating or leaving).
func kinds_on_screen() -> Array:
	var out: Array = []
	for child in customer_root.get_children():
		if child is GuestActor and child.has_meta("kind") and not child.is_queued_for_deletion(): out.append(str(child.get_meta("kind")))
	return out

## Kinds of the guests the shop has booked into seats right now.
func game_state_guests() -> Array:
	var out: Array = []
	if state_ref == null: return out
	for g in state_ref.data.guests:
		if int(g) >= 0: out.append(str(state_ref.catalog.characters[int(g)%state_ref.catalog.characters.size()].kind))
	return out

## Everyone visible anywhere: in the shop or strolling outside.
func busy_kinds() -> Array:
	var out = kinds_on_screen()
	if outdoor:
		for s in outdoor.strollers:
			if is_instance_valid(s): out.append(str(s.get_meta("kind","")))
	return out

func guest_kinds() -> Array:
	return ["riceball","laide","orange","anthony","naidan","naishu","pipi"]

## A copy of the mesh without the surface painted with this material
## (blend shapes kept), so neither it nor its outline is drawn.
func without_surface(src: Mesh, material_name: String) -> Mesh:
	if not src is ArrayMesh: return src.duplicate()
	var out = ArrayMesh.new()
	out.blend_shape_mode = src.blend_shape_mode
	for b in src.get_blend_shape_count(): out.add_blend_shape(src.get_blend_shape_name(b))
	for i in src.get_surface_count():
		var m = src.surface_get_material(i)
		if m and m.resource_name == material_name: continue
		out.add_surface_from_arrays(src.surface_get_primitive_type(i),src.surface_get_arrays(i),src.surface_get_blend_shape_arrays(i),{},src.surface_get_format(i) & ~Mesh.ARRAY_FORMAT_VERTEX & ~Mesh.ARRAY_FORMAT_INDEX & ~Mesh.ARRAY_FORMAT_NORMAL & ~Mesh.ARRAY_FORMAT_TANGENT & ~Mesh.ARRAY_FORMAT_TEX_UV & ~Mesh.ARRAY_FORMAT_TEX_UV2 & ~Mesh.ARRAY_FORMAT_COLOR & ~Mesh.ARRAY_FORMAT_BONES & ~Mesh.ARRAY_FORMAT_WEIGHTS & ~Mesh.ARRAY_FORMAT_CUSTOM0 & ~Mesh.ARRAY_FORMAT_CUSTOM1 & ~Mesh.ARRAY_FORMAT_CUSTOM2 & ~Mesh.ARRAY_FORMAT_CUSTOM3)
		out.surface_set_material(out.get_surface_count()-1,m)
		out.surface_set_name(out.get_surface_count()-1,src.surface_get_name(i))
	return out

## 皮皮: Yuanyuan's own plush, dyed light blue. Only the hue of her rose fur
## changes; saturation and brightness stay exactly as Yuanyuan's.
const PIPI_HUE = 0.565
func pipi_model() -> Node3D:
	var holder = Node3D.new()
	holder.name = "Pipi"
	var model: Node3D = load("res://assets/models/yuanyuan_mobile.glb").instantiate()
	use_refined_mesh(model,"res://assets/models/yuanyuan_refined.res")
	model.scale = Vector3.ONE*0.88
	holder.add_child(model)
	var fur = ["Rosewater plush","Inner ear velvet","Rose stitch"]
	for mi in model.find_children("*","MeshInstance3D",true,false):
		var mesh: Mesh = without_surface(mi.mesh,"Ivory ribbon linen")
		for i in mesh.get_surface_count():
			var base = mesh.surface_get_material(i)
			if not base is StandardMaterial3D or not fur.has(base.resource_name): continue
			var dyed: StandardMaterial3D = base.duplicate()
			var c = base.albedo_color
			dyed.albedo_color = Color.from_hsv(PIPI_HUE,c.s,c.v,c.a)
			mesh.surface_set_material(i,dyed)
		mi.mesh = mesh
	var anim: AnimationPlayer = model.find_child("AnimationPlayer",true,false)
	if anim and anim.has_animation("idle"):
		anim.get_animation("idle").loop_mode = Animation.LOOP_LINEAR
		anim.play("idle")
		anim.autoplay = "idle"
	return holder

## Reads the floor plan and places the props that were lifted out of the room.
func load_layout() -> void:
	layout = JSON.parse_string(FileAccess.get_file_as_string("res://data/layout.json"))
	for name in layout.props:
		var spot = layout.props[name]
		var node: Node3D = load("res://assets/models/%s.scn" % name).instantiate()
		node.position = Vector3(spot[0],0,spot[1])
		node.rotation.y = deg_to_rad(float(spot[2]))
		add_child(node)
		paint_model(node)
		prop_nodes[name] = node
		# The collection stand was retired; its corner stays open.
		if name == "pedestal": node.visible = false
	# The chalkboard easel stands outside by the door, facing the street.
	sign_node = load("res://assets/models/sign.scn").instantiate()
	sign_node.position = Vector3(-7.95,-0.135,2.55)
	sign_node.rotation.y = -PI/2
	add_child(sign_node)
	paint_model(sign_node)
	if layout.has("oven"):
		oven_node = load("res://assets/models/oven.scn").instantiate()
		oven_node.position = Vector3(layout.oven[0],0,layout.oven[2])
		add_child(oven_node)
		paint_model(oven_node)

## Brings in every table the shop has earned so far (tables never leave).
## With `animate`, new furniture drops in with a bounce, dust and sparkles.
func build_dining(level: int, animate: bool = false) -> void:
	if level <= dining_level: return
	var table_scene = load("res://assets/models/table.scn")
	var chair_scene = load("res://assets/models/chair.scn")
	var order = 0
	for i in range(layout.tables.size()):
		var t: Dictionary = layout.tables[i]
		if int(t.unlock) > level or int(t.unlock) <= dining_level: continue
		var pos = Vector3(t.x,0.12,t.z)
		tables.append(pos)
		var node: Node3D = table_scene.instantiate()
		node.position = Vector3(t.x,0,t.z)
		node.rotation.y = i*1.3
		add_child(node)
		paint_model(node)
		var shadow = MeshInstance3D.new()
		var plane = PlaneMesh.new()
		plane.size = Vector2(2.8,2.8)
		shadow.mesh = plane
		shadow.position = Vector3(0,0.115,0)
		var sm = ShaderMaterial.new()
		sm.shader = preload("res://shaders/contact_shadow.gdshader")
		shadow.material_override = sm
		shadow.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		node.add_child(shadow)
		table_nodes.append(node)
		var fresh: Array[Node3D] = [node]
		for c in layout.chairs:
			if int(c.table) != i: continue
			var seat: Node3D = chair_scene.instantiate()
			seat.position = Vector3(c.x,0,c.z)
			# The template chair's seat faces local +Z; turn each one to its table.
			var to_table = pos-seat.position
			seat.rotation.y = atan2(to_table.x,to_table.z)
			add_child(seat)
			paint_model(seat)
			var side = float(c.side)
			chairs.append({"node":seat,"home":Vector3(c.x,0,c.z),"out":Vector3(side,0,0),"inward":Vector3(-side,0,0),"top":float(c.top),"table":pos,"table_index":i,"owner":-1,"approach":Vector3.ZERO,"dirty":null,"index":chairs.size()})
			fresh.append(seat)
		if is_instance_valid(ambience): ambience.add_candle(pos)
		if animate:
			for k in range(fresh.size()):
				drop_in(fresh[k],0.15+order*0.5+k*0.16)
			order += 1
	dining_level = level
	rebuild_navigation()

## New furniture falls from just above, squashes on landing and settles.
func drop_in(node: Node3D, delay: float) -> void:
	var home = node.position
	node.position = home+Vector3(0,2.4,0)
	node.scale = Vector3.ONE*0.01
	var tw = node.create_tween()
	tw.tween_interval(delay)
	tw.tween_property(node,"scale",Vector3.ONE,0.12)
	tw.tween_property(node,"position",home,0.34).set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_IN)
	tw.tween_callback(func():
		if is_instance_valid(fx):
			fx.dust(home+Vector3(0,0.12,0),8)
			fx.sparkle(home+Vector3(0,0.9,0),12)
		shake = maxf(shake,0.12)
		landed.emit())
	tw.tween_property(node,"scale",Vector3(1.14,0.8,1.14),0.08)
	tw.tween_property(node,"scale",Vector3(0.95,1.08,0.95),0.1)
	tw.tween_property(node,"scale",Vector3.ONE,0.16).set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)

## Picks a free chair. Sometimes guests choose a table that already has
## someone, so friends end up sharing.
func choose_chair(slot: int) -> Dictionary:
	var free: Array = []
	var shared: Array = []
	var empty_tables: Array = []
	var used := {}
	for c in chairs:
		if c.owner >= 0: used[c.table_index] = used.get(c.table_index,0)+1
	for c in chairs:
		if c.owner >= 0 or c.dirty != null: continue
		free.append(c)
		if used.get(c.table_index,0) == 1: shared.append(c)
		elif used.get(c.table_index,0) == 0: empty_tables.append(c)
	if free.is_empty(): return {}
	var pick: Dictionary
	if not shared.is_empty() and randf() < 0.4: pick = shared.pick_random()
	elif not empty_tables.is_empty(): pick = empty_tables.pick_random()
	else: pick = free.pick_random()
	pick.owner = slot
	return pick

func free_chair(chair: Dictionary) -> void:
	chair.owner = -1
	chair.node.position = chair.home

## Where the manager stands to serve this guest.
func service_point(slot: int) -> Vector3:
	if slot < people.size() and is_instance_valid(people[slot]) and not people[slot].chair.is_empty():
		return people[slot].chair.approach
	return Vector3(0,0.12,3.1)

func use_refined_mesh(model: Node3D, path: String) -> void:
	if not ResourceLoader.exists(path): return
	for mi in model.find_children("*","MeshInstance3D",true,false):
		mi.mesh = load(path)
		break

func flower(parent: Node3D, pos: Vector3, size: float) -> void:
	cylinder(parent,pos-Vector3(0,size,0),0.012,size*2,"88a078")
	for j in range(6):
		var a = j*TAU/6.0
		ball(parent,pos+Vector3(cos(a)*size*0.65,0,sin(a)*size*0.65),Vector3(size*0.85,size*0.4,size*0.85),"fff6db")
	ball(parent,pos+Vector3(0,0.04,0),Vector3.ONE*size*0.7,"e2b95f")

func plant(pos: Vector3, size: float) -> void:
	cylinder(self,pos+Vector3(0,size*0.25,0),size*0.29,size*0.5,"d3a687",size*0.36)
	for i in range(7):
		var a = i*TAU/7.0
		var leaf = ball(self,pos+Vector3(cos(a)*size*0.22,size*0.7,sin(a)*size*0.22),Vector3(size*0.25,size*0.9,size*0.3),"8da684" if i%2 == 0 else "aabd92")
		leaf.rotation.z = cos(a)*0.4

## Guest scenes stay referenced, so a new stroller never re-parses its GLB.
var guest_scenes := {}
var closing_in = INF

var guest_protos := {}

## The most open floor near the middle of the shop: as far as possible from
## every table, chair and prop (nav clearance), gently preferring the centre.
func open_spot() -> Vector3:
	var best = manager.position
	var best_score = -INF
	for y in range(nav_size.y):
		for x in range(nav_size.x):
			var d = nav_dist[y*nav_size.x+x]
			if d < 0.9: continue
			var p = navigation.get_point_position(Vector2i(x,y))
			var score = d-0.15*Vector2(p.x,p.y-0.6).length()
			if score > best_score:
				best_score = score
				best = Vector3(p.x,0.12,p.y)
	return best

## Yuanyuan starts the day standing clear of all furniture.
func place_manager() -> void:
	if not path.is_empty() or is_cooking: return
	manager.position = open_spot()
	manager.rotation.y = 0.0

func character(kind: String, _color: String, _apron: bool = false) -> Node3D:
	if kind in GuestModels.KINDS:
		# Built once (warm_up does it while loading) and copied for each visit:
		# building 奶蛋/奶鼠 from their profiles cost 1–2 ms per arrival.
		if not guest_protos.has(kind):
			var built = GuestModels.build(kind)
			# Same storybook paint as the imported plush guests.
			for m in built.find_children("*","MeshInstance3D",true,false):
				if m.material_override is StandardMaterial3D: m.material_override = story_material(m.material_override)
			guest_protos[kind] = built
		return guest_protos[kind].duplicate()
	if kind == "pipi":
		if not guest_protos.has(kind): guest_protos[kind] = pipi_model()
		return guest_protos[kind].duplicate()
	if not guest_scenes.has(kind): guest_scenes[kind] = load("res://assets/models/guest_"+kind+".glb")
	return guest_scenes[kind].instantiate()

## Render each guest in a small offscreen world during loading. Placing them
## under the floor never compiled their visible shader variants, so the first
## arrivals could stall several frames while the phone built those pipelines.
func warm_up() -> void:
	var warm_view = SubViewport.new()
	warm_view.size = Vector2i(384,192)
	warm_view.own_world_3d = true
	warm_view.render_target_update_mode = SubViewport.UPDATE_ALWAYS
	add_child(warm_view)
	var holder = Node3D.new()
	warm_view.add_child(holder)
	var camera_warm = Camera3D.new()
	holder.add_child(camera_warm)
	camera_warm.position = Vector3(0,2.4,6.4)
	camera_warm.look_at(Vector3(0,0.8,0))
	camera_warm.current = true
	var key_warm = DirectionalLight3D.new()
	key_warm.rotation_degrees = Vector3(-35,-25,0)
	key_warm.shadow_enabled = not OS.has_feature("web")
	holder.add_child(key_warm)
	var x = -2.4
	for kind in guest_kinds():
		var model = character(kind,"")
		paint_model(model)
		var actor = GuestActor.new()
		actor.setup(self,model,kind)
		actor.position = Vector3(x,0,0)
		actor.set_process(false)
		holder.add_child(actor)
		x += 1.2
	for i in 6: await get_tree().process_frame
	warm_view.queue_free()

## Browsers (WebGL) compile a shader the first time it is drawn, synchronously:
## the shop's first frame after the check-in froze for seconds. Under the
## loading cover, the real shop (its own lights, sky and fog) draws every
## guest, every dish, the evening lamps and the floor effects in view of the
## camera, so every variant the day will need is compiled up front.
func web_showcase() -> void:
	var holder = Node3D.new()
	add_child(holder)
	var focus = manager.position
	var x = -2.6
	for kind in guest_kinds():
		var model = character(kind,"")
		paint_model(model)
		var actor = GuestActor.new()
		actor.setup(self,model,kind)
		actor.position = focus+Vector3(x,0,1.2)
		actor.set_process(false)
		holder.add_child(actor)
		x += 0.9
	var n = JSON.parse_string(FileAccess.get_file_as_string("res://data/catalog.json")).recipes.size()
	for i in range(n):
		dessert_copy(holder,focus+Vector3(-3.0+(i%10)*0.6,0.9,-0.6+(i/10)*0.5),i,0.8)
		if i % 6 == 5: await get_tree().process_frame
	if is_instance_valid(fx):
		fx.hearts(focus+Vector3(0,1.4,0),3)
		fx.sparkle(focus+Vector3(0,1.0,0),6)
		fx.dust(focus,3)
		fx.footstep(focus)
	# With and without the sun's shadows: the quality governor may switch
	# them off later, and that must not compile anything either.
	var had_shadow = sun.shadow_enabled
	sun.shadow_enabled = not had_shadow
	for i in 3: await get_tree().process_frame
	sun.shadow_enabled = had_shadow
	# Day, then night: every light the evening switches on, at once.
	var lights: Array = []
	if is_instance_valid(ambience):
		for l in ambience.find_children("*","Light3D",true,false):
			lights.append([l,l.light_energy,l.visible])
	for i in 4: await get_tree().process_frame
	for e in lights:
		e[0].visible = true
		e[0].light_energy = 1.0
	for i in 4: await get_tree().process_frame
	for e in lights:
		e[0].light_energy = e[1]
		e[0].visible = e[2]
	for i in 2: await get_tree().process_frame
	holder.queue_free()

static var recipe_kinds: Array = []
static var recipe_ids: Array = []
static var recipe_flavors: Array = []

## A dessert for the shop floor: built once per dish as a template, then
## placed as a copy that shares the template's meshes and materials (building
## every model from scratch cost a visible frame each time one appeared).
var dessert_templates := {}
func dessert_copy(parent: Node3D, pos: Vector3, index: int, size: float = 1.0) -> Node3D:
	if not dessert_templates.has(index):
		var holder = Node3D.new()
		dessert_templates[index] = dessert(holder,Vector3.ZERO,index,1.0)
	var copy: Node3D = dessert_templates[index].duplicate()
	copy.position = pos
	copy.scale = Vector3.ONE*size
	parent.add_child(copy)
	return copy

## Builds the menu's templates ahead of time, one per frame, while loading.
func prebuild_desserts(indices: Array) -> void:
	for i in indices:
		if not dessert_templates.has(i):
			var holder = Node3D.new()
			dessert_templates[i] = dessert(holder,Vector3.ZERO,i,1.0)
			await get_tree().process_frame

func dessert(parent: Node3D, pos: Vector3, index: int, size: float = 1.0) -> Node3D:
	if recipe_kinds.is_empty():
		for r in JSON.parse_string(FileAccess.get_file_as_string("res://data/catalog.json")).recipes:
			recipe_kinds.append(str(r.get("kind","pudding")))
			recipe_flavors.append(str(r.get("flavor","")))
			recipe_ids.append(str(r.get("id","")))
	var kind = recipe_kinds[clampi(index,0,recipe_kinds.size()-1)]
	var flavor = recipe_flavors[clampi(index,0,recipe_flavors.size()-1)]
	var rid = recipe_ids[clampi(index,0,recipe_ids.size()-1)]
	var root = Node3D.new()
	parent.add_child(root)
	root.position = pos
	root.scale = Vector3.ONE*size
	# Dishes rebuilt with the making scenes' own glassware and food.
	if BakeFood3D.has_model(rid):
		var held = Node3D.new()
		held.scale = Vector3.ONE*(0.26 if rid.begins_with("parfait") or rid.begins_with("soda") else (0.36 if rid in BakeFood3D.FOOD_MODELS else 0.3))
		root.add_child(held)
		if not kind.begins_with("drink") and not rid.begins_with("parfait") and rid != "grape_jelly" and not (rid in BakeFood3D.FOOD_MODELS): cylinder(root,Vector3(0,0.035,0),0.42,0.065,"fff2dc")
		BakeFood3D.build_model(held,rid)
		return root
	if not kind.begins_with("drink"): cylinder(root,Vector3(0,0.035,0),0.42,0.065,"fff2dc")
	match kind:
		"prism":
			var cake = Node3D.new()
			cake.position.y = 0.06
			cake.scale = Vector3.ONE*0.6
			root.add_child(cake)
			preload("res://scripts/prism_cake.gd").build(self,cake)
		"pudding":
			# Showa-style: a firm pudding on a footed glass dish, dark caramel,
			# piped cream and a cherry.
			cylinder(root,Vector3(0,0.09,0),0.1,0.06,"e9f2f4")
			var dish = cylinder(root,Vector3(0,0.135,0),0.36,0.04,"e9f2f4",0.4)
			dish.transparency = 0.25
			cylinder(root,Vector3(0,0.3,0),0.25,0.3,"f4cf7c",0.2)
			var caramel = cylinder(root,Vector3(0,0.455,0),0.205,0.04,"7a3f1c")
			caramel.material_override = DessertModels.gloss(self,"7a3f1c",0.3)
			var drip = ball(root,Vector3(0.12,0.4,0.12),Vector3(0.07,0.12,0.06),"7a3f1c")
			drip.material_override = DessertModels.gloss(self,"7a3f1c",0.3)
			DessertModels.cream(self,root,Vector3(0,0.46,0),0.75)
			DessertModels.cherry(self,root,Vector3(0.02,0.66,0.02))
			for k in range(3): ball(root,Vector3(cos(k*2.1+0.4)*0.27,0.2,sin(k*2.1+0.4)*0.27),Vector3(0.12,0.08,0.1),["fff6e6","f7c66a","e2475a"][k])
		"strawberry":
			cylinder(root,Vector3(0,0.23,0),0.32,0.36,"f4dcc0")
			cylinder(root,Vector3(0,0.23,0),0.326,0.07,"e9a19c")
			cylinder(root,Vector3(0,0.43,0),0.34,0.1,"fff3da")
			for j in range(3): ball(root,Vector3(cos(j*TAU/3)*0.16,0.55,sin(j*TAU/3)*0.16),Vector3(0.15,0.23,0.15),"d67d77")
		"matcha":
			cylinder(root,Vector3(0,0.15,0),0.33,0.2,"cca276",0.36)
			for i in range(3): ball(root,Vector3(0,0.29+i*0.11,0),Vector3(0.59-i*0.14,0.22,0.59-i*0.14),"a8bb8b")
			ball(root,Vector3(0,0.59,0),Vector3.ONE*0.12,"fff2d7")
		"macaron":
			var cols = ["f7b6c8","bfe6d3","fde3a8"]
			for i in range(3):
				var y = 0.12+i*0.15
				ball(root,Vector3(0,y,0),Vector3(0.42,0.1,0.42),cols[i])
				cylinder(root,Vector3(0,y+0.055,0),0.17,0.04,"fff6e6")
				ball(root,Vector3(0,y+0.1,0),Vector3(0.42,0.1,0.42),cols[i])
		"cookie":
			for i in range(3):
				var c = cylinder(root,Vector3(0.04*(i-1),0.1+i*0.07,0.03*i),0.24,0.06,"e3b77a")
				c.rotation.z = 0.08*(i-1)
				for k in range(4): ball(c,Vector3(cos(k*1.7)*0.12,0.03,sin(k*1.7)*0.12),Vector3.ONE*0.05,"6b3f2a")
		"cupcake":
			cylinder(root,Vector3(0,0.2,0),0.26,0.26,"f8c9d4",0.2)
			ball(root,Vector3(0,0.37,0),Vector3(0.52,0.2,0.52),"fff3e3")
			ball(root,Vector3(0,0.47,0),Vector3(0.36,0.16,0.36),"fff3e3")
			ball(root,Vector3(0,0.56,0),Vector3(0.2,0.12,0.2),"fff3e3")
			ball(root,Vector3(0,0.65,0),Vector3.ONE*0.1,"d6455a")
		"roll":
			var cake = cylinder(root,Vector3(0,0.22,0),0.2,0.5,"f6e3c6")
			cake.rotation.z = PI/2
			var cream = cylinder(root,Vector3(0.0,0.22,0),0.12,0.52,"fffaf0")
			cream.rotation.z = PI/2
			ball(root,Vector3(0,0.44,0),Vector3(0.12,0.1,0.12),"fffaf0")
			ball(root,Vector3(0,0.52,0),Vector3.ONE*0.08,"d6455a")
		"tart":
			cylinder(root,Vector3(0,0.12,0),0.34,0.12,"d9a462",0.36)
			cylinder(root,Vector3(0,0.17,0),0.29,0.05,"fbe07a")
			for k in range(6): ball(root,Vector3(cos(k*TAU/6)*0.18,0.23,sin(k*TAU/6)*0.18),Vector3(0.1,0.12,0.1),"fff6e6")
			ball(root,Vector3(0,0.25,0),Vector3(0.14,0.05,0.14),"f6e27a")
		"mochi":
			for k in [-1,1]:
				ball(root,Vector3(0.14*k,0.2,0),Vector3(0.3,0.26,0.3),"fbf3f0")
				ball(root,Vector3(0.14*k+0.04,0.33,0.06),Vector3(0.12,0.1,0.1),"e2556b")
			ball(root,Vector3(0,0.42,0),Vector3(0.06,0.05,0.06),"7fae4f")
		"parfait":
			var layers = {"matcha":["c6dca6","7da35a","6d3b2c"],"choco":["c9a27a","5a3322","3b2014"]}.get(flavor,["ffd1a8","f8b4c4","d6455a"])
			cylinder(root,Vector3(0,0.12,0),0.12,0.1,"e8f4f8")
			cylinder(root,Vector3(0,0.34,0),0.2,0.36,layers[0],0.12)
			cylinder(root,Vector3(0,0.42,0),0.205,0.08,layers[1])
			ball(root,Vector3(0,0.58,0),Vector3(0.36,0.2,0.36),"fff6e6" if flavor != "matcha" else "b9d494")
			if flavor == "choco":
				var sauce = ball(root,Vector3(0,0.64,0),Vector3(0.3,0.06,0.3),"3b2014")
				sauce.material_override = DessertModels.gloss(self,"3b2014")
			ball(root,Vector3(0.08,0.69,0),Vector3.ONE*0.1,layers[2])
			var wafer = box(root,Vector3(-0.08,0.72,0),Vector3(0.05,0.24,0.08),"e3b77a")
			wafer.rotation.z = 0.3
		"puff":
			for k in range(3):
				var a = k*TAU/3
				ball(root,Vector3(cos(a)*0.14,0.18+0.02*k,sin(a)*0.14),Vector3(0.3,0.24,0.3),"f2d29b")
			ball(root,Vector3(0,0.36,0),Vector3(0.3,0.24,0.3),"f2d29b")
			ball(root,Vector3(0,0.47,0),Vector3(0.24,0.06,0.24),"fffdf8")
		"cheesecake":
			cylinder(root,Vector3(0,0.12,0),0.33,0.1,"c79b6a")
			cylinder(root,Vector3(0,0.25,0),0.32,0.18,"fbf3dc")
			cylinder(root,Vector3(0,0.36,0),0.32,0.05,"8f6bc4")
			for k in range(7): ball(root,Vector3(cos(k*0.9)*0.18,0.41,sin(k*0.9)*0.18),Vector3.ONE*0.07,"5d4a9e")
		"drink_hot":
			cylinder(root,Vector3(0,0.025,0),0.32,0.05,"fff2dc")
			cylinder(root,Vector3(0,0.22,0),0.2,0.34,"fff8ee",0.22)
			var handle = ring(root,Vector3(0.24,0.22,0),0.08,"fff8ee")
			handle.rotation.x = PI/2
			cylinder(root,Vector3(0,0.385,0),0.2,0.02,"c89c74" if index == 5 else ("8a5a44" if index == 12 else "9fbf7e"))
			ball(root,Vector3(0,0.4,0),Vector3(0.12,0.02,0.1),"fff6e6")
		"drink_iced":
			var tea_body = cylinder(root,Vector3(0,0.27,0),0.17,0.5,"c0703c",0.14)
			tea_body.material_override = DessertModels.gloss(self,"c0703c",0.3)
			var tea_rim = ring(root,Vector3(0,0.52,0),0.17,"eef8fb")
			tea_rim.mesh.inner_radius = 0.16
			tea_rim.mesh.outer_radius = 0.18
			for k in range(3): box(root,Vector3(0.05*(k-1),0.46+0.02*k,0.03*(k%2)),Vector3(0.09,0.09,0.09),"eaf6fb")
			var lemon = cylinder(root,Vector3(0.16,0.57,0),0.08,0.02,"fbe07a")
			lemon.rotation.z = PI/2
			var straw = cylinder(root,Vector3(-0.05,0.68,0),0.015,0.4,"f590a0")
			straw.rotation.z = 0.2
		"drink_glass":
			var milk = cylinder(root,Vector3(0,0.26,0),0.16,0.48,"f5b4c3",0.13)
			milk.material_override = DessertModels.gloss(self,"f5b4c3",0.4)
			var milk_rim = ring(root,Vector3(0,0.5,0),0.16,"eef8fb")
			milk_rim.mesh.inner_radius = 0.15
			milk_rim.mesh.outer_radius = 0.17
			ball(root,Vector3(0.14,0.56,0),Vector3(0.12,0.14,0.12),"e2556b")
			var straw2 = cylinder(root,Vector3(-0.05,0.64,0),0.015,0.36,"7ccfaf")
			straw2.rotation.z = 0.2
		_: DessertModels.build(self,root,kind,flavor)
	return root

## True when a seat's actor no longer matches its booking (served, or the
## booking is gone) even though the booking list itself looks unchanged.
func seats_out_of_date(state: BakeryState) -> bool:
	for i in range(mini(people.size(),state.data.guests.size())):
		var p = people[i]
		if p != null and is_instance_valid(p) and (p.has_meta("served") or int(state.data.guests[i]) < 0): return true
	return false

func sync(state: BakeryState) -> void:
	state_ref = state
	helper.visible = false
	is_baking = not state.data.job.is_empty()
	reduced_motion = not state.data.motion
	if atmosphere: atmosphere.set_shader_parameter("moving",float(state.data.motion))
	if last_cargo != state.data.cargo:
		last_cargo = state.data.cargo.duplicate()
		for child in carry_root.get_children():
			if child.get_index() > 0: child.queue_free()
		carry_root.visible = not last_cargo.is_empty()
		for i in range(last_cargo.size()):
			var centred_x = (float(i)-float(last_cargo.size()-1)*0.5)*0.18
			dessert_copy(carry_root,Vector3(centred_x,0.04,0),int(last_cargo[i]),0.35)
	for pot in room_extra.get_children(): pot.visible = int(pot.get_meta("unlock",9)) <= int(state.data.expansion)
	if int(state.data.expansion) > dining_level: build_dining(int(state.data.expansion),synced_once)
	synced_once = true
	if (last_guests != state.data.guests or seats_out_of_date(state)) and not closed and process_mode != Node.PROCESS_MODE_DISABLED:
		var previous = last_guests.duplicate()
		last_guests = state.data.guests.duplicate()
		var created_this_frame = 0
		var pending_arrivals = false
		for i in range(state.data.orders.size()):
			var here: Node3D = people[i] if i < people.size() and is_instance_valid(people[i]) else null
			# Unchanged only if the seat's actor really is that booking: a guest who
			# was served (or a seat that is now empty) always moves on.
			var same = i < previous.size() and int(previous[i]) == int(state.data.guests[i]) and i < people.size()
			if same and here != null and (here.has_meta("served") or int(state.data.guests[i]) < 0): same = false
			if same: continue
			if (created_this_frame >= 1 or t < next_arrival_time) and int(state.data.guests[i]) >= 0:
				last_guests[i] = -2
				pending_arrivals = true
				continue
			if i < people.size() and is_instance_valid(people[i]): send_guest_home(people[i])
			if int(state.data.guests[i]) < 0:
				if i < people.size(): people[i] = null
				else: people.append(null)
				continue
			created_this_frame += 1
			next_arrival_time = t+ARRIVAL_GAP
			var who = state.catalog.characters[int(state.data.guests[i])%state.catalog.characters.size()]
			var model = character(who.kind,who.color)
			paint_model(model)
			var person = GuestActor.new()
			person.setup(self,model,who.kind)
			person.set_meta("kind",str(who.kind))
			person.position = OUTSIDE+Vector3(-0.4,0,0)
			person.footstep.connect(func(at): if is_instance_valid(fx): fx.footstep(at))
			person.done_eating.connect(finished_eating)
			customer_root.add_child(person)
			guest_arrived.emit(i)
			if i < people.size(): people[i] = person
			else: people.append(person)
			var chair = choose_chair(i)
			var route = [OUTSIDE,ENTRANCE]
			route.append_array(npc_route(ENTRANCE,chair.approach if not chair.is_empty() else Vector3(0,0.12,3)))
			if not chair.is_empty(): route.append(chair.approach)
			person.enter(route,chair,0.3)
			hit(person,Vector3(0,0.8,0),Vector3(0.9,1.9,0.9),"guest",i)
		if pending_arrivals and not arrival_timer_armed:
			arrival_timer_armed = true
			var wait_seconds = maxf(0.05,next_arrival_time-t)
			get_tree().create_timer(wait_seconds).timeout.connect(func():
				arrival_timer_armed = false
				if is_instance_valid(self) and not closed and process_mode != Node.PROCESS_MODE_DISABLED: sync(state_ref))
	var total_stock = state.stock_total()
	if total_stock != last_stock:
		last_stock = total_stock
		# Ready desserts on the counter: only the slots whose dish changed are
		# rebuilt (rebuilding all five models at once cost a visible frame).
		var want: Array = []
		for index in range(state.data.stock.size()):
			for j in range(mini(3,state.data.stock[index])):
				if want.size() < 5: want.append(index)
		for slot in range(maxi(want.size(),counter_items.size())):
			var have = counter_items[slot] if slot < counter_items.size() else null
			var dish = int(want[slot]) if slot < want.size() else -1
			if have != null and is_instance_valid(have) and int(have.get_meta("dish",-2)) == dish: continue
			if have != null and is_instance_valid(have): have.queue_free()
			var node: Node3D = null
			if dish >= 0:
				node = dessert_copy(cake_root,Vector3(-0.15+slot*0.32,1.36,-0.65),dish,0.4)
				node.set_meta("dish",dish)
			if slot < counter_items.size(): counter_items[slot] = node
			else: counter_items.append(node)
		while counter_items.size() > want.size() and counter_items.back() == null: counter_items.pop_back()
	if false and state.data.equipped != last_equipped:
		last_equipped = state.data.equipped
		for child in display_root.get_children(): child.queue_free()
		if last_equipped.is_empty(): flower(display_root,Vector3(0,0.4,0),0.28)
		for item in state.catalog.collectibles:
			if item.id == last_equipped: make_collectible(display_root,item)

func make_collectible(parent: Node3D, item: Dictionary) -> Node3D:
	var root = Node3D.new()
	parent.add_child(root)
	var rarity = int(item.rarity)
	var palette = ["efe8dc","8cc8f5","c39af2","f2c35a","f4a9d3"]
	var color: String = palette[rarity]
	if item.id == "rainbow":
		preload("res://scripts/prism_cake.gd").build(self,root)
		return root
	var main_mesh: MeshInstance3D
	match item.id:
		"daisy":
			main_mesh = cylinder(root,Vector3(0,0.17,0),0.16,0.34,color,0.12)
			for i in range(3): flower(root,Vector3((i-1)*0.15,0.6+0.08*(i%2),0),0.18)
		"cup":
			main_mesh = cylinder(root,Vector3(0,0.23,0),0.25,0.43,color)
			var handle = ring(root,Vector3(0.28,0.25,0),0.15,"bfa888")
			handle.rotation.x = PI/2
			cylinder(root,Vector3(0,0.45,0),0.21,0.025,"9b7057")
		"bell":
			main_mesh = cylinder(root,Vector3(0,0.26,0),0.29,0.38,color,0.1)
			ball(root,Vector3(0,0.5,0),Vector3.ONE*0.13,"f6dc9b")
		"crystal":
			main_mesh = cylinder(root,Vector3(0,0.37,0),0.26,0.65,color,0)
			main_mesh.mesh.radial_segments = 6
		"moon":
			main_mesh = ball(root,Vector3(0,0.25,0),Vector3(0.72,0.24,0.6),color)
			ball(root,Vector3(0,0.4,0),Vector3(0.72,0.2,0.6),"e2cbe7")
		"mushroom":
			cylinder(root,Vector3(0,0.23,0),0.14,0.4,"f4e3c8")
			main_mesh = ball(root,Vector3(0,0.5,0),Vector3(0.75,0.4,0.7),color)
			for x in [-0.2,0,0.2]: ball(root,Vector3(x,0.67,0),Vector3.ONE*0.09,"fff1df")
		"crown":
			main_mesh = cylinder(root,Vector3(0,0.22,0),0.31,0.24,color)
			for i in range(5):
				var a = i*TAU/5.0
				cylinder(root,Vector3(cos(a)*0.24,0.43,sin(a)*0.24),0.095,0.36,color,0)
				ball(root,Vector3(cos(a)*0.24,0.63,sin(a)*0.24),Vector3.ONE*0.08,"fff0bb")
		"sun":
			main_mesh = cylinder(root,Vector3(0,0.25,0),0.34,0.45,color,0.1)
		"star":
			main_mesh = ball(root,Vector3(0,0.38,0),Vector3(0.59,0.7,0.59),color)
			cylinder(root,Vector3(0,0.76,0),0.13,0.1,"e6c37d")
	if rarity >= 2:
		var halo = ring(root,Vector3(0,0.4,0),0.52,color)
		halo.rotation_degrees = Vector3(25,0,20)
		halo.set_meta("spin",true)
	if rarity >= 3:
		for i in range(5):
			var a = i*TAU/5.0
			var mote = ball(root,Vector3(cos(a)*0.5,0.6+i*0.08,sin(a)*0.5),Vector3.ONE*0.07,"fff0bd")
			mote.set_meta("spark",true)
	if rarity >= 3:
		var shader_mat = ShaderMaterial.new()
		shader_mat.shader = preload("res://shaders/prism.gdshader")
		shader_mat.set_shader_parameter("tint",Color(color))
		shader_mat.set_shader_parameter("strength",1.0 if rarity == 4 else 0.45)
		main_mesh.material_override = shader_mat
		var halo2 = ring(root,Vector3(0,0.45,0),0.65,"e3c5df")
		halo2.rotation_degrees.z = 65
		halo2.set_meta("spin",true)
	return root

## Story scenes lean the camera in on whoever is talking.
var focus_point := Vector3(0,0.62,0.1)
var focus_goal := 0.0
var focus_k := 0.0

func focus_on(point: Vector3) -> void:
	focus_point = point
	focus_goal = 1.0

func unfocus() -> void:
	focus_goal = 0.0

func update_camera() -> void:
	var a = 0.16 + orbit
	var home = Vector3(0,0.62,0.1)
	var k = focus_k*focus_k*(3.0-2.0*focus_k)
	var look = home.lerp(focus_point,k)
	camera.position = Vector3(sin(a)*15.6,12.1,cos(a)*15.6)+(look-home)
	camera.look_at(look)
	camera.h_offset = randf_range(-1,1)*shake
	# Lift the speaker into the upper part of the frame, clear of the dialogue box.
	camera.v_offset = randf_range(-1,1)*shake-0.85*k
	camera.fov = (zoom*2.0 - reveal_power*0.5)*lerpf(1.0,0.5,k)

func pick(point: Vector2) -> void:
	var origin = camera.project_ray_origin(point)
	var query = PhysicsRayQueryParameters3D.create(origin,origin+camera.project_ray_normal(point)*60)
	var result = get_world_3d().direct_space_state.intersect_ray(query)
	if not result.is_empty():
		if result.collider.get_meta("kind","") == "floor": ground_tapped.emit(result.position)
		else: tapped.emit(result.collider.get_meta("kind",""),result.collider.get_meta("index",0))

func _process(delta: float) -> void:
	t += delta
	orbit = lerpf(orbit,target_orbit,1-exp(-delta*8))
	focus_k = move_toward(focus_k,focus_goal,delta*1.6)
	shake = move_toward(shake,0.0,delta*0.9)
	update_camera()
	var movement = 0.0 if reduced_motion else 1.0
	step_manager(delta)
	helper.position.y = 0.1+sin(t*3)*0.03*movement
	check_door()
	step_guests(delta)
	for i in range(steam.size()):
		steam[i].visible = is_baking
		var phase = fmod(t*0.42+i*0.2,1.0)
		steam[i].position = Vector3(3.1+sin(phase*5+i)*0.16,1.7+phase*0.8,-1.0)
		steam[i].scale = Vector3.ONE*.11*(0.5+sin(phase*PI)*1.2)
	for i in range(sparkles.size()):
		var phase = t*0.2+i*2.4
		sparkles[i].position = Vector3(sin(phase*0.7+i)*4,0.5+fmod(t*0.11+i*0.26,2.5),cos(phase+i)*3)
		sparkles[i].visible = false
	if display_root.get_child_count() > 0:
		var item = display_root.get_child(0)
		if item is Node3D:
			item.rotation.y += delta*0.35*movement
			item.position.y = sin(t*1.6)*0.045*movement
			for child in item.get_children():
				if child.has_meta("spin"): child.rotation.y += delta*0.5*movement

## Free floor for a walker's body.
func guest_walkable(pos: Vector3) -> bool:
	return walkable(pos)

## Everyone walking around inside, refreshed once per frame for avoidance.
func walkers() -> Array:
	var frame = Engine.get_process_frames()
	if frame != walker_frame:
		walker_frame = frame
		walker_cache = [manager]
		for m in minis:
			if is_instance_valid(m): walker_cache.append(m)
		for child in customer_root.get_children():
			if child is GuestActor and not child.door_waiting and not child.stroll and child.delay <= 0.0 and child.visible and child.state in ["enter","exit","wait"]: walker_cache.append(child)
	return walker_cache

func npc_route(from: Vector3, to: Vector3) -> Array:
	var route: Array = []
	for p in route_between(from,to): route.append(p)
	return route

## Replan once around a moving actor, then restore the shared static grid.
## This runs only after a walker has actually stopped progressing.
func route_around(from: Vector3, to: Vector3, blocker: Node3D) -> Array:
	if not is_instance_valid(blocker): return npc_route(from,to)
	var centre = cell_of(blocker.position)
	var start = nearest_cell(from)
	var finish = nearest_cell(to)
	var temporarily_blocked: Array[Vector2i] = []
	for y in range(centre.y-4,centre.y+5):
		for x in range(centre.x-4,centre.x+5):
			var cell = Vector2i(x,y)
			if x < 0 or y < 0 or x >= nav_size.x or y >= nav_size.y or cell == start or cell == finish: continue
			if navigation.is_point_solid(cell): continue
			var at = navigation.get_point_position(cell)
			if at.distance_to(Vector2(blocker.position.x,blocker.position.z)) > 0.52: continue
			navigation.set_point_solid(cell,true)
			temporarily_blocked.append(cell)
	var alternative = npc_route(from,to)
	for cell in temporarily_blocked: navigation.set_point_solid(cell,false)
	return alternative

func add_contact_shadow(actor: Node3D, footprint: Vector2) -> void:
	var shadow = MeshInstance3D.new()
	var plane = PlaneMesh.new()
	plane.size = footprint
	shadow.mesh = plane
	shadow.position.y = -0.005
	var m = ShaderMaterial.new()
	m.shader = preload("res://shaders/contact_shadow.gdshader")
	m.set_shader_parameter("opacity",0.28)
	shadow.material_override = m
	shadow.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	actor.add_child(shadow)

func release_guest(slot: int) -> void:
	if slot < last_guests.size(): last_guests[slot] = -1
	if closed and slot < people.size() and is_instance_valid(people[slot]):
		send_guest_home(people[slot])

func send_guest_home(person: Node3D) -> void:
	if not person is GuestActor: return
	# A served guest stays and enjoys the dessert before leaving.
	if person.has_meta("served") and person.state == "seated":
		person.start_eating(int(person.get_meta("served")))
		diners.append(person)
		return
	walk_home(person)

func walk_home(person: GuestActor) -> void:
	var start: Vector3 = person.chair.approach if person.state in ["seated","tuck","eating"] and not person.chair.is_empty() else person.position
	var out = npc_route(start,ENTRANCE)
	out.append_array([ENTRANCE,OUTSIDE,OUTSIDE+Vector3(-1.2,0,0.4)])
	person.leave(out)
	departing.append(person)

## Called when a guest finishes eating: they leave, the plate stays.
func table_serving_position(chair: Dictionary) -> Vector3:
	# The wooden top sits at y=1.105 in the table scene. Keep both the
	# dessert and the empty plate at the same seat-side place on its surface.
	return Vector3(chair.table.x,1.13,chair.table.z)-chair.inward*0.46

func finished_eating(person: GuestActor) -> void:
	diners.erase(person)
	if not person.chair.is_empty(): leave_plate(person.chair)
	walk_home(person)

func leave_plate(chair: Dictionary) -> void:
	if chair.dirty != null: return
	var plate = Node3D.new()
	plate.position = table_serving_position(chair)
	add_child(plate)
	cylinder(plate,Vector3(0,0.02,0),0.2,0.03,"fff6e6")
	for i in range(4):
		ball(plate,Vector3(randf_range(-0.09,0.09),0.05,randf_range(-0.09,0.09)),Vector3.ONE*0.035,"d9a46a")
	var fork = box(plate,Vector3(0.05,0.045,0.02),Vector3(0.22,0.012,0.025),"c9ced3")
	fork.rotation.y = 0.6
	hit(plate,Vector3(0,0.1,0),Vector3(0.6,0.5,0.6),"dirty",chair.index)
	chair.dirty = plate
	plate.scale = Vector3.ONE*0.01
	plate.create_tween().tween_property(plate,"scale",Vector3.ONE,0.35).set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)
	dirty_plates.append(chair)
	plate_left.emit(chair.index)

func clean_plate(chair_index: int) -> bool:
	if chair_index < 0 or chair_index >= chairs.size(): return false
	var chair = chairs[chair_index]
	if chair.dirty == null: return false
	var plate: Node3D = chair.dirty
	chair.dirty = null
	dirty_plates.erase(chair)
	if is_instance_valid(fx):
		fx.sparkle(plate.global_position+Vector3(0,0.2,0),14,Color(0.8,0.95,1.0))
		for i in range(8): fx.spawn(WorldFX.PUFF,plate.global_position+Vector3(randf_range(-0.2,0.2),0.1,randf_range(-0.2,0.2)),Vector3(0,0.8,0),0.7,0.12,Color(0.85,0.95,1.0,0.8),0.0,0.6)
	var tw = plate.create_tween()
	tw.tween_property(plate,"scale",Vector3.ONE*1.2,0.08)
	tw.tween_property(plate,"scale",Vector3.ONE*0.01,0.2)
	tw.tween_callback(plate.queue_free)
	return true

func step_guests(delta: float) -> void:
	diners = diners.filter(func(actor): return is_instance_valid(actor) and actor.state == "eating")
	departing = departing.filter(func(actor): return is_instance_valid(actor) and not actor.is_queued_for_deletion())
	# The door only moves while it is opening or closing (no transform writes
	# every frame while it rests).
	if is_instance_valid(door):
		var want = -1.25 if door_open_request else 0.0
		if absf(door.rotation.y-want) > 0.002: door.rotation.y = lerpf(door.rotation.y,want,1-exp(-delta*4))
	door_open_request = false

# ------------------------------------------------------------ crowd
## Runs after every walker has moved this frame (high process priority), so
## bodies are separated before anything is drawn.
class CrowdSolver extends Node:
	var world
	func _process(_delta: float) -> void:
		if is_instance_valid(world): world.resolve_crowd()

var crowd_solver: CrowdSolver

## [node, radius, mobility]. Mobility 0 means "solid, never pushed": guests in
## the middle of pulling out a chair or hopping are animated precisely.
func crowd_bodies() -> Array:
	var out: Array = []
	if is_instance_valid(manager):
		# Yuanyuan goes where the player sent her: while she walks, everyone
		# else makes way and she is never pushed back. (A helper standing on
		# her destination used to hold her off it for good.)
		out.append([manager,0.34,0.0 if not path.is_empty() else 0.45])
	for m in minis:
		if is_instance_valid(m) and m.visible: out.append([m,0.22,1.0])
	if is_instance_valid(customer_root):
		for child in customer_root.get_children():
			if not child is GuestActor or not child.visible or child.is_queued_for_deletion() or child.delay > 0.0: continue
			# Whoever holds the doorway goes through; people waiting give way.
			if child.state in ["enter","exit","wait"]: out.append([child,0.28,0.15 if holds_door(child) else (1.0 if child.door_waiting else 0.8)])
			elif child.state in ["pull","hop_on","hop_off","tuck","untuck","exit_chair"]: out.append([child,0.26,0.0])
	return out

## Pairwise soft-body separation. Pushes are split by mobility and only land on
## walkable floor (walkers already outside the grid, at the door or strolling
## past, move freely), so nobody is shoved into furniture.
func resolve_crowd() -> void:
	var bodies = crowd_bodies()
	track_progress(bodies)
	# Someone who has been stuck on another walker slips past for a moment,
	# so no pair of walkers can ever lock each other in place.
	bodies = bodies.filter(func(b): return float(b[0].get_meta("ghost_until",0.0)) < t)
	var n = bodies.size()
	if n < 2: return
	for _pass in range(2):
		for i in range(n):
			for j in range(i+1,n):
				var a: Node3D = bodies[i][0]
				var b: Node3D = bodies[j][0]
				var d = Vector2(b.position.x-a.position.x,b.position.z-a.position.z)
				var gap = float(bodies[i][1])+float(bodies[j][1])
				var l = d.length()
				if l >= gap: continue
				var ma = float(bodies[i][2])
				var mb = float(bodies[j][2])
				if ma+mb <= 0.0: continue
				var normal = d/l if l > 0.0005 else Vector2(1,0).rotated(float(i*7+j*13))
				var overlap = gap-l
				nudge(a,-normal*overlap*ma/(ma+mb))
				nudge(b,normal*overlap*mb/(ma+mb))
				# Head-on: both step to their own right, like people in a hallway,
				# instead of pushing straight into each other.
				var ha: Vector2 = a.get_meta("heading",Vector2.ZERO)
				var hb: Vector2 = b.get_meta("heading",Vector2.ZERO)
				if ha.length_squared() > 0.01 and hb.length_squared() > 0.01 and ha.dot(hb) < -0.3:
					var side = 0.35*overlap
					if ma > 0.0: nudge(a,Vector2(-ha.y,ha.x)*side)
					if mb > 0.0: nudge(b,Vector2(-hb.y,hb.x)*side)

## Who wants to walk right now (manager with a path, guests entering or
## leaving, a busy helper).
func wants_to_walk(actor: Node3D) -> bool:
	if actor == manager: return not path.is_empty()
	if actor is GuestActor: return actor.state in ["enter","exit"] and not actor.door_waiting
	if actor in minis: return not actor.route.is_empty()
	return false

## Heading and stuck time per walker; after 1.4 s without progress a walker
## ghosts through the crowd for 0.9 s.
func track_progress(bodies: Array) -> void:
	for b in bodies:
		var a: Node3D = b[0]
		var here = Vector2(a.position.x,a.position.z)
		var last: Vector2 = a.get_meta("last_pos",here)
		var moved = here-last
		a.set_meta("last_pos",here)
		if moved.length() > 0.0005: a.set_meta("heading",a.get_meta("heading",moved.normalized()).lerp(moved.normalized(),0.3))
		if not wants_to_walk(a):
			a.set_meta("stuck",0.0)
			a.set_meta("heading",Vector2.ZERO)
			continue
		var dt = get_process_delta_time()
		var stuck = float(a.get_meta("stuck",0.0))
		stuck = stuck+dt if moved.length() < 0.25*dt else maxf(0.0,stuck-dt*2.0)
		if stuck > 1.4:
			a.set_meta("ghost_until",t+0.9)
			stuck = 0.0
		a.set_meta("stuck",stuck)

func nudge(actor: Node3D, by: Vector2) -> void:
	if by.length_squared() < 1e-8: return
	var from = actor.position
	var free = not walkable(from)
	# Straight away first, then along either axis, then sideways, so someone
	# backed against furniture still slides clear.
	var side = Vector3(-by.y,0,by.x)
	for candidate in [Vector3(by.x,0,by.y),Vector3(by.x,0,0),Vector3(0,0,by.y),side,-side]:
		var to = from+candidate
		if free or walkable(to):
			actor.position = Vector3(to.x,from.y,to.z)
			return

func build_sunlight() -> void:
	atmosphere = InkCamera.install(camera,true,1.42)

## The shadow pass draws every caster at full detail (it does not use mesh
## LODs), and the shop's big models cost more there than in the picture
## itself. Each heavy static mesh casts its shadow from one of its own LODs
## instead: the shadow map's texels are far coarser than the dropped detail,
## so the shadows look the same at a fraction of the triangles.
func make_shadow_proxies(root: Node = self) -> int:
	var made = 0
	for n in root.find_children("*", "MeshInstance3D", true, false):
		var mi: MeshInstance3D = n
		if mi.mesh == null or mi.skin != null or mi.cast_shadow == GeometryInstance3D.SHADOW_CASTING_SETTING_OFF: continue
		if mi.cast_shadow == GeometryInstance3D.SHADOW_CASTING_SETTING_SHADOWS_ONLY: continue
		if not (mi.mesh is ArrayMesh) or mi.has_meta("shadow_proxy"): continue
		if str(mi.skeleton) != "" and mi.get_node_or_null(mi.skeleton) is Skeleton3D: continue
		var proxy_mesh = shadow_lod_mesh(mi.mesh)
		if proxy_mesh == null: continue
		var proxy = MeshInstance3D.new()
		proxy.mesh = proxy_mesh
		proxy.material_override = mi.material_override
		for s in proxy_mesh.get_surface_count():
			var mat = mi.get_surface_override_material(s)
			if mat: proxy.set_surface_override_material(s, mat)
		proxy.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_SHADOWS_ONLY
		proxy.layers = mi.layers
		mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		mi.set_meta("shadow_proxy", true)
		mi.add_child(proxy)
		made += 1
	return made

static var shadow_cache := {}
func shadow_lod_mesh(mesh: ArrayMesh) -> ArrayMesh:
	if shadow_cache.has(mesh): return shadow_cache[mesh]
	var out: ArrayMesh = null
	var total = 0
	var saved = 0
	var built = ArrayMesh.new()
	for s in mesh.get_surface_count():
		var arrays = mesh.surface_get_arrays(s)
		var info = RenderingServer.mesh_get_surface(mesh.get_rid(), s)
		var full: PackedInt32Array = arrays[Mesh.ARRAY_INDEX] if arrays[Mesh.ARRAY_INDEX] else PackedInt32Array()
		var count = full.size()
		total += count
		var pick = full
		var lods: Array = info.get("lods", [])
		var bytes: PackedByteArray = info.get("index_data", PackedByteArray())
		if count > 3000 and not lods.is_empty() and bytes.size() > 0:
			var width = bytes.size() / count
			# The coarsest LOD that still keeps about a quarter of the triangles.
			for lod in lods:
				var data: PackedByteArray = lod.get("index_data", PackedByteArray())
				var n = data.size() / width
				if n < count * 0.22 or n % 3 != 0: break
				pick = data.to_int32_array() if width == 4 else unpack16(data)
		saved += count - pick.size()
		# Shadows need only positions (and UVs for cut-out materials).
		var lean = []
		lean.resize(Mesh.ARRAY_MAX)
		lean[Mesh.ARRAY_VERTEX] = arrays[Mesh.ARRAY_VERTEX]
		lean[Mesh.ARRAY_NORMAL] = arrays[Mesh.ARRAY_NORMAL]
		lean[Mesh.ARRAY_TEX_UV] = arrays[Mesh.ARRAY_TEX_UV]
		lean[Mesh.ARRAY_INDEX] = pick
		arrays = lean
		built.add_surface_from_arrays(mesh.surface_get_primitive_type(s), arrays)
		built.surface_set_material(built.get_surface_count() - 1, mesh.surface_get_material(s))
	if total > 0 and saved > total * 0.3: out = built
	shadow_cache[mesh] = out
	return out

static func unpack16(data: PackedByteArray) -> PackedInt32Array:
	var out = PackedInt32Array()
	out.resize(data.size() / 2)
	for i in out.size(): out[i] = data.decode_u16(i * 2)
	return out
