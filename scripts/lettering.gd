class_name Lettering
extends RefCounted
## Colours of every reward word. Each letter takes a hue along a range across
## the word (`start` for the first letter, turning by `span` degrees by the
## last), at a set vividness (`sat`) and brightness (`val`); `ink` is the
## outline and drop shadow, `lip` the visible side under the letters.
## Defaults live in data/lettering.json; the lettering studio
## (studio/lettering.html) edits them and hands back a code that the settings
## sheet pastes into user://lettering.json, which overrides the defaults.
##
## Code format: "YYLT2:" + base64 of {"kind":{"start":…,"span":…,"sat":…,
## "val":…,"ink":"rrggbb","lip":"rrggbb"}, …}; any field may be left out.

const DEFAULTS = "res://data/lettering.json"
const OVERRIDE = "user://lettering.json"
const PREFIX = "YYLT2:"
const FIELDS = ["start","span","sat","val","ink","lip"]
static var _data: Dictionary = {}
static var _custom: Dictionary = {}

static func load_all() -> void:
	_data = JSON.parse_string(FileAccess.get_file_as_string(DEFAULTS))
	_custom = {}
	if FileAccess.file_exists(OVERRIDE):
		var saved = JSON.parse_string(FileAccess.get_file_as_string(OVERRIDE))
		if saved is Dictionary: _custom = clean(saved)

## The colours of one kind of word, or an empty dictionary if unknown:
## {start, span (turns, 0..1 per full circle), sat, val, ink: Color, lip: Color}.
static func look(kind: String) -> Dictionary:
	if _data.is_empty(): load_all()
	var texts: Dictionary = _data.get("texts",{})
	if kind.is_empty() or not texts.has(kind): return {}
	var d: Dictionary = texts[kind].duplicate()
	d.merge(_custom.get(kind,{}),true)
	var own: Dictionary = _custom.get(kind,{})
	return {"custom":own.has("start") or own.has("span") or own.has("sat") or own.has("val"),"start":float(d.start)/360.0,"span":float(d.span)/360.0,"sat":float(d.sat),"val":float(d.val),"ink":Color(str(d.ink)),"lip":Color(str(d.lip)),
		"tint":[Color(str(d.tint[0])),Color(str(d.tint[1]))] if d.has("tint") else []}

## Keeps only known kinds and well-formed fields.
static func clean(raw: Dictionary) -> Dictionary:
	if _data.is_empty(): _data = JSON.parse_string(FileAccess.get_file_as_string(DEFAULTS))
	var out = {}
	var texts: Dictionary = _data.get("texts",{})
	for k in raw:
		if not texts.has(k) or not raw[k] is Dictionary: continue
		var v: Dictionary = raw[k]
		var keep = {}
		for f in FIELDS:
			if not v.has(f): continue
			if f in ["ink","lip"]:
				if Color.html_is_valid(str(v[f])): keep[f] = str(v[f]).trim_prefix("#")
			elif typeof(v[f]) in [TYPE_FLOAT,TYPE_INT]:
				keep[f] = clampf(float(v[f]),-720.0,720.0) if f in ["start","span"] else clampf(float(v[f]),0.0,1.0)
		if not keep.is_empty(): out[k] = keep
	return out

## Reads a code from the studio. Returns how many words it recoloured, or -1.
static func apply_code(code: String) -> int:
	if _data.is_empty(): load_all()
	code = code.strip_edges()
	var at = code.find(PREFIX)
	if at < 0: return -1
	var body = code.substr(at+PREFIX.length()).split(" ")[0].split("\n")[0]
	var raw = JSON.parse_string(Marshalls.base64_to_utf8(body))
	if not raw is Dictionary: return -1
	var picked = clean(raw)
	if picked.is_empty(): return -1
	_custom = picked
	var f = FileAccess.open(OVERRIDE,FileAccess.WRITE)
	if f:
		f.store_string(JSON.stringify(_custom))
		f.close()
	return picked.size()

static func reset() -> void:
	_custom = {}
	if FileAccess.file_exists(OVERRIDE): DirAccess.remove_absolute(OVERRIDE)
