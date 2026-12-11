class_name Story
extends RefCounted
## Every line the characters say, and each guest's special story events.
## Defaults live in data/story.json; the dialogue studio (studio/story.html)
## edits them and hands back a code that the settings sheet pastes into
## user://story.json, which then replaces the defaults.
##
## An event becomes available once its trigger is met (friendship level,
## shop day, an earlier event). When that guest sits down, their order
## bubble shows a "!" and tapping it plays the scene. Most scenes end with a
## special request: serve that dish to the guest to see the ending and
## collect the reward.

const DEFAULTS = "res://data/story.json"
const OVERRIDE = "user://story.json"
const PREFIX = "YYST1:"
const CATEGORIES = ["greet","chat","waiting","served","perfect","leave","open","close"]

var state: BakeryState
var book: Dictionary = {}
var rng = RandomNumberGenerator.new()
## Runtime only: which event each seat is offering, and the request in play.
var offers: Dictionary = {}     # slot -> event id
var request: Dictionary = {}    # {slot, event, recipe}
var shown_today = 0

func _init(s: BakeryState) -> void:
	state = s
	rng.randomize()
	reload()

func reload() -> void:
	book = JSON.parse_string(FileAccess.get_file_as_string(DEFAULTS))
	if FileAccess.file_exists(OVERRIDE):
		var custom = JSON.parse_string(FileAccess.get_file_as_string(OVERRIDE))
		# A code pasted before a rewrite of the built-in lines is set aside.
		if custom is Dictionary and custom.get("format","") == "yuanyuan-story" and int(custom.get("version",1)) >= int(book.get("version",1)): book = custom

func saved() -> Dictionary:
	if not state.data.has("story") or not state.data.story is Dictionary: state.data.story = {}
	state.data.story.merge({"done":{}},false)
	return state.data.story

func speaker(who: String) -> Dictionary:
	var s: Dictionary = book.get("speakers",{}).get(who,{})
	return {"name":str(s.get("name",who)),"color":Color(str(s.get("color","f590a0")))}

## A random line of one kind for one character ("" if they have none).
func line(who: String, kind: String) -> String:
	var pool: Array = book.get("lines",{}).get(who,{}).get(kind,[])
	return str(pool[rng.randi_range(0,pool.size()-1)]) if not pool.is_empty() else ""

func event(id: String) -> Dictionary:
	for e in book.get("events",[]):
		if e.id == id: return e
	return {}

func is_done(id: String) -> bool:
	return saved().done.has(id)

## Guest stories are switched off until they are designed.
const ENABLED = false

func can_play(e: Dictionary) -> bool:
	if not ENABLED: return false
	if is_done(e.id): return false
	if e.has("after") and not str(e.after).is_empty() and not is_done(str(e.after)): return false
	var t: Dictionary = e.get("trigger",{})
	if state.affection_level(str(e.guest)) < int(t.get("heart",1)): return false
	if int(state.data.day) < int(t.get("day",1)): return false
	if int(state.progress.data().main.chapter) < int(t.get("chapter",0)): return false
	return true

## Called when a guest sits down: maybe they have something to tell.
func roll_offer(slot: int, guest_id: String) -> void:
	offers.erase(slot)
	if shown_today >= 2 or not request.is_empty() or offers.size() > 0: return
	for e in book.get("events",[]):
		if str(e.guest) != guest_id or not can_play(e): continue
		if rng.randf() <= float(e.get("trigger",{}).get("chance",0.6)): offers[slot] = str(e.id)
		return

func offer(slot: int) -> String:
	return str(offers.get(slot,""))

func clear_slot(slot: int) -> void:
	offers.erase(slot)
	if int(request.get("slot",-1)) == slot: request = {}

func new_day() -> void:
	offers.clear()
	request = {}
	shown_today = 0

## The dish the scene asks for. A guest's favourite that is not on the menu
## yet is learned on the spot (the story teaches Yuanyuan the recipe).
func request_recipe(e: Dictionary) -> int:
	var r: Dictionary = e.get("request",{})
	if r.is_empty(): return -1
	return clampi(int(r.recipe),0,state.catalog.recipes.size()-1)

func finish(id: String) -> Dictionary:
	var e = event(id)
	if e.is_empty() or is_done(id): return {}
	saved().done[id] = Progress.today()
	request = {}
	state.progress.grant(e.get("reward",{}))
	state.progress.record("story")
	state.feat("stories",saved().done.size())
	return e.get("reward",{})

## Every event with whether it is done, open, or still locked (for the
## side-quest list).
func overview() -> Array:
	if not ENABLED: return []
	var out = []
	for e in book.get("events",[]):
		var t: Dictionary = e.get("trigger",{})
		var status = "done" if is_done(e.id) else ("open" if can_play(e) else "locked")
		var hint = "好感度 Lv.%d" % int(t.get("heart",1))
		if int(t.get("day",1)) > 1: hint += "・第 %d 天後" % int(t.get("day",1))
		if e.has("after"): hint += "・接續「%s」" % str(event(str(e.after)).get("title",""))
		out.append({"id":e.id,"guest":e.guest,"title":e.title,"status":status,"hint":hint,"reward":e.get("reward",{})})
	return out

# ------------------------------------------------------------ studio codes
## Reads a code from the dialogue studio. Returns the number of events, or -1.
func apply_code(code: String) -> int:
	code = code.strip_edges()
	if not code.begins_with(PREFIX): return -1
	var raw = Marshalls.base64_to_utf8(code.substr(PREFIX.length()))
	var parsed = JSON.parse_string(raw)
	if not parsed is Dictionary or parsed.get("format","") != "yuanyuan-story" or not parsed.get("events",null) is Array: return -1
	var f = FileAccess.open(OVERRIDE,FileAccess.WRITE)
	if not f: return -1
	f.store_string(JSON.stringify(parsed))
	f.close()
	reload()
	return book.events.size()

func reset() -> void:
	if FileAccess.file_exists(OVERRIDE): DirAccess.remove_absolute(OVERRIDE)
	reload()
