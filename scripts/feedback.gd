class_name BakeryFeedback
extends Node
## Sound and haptics. Every cue is a pre-rendered file in assets/sfx (made by
## tools/build_sfx.py); this node plays them through a small voice pool with
## gentle pitch variation so repeated sounds (coins, ticks, whisks) never
## sound machine-gunned, and pairs each with its own Core Haptics rhythm.

var enabled_sound = true
var enabled_haptics = true
var streams: Dictionary = {}
var pool: Array[AudioStreamPlayer] = []
var next_voice = 0
var last_played: Dictionary = {}
const VOICES = 24
const SFX_DIR = "res://assets/sfx/"

## Old names used around the game, mapped onto the new library.
const ALIASES = {
	"bake":"dish_done", "draw":"capsule", "rare":"reveal3", "open":"sheet_open", "closing":"close_fanfare",
	"discovery":"discovery", "upgrade":"upgrade", "mint":"glass", "strawberry":"sweet", "cream":"paper",
}
## Loudness per cue (dB). Ceremonies stand out, UI stays polite.
const VOLUME = {
	"tap":-9.0, "paper":-8.0, "glass":-9.0, "sweet":-8.0, "honey":-8.0, "sky":-9.0, "gear":-8.0, "floor":-13.0,
	"guest":-8.0, "order":-7.0, "toast":-12.0, "count_tick":-14.0, "crank_tick":-6.0, "whisk":-9.0,
	"coin_land":-9.0, "star_land":-8.0, "sheet_open":-10.0, "sheet_close":-12.0, "toggle_on":-8.0, "toggle_off":-8.0,
	"open_fanfare":-2.0, "close_fanfare":-3.0, "achievement":-2.0, "level_up":-3.0, "rainbow_confirm":-1.0,
	"coin_shower":-5.0, "capsule":-7.0, "error":-6.0, "pour":-8.0,
}
## Cues that should vary in pitch each time (semitone range).
const JITTER = {"tap":1.0,"paper":1.5,"coin_land":0.0,"count_tick":2.0,"whisk":2.5,"crank_tick":1.0,"floor":1.5,"guest":2.0,"heart":1.0,"capsule_shake":2.0,"pickup":1.0,"star_land":1.0,"order":0.5}
## Core Haptics rhythms: [on ms, gap ms, on ms, ...] and strength.
const HAPTICS = {
	"tap":[[8],0.35], "paper":[[8],0.3], "glass":[[10],0.4], "sweet":[[10,30,8],0.45], "honey":[[12],0.45], "sky":[[8],0.3],
	"gear":[[6,30,6],0.4], "toggle_on":[[8,40,12],0.5], "toggle_off":[[12,40,6],0.4], "error":[[30,50,30],0.7],
	"order":[[12],0.5], "guest":[[10],0.4], "floor":[[6],0.25], "capsule":[[8,20,8,20,8],0.5],
	"coin":[[16,35,22],0.75], "pickup":[[14],0.5], "serve":[[25,40,18],0.8], "dish_done":[[20,60,30],0.75],
	"perfect":[[18,30,18,30,40],0.9], "upgrade":[[22,45,40],0.8], "heart":[[10,40,10],0.5], "clean":[[14,30,14],0.5],
	"level_up":[[40,60,30,60,80],1.0], "achievement":[[10,30,10,30,10,30,90],1.0], "stamp":[[60],1.0],
	"open_fanfare":[[20,80,20,300,90],0.9], "close_fanfare":[[30,250,30],0.5], "gift":[[12,40,12,40,40],0.7],
	"capsule_drop":[[40,180,20,120,10],0.8], "capsule_open":[[60],1.0], "rainbow_confirm":[[120,60,80,60,120],1.0],
	"tier_up1":[[30,50,40],0.8], "tier_up2":[[35,45,50],0.85], "tier_up3":[[40,40,60],0.9], "tier_up4":[[60,40,90],1.0],
	"reveal0":[[20],0.6], "reveal1":[[25,40,20],0.7], "reveal2":[[30,40,30],0.8], "reveal3":[[40,40,40,40,60],0.9], "reveal4":[[60,40,60,40,120],1.0],
	"combo_hit":[[25],0.8], "impact":[[80],1.0], "xp":[[8,30,8,30,12],0.5], "star_land":[[10],0.45], "coin_shower":[[10,40,10,40,10,40,10],0.6],
}

func _ready() -> void:
	for i in range(VOICES):
		var p = AudioStreamPlayer.new()
		add_child(p)
		pool.append(p)
	var dir = DirAccess.open(SFX_DIR)
	if dir:
		for f in dir.get_files():
			var file = f.trim_suffix(".import").trim_suffix(".remap")
			if not file.ends_with(".wav") or streams.has(file.get_basename()): continue
			var res = load(SFX_DIR+file)
			if res: streams[file.get_basename()] = res

func resolve(kind: String) -> String:
	if streams.has(kind): return kind
	var alias = ALIASES.get(kind,"")
	if streams.has(alias): return alias
	if kind == "coin_land": return "coin_land%d" % (randi()%5)
	return "tap"

## Plays a cue. `pitch` is in semitones; `volume` adds dB on top of the mix.
func sound(kind: String, pitch: float = 0.0, volume: float = 0.0, delay: float = 0.0) -> void:
	if not enabled_sound: return
	if delay > 0.0:
		await get_tree().create_timer(delay,true,false,true).timeout
		if not enabled_sound: return
	var name = resolve(kind)
	var stream = streams.get(name)
	if stream == null: return
	# Rate-limit identical cues so a burst of 30 coins is one shimmering roll.
	var now = Time.get_ticks_msec()
	if now-int(last_played.get(name,-1000)) < 28 and not name.begins_with("coin_land"): return
	last_played[name] = now
	var family = name.rstrip("0123456789")
	var jitter = float(JITTER.get(family,0.0))
	var p = pool[next_voice]
	next_voice = (next_voice+1)%pool.size()
	p.stop()
	p.stream = stream
	p.volume_db = float(VOLUME.get(name,VOLUME.get(family,-5.0)))+volume
	p.pitch_scale = pow(2.0,(pitch+randf_range(-jitter,jitter)*0.5)/12.0)
	p.play()

func play(kind: String = "tap") -> void:
	sound(kind)
	haptic(resolve(kind))

func haptic(kind: String) -> void:
	if not enabled_haptics: return
	var spec = HAPTICS.get(kind,HAPTICS.get(kind.rstrip("0123456789"),[[10],0.4]))
	var pattern: Array = spec[0]
	for i in range(pattern.size()):
		if i%2 == 0: Input.vibrate_handheld(int(pattern[i]),float(spec[1]))
		else: await get_tree().create_timer(pattern[i]/1000.0,true,false,true).timeout

## A tuned celesta note (the bell sample transposed to `frequency`). Keeps
## the old blip(frequency, length, volume, delay) call sites working, now with
## a real instrument instead of a sine beep.
func blip(frequency: float, _length: float = 0.18, volume: float = -8.0, delay: float = 0.0) -> void:
	var semis = 12.0*log(maxf(20.0,frequency)/1046.5)/log(2.0)
	sound("bell_ref",clampf(semis,-36,30),volume+4.0,delay)

## Snaps any frequency to the C-major pentatonic so improvised runs stay sweet.
func pentatonic(step: int, base: float = 523.25) -> float:
	var scale = [0,2,4,7,9]
	var octave = floori(step/5.0)
	return base*pow(2.0,(octave*12+scale[posmod(step,5)])/12.0)

## Anticipation: a rising riser under ticking clicks.
func anticipation(duration: float) -> void:
	sound("riser",0.0,-4.0)
	for i in range(5):
		await get_tree().create_timer(duration/6.0,true,false,true).timeout
		sound("crank_tick",i*2.0)
		if enabled_haptics: Input.vibrate_handheld(8+i*3,0.2+i*.1)

## Combo landing: a punchy hit plus a celesta that climbs a pentatonic step per
## combo, gaining a third and a fifth as the streak grows.
func combo(n: int) -> void:
	var tier = clampi(n/4,0,4)
	sound("combo_hit",tier*0.5,-4.0+tier)
	var root = pentatonic(mini(n-1,14),523.25)
	blip(root,0.25,-6)
	if n >= 4: blip(root*1.26,0.25,-9,0.03)
	if n >= 8: blip(root*1.5,0.3,-9,0.06)
	if n >= 12: blip(root*2.0,0.4,-10,0.09)
	if n >= 16: sound("star_land",0,-4,0.1)
	if enabled_haptics:
		Input.vibrate_handheld(18+tier*12,0.6+tier*0.1)
		if tier >= 2:
			await get_tree().create_timer(0.07,true,false,true).timeout
			Input.vibrate_handheld(25+tier*10,1.0)

## Short celebratory flourish (grades, small wins).
func fanfare() -> void:
	sound("grade_great")
	sound("star_land",2.0,-6.0,0.1)
	if enabled_haptics: Input.vibrate_handheld(40,0.8)

func buzz(strength: float = 0.5, ms: int = 15) -> void:
	if enabled_haptics: Input.vibrate_handheld(ms,strength)

## Legacy helper (procedural sine tone), still used by a few tests.
func tone(frequency: float, length: float) -> AudioStreamWAV:
	var stream = AudioStreamWAV.new()
	stream.mix_rate = 22050
	stream.format = AudioStreamWAV.FORMAT_16_BITS
	var bytes = PackedByteArray()
	bytes.resize(int(22050*length)*2)
	for i in range(bytes.size()/2):
		var t = float(i)/22050.0
		var envelope = minf(t*80.0,1.0)*pow(maxf(0.0,1.0-t/length),2.3)
		bytes.encode_s16(i*2,int(sin(t*frequency*TAU)*envelope*0.14*32767))
	stream.data = bytes
	return stream
