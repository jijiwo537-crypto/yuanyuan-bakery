class_name GlyphWarmup
extends Control
## Fonts draw each character from a cache that is filled the first time a
## character is needed at a given size and outline. Filling it costs a
## fraction of a millisecond per character, which added up to dropped frames
## whenever new text appeared (a timer's first digits, a toast, a sheet).
## This node fills the cache ahead of time, a few milliseconds per frame:
## every character the game uses, in the bold and regular faces, at the
## sizes and outlines the interface draws with. It works through the list
## while the player is on menus and slows down to a trickle during service.

const SIZES_BOLD = [12,13,14,15,16,17,18,19,20,21,22,23,24,26,27,28,30,32,34,40,56]
const SIZES_REGULAR = [13,14,15,16,17,18,19,20,21,22,24]
## [size, outline] pairs drawn with an outline in the interface.
const OUTLINED = [[13,4],[14,5],[15,5],[18,6],[20,6],[21,9],[22,8],[24,4],[24,6],[24,7],[26,8],[30,8],[32,10],[34,8],[34,10],[46,12]]
var jobs: Array = []
var text = ""
var cursor = 0
var busy: Callable

func _ready() -> void:
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	position = Vector2(-6000,-6000)
	text = gather()
	var bold = UIKit.bold()
	var regular = UIKit.font()
	# Digits, punctuation and Latin first: they change every second.
	for s in SIZES_BOLD: jobs.append([bold,s,0])
	for p in OUTLINED: jobs.append([bold,p[0],p[1]])
	# The common outline widths at the common sizes (result stamp, ribbons,
	# buttons), so a sheet's first frame never rasterises outlines.
	for size in [18,20,22,24,26,28,30]:
		for w in [3,4,5,6,7]:
			if not OUTLINED.has([size,w]): jobs.append([bold,size,w])
	for s in SIZES_REGULAR: jobs.append([regular,s,0])

## Every character in the game's text: scripts, data and the latin set.
static func gather() -> String:
	var seen = {}
	var out = "0123456789:+-×%/.,!?()  ABCDEFGHIJKLMNOPQRSTUVWXYZabcdefghijklmnopqrstuvwxyz"
	for ch in out: seen[ch] = true
	for dir_path in ["res://scripts","res://data"]:
		var dir = DirAccess.open(dir_path)
		if dir == null: continue
		for file in dir.get_files():
			if not (file.ends_with(".gd") or file.ends_with(".json")): continue
			for ch in FileAccess.get_file_as_string(dir_path+"/"+file):
				if ch.unicode_at(0) < 0x2000 or seen.has(ch): continue
				seen[ch] = true
				out += ch
	# The player's own lines from the dialogue studio.
	for extra in ["user://story.json","user://lettering.json"]:
		if not FileAccess.file_exists(extra): continue
		for ch in FileAccess.get_file_as_string(extra):
			if ch.unicode_at(0) < 0x2000 or seen.has(ch): continue
			seen[ch] = true
			out += ch
	return out

func _process(_delta: float) -> void:
	if jobs.is_empty():
		queue_free()
		return
	queue_redraw()

func _draw() -> void:
	# A few milliseconds on menus; a sliver while the shop is busy.
	var budget = 500 if busy.is_valid() and busy.call() else 4000
	var start = Time.get_ticks_usec()
	while not jobs.is_empty() and Time.get_ticks_usec()-start < budget:
		var job: Array = jobs[0]
		var chunk = text.substr(cursor,24)
		if job[2] > 0: draw_string_outline(job[0],Vector2.ZERO,chunk,HORIZONTAL_ALIGNMENT_LEFT,-1,job[1],job[2],Color.WHITE)
		draw_string(job[0],Vector2.ZERO,chunk,HORIZONTAL_ALIGNMENT_LEFT,-1,job[1],Color.WHITE)
		cursor += 24
		if cursor >= text.length():
			cursor = 0
			jobs.pop_front()
