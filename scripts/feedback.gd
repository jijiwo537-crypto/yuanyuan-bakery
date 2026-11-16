class_name BakeryFeedback
extends Node

var enabled_sound = true
var enabled_haptics = true
var streams: Dictionary = {}

func _ready() -> void:
	for pair in [["tap",660.0],["paper",440.0],["glass",880.0],["sweet",987.77],["discovery",740.0],["open",659.25],["closing",523.25],["coin",1046.5],["bake",783.99],["upgrade",1318.5],["draw",523.25],["rare",1567.98],["error",220.0]]:
		streams[pair[0]] = tone(pair[1],0.2 if pair[0] != "rare" else 0.65)

func tone(frequency: float, length: float) -> AudioStreamWAV:
	var stream = AudioStreamWAV.new()
	stream.mix_rate = 22050
	stream.format = AudioStreamWAV.FORMAT_16_BITS
	var bytes = PackedByteArray()
	bytes.resize(int(22050*length)*2)
	for i in range(bytes.size()/2):
		var t = float(i)/22050.0
		var envelope = minf(t*80.0,1.0)*pow(maxf(0.0,1.0-t/length),2.3)
		var sample = (sin(t*frequency*TAU)+sin(t*frequency*2*TAU)*0.18)*envelope*0.14
		bytes.encode_s16(i*2,int(sample*32767))
	stream.data = bytes
	return stream

func play(kind: String = "tap") -> void:
	if enabled_sound and streams.has(kind):
		var player = AudioStreamPlayer.new()
		player.stream = streams[kind]
		player.volume_db = -11 if kind in ["paper","glass","sweet","discovery"] else -7
		player.pitch_scale = {"paper":0.8,"glass":1.13,"sweet":1.22,"discovery":0.95,"closing":0.78}.get(kind,1.0)
		add_child(player)
		player.finished.connect(player.queue_free)
		player.play()
		if kind in ["open","closing","discovery","sweet"]:
			var notes = {"open":[1.25,1.5,2.0],"closing":[1.5,1.25,1.0],"discovery":[1.25,1.5],"sweet":[1.5]}[kind]
			for i in notes.size(): blip(float({"open":659.25,"closing":523.25,"discovery":740.0,"sweet":987.77}[kind])*notes[i],0.12,-17,0.045*(i+1))
	if not enabled_haptics: return
	# Godot 4.7's OS_AppleEmbedded routes this through Core Haptics on
	# supported iPhones, with the engine's system-vibration fallback.
	var patterns = {"tap":[12],"coin":[16,35,22],"bake":[20,60,30],"upgrade":[22,45,40],"draw":[15,65,15,65,30],"rare":[12,50,18,55,25,60,65],"error":[35]}
	var pattern: Array = patterns.get(kind,[12])
	for i in range(pattern.size()):
		if i%2 == 0: Input.vibrate_handheld(pattern[i],0.45 if kind == "tap" else 0.75)
		else: await get_tree().create_timer(pattern[i]/1000.0).timeout

func anticipation(duration: float) -> void:
	for i in range(5):
		await get_tree().create_timer(duration/7.0).timeout
		if enabled_sound:
			var player = AudioStreamPlayer.new()
			player.stream = tone(440.0*pow(1.16,i),0.12)
			player.volume_db = -18+i
			add_child(player)
			player.finished.connect(player.queue_free)
			player.play()
		if enabled_haptics: Input.vibrate_handheld(8+i*3,0.2+i*.1)

var tone_cache: Dictionary = {}

func cached_tone(frequency: float, length: float) -> AudioStreamWAV:
	var key = "%d:%d" % [int(frequency),int(length*100)]
	if not tone_cache.has(key): tone_cache[key] = tone(frequency,length)
	return tone_cache[key]

func blip(frequency: float, length: float = 0.18, volume: float = -8.0, delay: float = 0.0) -> void:
	if not enabled_sound: return
	if delay > 0: await get_tree().create_timer(delay,true,false,true).timeout
	var player = AudioStreamPlayer.new()
	player.stream = cached_tone(frequency,length)
	player.volume_db = volume
	add_child(player)
	player.finished.connect(player.queue_free)
	player.play()

## A percussive thump: a fast pitch drop with noise, like a hit landing.
func hit_stream(weight: float) -> AudioStreamWAV:
	var key = "hit:%d" % int(weight*10)
	if tone_cache.has(key): return tone_cache[key]
	var stream = AudioStreamWAV.new()
	stream.mix_rate = 22050
	stream.format = AudioStreamWAV.FORMAT_16_BITS
	var length = 0.16+0.1*weight
	var bytes = PackedByteArray()
	bytes.resize(int(22050*length)*2)
	var phase = 0.0
	for i in range(bytes.size()/2):
		var t = float(i)/22050.0
		var f = lerpf(220.0+120*weight,60.0,minf(1.0,t*14.0))
		phase += f*TAU/22050.0
		var env = pow(maxf(0.0,1.0-t/length),3.0)
		var noise = (randf()*2.0-1.0)*maxf(0.0,1.0-t*30.0)*0.6
		var sample = (sin(phase)*0.9+noise)*env*0.32
		bytes.encode_s16(i*2,int(clampf(sample,-1,1)*32767))
	stream.data = bytes
	tone_cache[key] = stream
	return stream

## Combo landing: the thump gets heavier and the chime climbs a semitone per
## step, gaining a third and a fifth as the streak grows.
func combo(n: int) -> void:
	var tier = clampi(n/4,0,4)
	if enabled_sound:
		var p = AudioStreamPlayer.new()
		p.stream = hit_stream(tier/4.0)
		p.volume_db = -6+tier
		add_child(p)
		p.finished.connect(p.queue_free)
		p.play()
		var root = 523.25*pow(2.0,minf(n-1,24)/12.0)
		blip(root,0.25,-9)
		if n >= 4: blip(root*1.26,0.25,-11,0.03)
		if n >= 8: blip(root*1.5,0.3,-11,0.06)
		if n >= 12: blip(root*2.0,0.4,-12,0.09)
		if n >= 16:
			for k in range(4): blip(root*pow(1.26,k)*2.0,0.15,-14,0.12+k*0.05)
	if enabled_haptics:
		Input.vibrate_handheld(18+tier*12,0.6+tier*0.1)
		if tier >= 2:
			await get_tree().create_timer(0.07,true,false,true).timeout
			Input.vibrate_handheld(25+tier*10,1.0)

func fanfare() -> void:
	for k in range(4): blip([659.25,783.99,1046.5,1318.5][k],0.22,-8,k*0.08)
	if enabled_haptics: Input.vibrate_handheld(40,0.8)

func buzz(strength: float = 0.5, ms: int = 15) -> void:
	if enabled_haptics: Input.vibrate_handheld(ms,strength)
