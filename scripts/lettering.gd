class_name Lettering
extends RefCounted
## Colours of every reward word: a gradient from `top` to `bottom` inside the
## cocoa ink outline. Defaults live in data/lettering.json; the lettering
## studio (a web page) edits them and hands back a code that the settings
## sheet pastes into user://lettering.json, which overrides the defaults.
##
## Code format: "YYLT1:" followed by base64 of {"kind":["top","bottom"], …}.

const DEFAULTS = "res://data/lettering.json"
const OVERRIDE = "user://lettering.json"
const PREFIX = "YYLT1:"
static var _data: Dictionary = {}
static var _custom: Dictionary = {}

static func load_all() -> void:
	_data = JSON.parse_string(FileAccess.get_file_as_string(DEFAULTS))
	_custom = {}
	if FileAccess.file_exists(OVERRIDE):
		var saved = JSON.parse_string(FileAccess.get_file_as_string(OVERRIDE))
		if saved is Dictionary: _custom = clean(saved)

## [top, bottom] for a kind of word; empty when the kind is unknown.
static func colors(kind: String) -> Array:
	if _data.is_empty(): load_all()
	var texts: Dictionary = _data.get("texts",{})
	if not texts.has(kind): return []
	var pair = _custom.get(kind,[texts[kind].top,texts[kind].bottom])
	return [Color(pair[0]),Color(pair[1])]

static func kinds() -> Array:
	if _data.is_empty(): load_all()
	return _data.get("texts",{}).keys()

## Keeps only known kinds with two valid colours.
static func clean(raw: Dictionary) -> Dictionary:
	var out = {}
	var texts: Dictionary = _data.get("texts",{})
	for k in raw:
		var v = raw[k]
		if not texts.has(k) or not v is Array or v.size() < 2: continue
		if not Color.html_is_valid(str(v[0])) or not Color.html_is_valid(str(v[1])): continue
		out[k] = [str(v[0]).trim_prefix("#"),str(v[1]).trim_prefix("#")]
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
