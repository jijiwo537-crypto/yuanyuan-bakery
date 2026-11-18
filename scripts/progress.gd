class_name Progress
extends RefCounted
## Long and short goals: the main storyline (chapters), side quests (each
## guest's friendship and special stories), ten weekly tasks, three daily
## tasks, and the seven-day check-in. Definitions live in data/quests.json;
## progress is kept in state.data.progress and saved with the game.
##
## Gameplay reports what happened through `record(stat, amount)`:
##   serve, bake, perfect, earn, tip, clean, draw, upgrade, day, stars3,
##   heart, story, vip, special, checkin            (counted)
##   combo                                          (best value in the period)
## and a few goals read the shop directly: menu, menu_star, menu_all,
## heart_level, friends3.

var state: BakeryState
var defs: Dictionary
## Fired when something becomes claimable, so the HUD can light its dot.
signal changed

const DERIVED = ["menu","menu_star","menu_all","heart_level","friends3"]

func _init(s: BakeryState) -> void:
	state = s
	defs = JSON.parse_string(FileAccess.get_file_as_string("res://data/quests.json"))
	ensure()

func data() -> Dictionary:
	# The save can be swapped out under us (load, reset, tests): repair lazily.
	if not state.data.has("progress") or not state.data.progress is Dictionary or not state.data.progress.has("checkin"): ensure()
	return state.data.progress

## Creates or repairs the saved progress and rolls daily/weekly tasks over.
func ensure() -> void:
	if not state.data.has("progress") or not state.data.progress is Dictionary: state.data.progress = {}
	var p: Dictionary = state.data.progress
	for key in ["main","daily","weekly","side","checkin"]:
		if not p.has(key) or not p[key] is Dictionary: p[key] = {}
	for key in ["daily","weekly"]: p[key].merge({"ids":[],"counts":{},"claimed":{}},false)
	p.main.merge({"chapter":0,"counts":{}},false)
	p.side.merge({"claimed":{}},false)
	p.checkin.merge({"last":"","streak":0,"weeks":0,"total":0},false)
	roll_periods()

static func today() -> String:
	return Time.get_date_string_from_system(false)

static func day_number() -> int:
	var d = Time.get_date_dict_from_system(false)
	return int(Time.get_unix_time_from_datetime_dict({"year":d.year,"month":d.month,"day":d.day,"hour":12,"minute":0,"second":0})/86400)

## Monday-based week number (1970-01-01 was a Thursday).
static func week_key() -> String:
	return str(int(floor((day_number()+3)/7.0)))

func pick(pool: Array, count: int, seed_text: String) -> Array:
	var rng = RandomNumberGenerator.new()
	rng.seed = hash(seed_text)
	var ids: Array = []
	for d in pool: ids.append(d.id)
	for i in range(ids.size()-1,0,-1):
		var j = rng.randi_range(0,i)
		var tmp = ids[i]; ids[i] = ids[j]; ids[j] = tmp
	return ids.slice(0,mini(count,ids.size()))

func roll_periods() -> void:
	var p = data()
	if p.daily.get("date","") != today():
		p.daily = {"date":today(),"ids":pick(defs.daily_pool,int(defs.daily_count),"day"+today()),"counts":{},"claimed":{}}
	if p.weekly.get("week","") != week_key():
		p.weekly = {"week":week_key(),"ids":pick(defs.weekly_pool,int(defs.weekly_count),"week"+week_key()),"counts":{},"claimed":{}}

# ------------------------------------------------------------------ tracking
func record(stat: String, amount: int = 1) -> void:
	roll_periods()
	var p = data()
	var before = claimable_count()
	for scope in [p.daily,p.weekly]:
		for id in scope.ids:
			var d = find(defs.daily_pool if scope == p.daily else defs.weekly_pool,id)
			if d.is_empty() or d.stat != stat: continue
			bump(scope.counts,id,d,amount)
	var ch = chapter()
	if not ch.is_empty():
		for g in ch.goals:
			if g.stat == stat: bump(p.main.counts,g.id,g,amount)
	if claimable_count() != before: changed.emit()

func bump(counts: Dictionary, id: String, d: Dictionary, amount: int) -> void:
	if d.get("kind","sum") == "max": counts[id] = maxi(int(counts.get(id,0)),amount)
	else: counts[id] = int(counts.get(id,0))+amount

func find(pool: Array, id: String) -> Dictionary:
	for d in pool:
		if d.id == id: return d
	return {}

## Current value of a goal's stat (derived goals read the shop itself).
func value(d: Dictionary, counts: Dictionary) -> int:
	match d.stat:
		"menu": return state.menu_count()
		"menu_all": return 1 if state.menu_count() >= state.catalog.recipes.size() else 0
		"menu_star":
			var best = 0
			for i in range(state.catalog.recipes.size()): best = maxi(best,state.menu_stars(i))
			return best
		"heart_level":
			var best = 1
			for id in state.data.affection: best = maxi(best,state.affection_level(id))
			return best
		"friends3":
			var n = 0
			for c in state.catalog.characters:
				if state.affection_level(str(c.id)) >= 3: n += 1
			return n
	return int(counts.get(d.id,0))

func done(d: Dictionary, counts: Dictionary) -> bool:
	return value(d,counts) >= int(d.count)

# ------------------------------------------------------------------ main line
func chapter() -> Dictionary:
	var i = int(data().main.chapter)
	return defs.main[i] if i < defs.main.size() else {}

func chapter_done() -> bool:
	var ch = chapter()
	if ch.is_empty(): return false
	for g in ch.goals:
		if not done(g,data().main.counts): return false
	return true

## The first unfinished goal of the chapter, for the HUD tracker.
func next_goal() -> Dictionary:
	var ch = chapter()
	if ch.is_empty(): return {}
	for g in ch.goals:
		if not done(g,data().main.counts): return g
	return ch.goals.back()

func claim_chapter() -> Dictionary:
	if not chapter_done(): return {}
	var ch = chapter()
	data().main.chapter = int(data().main.chapter)+1
	data().main.counts = {}
	grant(ch.reward)
	changed.emit()
	return ch.reward

# ------------------------------------------------------------------ daily / weekly
func tasks(kind: String) -> Array:
	roll_periods()
	var scope = data()[kind]
	var pool = defs.daily_pool if kind == "daily" else defs.weekly_pool
	var out = []
	for id in scope.ids:
		var d = find(pool,id)
		if not d.is_empty(): out.append({"def":d,"value":mini(value(d,scope.counts),int(d.count)),"done":done(d,scope.counts),"claimed":scope.claimed.has(id)})
	return out

func claim_task(kind: String, id: String) -> Dictionary:
	var scope = data()[kind]
	var pool = defs.daily_pool if kind == "daily" else defs.weekly_pool
	var d = find(pool,id)
	if d.is_empty() or scope.claimed.has(id) or not done(d,scope.counts): return {}
	scope.claimed[id] = true
	grant(d.reward)
	changed.emit()
	return d.reward

# ------------------------------------------------------------------ side quests
## Friendship goals for every guest, plus their special stories (Story).
func side_quests() -> Array:
	var out = []
	for c in state.catalog.characters:
		for lv in [3,5,8]:
			var id = "heart_%s_%d" % [c.id,lv]
			var level = state.affection_level(str(c.id))
			out.append({"id":id,"title":"和%s成為好朋友 Lv.%d" % [c.name,lv],"desc":"款待%s，好感度達到 Lv.%d" % [c.name,lv],"value":mini(level,lv),"count":lv,"done":level >= lv,"claimed":data().side.claimed.has(id),"reward":{"stars":lv,"coins":lv*60},"guest":str(c.id)})
	return out

func claim_side(id: String) -> Dictionary:
	for q in side_quests():
		if q.id == id and q.done and not q.claimed:
			data().side.claimed[id] = true
			grant(q.reward)
			changed.emit()
			return q.reward
	return {}

# ------------------------------------------------------------------ check-in
func checked_in_today() -> bool:
	return data().checkin.last == today()

## Which of the seven days today would be (1-7), keeping the streak only if
## yesterday was signed.
func checkin_day() -> int:
	var c = data().checkin
	if checked_in_today(): return int(c.streak)
	var yesterday = Time.get_date_string_from_unix_time((day_number()-1)*86400+43200)
	var streak = int(c.streak) if c.last == yesterday else 0
	return streak%7+1

func checkin_rewards() -> Array:
	var cycles: Array = defs.checkin.cycles
	return cycles[int(data().checkin.weeks)%cycles.size()]

## Coins grow 10% for every full week in a row, up to +50%.
func checkin_bonus() -> float:
	return 1.0+0.1*mini(int(data().checkin.weeks),5)

func check_in() -> Dictionary:
	if checked_in_today(): return {}
	var day = checkin_day()
	var c = data().checkin
	var reward: Dictionary = checkin_rewards()[day-1].duplicate()
	if reward.has("coins"): reward.coins = int(round(float(reward.coins)*checkin_bonus()))
	c.last = today()
	c.streak = day
	c.total = int(c.total)+1
	if day == 7: c.weeks = int(c.weeks)+1
	grant(reward)
	record("checkin")
	state.feat("streak",day+7*int(c.weeks)-(7 if day == 7 else 0))
	if int(Time.get_time_dict_from_system().hour) < 7: state.feat("early_bird")
	return reward

# ------------------------------------------------------------------ rewards
func grant(reward: Dictionary) -> void:
	state.data.coins += int(reward.get("coins",0))
	state.data.stars += int(reward.get("stars",0))
	state.data.xp += int(reward.get("xp",0))

## How many rewards are waiting to be collected (for the HUD dot).
func claimable_count() -> int:
	var n = 1 if chapter_done() else 0
	for kind in ["daily","weekly"]:
		for t in tasks(kind):
			if t.done and not t.claimed: n += 1
	for q in side_quests():
		if q.done and not q.claimed: n += 1
	return n
