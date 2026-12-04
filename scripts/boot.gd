extends Node
## Launcher: shows the loading screen, keeps the desktop app's content up to
## date from GitHub Pages (progress lives in user:// and is never touched),
## then hands the same loading screen over to the shop.

const UPDATE_URL = "https://jijiwo537-crypto.github.io/yuanyuan-bakery/update/"
const DIR = "user://update"

var loader

func _ready() -> void:
	loader = preload("res://scripts/loader_screen.gd").new()
	if OS.get_name() == "Web":
		# The page's own loader already drew the first 30%.
		loader.set_progress(0.3, "載入甜點店")
		loader.shown = 0.3
	get_tree().root.add_child.call_deferred(loader)
	await get_tree().process_frame
	await get_tree().process_frame
	if OS.get_name() != "Web" and (not OS.has_feature("editor") or OS.get_environment("YY_UPDATE_URL") != ""):
		await update_content()
	loader.set_progress(0.3, "載入甜點店")
	await load_main()

func build_of(path: String) -> int:
	if not FileAccess.file_exists(path): return 0
	return int(FileAccess.get_file_as_string(path).strip_edges())

func update_content() -> void:
	DirAccess.make_dir_recursive_absolute(DIR)
	var have = build_of("res://build.txt")
	var saved = build_of(DIR + "/build.txt")
	var pack = DIR + "/game.pck"
	if saved > have and FileAccess.file_exists(pack):
		if ProjectSettings.load_resource_pack(pack, true): have = saved
	loader.set_progress(0.05, "檢查更新")
	var base = OS.get_environment("YY_UPDATE_URL") if OS.get_environment("YY_UPDATE_URL") != "" else UPDATE_URL
	var info = await fetch(base + "version.json", 6.0)
	if info == null: return
	var json = JSON.parse_string(info.get_string_from_utf8())
	if typeof(json) != TYPE_DICTIONARY: return
	var latest = int(json.get("build", 0))
	if latest <= have: return
	loader.set_progress(0.08, "下載更新")
	var tmp = DIR + "/game.pck.part"
	var ok = await fetch(base + "game.pck?b=%d" % latest, 300.0, tmp, 0.08, 0.28)
	if ok == null or not FileAccess.file_exists(tmp): return
	DirAccess.remove_absolute(pack)
	DirAccess.rename_absolute(tmp, pack)
	if ProjectSettings.load_resource_pack(pack, true):
		var f = FileAccess.open(DIR + "/build.txt", FileAccess.WRITE)
		f.store_string(str(latest))
		f.close()

## Returns the body (or true when saved to a file), or null on any failure.
func fetch(url: String, timeout: float, file := "", p0 := 0.0, p1 := 0.0):
	var req = HTTPRequest.new()
	req.timeout = timeout
	if file != "": req.download_file = file
	add_child(req)
	if req.request(url) != OK:
		req.queue_free()
		return null
	var result = [null]
	req.request_completed.connect(func(r, code, _h, body): result[0] = [r, code, body])
	while result[0] == null:
		if file != "" and req.get_body_size() > 0:
			loader.set_progress(lerpf(p0, p1, float(req.get_downloaded_bytes()) / req.get_body_size()))
		await get_tree().process_frame
	req.queue_free()
	var r = result[0]
	if r[0] != HTTPRequest.RESULT_SUCCESS or r[1] != 200: return null
	return true if file != "" else r[2]

func load_main() -> void:
	var path = "res://scenes/main.tscn"
	ResourceLoader.load_threaded_request(path)
	var prog = []
	while true:
		var st = ResourceLoader.load_threaded_get_status(path, prog)
		if st != ResourceLoader.THREAD_LOAD_IN_PROGRESS: break
		loader.set_progress(0.3 + 0.25 * (prog[0] if prog.size() else 0.0))
		await get_tree().process_frame
	var scene: PackedScene = ResourceLoader.load_threaded_get(path)
	loader.set_progress(0.58, "佈置店面")
	await get_tree().process_frame
	var main = scene.instantiate()
	main.set("boot_loader", loader)
	get_tree().root.add_child(main)
	get_tree().current_scene = main
	queue_free()
